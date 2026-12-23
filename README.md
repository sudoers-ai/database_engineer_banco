# 🏦 Banco Sudoers — Database Engineering

> 🗺️ **Na Jornada, este curso é «O extrato que sumiu».** Você vai modelar o banco, garantir que nenhuma transferência crie ou some com dinheiro, provar que consegue recuperar tudo depois de um incidente, proteger os dados com criptografia e documentar quem pode ver o quê.
> Veja onde ele fica no [Mapa da Jornada](https://sudoers-ai.github.io/#/mapa/database_engineer_banco) e [como a Jornada funciona](https://sudoers-ai.github.io/#/como).

> **Bloco B5 — Dados: Modelagem, Armazenamento e Governança.** Trilha prática
> em três laboratórios de 3 horas. Você só precisa de Docker: tudo roda em
> containers na sua máquina, com dados 100% sintéticos.

O Banco Sudoers vai lançar um serviço simples de **contas, transferências
internas e extrato**. Você é a pessoa de dados do time: vai modelar o banco,
garantir que nenhuma transferência crie ou some com dinheiro, provar que
consegue recuperar tudo depois de um incidente, proteger os dados com
criptografia e documentar quem pode ver o quê.

Um mesmo caso do começo ao fim: o banco que você cria no Lab 1 é o que você
recupera no Lab 2 e governa no Lab 3.

> 📦 **O que já vem pronto neste repositório:**
>
> * os **scripts** do ambiente, da conferência (`make conferir`) e da recuperação de quem faltou (`make ponto-de-partida`);
> * o **gerador de dados sintéticos**, que você executa no Lab 1 (10 mil clientes, 12 mil contas e 400 mil transferências, sempre os mesmos números);
> * os **roteiros de segurança** do Lab 2, que guiam a criação das chaves e dos certificados de treinamento. Nenhuma chave ou certificado vem no repositório: você os cria no próprio lab.
>
> O seu trabalho é rodar, entender, medir e decidir; não digitar o sistema do zero.

---

## 🎯 O que você vai aprender

| Lab | Pergunta que você vai saber responder | Com o quê |
|---|---|---|
| 1 | "Como garantir que uma transferência nunca debita sem creditar, nem roda duas vezes?" | modelagem no dbdiagram.io, chaves, `CHECK`, transação, idempotência, `EXPLAIN ANALYZE` |
| 2 | "Apagaram o extrato. Quanto perdemos, em quanto tempo voltamos, e o backup está protegido?" | `pg_dump`/`pg_restore`, RPO e RTO medidos, `gpg`, TLS com `verify-full`, `pgcrypto` |
| 3 | "Quem pode ver o CPF do cliente? E como você prova?" | inventário de dados, perfis com `GRANT`/`REVOKE`, visão com dados mínimos, checklist de controles |

Ao final, a turma entrega: **modelo de dados, justificativa das decisões
(ADR), banco implementado, recuperação comprovada, controles de criptografia
e documentação de governança**.

---

## 🏗️ O ambiente

Um servidor PostgreSQL 16 num container, com três "discos" separados de
propósito:

```
                 ┌───────────────────────────────────────────┐
  make psql ───► │  producao  (PostgreSQL 16)                │
  make carga     │  localhost:5470                           │
  (o "app")      │                                           │
                 │  banco_sudoers     o banco do Banco       │
                 │  banco_restaurado  a cópia isolada (Lab 2)│
                 └──────┬──────────────────┬─────────────────┘
                        │                  │
          ┌─────────────▼──────┐   ┌───────▼─────────────────┐
          │ /backup            │   │ /cofre                  │
          │ as CÓPIAS (dumps)  │   │ as CHAVES (backup,      │
          │                    │   │ campos, AC do TLS)      │
          └────────────────────┘   └─────────────────────────┘
```

* O banco `banco_sudoers` nasce **vazio**. No Lab 1 você roda o modelo e a
  carga sintética, que já estão prontos em `labs/1_modelagem/sql/`.
* `/backup` e `/cofre` são volumes diferentes: guardar a chave junto com a
  cópia que ela protege anula a proteção. Esse é um dos assuntos do Lab 2.

---

## ✅ Pré-requisitos

* [ ] **Docker** e **Docker Compose v2** (o comando é `docker compose`, com espaço)
* [ ] **`make`** — todos os comandos da trilha começam com ele
* [ ] ~1 GB de RAM livre e ~1 GB de disco para a imagem
* [ ] Um navegador, para o [dbdiagram.io](https://dbdiagram.io/d) (gratuito; não precisa de conta para desenhar)

> **Você não precisa instalar PostgreSQL nem cliente nenhum.** Tudo roda
> dentro do container.

A turma tem **dois perfis**: quem usa **Windows** e quem usa **Linux**. Os
labs são os mesmos para os dois; o que muda é a preparação da máquina e o
terminal onde você digita. Escolha o seu e faça o guia uma vez só, **antes
da primeira aula**:

| Perfil | Guia de preparação | Onde você digita os comandos | Tempo |
|---|---|---|---|
| 🪟 **Windows 10 ou 11** | **[Preparando o Windows](./docs/windows.md)** (WSL2 + Docker) | no terminal do **Ubuntu (WSL)**, nunca no PowerShell | ~20 min |
| 🐧 **Ubuntu** (22.04 ou 24.04) | **[Preparando o Ubuntu](./docs/linux.md)** (Docker Engine) | no terminal do Ubuntu | ~10 min |

> 🏢 **Computador ou rede da empresa?** Comece por **[Computador e rede da empresa](./docs/ambiente_corporativo.md)**:
> o que pedir à TI, Docker sem o Docker Desktop (Docker Engine no WSL),
> imagem do registro interno ou em arquivo, proxy e certificado da empresa.
> O Podman aparece lá como **alternativa em validação**.

Ao terminar o guia, volte para cá e continue do passo
[3. Confira o terreno](#3-confira-o-terreno).

### 🪟 Perfil Windows

* Tudo roda dentro do **WSL2** (um Ubuntu dentro do Windows). O Docker pode
  ser o **Docker Desktop** ou, em computador da empresa sem licença, o
  **Docker Engine instalado no próprio Ubuntu** (opção B do guia). Depois de
  instalado, **todos os comandos da trilha são digitados no terminal do
  Ubuntu**, nunca no PowerShell nem no Prompt de Comando: eles não têm
  `make` e não rodam os scripts.
* O repositório fica **dentro do Ubuntu** (`~/jornada/database_engineer_banco`), não
  numa pasta do Windows (`/mnt/c/...`).
* Para editar as entregas, abra a pasta no VS Code a partir do Ubuntu, com
  `code .` (o VS Code instala sozinho a extensão do WSL), ou no Explorador
  de Arquivos com `explorer.exe .`.

### 🐧 Perfil Ubuntu

* O Docker roda direto no sistema: é o caminho mais simples.
* Se você já tem Docker, confira com `docker compose version` (com espaço).
  Se responder com um número de versão, falta só o `make`:

  ```bash
  sudo apt update && sudo apt install -y make git
  ```

* O [Podman](./docs/ambiente_corporativo.md#ubuntu-podman-alternativa-em-validação) é uma
  **alternativa em validação**: use-o só depois que o instrutor rodar a
  trilha completa com ele e liberar para a turma.

> Usa Mac? Não é um perfil da turma, mas há um [guia](./docs/mac.md).

Se você tem um PostgreSQL instalado na máquina, ele **não atrapalha**: a
porta deste repositório (5470) é outra.

---

## ▶️ Começando em 5 minutos (o preflight)

Faça esta parte **antes da primeira aula**. Ela baixa a imagem do PostgreSQL
(uns 450 MB) e confere cada ferramenta que os três labs usam.

### 1. Baixe o repositório

Digite uma linha de cada vez:

```bash
mkdir -p ~/jornada
cd ~/jornada
git clone https://github.com/sudoers-ai/database_engineer_banco.git
cd database_engineer_banco
```

É a mesma pasta do botão **Instalar**, então a Jornada reconhece a cópia. Se ela já estiver aberta, recarregue a página.

Já baixou em outra pasta e ainda não clicou em **Instalar**? No terminal, crie a pasta com `mkdir -p ~/jornada`, mova o curso com `mv ~/database_engineer_banco ~/jornada/` (se você baixou em outro lugar, troque `~/database_engineer_banco` por ele) e recarregue a página. Se já clicou, peça ajuda na Recepção da Liga antes de mover.

(Se você seguiu um dos guias de preparação, já fez isso. No Windows, dentro
do terminal do Ubuntu.)

### 2. Confira se você tem o `make`

<!-- rodar: shell -->
```bash
make --version
```

Tem que aparecer a versão, em algo como:

```text
GNU Make 4.3
```

Se aparecer `make: command not found` (ou `comando não encontrado`):

* **no Windows**, você provavelmente está no PowerShell. Abra o terminal do
  **Ubuntu** e veja o [guia de preparação](./docs/windows.md);
* **no Ubuntu**, instale com o comando da tabela do
  [perfil Ubuntu](#-perfil-ubuntu) e repita este passo.

### 3. Confira o terreno

<!-- rodar: shell -->
```bash
make verificar
```

Ele checa Docker, Compose, porta e memória, e diz em português o que fazer
se algo estiver errado:

```
Conferindo o ambiente

  ✅ Docker respondendo (29.9.0)
  ✅ Docker Compose v2 (5.6.0)
  ✅ porta 5470 livre
  ✅ memória disponível para o Docker: 31 GB

Tudo certo.
```

> Se a porta estiver ocupada, a mensagem diz qual linha do arquivo `.env`
> trocar. Não precisa mexer em mais nada.

### 4. Rode o preflight

<!-- rodar: shell -->
```bash
make preflight
```

Ele sobe o banco e testa, dentro do container, tudo o que os labs vão usar:

```
...
Preflight: as ferramentas dos três labs

  ✅ PostgreSQL no ar 16.16 (Debian 16.16-1.pgdg13+1)
  ✅ pg_dump e pg_restore (Lab 2) pg_dump (PostgreSQL) 16.16 (Debian 16.16-1.pgdg13+1)
  ✅ pgbench, para a carga (Lab 2) pgbench (PostgreSQL) 16.16 (Debian 16.16-1.pgdg13+1)
  ✅ gpg, cifra o backup (Lab 2) gpg (GnuPG) 2.4.7
  ✅ openssl, certificados TLS (Lab 2) OpenSSL 3.5.10 1 Dec 2026 (Library: OpenSSL 3.5.10 1 Dec 2026)
  ✅ pgcrypto disponível (Lab 2) versão 1.3
  ✅ pasta /backup gravável (cópias) ok
  ✅ pasta /cofre gravável (chaves) permissão 700
  ✅ arquivos do repositório visíveis /repo

Pronto para o Lab 1. Até a aula, pode desligar com make derruba.
```

Algum ❌? Rode `make diagnostico` e mande a saída ao instrutor **antes** da
aula.

### 5. Veja onde você está

<!-- rodar: shell -->
```bash
make status
```

```
  producao   no ar   PostgreSQL 16.16   banco_sudoers: 7582 kB   porta 5470

  Lab 1  Modelagem e implementação
    ⬜  etapa 1   conta  O seu modelo e a transferência
    ⬜  etapa 2   conta  A carga e a transferência atômica
    ⬜  etapa 3   conta  O extrato rápido e o ADR
  Lab 2  Backup, recuperação e criptografia
    ⬜  etapa 4   conta  O backup, o incidente e a recuperação
    ⬜  etapa 5   conta  O backup cifrado e a chave no cofre
    ⬜  etapa 6   conta  A conexão com TLS
    ⬜  etapa 7   conta  A renda cifrada e o relatório
  Lab 3  Governança, acessos e consolidação
    ⬜  etapa 8   conta  O inventário dos dados
    ⬜  etapa 9   conta  Os perfis, a visão e os testes de acesso
    ⬜  etapa 10  conta  O checklist e o ADR revisado
  Extras (opcionais, não contam)
    ⬜  etapa 11  extra  Recuperação até um instante (PITR)

  Etapas que contam: 0 de 10

  Chamados do dia a dia  (abra um com: make cenario c=j1)
  ...

  ➡️  Você está no começo da trilha. Abra o roteiro do Lab 1: labs/1_modelagem/README.md
  O detalhe de uma etapa: make conferir e=1   (ou de um lab inteiro: make conferir l=1)
```

É o seu "onde eu parei?". Leia assim:

* **a primeira linha** é o banco: tem que dizer `no ar`. Se disser
  `desligado` ou `não criado`, rode `make subir`.
* **as linhas dos labs** mostram o que já está feito (✅) e o que falta (⬜).
  Agora está tudo em ⬜: você ainda não começou.
* **a linha com ➡️** diz qual é o próximo lab e qual roteiro abrir.

Rode este comando no começo de toda aula. A seção
[Onde eu parei? Fiz certo?](#-onde-eu-parei-fiz-certo) explica os detalhes.

---

## 🚪 O que subiu

| Nó | Container | Endereço | Bancos |
|---|---|---|---|
| `producao` | `dbb_producao` | `localhost:5470` | `banco_sudoers` (e, no Lab 2, `banco_restaurado`) |

Usuário `sudoers`, senha `password` (de laboratório). Duas formas de entrar:

```bash
make psql      # abre o psql (o "prompt do banco")   - saia com \q
make bash      # abre um terminal DENTRO do servidor - saia com exit
```

O `make bash` é o equivalente a entrar por SSH no servidor: é lá que rodam
`pg_dump`, `gpg` e `openssl`.

---

## 📖 Como ler os roteiros

Todo bloco de comando dos roteiros diz **onde** ele deve ser colado:

| Aviso antes do bloco | Onde colar |
|---|---|
| 🖥️ **No seu terminal** | no terminal da sua máquina, na pasta do repositório |
| 🐘 **No psql** | dentro do `make psql` (o prompt mostra `banco_sudoers=#`) |
| 📦 **No terminal do servidor** | dentro do `make bash` (o prompt mostra `postgres@producao`) |
| 🌐 **No dbdiagram** | no navegador, em https://dbdiagram.io/d |

> **Dica:** deixe três janelas abertas: o seu terminal, o psql e o terminal
> do servidor. Errar de janela é o erro número 1 desta disciplina.

### O começo de cada aula, em cada perfil

| | 🪟 Windows | 🐧 Linux |
|---|---|---|
| 1. Ligar o Docker | opção A: abra o **Docker Desktop** e espere a baleia parar. Opção B (Docker Engine no Ubuntu): nada, ele sobe sozinho | já está ligado (se não: `sudo systemctl start docker`) |
| 2. Abrir o terminal | menu Iniciar → **Ubuntu** | o terminal do Ubuntu |
| 3. Entrar na pasta | `cd ~/jornada/database_engineer_banco` | `cd ~/jornada/database_engineer_banco` (ou onde você clonou) |
| 4. Subir e ver onde parou | `make subir && make status` | `make subir && make status` |
| Mais terminais | nova aba do Windows Terminal → Ubuntu, e o `cd` do passo 3 | nova aba do terminal, e o `cd` do passo 3 |
| Colar blocos de comando | `Ctrl+Shift+V` ou botão direito | `Ctrl+Shift+V` |
| Editar as entregas | `code .` ou `explorer.exe .` no Ubuntu | o editor que preferir |

Cada roteiro começa com uma tabela de tempo, tem uma conferência ao fim de
cada **etapa** (`make conferir e=N`) e outra ao fim do lab. As duas olham o
estado do banco e dos arquivos (não o que você digitou).

---

## 🗺️ A trilha

**Siga na ordem**: cada lab parte do banco como o anterior deixou.

| Lab | Tema | Tempo | A prova de que deu certo |
|---|---|---|---|
| 1 | [Modelagem e implementação](./labs/1_modelagem/README.md) | 180 min | `make conferir l=1` + o seu ADR |
| 2 | [Backup, recuperação e criptografia](./labs/2_backup_criptografia/README.md) | 180 min | `make conferir l=2` + o relatório de recuperação |
| 3 | [Governança, acessos e consolidação](./labs/3_governanca/README.md) | 180 min | `make conferir l=3` + inventário, checklist e apresentação |

### As etapas do passo a passo

Os três labs se dividem em 10 etapas que **contam** e uma **extra**, que é
opcional e não conta. Cada uma tem a sua conferência.

| Etapa | O que você entrega | Lab | Conta ou extra | Confira |
|---|---|---|---|---|
| 1 | o seu modelo, as tabelas e as funções | 1 (1.1 a 1.5) | conta | `make conferir e=1` |
| 2 | a carga e a transferência atômica | 1 (1.6 a 1.8) | conta | `make conferir e=2` |
| 3 | o índice do extrato e o ADR | 1 (1.9 e 1.10) | conta | `make conferir e=3` |
| 4 | o backup, o incidente e a recuperação | 2 (2.1 a 2.7) | conta | `make conferir e=4` |
| 5 | o backup cifrado e a chave no cofre | 2 (2.8 e 2.9) | conta | `make conferir e=5` |
| 6 | a conexão com TLS | 2 (2.10) | conta | `make conferir e=6` |
| 7 | a renda cifrada, o relatório e a estratégia | 2 (2.11 e 2.12) | conta | `make conferir e=7` |
| 8 | o inventário dos dados | 3 (3.1 e 3.2) | conta | `make conferir e=8` |
| 9 | os perfis, a visão e os testes de acesso | 3 (3.3 a 3.5) | conta | `make conferir e=9` |
| 10 | o checklist e o ADR revisado | 3 (3.6) | conta | `make conferir e=10` |
| 11 | a recuperação até um instante (PITR) | [demonstração](./demos/pitr/README.md) | extra | `make conferir e=11` |

### Entre uma aula e outra

O ambiente guarda **tudo** (banco, backups e chaves) entre as aulas:

```bash
make derruba     # no fim da aula: para o container e MANTÉM tudo
make subir       # no começo da próxima: volta de onde parou
make status      # onde eu parei?
```

> **Faltou numa aula?** Com `make ponto-de-partida l=1` a Liga restaura o
> banco do fim do Lab 1 para você seguir (`l=2`, o do fim do Lab 2). Leia o roteiro que você perdeu mesmo assim: as perguntas dele
> caem na apresentação do Lab 3.
>
> Antes de rodar, saiba: o que a Liga restaura por você deixa de contar. Com
> `l=1`, a etapa 2 (depois do incidente do Lab 2, a 4 no lugar dela); com
> `l=2`, as etapas 2, 4, 5 e 6; com `l=3`, as etapas 2, 4, 5, 6 e 9. O que
> você já tinha feito continua contando.

---

## 🧭 Onde eu parei? Fiz certo?

Dois comandos acompanham você pelos três labs. Eles olham o **estado** do
banco e dos arquivos (as tabelas, os backups, as chaves, os perfis), e não o
que você digitou. E só **leem**: nada é alterado, então pode rodar quantas
vezes quiser.

```bash
make status          # onde eu parei?  o banco, as etapas e os chamados
make conferir e=5    # fiz certo?      uma etapa (aqui, a 5)
make conferir l=2    # fiz certo?      um lab inteiro (aqui, o 2), item por item
```

### `make status` — onde eu parei?

É o comando do **começo** de cada aula. Este é o de quem terminou o Lab 1:

```
  producao   no ar   PostgreSQL 16.16   banco_sudoers: 216 MB   porta 5470

  Lab 1  Modelagem e implementação
    ✅  etapa 1   conta  O seu modelo e a transferência
    ✅  etapa 2   conta  A carga e a transferência atômica
    ✅  etapa 3   conta  O extrato rápido e o ADR
  Lab 2  Backup, recuperação e criptografia
    ⬜  etapa 4   conta  O backup, o incidente e a recuperação
    ⬜  etapa 5   conta  O backup cifrado e a chave no cofre
    ⬜  etapa 6   conta  A conexão com TLS
    ⬜  etapa 7   conta  A renda cifrada e o relatório
  Lab 3  Governança, acessos e consolidação
    ⬜  etapa 8   conta  O inventário dos dados
    ⬜  etapa 9   conta  Os perfis, a visão e os testes de acesso
    ⬜  etapa 10  conta  O checklist e o ADR revisado
  Extras (opcionais, não contam)
    ⬜  etapa 11  extra  Recuperação até um instante (PITR)

  Etapas que contam: 3 de 10

  Chamados do dia a dia  (abra um com: make cenario c=j1)
  ...

  ➡️  Continue na etapa 4 - O backup, o incidente e a recuperação: labs/2_backup_criptografia/README.md
  O detalhe de uma etapa: make conferir e=4   (ou de um lab inteiro: make conferir l=1)
```

✅ é o que já está feito, ⬜ o que falta, e a linha com ➡️ diz qual roteiro
abrir. Depois das etapas vêm os [chamados](#-os-chamados-do-dia-a-dia).

Nas etapas que pedem um documento, o ✅ do `make status` segue a mesma regra
do `make conferir`: o modelo em branco, sem os `(preencha)` ou com um campo
`(preencha: ...)` esquecido não conta.

### `make conferir` — fiz certo?

`make conferir e=N` é o comando do fim de cada **etapa** (o roteiro lembra
você): o entregável dela precisa estar preenchido. `make conferir l=N` é o do
fim de cada **lab** (1, 2 ou 3), e serve também no meio, para ver o que ainda
falta: ali um entregável por preencher é só um lembrete. Os dois mostram um
item por linha:

| Símbolo | Quer dizer | O que fazer |
|---|---|---|
| ✅ | Está feito e está certo | Nada |
| ❌ | Falta fazer, ou ficou diferente do esperado | O texto entre parênteses diz qual seção do roteiro resolve. Refaça a seção e confira de novo |
| ⚠️ | Um lembrete: um entregável que ainda não existe ou ainda tem campos `(preencha)` | Leia; não impede de seguir. O documento pode ser terminado depois |

Por exemplo, quem chega ao Lab 3 e ainda não criou os perfis vê:

```
Conferindo o Lab 3 - Governança, acessos e consolidação

  ⚠️  entregável: falta entregas/inventario.md (o inventário dos dados). Copie de templates/ e preencha
  ❌ faltam perfis ou usuários (seção 3.3: 01_perfis.sql)
  ❌ falta a visão banco.vw_atendimento_transferencias (seção 3.4)
  ⚠️  entregável: falta entregas/checklist_controles.md (requisito, controle, evidência e pendência). Copie de templates/ e preencha
  ⚠️  entregável: entregas/adr.md ainda tem campos (preencha)

2 itens a corrigir. O texto entre parênteses diz qual seção do roteiro resolve (labs/3_governanca/README.md).

make: *** [Makefile:86: conferir] Error 1
```

Cada ❌ diz o que falta e onde está a solução (`seção 3.3: 01_perfis.sql`,
`seção 3.4`). Os ⚠️ lembram os documentos que a equipe ainda vai escrever.

> A última linha, `make: *** [...] Error 1`, aparece sempre que há um ❌. Não é
> um erro novo: é só o `make` avisando que a conferência não passou.

O que cada conferência olha:

| Comando | Roteiro | O que é conferido |
|---|---|---|
| `make preflight` | [este README](#4-rode-o-preflight) | antes da primeira aula: Docker, porta, memória e as ferramentas dos três labs |
| `make conferir e=N` | a tabela [das etapas](#as-etapas-do-passo-a-passo) | só a etapa `N`, com o entregável dela |
| `make conferir l=1` | [Lab 1](./labs/1_modelagem/README.md) | o seu modelo, as tabelas, as funções, a carga, o índice do extrato, as 4 invariantes e uma transferência de teste (desfeita no fim); o ADR |
| `make conferir l=2` | [Lab 2](./labs/2_backup_criptografia/README.md) | o backup cifrado e a chave que o abre, a cópia isolada e a produção com as invariantes fechando, o TLS com `verify-full`, a renda cifrada; o relatório e a estratégia |
| `make conferir l=3` | [Lab 3](./labs/3_governanca/README.md) | os perfis e os usuários, os privilégios de cada um, a visão do atendimento; o inventário, o checklist e o ADR revisado |

### Voltando para a aula seguinte

1. Ligue o Docker e abra o terminal na pasta do repositório (o passo a passo
   de cada perfil está em
   [o começo de cada aula](#o-começo-de-cada-aula-em-cada-perfil)).
2. Suba o ambiente: `make subir`. O banco, os backups e as chaves continuam
   onde você deixou.
3. Rode `make status` e leia a linha com ➡️.
4. Abra o roteiro que ela indica e continue de onde parou. Na dúvida sobre o
   que já fez dentro do lab, `make conferir l=N` mostra item por item.
5. Ao terminar uma etapa, `make conferir e=N`; ao terminar o lab, `make conferir l=N`.
6. Ao fim da aula, `make derruba` para o container e **mantém** tudo.

---

## 📺 Recursos complementares

Os vídeos abaixo, do canal da Sudoers, explicam os fundamentos que esta
trilha coloca em prática.

- [Aula 02 - Transacional](https://www.youtube.com/watch?v=e5jm15ui1T0&list=PLD3-a_5KsN3kBwoeBT78q1ZyARwtwhjwT&index=13) — o tipo de banco que você vai modelar (antes do Lab 1)  
- [Aula 03 - A importância do ACID](https://www.youtube.com/watch?v=3GlHqI0LP9w&list=PLD3-a_5KsN3kBwoeBT78q1ZyARwtwhjwT&index=14) — atomicidade é o que garante a transferência (antes do Lab 1)  
- [Aula 16 - A importância da Durabilidade](https://www.youtube.com/watch?v=SbPvboEf5lE&list=PLD3-a_5KsN3kBwoeBT78q1ZyARwtwhjwT&index=37) — o que "confirmado" significa para o banco (antes do Lab 2)  
- [Curso de SQL Básico](https://www.youtube.com/watch?v=aQd5_vcn18U&list=PLD3-a_5KsN3nuXukrq8kCYtxnZR4FD2nJ) — se o `SELECT`, o `INSERT` e o `UPDATE` ainda não são naturais para você, comece por aqui  

**Antes do Lab 1 — modelagem**
- [SQL Básico 15 - Fazendo DDL's](https://www.youtube.com/watch?v=BRz-hU7FLr0&list=PLD3-a_5KsN3nuXukrq8kCYtxnZR4FD2nJ) (14 min) — tabelas, chaves e restrições  
- [PostgreSQL Administração 11 - Criando Índices](https://www.youtube.com/watch?v=SxnGayoD3_4&list=PLD3-a_5KsN3keC87CbcW8qSiWlFy7G7bA) (10 min) — para a seção 1.9  

**Antes do Lab 2 — backup e conexão segura**
- [PostgreSQL Backup/Restore 01 - Backup de Databases](https://www.youtube.com/watch?v=aCvAFbOzfLY&list=PLD3-a_5KsN3mhIuEYsg6mgViiEUzxlfgb) (11 min) — o backup lógico (seção 2.2)  
- [PostgreSQL Backup/Restore 05 - Restauração com pg_restore](https://www.youtube.com/watch?v=6r1nzXiFN7I&list=PLD3-a_5KsN3mhIuEYsg6mgViiEUzxlfgb) (4 min) — para a restauração isolada (seção 2.5)  
- [PostgreSQL Backup/Restore 11 - Testando um Backup](https://www.youtube.com/watch?v=OWI3H_FAoJg&list=PLD3-a_5KsN3mhIuEYsg6mgViiEUzxlfgb) (3 min) — backup que ninguém restaurou não é backup  
- [PostgreSQL Administração 15 - pg_hba.conf (parte 1)](https://www.youtube.com/watch?v=D3U5xL1RHLc&list=PLD3-a_5KsN3keC87CbcW8qSiWlFy7G7bA) (6 min) — quem pode se conectar, e como (seção 2.10)  
- [PostgreSQL Administração 15 - pg_hba.conf (parte 2)](https://www.youtube.com/watch?v=h4ItkK634Hs&list=PLD3-a_5KsN3keC87CbcW8qSiWlFy7G7bA) (10 min) — continuação  

**Antes da demonstração de PITR**
- [PostgreSQL Backup/Restore 07 - Preparação Backup PITR](https://www.youtube.com/watch?v=hXJ6WFIgvkY&list=PLD3-a_5KsN3mhIuEYsg6mgViiEUzxlfgb) (9 min) — ligando o arquivamento  
- [PostgreSQL Backup/Restore 09 - Restaurando o Cluster (parte 1)](https://www.youtube.com/watch?v=O5knybvQKss&list=PLD3-a_5KsN3mhIuEYsg6mgViiEUzxlfgb) (11 min) — a recuperação até um instante  
- [PostgreSQL Backup/Restore 09 - Restaurando o Cluster (parte 2)](https://www.youtube.com/watch?v=nQej5GD2u_0&list=PLD3-a_5KsN3mhIuEYsg6mgViiEUzxlfgb) (11 min) — continuação  

**Antes do Lab 3 — acessos e governança**
- [PostgreSQL Administração 13 - Usuários e Superusuários](https://www.youtube.com/watch?v=V4ANqij-jns&list=PLD3-a_5KsN3keC87CbcW8qSiWlFy7G7bA) (6 min) — por que a aplicação não usa o superusuário  
- [PostgreSQL Administração 16 - Regras e Privilégios](https://www.youtube.com/watch?v=syc1McI2Mcc&list=PLD3-a_5KsN3keC87CbcW8qSiWlFy7G7bA) (7 min) — as *roles* da seção 3.3  
- [SQL Básico 16 - Criando Visões e Esquemas](https://www.youtube.com/watch?v=bCsTWI1luyc&list=PLD3-a_5KsN3nuXukrq8kCYtxnZR4FD2nJ) (8 min) — para a visão com dados mínimos (seção 3.4)  
- [Governança de Dados](https://www.youtube.com/watch?v=SaSXiymcBUE&list=PLD3-a_5KsN3kBwoeBT78q1ZyARwtwhjwT) (7 min) — por que governar  
- [Ferramentas e metodologia para governança](https://www.youtube.com/watch?v=p-1COTAHoS4&list=PLD3-a_5KsN3kBwoeBT78q1ZyARwtwhjwT) (4 min) — como governar  

> ⚠️ **Assista pelo conceito e siga os comandos do roteiro.** Os cursos de
> PostgreSQL foram gravados entre 2020 e 2022, em máquinas virtuais e numa versão
> mais antiga do banco. Três diferenças que você vai notar:
>
> * o vídeo fala em *master* e *slave*; aqui, **primário** e **réplica**;
> * os de restauração falam em `recovery.done`, do tempo do `recovery.conf`. Desde
>   a versão 12 esse arquivo não existe: usa-se o `recovery.signal`;
> * os caminhos e o `pg_ctlcluster` são do Ubuntu; aqui tudo roda em containers.

### 🎓 A Jornada DBRE — o curso completo

O curso **DBRE com PostgreSQL** (65 aulas, gravadas em 2026) é a Jornada DBRE
inteira. As aulas abaixo são as que tocam nos três labs desta disciplina; as
demais, que vão muito além do Banco Sudoers, ficam em **Para aprofundar**. A
[playlist completa](https://www.youtube.com/playlist?list=PLJduK3kNxbUY) está no canal.

**Antes do Lab 1 — modelagem, transações e índices**
- [Aula 25 – Isolamento e lock na prática: achando a transação travada](https://www.youtube.com/watch?v=7GVTNMD6Vk8&list=PLJduK3kNxbUY) — a transação travada e o lock ao vivo (antes do Lab 1)  
- [Aula 26 – Lock e deadlock ao vivo: como acontecem e como resolver](https://www.youtube.com/watch?v=BGEDnnxpUS0&list=PLJduK3kNxbUY) — lock e deadlock na prática (antes do Lab 1)  
- [Aula 27 – Lost update: por que o saldo some no modelo otimista](https://www.youtube.com/watch?v=vVrb0l3zqU8&list=PLJduK3kNxbUY) — o problema de concorrência que a transação do Lab 1 resolve  
- [Aula 28 – Índices: B-tree, BRIN, GIN, parcial, composto e por função](https://www.youtube.com/watch?v=_sRusdTE9Eo&list=PLJduK3kNxbUY) — os tipos de índice, como na seção 1.9  
- [Aula 29 – EXPLAIN na prática: do Seq Scan ao índice](https://www.youtube.com/watch?v=WlzrI0-Kv38&list=PLJduK3kNxbUY) — lendo o EXPLAIN, como na seção 1.9  
- [Aula 31 – Índices têm custo: impacto na escrita, ordem crescente e quem cria](https://www.youtube.com/watch?v=Pf3tWHhqqBM&list=PLJduK3kNxbUY) — o custo de cada índice na escrita (seção 1.9)  

**Antes do Lab 2 — durabilidade, backup e recuperação**
- [Aula 23 – Durabilidade, WAL e streaming: ler o log para fazer CDC](https://www.youtube.com/watch?v=lddXcbE1zPs&list=PLJduK3kNxbUY) — o que “confirmado” significa para o banco (antes do Lab 2)  
- [Curso de PostgreSQL Backup/Restore 02 - Backup de Cluster](https://www.youtube.com/watch?v=Om-15zGDuzA&list=PLJduK3kNxbUY) — o backup de todo o cluster (antes do Lab 2)  
- [Aula 44 – PITR na prática: XID, WAL arquivado e ponto de parada](https://www.youtube.com/watch?v=fySnGuh1IAc&list=PLJduK3kNxbUY) — PITR na prática, como na demonstração de PITR  
- [Curso de PostgreSQL Backup/Restore 18 - Backup Completo](https://www.youtube.com/watch?v=VgJZkfZ7H8A&list=PLJduK3kNxbUY) — o backup físico completo (antes do Lab 2)  
- [Curso de PostgreSQL Backup/Restore 19 - Restauração Completa](https://www.youtube.com/watch?v=hGBex5pCHAw&list=PLJduK3kNxbUY) — a restauração física completa (antes do Lab 2)  

**Para aprofundar — a Jornada DBRE além dos três labs**

*O papel do DBRE e a confiabilidade*
- [Aula 01 – O que faz um DBRE: evolução do DBA, automação e diagnóstico](https://www.youtube.com/watch?v=oD7z6PWY4Hg&list=PLJduK3kNxbUY)  
- [Aula 02 – Banco ou aplicação: quem leva a culpa e o papel do DBRE](https://www.youtube.com/watch?v=1NKde0WwIb8&list=PLJduK3kNxbUY)  
- [Aula 03 – Confiabilidade, monitoramento e observabilidade](https://www.youtube.com/watch?v=UJb3nFhQ34s&list=PLJduK3kNxbUY)  
- [Aula 04 – Desafios do DBRE: vários bancos, IaC, CI/CD e teste de backup](https://www.youtube.com/watch?v=TUQ-UUhfkaQ&list=PLJduK3kNxbUY)  
- [Aula 05 – MTTD e MTTR: o caso do transaction ID wraparound](https://www.youtube.com/watch?v=xsfj8Ih5hxo&list=PLJduK3kNxbUY)  

*Sistema operacional, memória e kernel*
- [Aula 06 – Hierarquia de memória e o papel do kernel](https://www.youtube.com/watch?v=XG-pjlDZ468&list=PLJduK3kNxbUY)  
- [Aula 07 – Blocos limpos e sujos, blocos de 4 KB e read-ahead](https://www.youtube.com/watch?v=zUYhogSSo9M&list=PLJduK3kNxbUY)  
- [Aula 08 – Processos x threads: MySQL x PostgreSQL](https://www.youtube.com/watch?v=fSEBE86KADQ&list=PLJduK3kNxbUY)  
- [Aula 09 – Troca de contexto: por que muitas conexões derrubam o PostgreSQL](https://www.youtube.com/watch?v=ymJpCcFhUKI&list=PLJduK3kNxbUY)  
- [Aula 10 – Memória virtual, swap e page fault](https://www.youtube.com/watch?v=VX1jQGBBee0&list=PLJduK3kNxbUY)  
- [Linux (4.41) - Fazendo SWAP](https://www.youtube.com/watch?v=xa_hb4Mew6A&list=PLJduK3kNxbUY)  
- [Aula 12 – Swappiness e swap em servidor de banco dedicado](https://www.youtube.com/watch?v=nP6ylmgAZSY&list=PLJduK3kNxbUY)  
- [Aula 13 – Huge Pages e o TLB](https://www.youtube.com/watch?v=XvyXWeNqWJY&list=PLJduK3kNxbUY)  
- [Aula 14 – OOM Killer: caso real de banco que morria](https://www.youtube.com/watch?v=obDp3KJgKvg&list=PLJduK3kNxbUY)  

*Disco, RAID e sistema de arquivos*
- [Aula 15 – HD, SSD e NVMe: IOPS e escolha de disco para banco de dados](https://www.youtube.com/watch?v=P70copCOPFQ&list=PLJduK3kNxbUY)  
- [Aula 16 – Read-ahead, NVMe e desgaste do SSD](https://www.youtube.com/watch?v=t2dxHMyiiL8&list=PLJduK3kNxbUY)  
- [Aula 17 – Dirty pages e algoritmo de elevador para disco](https://www.youtube.com/watch?v=aBJkBz5hxUI&list=PLJduK3kNxbUY)  
- [Aula 18 – Partições, file systems e inodes: o caso Cassandra](https://www.youtube.com/watch?v=VvEnX9NGGvA&list=PLJduK3kNxbUY)  
- [Aula 19 – RAID 0, 1, 5 e 10 para bancos de dados](https://www.youtube.com/watch?v=AFsDXzVvMzM&list=PLJduK3kNxbUY)  
- [Aula 20 – LVM a quente e snapshots](https://www.youtube.com/watch?v=fsIcTXfH8CI&list=PLJduK3kNxbUY)  
- [Aula 21 – Caso real: tuning de Linux e 18 milhões de transações por dia](https://www.youtube.com/watch?v=qovHVFaTbT8&list=PLJduK3kNxbUY)  

*Desempenho e manutenção*
- [Aula 22 – Tamanho de bloco do banco: OLTP x analítico e impacto na performance](https://www.youtube.com/watch?v=umBf9bjdCJs&list=PLJduK3kNxbUY)  
- [Aula 24 – Bloat em índices, VACUUM e autovacuum: manutenção no PostgreSQL](https://www.youtube.com/watch?v=SF9HAYY5hLE&list=PLJduK3kNxbUY)  

*Observabilidade e métricas*
- [Aula 32 – Sinais vitais do banco: saúde, performance, capacidade e segurança](https://www.youtube.com/watch?v=NB-Ta5_ryH0&list=PLJduK3kNxbUY)  
- [Aula 33 – Métricas de banco: latência, QPS, CPU, memória, conexões e cache](https://www.youtube.com/watch?v=xquybL1RtCc&list=PLJduK3kNxbUY)  
- [Aula 34 – Estatísticas do PostgreSQL: uso de índices, cache e pg_stat_database](https://www.youtube.com/watch?v=TWfvG4-kQvg&list=PLJduK3kNxbUY)  
- [Aula 35 – Alertas e dashboards: informativo, advertência, crítico e fadiga](https://www.youtube.com/watch?v=HTYj2ZpK438&list=PLJduK3kNxbUY)  
- [Aula 36 – Arquitetura de observabilidade e 3 pilares: logs, métricas e traces](https://www.youtube.com/watch?v=6j0YqUpngEA&list=PLJduK3kNxbUY)  
- [Aula 37 – Ferramentas de observabilidade: ELK, Zabbix, New Relic e Datadog](https://www.youtube.com/watch?v=Cbjol63F6EQ&list=PLJduK3kNxbUY)  
- [Aula 38 – Zabbix x New Relic x Datadog x Prometheus: comparação e integração](https://www.youtube.com/watch?v=lCC64iXoq74&list=PLJduK3kNxbUY)  
- [Aula 39 – Data Observability: métricas, linhagem e ferramentas](https://www.youtube.com/watch?v=tRf2_bHggu8&list=PLJduK3kNxbUY)  
- [Aula 40 – Observabilidade na prática: acessos anormais de madrugada no JBoss](https://www.youtube.com/watch?v=dyolaeOgOP8&list=PLJduK3kNxbUY)  

*Replicação e alta disponibilidade*
- [Aula 47 – Replicação por dentro: WAL, backup full, incrementais e split-brain](https://www.youtube.com/watch?v=QLINiGzj5cY&list=PLJduK3kNxbUY) — você opera isso no curso de cluster e réplica (Database Engineering)  
- [Aula 48 – Log shipping x streaming: latência, RPO, failover e failback](https://www.youtube.com/watch?v=nl3nCJ2iUKg&list=PLJduK3kNxbUY) — você opera isso no curso de cluster e réplica (Database Engineering)  
- [Aula 49 – Criando uma réplica com pg_basebackup: provando que é só leitura](https://www.youtube.com/watch?v=XwDYcuta8DQ&list=PLJduK3kNxbUY) — você opera isso no curso de cluster e réplica (Database Engineering)  
- [Curso de PostgreSQL Replicação 07 -  Catálogo pg stat replication](https://www.youtube.com/watch?v=1jf5DgiL9A8&list=PLJduK3kNxbUY) — você opera isso no curso de cluster e réplica (Database Engineering)  
- [Aula 51 – Réplica fora do ar e réplica síncrona: o que acontece com o primário](https://www.youtube.com/watch?v=wvbYRaL7_10&list=PLJduK3kNxbUY) — você opera isso no curso de cluster e réplica (Database Engineering)  
- [Aula 52 – Alta disponibilidade: janela de inconsistência, DNS e failover](https://www.youtube.com/watch?v=AwkQCTZyyXU&list=PLJduK3kNxbUY) — você opera isso no curso de cluster e réplica (Database Engineering)  
- [Aula 53 – Failover manual: promover a réplica, timeline e que ficou para trás](https://www.youtube.com/watch?v=c7_klZschnw&list=PLJduK3kNxbUY) — você opera isso no curso de cluster e réplica (Database Engineering)  
- [Aula 54 – Split brain: dois masters ao mesmo tempo e por que usar testemunha](https://www.youtube.com/watch?v=Ym4PphgMjCE&list=PLJduK3kNxbUY) — você opera isso no curso de cluster e réplica (Database Engineering)  
- [Aula 55 – Pool de conexões e pgpool: trocar o banco sem derrubar a aplicação](https://www.youtube.com/watch?v=gOi6fsEUoFU&list=PLJduK3kNxbUY) — você opera isso no curso de cluster e réplica (Database Engineering)  
- [Curso de PostgreSQL Replicação 19 - Usando o Switchover](https://www.youtube.com/watch?v=Yo_BKYsYhJQ&list=PLJduK3kNxbUY) — você opera isso no curso de cluster e réplica (Database Engineering)  
- [Curso de PostgreSQL Replicação 11 - Usando o pg rewind](https://www.youtube.com/watch?v=d0LBfmaY3Jo&list=PLJduK3kNxbUY) — você opera isso no curso de cluster e réplica (Database Engineering)  
- [Curso de PostgreSQL Replicação 21 - Daemon Repmgrd](https://www.youtube.com/watch?v=InkMxVbeuAs&list=PLJduK3kNxbUY) — você opera isso no curso de cluster e réplica (Database Engineering)  

*Escala, nuvem e entrega*
- [Aula 59 – Como escalar um banco: scale up, scale out, partição e réplica](https://www.youtube.com/watch?v=6QLbhnJ7U70&list=PLJduK3kNxbUY) — você opera isso no curso de cluster e réplica (Database Engineering)  
- [Aula 60 – Particionamento: tablespace e partição por hash, lista e intervalo](https://www.youtube.com/watch?v=nAXIxMJbE8U&list=PLJduK3kNxbUY) — você opera isso no curso de cluster e réplica (Database Engineering)  
- [Aula 61 – Tabelas particionadas por lista: o custo dos índices](https://www.youtube.com/watch?v=rVtx3upHjWY&list=PLJduK3kNxbUY) — você opera isso no curso de cluster e réplica (Database Engineering)  
- [Aula 62 – Multi-tenancy em banco de dados: banco, schema ou partição](https://www.youtube.com/watch?v=2nMMmqMHS04&list=PLJduK3kNxbUY)  
- [Aula 63 – Banco na nuvem e FinOps: latência e custo](https://www.youtube.com/watch?v=Cda9bu9hlSM&list=PLJduK3kNxbUY)  
- [Aula 64 – Banco de dados e CI/CD: versionar a estrutura](https://www.youtube.com/watch?v=BvWvrZrSaNQ&list=PLJduK3kNxbUY)  
- [Aula 65 – O futuro do DBRE: tendências, livros e certificações](https://www.youtube.com/watch?v=bd6j0-8U9nE&list=PLJduK3kNxbUY)  

Deixe seu like e comentário nos vídeos do YouTube, isso ajuda e incentiva nosso trabalho.

---

## 📚 Material de apoio

* [✅ Checklist do aluno](./docs/checklist.md) — para marcar o que já fez
* [📖 Glossário](./docs/glossario.md) — idempotência, RPO, TLS, RBAC... em português claro
* [❓ FAQ de aula](./docs/faq.md) — erros comuns e como resolver
* [⌨️ Comandos](./docs/comandos.md) — todo `make` e o `docker` equivalente
* [🧩 Modelo de referência em DBML](./modelo/banco_sudoers.dbml) — para colar no dbdiagram.io
* [🎬 Demonstração de WAL e PITR](./demos/pitr/README.md) — material **opcional** de estudo: a recuperação até um instante, na prática (a Aula 03 trata do assunto em conceito)
* [📝 Templates dos entregáveis](./templates/) — ADR, relatório, inventário e checklist
* [🪟 Windows](./docs/windows.md) · [🐧 Ubuntu](./docs/linux.md) — preparação, passo a passo, para os dois perfis da turma
* [🏢 Computador e rede da empresa](./docs/ambiente_corporativo.md) — o que pedir à TI, Docker Engine no WSL, registro interno, proxy, certificado (Podman: em validação)
* [👩‍🏫 Material do instrutor](./instrutor/README.md) — preparação, os seis encontros e avaliação

---

## 🚨 Os chamados do dia a dia

Depois da trilha (ou quando quiser, com o banco no ar), chegam os chamados:
problemas de verdade, criados no seu ambiente, para você diagnosticar e
resolver. São nove, em três níveis.

```bash
make cenarios          # a lista: abertos, resolvidos e as dicas vistas
make cenario c=j1      # abre o chamado j1 e mostra o pedido
make dica c=j1         # a próxima dica (são três)
make conferir c=j1     # resolveu? sem estragar o resto?
make cenario c=0       # desfaz os chamados abertos (os seus arquivos ficam)
```

| Nível | Chamados |
|---|---|
| 🟢 Júnior | `j1` a transferência que não termina · `j2` o acesso do suporte ao extrato · `j3` o backup que diz OK |
| 🟡 Pleno | `p1` a tabela que só cresce · `p2` cobrado duas vezes · `p3` deadlock no fim do mês |
| 🔴 Sênior | `s1` o extrato sumiu · `s2` extrato que ninguém reescreve · `s3` mudança sem janela |

Cada chamado trabalha num banco próprio (`cham_j1`, `cham_p2`...), uma cópia
pequena do Banco Sudoers: o banco dos labs e as suas entregas não são tocados.
O repositório não sabe de tokens. O relógio, o preço das dicas e os tokens de
conhecimento são da Jornada.

---

## 🧰 Comandos do dia a dia

```bash
make ajuda          # lista todos os comandos
make status         # onde eu parei? o banco, as etapas, os chamados e o próximo passo
make psql           # entra no banco
make carga t=30     # simula 30 segundos de transferências pelo "app"
make conferir e=5   # fiz certo? confere a etapa 5 (l=2 confere o Lab 2 inteiro)
make cenario c=j1   # abre um chamado do dia a dia
make derruba        # para tudo, MANTENDO os dados (use ao fim da aula)
make subir          # volta de onde parou
make limpar         # APAGA banco, backups e chaves (pede confirmação)
make diagnostico    # relatório para mandar ao instrutor
```

---

## 🤝 Contribuição

Antes de enviar uma mudança nos roteiros, rode as conferências de quem
mantém o repositório (precisam de Python 3 na máquina; o aluno não precisa):

```bash
python3 tests/conferir_docs.py                            # links, âncoras e comandos make (sem Docker)
make limpar SIM=1 && python3 tests/seguir_trilha.py       # executa os três labs, como um aluno (~2 min)
make testar-conferencias SIM=1                            # tenta enganar o conferir e o status (APAGA o banco)
```

O `seguir_trilha.py` roda cada bloco marcado com `<!-- rodar: ... -->` nos
READMEs, na ordem. Se um roteiro mandar o aluno fazer algo que não
funciona, ele quebra.

## 📜 Licença

Este projeto está licenciado sob a **Licença SUDOERS**.

---

# ➡️ Comece em [labs/1_modelagem/README.md](./labs/1_modelagem/README.md)

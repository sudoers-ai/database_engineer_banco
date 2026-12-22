# Os chamados do dia a dia: como são feitos

> ⬅️ [README principal](../README.md)

Para quem mantém o repositório. O motor é `scripts/cenario.sh`, e os ajudantes que os chamados usam
estão em `scripts/chamados.sh`. Cada chamado é uma pasta com `chamado.md`, `dica1.md` a
`dica3.md`, `abrir.sh`, `desfazer.sh`, `conferir.sh` e, quando há um arquivo para o aluno
corrigir, `arquivo.sh` ou `arquivo.sql` (copiado para `chamados/<c>.sh` ou `.sql` ao abrir).

Regras:

* Cada chamado trabalha no seu banco, `cham_<c>`, uma cópia do schema do Lab 1 com uma carga
  pequena (`cenarios/base.sql`, montada uma vez em `cham_modelo`). O `banco_sudoers` e os
  entregáveis nunca são tocados.
* Usuários do chamado começam com `cham_<c>_`; cópias de arquivos ficam em `/backup/chamados/<c>`.
  O `desfazer.sh` apaga tudo isso.
* A conferência olha o **estado** e o **comportamento** (tentar o que não pode, provocar a
  concorrência), nunca o texto do que o aluno digitou. Só vale com o chamado aberto, e a última
  linha é a que o aluno vê na Jornada.
* `chamados/` e `.cenarios/` estão no `.gitignore`: o repositório nunca ganha commit do aluno.

## Testar

Com o banco no ar (`make subir`):

* `make testar-cenarios`: cada chamado abre, reprova sem solução, mostra as 3 dicas e se desfaz;
* `make testar-cenarios s=PASTA`: além disso, cada `PASTA/<c>.errada*.sh` tem de reprovar e o
  `PASTA/<c>.sh` (a solução) tem de aprovar. As soluções não ficam neste repositório, que é
  público.

* `make testar-conferencias SIM=1` (**apaga** o banco): tenta enganar o `make conferir` e o
  `make status` (modelo em branco, campo esquecido, função ou script com laço sem fim).

Tudo o que o aluno escreve e a conferência executa tem limite de tempo: `LIMITE_SQL` (a função,
30 s) e `LIMITE_SCRIPT` (os scripts, 120 s), em `scripts/comum.sh`.

Os testes guardam o trabalho do aluno (`chamados/`, `.cenarios/`) e devolvem no fim; os chamados
que estavam abertos voltam ao banco do começo.

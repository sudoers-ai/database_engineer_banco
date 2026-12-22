# A transferência que não termina

**De:** Carla, do Atendimento

Três clientes ligaram: transferir da conta **10** no aplicativo fica girando e não termina nunca.
As outras contas estão normais. O relatório de fechamento da Controladoria está rodando agora e
**não pode cair**: se cair, só amanhã.

**O que precisa estar certo:**

* a transferência da conta 10 volta a passar;
* o relatório de fechamento continua rodando;
* se o aplicativo esquecer uma transação aberta de novo, o **próprio banco** a encerra em até
  10 minutos. Vale só para o usuário do aplicativo (`cham_j1_app`) ou para este banco, sem mudar a
  configuração do servidor inteiro.

Tudo acontece no banco **cham_j1**, uma cópia pequena do Banco Sudoers criada só para este chamado.
O banco dos labs não é tocado. Reiniciar o servidor ou derrubar todas as sessões não resolve.

<!-- videos:inicio -->
## 💡 Dica de apoio (grátis)

Esta dica é grátis: o material explica o conceito por trás do chamado, não a resposta.

- [DBRE com PostgreSQL | Aula 25 – Isolamento e lock na prática: achando a transação travada](https://www.youtube.com/watch?v=7GVTNMD6Vk8)
<!-- videos:fim -->

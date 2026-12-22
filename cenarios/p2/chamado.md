# Cobrado duas vezes

**De:** Rafaela, da Controladoria

Há clientes com a mesma transferência debitada duas vezes. O aplicativo repete o pedido quando a
rede falha, com a **mesma chave**, e o banco deveria perceber. Alguém mexeu nisso.

Autorizado pela Controladoria: apagar as repetições indevidas (a **primeira** de cada chave é a
verdadeira) e devolver o dinheiro, guardando antes uma cópia das transferências apagadas na tabela
`banco.duplicatas_p2`, com as mesmas colunas de `transferencias`.

**O que precisa estar certo:**

* cada chave com uma transferência só, e o dinheiro das repetições de volta: saldos e extrato
  batendo (`SELECT * FROM auditoria();`);
* a cópia das apagadas em `banco.duplicatas_p2`;
* o banco **impede** que aconteça de novo, inclusive quando as duas repetições chegam ao mesmo tempo.

O arquivo `chamados/p2.sql` é a função `transferir` que está no ar. Corrija e aplique com
`make sql f=chamados/p2.sql d=cham_p2`. Tudo acontece no banco **cham_p2**, uma cópia pequena do
Banco Sudoers criada só para este chamado.

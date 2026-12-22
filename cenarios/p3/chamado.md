# Deadlock no fim do mês

**De:** Bruno, do Produto

No fim do mês, quando muita gente se paga de volta, o aplicativo mostra erro:
`ERROR: deadlock detected`. Quase sempre são duas pessoas transferindo **uma para a outra** ao
mesmo tempo. Acerte na causa: repetir o pedido até passar não é solução.

**O que precisa estar certo:**

* duas transferências cruzadas (A para B e B para A) não travam uma à outra;
* transferências entre contas que não têm nada a ver continuam andando **ao mesmo tempo**;
* as regras seguem valendo: débito e crédito juntos, sem saldo negativo, sem cobrar duas vezes.

O arquivo `chamados/p3.sql` é a função `transferir` que está no ar. Corrija e aplique com
`make sql f=chamados/p3.sql d=cham_p3`. Tudo acontece no banco **cham_p3**, uma cópia pequena do
Banco Sudoers criada só para este chamado.

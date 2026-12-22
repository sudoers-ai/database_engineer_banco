# O extrato sumiu

**De:** Teresa, diretora de Operações

Às 9h alguém rodou na produção um `DELETE` sem `WHERE` na tabela `banco.lancamentos`: o extrato
de **todas** as contas sumiu. Existe o backup da madrugada,
`/backup/chamados/s1/madrugada.dump` (formato `-Fc`). Desde então os clientes continuaram
transferindo, e as transferências estão lá.

**O que precisa estar certo:**

* o extrato volta **inteiro**, como era: cada lançamento na sua conta, com o seu valor e a sua data,
  inclusive os aportes e o que aconteceu depois do backup;
* nenhuma transferência se perde e nada é inventado;
* a auditoria fecha (`SELECT * FROM auditoria();`).

Tudo acontece no banco **cham_s1**, uma cópia pequena do Banco Sudoers criada só para este chamado.
Não restaure o backup por cima dele: se precisar de uma cópia para consultar, o nome é
**cham_s1_copia**. O banco dos labs não é tocado.

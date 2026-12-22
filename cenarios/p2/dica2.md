**Dica 2: o que está errado.** Faltam as duas proteções: a restrição `UNIQUE` em
`chave_idempotencia` foi removida, e a função perdeu o `ON CONFLICT`. Um `SELECT` antes de travar
as contas não basta: duas repetições ao mesmo tempo passam juntas por ele. E só a restrição
protege também de quem grava por fora da função. Para pôr a
restrição de volta, primeiro as repetições precisam sair, junto com os lançamentos delas, e os
saldos precisam ser corrigidos, tudo na **mesma transação**.

# Extrato que ninguém reescreve

**De:** Gabriela, de Governança

A auditoria externa fez duas perguntas que não soubemos responder. Quem garante que ninguém altera
o extrato? E quem bloqueou a conta que o cliente reclama? Hoje o usuário do aplicativo
(`cham_s2_app`) e o da operação (`cham_s2_operador`) podem apagar qualquer coisa.

**O que precisa estar certo:**

* o extrato (`banco.lancamentos`) só **recebe** linhas: `UPDATE`, `DELETE` e `TRUNCATE` desses
  dois usuários dão erro;
* toda mudança de `contas.status` fica registrada em `banco.auditoria_contas`, com as colunas
  `conta_id`, `status_anterior`, `status_novo`, `usuario` (quem se conectou) e `quando`;
* a trilha é confiável: esses usuários não escrevem, não alteram e não apagam nada nela;
* o aplicativo continua transferindo, e a operação continua consultando e mudando o status.

Tudo acontece no banco **cham_s2**, uma cópia pequena do Banco Sudoers criada só para este chamado.
Para experimentar como um deles, no `make psql d=cham_s2` use `SET ROLE cham_s2_operador;` e depois
`RESET ROLE;`.

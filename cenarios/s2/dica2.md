**Dica 2: o que está errado.** Os dois usuários têm `UPDATE`, `DELETE` (e a operação,
`TRUNCATE`) no extrato, e nada registra mudança de status. Cuidado com o gatilho: se ele gravar com
a permissão de quem fez a mudança, o usuário precisa de `INSERT` na trilha e pode forjá-la. Uma
função `SECURITY DEFINER` grava com a permissão do dono; dentro dela, quem se conectou é o
`session_user` (o `current_user` passa a ser o dono).

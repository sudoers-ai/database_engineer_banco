**Dica 2: o que está errado.** O usuário não tem nenhuma das três: falta `CONNECT` no banco,
`USAGE` no schema `banco` e `SELECT` na visão. A visão lê as tabelas com a permissão do dono
dela, então não é preciso (nem se deve) dar acesso às tabelas.

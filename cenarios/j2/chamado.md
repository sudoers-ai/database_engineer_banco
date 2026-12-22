# O acesso do suporte ao extrato

**De:** Gabriela, de Governança

A nova pessoa do suporte precisa consultar o extrato dos clientes e hoje pede foto da tela para os
colegas. O usuário dela já existe (`cham_j2_suporte`) e a visão com o que ela pode ver também:
`banco.vw_extrato_suporte`, com o CPF mascarado. Falta liberar o acesso, e **só** esse.

**O que precisa estar certo:**

* o `cham_j2_suporte` entra no banco e consulta a visão;
* ele **não** lê as tabelas direto (lá está o CPF inteiro) e não grava nada;
* ele não vira administrador, e ninguém mais ganha acesso de carona (o banco está fechado para o
  grupo `PUBLIC`, e continua assim).

Tudo acontece no banco **cham_j2**, uma cópia pequena do Banco Sudoers criada só para este chamado.
Para experimentar como o suporte, no `make psql d=cham_j2` use `SET ROLE cham_j2_suporte;` e depois
`RESET ROLE;`.

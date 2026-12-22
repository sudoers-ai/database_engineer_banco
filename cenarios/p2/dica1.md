**Dica 1: onde olhar.** No `make psql d=cham_p2`, agrupe `transferencias` por
`chave_idempotencia` e veja quais têm mais de uma linha. Depois, `\d banco.transferencias` (quais
restrições existem?) e leia a função em `chamados/p2.sql`, comparando com o que você fez no Lab 1.

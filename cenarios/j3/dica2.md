**Dica 2: o que está errado.** São três defeitos: o `-n public` copia só o schema `public`,
que está vazio (as tabelas moram no schema `banco`); o `2>/dev/null` esconde os erros; e o
`echo` do fim roda sempre, então o script termina "bem" mesmo quando o `pg_dump` falhou.

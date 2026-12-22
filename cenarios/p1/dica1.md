**Dica 1: onde olhar.** No `make psql d=cham_p1`: `SELECT n_live_tup, n_dead_tup,
last_autovacuum FROM pg_stat_user_tables WHERE relname = 'contas';`, o `\d+ banco.contas` (olhe
as **Options**) e a `pg_stat_activity` (quem está com transação aberta há tempo?). Tente um
`VACUUM (VERBOSE) banco.contas;` e leia o que ele diz sobre linhas que não pôde remover.

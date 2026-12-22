**Dica 1: onde olhar.** Abra o banco do chamado (`make psql d=cham_j1`) e veja quem está
conectado e quem espera quem: a visão `pg_stat_activity` (colunas `pid`, `usename`,
`application_name`, `state`, `wait_event_type`, `query`) e a função `pg_blocking_pids(pid)`.

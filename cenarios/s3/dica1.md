**Dica 1: onde olhar.** Simule a produção: numa janela de `make psql d=cham_s3`, `BEGIN;`
e uma transferência, sem `COMMIT`. Noutra, rode o seu `ALTER TABLE`. Numa terceira, tente mais
uma transferência e olhe `pg_blocking_pids`. Quem está na fila de quem?

**Dica 3: como resolver.** No `make psql d=cham_j1`, encerre **só** a sessão parada no meio da
transação e dê ao usuário do aplicativo um tempo máximo para isso:

```sql
SELECT pg_terminate_backend(pid)
  FROM pg_stat_activity
 WHERE datname = current_database() AND state = 'idle in transaction';

ALTER ROLE cham_j1_app SET idle_in_transaction_session_timeout = '1min';
```

Depois, `make conferir c=j1`.

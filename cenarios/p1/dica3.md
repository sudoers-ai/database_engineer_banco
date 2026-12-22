**Dica 3: como resolver.** No `make psql d=cham_p1`, nesta ordem:

```sql
SELECT pg_terminate_backend(pid)
  FROM pg_stat_activity
 WHERE datname = current_database() AND state = 'idle in transaction';

ALTER TABLE banco.contas RESET (autovacuum_enabled);

VACUUM (VERBOSE, ANALYZE) banco.contas;
```

Depois, `make conferir c=p1`.

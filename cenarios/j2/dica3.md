**Dica 3: como resolver.** No `make psql d=cham_j2`:

```sql
GRANT CONNECT ON DATABASE cham_j2 TO cham_j2_suporte;
GRANT USAGE ON SCHEMA banco TO cham_j2_suporte;
GRANT SELECT ON banco.vw_extrato_suporte TO cham_j2_suporte;
```

Depois, `make conferir c=j2`.

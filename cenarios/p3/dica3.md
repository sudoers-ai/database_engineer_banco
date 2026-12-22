**Dica 3: como resolver.** No `chamados/p3.sql`, troque as duas primeiras consultas do passo 2
por uma que trava as duas contas em ordem de id, e depois leia cada uma:

```sql
PERFORM 1 FROM contas WHERE id IN (p_origem, p_destino) ORDER BY id FOR UPDATE;
SELECT * INTO v_origem  FROM contas WHERE id = p_origem;
SELECT * INTO v_destino FROM contas WHERE id = p_destino;
```

```bash
make sql f=chamados/p3.sql d=cham_p3
make conferir c=p3
```

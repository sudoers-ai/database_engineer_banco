**Dica 3: como resolver.** No `make bash`, devolva a tabela do backup direto para o banco do
chamado, só os dados:

```bash
pg_restore -U sudoers --data-only -n banco -t lancamentos -d cham_s1 /backup/chamados/s1/madrugada.dump
```

Depois, no `make psql d=cham_s1`, recrie o que veio depois do backup:

```sql
INSERT INTO banco.lancamentos (conta_id, transferencia_id, tipo, valor, criado_em)
SELECT x.conta, x.id, x.tipo, x.valor, x.solicitada_em
  FROM (SELECT conta_origem_id AS conta, id, 'D' AS tipo, valor, solicitada_em FROM banco.transferencias
        UNION ALL
        SELECT conta_destino_id, id, 'C', valor, solicitada_em FROM banco.transferencias) x
 WHERE NOT EXISTS (SELECT 1 FROM banco.lancamentos l WHERE l.transferencia_id = x.id);
SELECT * FROM auditoria();
```

Depois, `make conferir c=s1`.

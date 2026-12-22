**Dica 3: como resolver.** Primeiro os dados, numa transação só, no `make psql d=cham_p2`:

```sql
BEGIN;
CREATE TABLE banco.duplicatas_p2 AS
  SELECT * FROM banco.transferencias t
   WHERE EXISTS (SELECT 1 FROM banco.transferencias o
                  WHERE o.chave_idempotencia = t.chave_idempotencia AND o.id < t.id);

UPDATE banco.contas c SET saldo = c.saldo + x.total
  FROM (SELECT conta_origem_id AS conta, sum(valor) AS total
          FROM banco.duplicatas_p2 GROUP BY 1) x
 WHERE c.id = x.conta;
UPDATE banco.contas c SET saldo = c.saldo - x.total
  FROM (SELECT conta_destino_id AS conta, sum(valor) AS total
          FROM banco.duplicatas_p2 GROUP BY 1) x
 WHERE c.id = x.conta;

DELETE FROM banco.lancamentos    WHERE transferencia_id IN (SELECT id FROM banco.duplicatas_p2);
DELETE FROM banco.transferencias WHERE id IN (SELECT id FROM banco.duplicatas_p2);
ALTER TABLE banco.transferencias ADD UNIQUE (chave_idempotencia);
COMMIT;
```

Depois a função: a versão certa é a do Lab 1, com `ON CONFLICT (chave_idempotencia) DO NOTHING`.

```bash
make sql f=labs/1_modelagem/sql/02_transferencia.sql d=cham_p2
make conferir c=p2
```

**Dica 3: como resolver.** No `make psql d=cham_s2`:

```sql
REVOKE UPDATE, DELETE, TRUNCATE ON banco.lancamentos FROM cham_s2_app, cham_s2_operador;

CREATE TABLE banco.auditoria_contas (
  id              bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  conta_id        bigint      NOT NULL,
  status_anterior text        NOT NULL,
  status_novo     text        NOT NULL,
  usuario         text        NOT NULL,
  quando          timestamptz NOT NULL DEFAULT now()
);

CREATE FUNCTION banco.registra_status() RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER SET search_path = banco, pg_temp AS $$
BEGIN
  INSERT INTO auditoria_contas (conta_id, status_anterior, status_novo, usuario)
  VALUES (OLD.id, OLD.status, NEW.status, session_user);
  RETURN NEW;
END $$;

CREATE TRIGGER contas_status AFTER UPDATE OF status ON banco.contas
  FOR EACH ROW WHEN (OLD.status IS DISTINCT FROM NEW.status)
  EXECUTE FUNCTION banco.registra_status();
```

Sem nenhum `GRANT` de escrita na trilha para os dois. Depois, `make conferir c=s2`.

**Dica 3: como resolver.** No `chamados/s3.sh`:

```bash
set -euo pipefail
B="${BANCO:-cham_s3}"
com_paciencia() {   # tenta com trava curta, até conseguir
  for _ in $(seq 60); do
    psql -X -q -v ON_ERROR_STOP=1 -U sudoers -d "$B" -c "SET lock_timeout = '500ms'" -c "$1" && return 0
    sleep 0.5
  done
  return 1
}

com_paciencia "ALTER TABLE banco.transferencias ADD COLUMN IF NOT EXISTS canal text NOT NULL DEFAULT 'app'"
com_paciencia "ALTER TABLE banco.transferencias DROP CONSTRAINT IF EXISTS transferencias_canal_check,
  ADD CONSTRAINT transferencias_canal_check CHECK (canal IN ('app','agencia','parceiro')) NOT VALID"
com_paciencia "ALTER TABLE banco.transferencias VALIDATE CONSTRAINT transferencias_canal_check"
psql -X -q -v ON_ERROR_STOP=1 -U sudoers -d "$B" -c \
  "CREATE INDEX CONCURRENTLY IF NOT EXISTS idx_transferencias_canal ON banco.transferencias (canal, solicitada_em)"
```

Os avisos de "lock timeout" no meio do caminho são esperados. Depois, `make conferir c=s3`.

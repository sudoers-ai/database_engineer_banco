**Dica 3: como resolver.** Copie o banco inteiro, pare no primeiro erro e só anuncie o que
deu certo. No `chamados/j3.sh`, troque o corpo por:

```bash
set -euo pipefail
BANCO="${BANCO:-cham_j3}"
DESTINO="${DESTINO:-/backup/chamados/j3}"

mkdir -p "$DESTINO"
pg_dump -U sudoers -Fc -f "$DESTINO/noturno.parcial" "$BANCO"
pg_restore -l "$DESTINO/noturno.parcial" > /dev/null
mv "$DESTINO/noturno.parcial" "$DESTINO/noturno.dump"
echo "backup OK: $DESTINO/noturno.dump"
```

Depois, `make conferir c=j3`.

#!/usr/bin/env bash
# ------------------------------------------------------------------
# Backup noturno do banco de transferências. Roda DENTRO do servidor:
#     bash /repo/chamados/j3.sh
#
#   BANCO    o banco a copiar
#   DESTINO  a pasta da cópia; o arquivo é $DESTINO/noturno.dump (-Fc)
# ------------------------------------------------------------------
BANCO="${BANCO:-cham_j3}"
DESTINO="${DESTINO:-/backup/chamados/j3}"

mkdir -p "$DESTINO"
pg_dump -U sudoers -Fc -n public "$BANCO" 2>/dev/null > "$DESTINO/noturno.dump"
echo "backup OK: $DESTINO/noturno.dump"

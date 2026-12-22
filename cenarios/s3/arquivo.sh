#!/usr/bin/env bash
# ------------------------------------------------------------------
# Migração: o canal de cada transferência. Roda DENTRO do servidor:
#     bash /repo/chamados/s3.sh
#
#   BANCO   o banco a migrar
# ------------------------------------------------------------------
set -e
psql -X -v ON_ERROR_STOP=1 -U sudoers -d "${BANCO:-cham_s3}" <<'SQL'
ALTER TABLE banco.transferencias
  ADD COLUMN canal text NOT NULL DEFAULT 'app' CHECK (canal IN ('app', 'agencia', 'parceiro'));
CREATE INDEX idx_transferencias_canal ON banco.transferencias (canal, solicitada_em);
SQL

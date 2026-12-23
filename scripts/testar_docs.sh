#!/usr/bin/env bash
# (manutencao) sentinela dos textos e das versões. Roda sem banco e sem Docker.
set -uo pipefail
cd "$(dirname "$0")/.."
falhas=0
fal() { echo "  ❌ $*"; falhas=$((falhas + 1)); }

grep -qx 'FAMILIA=2027.1' liga.versao || fal "liga.versao deveria fixar FAMILIA=2027.1"
grep -qF 'image: ${IMAGEM_POSTGRES:-pgvector/pgvector:pg16}' docker-compose.yml \
  || fal "docker-compose.yml deveria usar o Postgres único da família (pgvector/pgvector:pg16)"
grep -qx 'IMAGEM_POSTGRES=pgvector/pgvector:pg16' .env.example || fal ".env.example deveria trazer a mesma imagem"
grep -nE '^[^#]*image:.*:latest' docker-compose.yml && fal "imagem com :latest"

# os textos não falam de pontuação: isso é da Jornada
ruins=$(git grep -nIiE '\bm[o]edas?\b|\bpont[o]s\b|'$'\xF0\x9F\xAA\x99' -- . || true)
[ -z "$ruins" ] || fal "palavras que o curso não usa:"$'\n'"$ruins"

[ "$falhas" = 0 ] || { echo "❌ $falhas problema(s) nos textos e versões."; exit 1; }
echo "✅ textos e versões: família 2027.1, imagem fixada, sem palavras proibidas."

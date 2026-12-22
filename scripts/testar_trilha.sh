#!/usr/bin/env bash
# ==========================================================================
# (manutencao) testa as etapas. APAGA o banco, os backups e as chaves do curso:
# só roda no CI (CI=true) ou com SIM=1.
#
#   make testar-trilha SIM=1            num banco vazio, nenhuma etapa passa;
#                                       com os modelos em branco, também não
#   make testar-trilha SIM=1 s=PASTA    e também: segue os roteiros inteiros,
#                                       copia PASTA/entregas/ e confere que todas
#                                       as etapas e os três labs aprovam
#
# Os entregáveis preenchidos NÃO ficam neste repositório, que é público.
# A sua pasta entregas/ é guardada antes e devolvida no fim.
# ==========================================================================
set -uo pipefail
cd "$(dirname "$0")/.." && . scripts/comum.sh && . scripts/etapas.sh
if [ "${CI:-}" != "true" ] && [ "${SIM:-}" != "1" ]; then
  echo "Este teste APAGA o banco, os backups e as chaves deste curso. Nada foi feito."
  echo "Rode só numa cópia de teste: make testar-trilha SIM=1"
  exit 1
fi
S="${1:-}"
if [ -n "$S" ]; then
  S0="$S"
  S=$(cd "$S" 2>/dev/null && pwd) || { echo "A pasta de soluções não existe: $S0" >&2; exit 1; }
  [ -d "$S/entregas" ] || { echo "Falta $S/entregas (os entregáveis preenchidos)" >&2; exit 1; }
fi

guarda=$(mktemp -d)
mkdir -p "$guarda/entregas"
find entregas -mindepth 1 -maxdepth 1 ! -name README.md -exec mv {} "$guarda/entregas/" \;
devolve() {
  find entregas -mindepth 1 -maxdepth 1 ! -name README.md -exec rm -rf {} +
  find "$guarda/entregas" -mindepth 1 -maxdepth 1 -exec cp -a {} entregas/ \;
  rm -rf "$guarda"
}
trap devolve EXIT

falhas=0
# o resumo das provas privadas conta as linhas "aprovado" e "reprovado"
fal() { echo "  ❌ reprovado: $*"; falhas=$((falhas + 1)); }
ultima() { sed 's/\x1b\[[0-9;]*m//g' | grep -v '^make' | grep -v '^\s*$' | tail -1; }

reprovam() {   # reprovam "em que situação" etapas...
  local quando=$1 e; shift
  for e in "$@"; do
    if make --no-print-directory conferir e="$e" >/dev/null 2>&1; then fal "etapa $e passou $quando"
    else echo "  ✅ etapa $e reprova $quando"; fi
  done
}

make --no-print-directory limpar SIM=1 >/dev/null || exit 1
make --no-print-directory subir >/dev/null || exit 1
reprovam "sem nada feito" $(numeros_etapas)
for l in 1 2 3; do
  make --no-print-directory conferir l="$l" >/dev/null 2>&1 && fal "o lab $l passou sem nada feito"
done
for f in templates/*.md; do cp "$f" entregas/; done
cp modelo/banco_sudoers.dbml entregas/meu_modelo.dbml
reprovam "só com os modelos em branco e a cópia da referência" $(numeros_etapas)

if [ -n "$S" ]; then
  find entregas -mindepth 1 -maxdepth 1 ! -name README.md -exec rm -rf {} +
  echo "  seguindo os roteiros (leva alguns minutos)..."
  saida=$(python3 tests/seguir_trilha.py 2>&1) || { fal "um bloco do roteiro falhou:"; printf '%s\n' "$saida" | tail -15; }
  # os roteiros copiaram os modelos em branco: os entregáveis ainda não contam
  reprovam "com os entregáveis em branco" 1 3 7 8 10
  cp -a "$S/entregas/." entregas/
  for e in $(numeros_etapas); do
    if saida=$(make --no-print-directory conferir e="$e" 2>&1); then echo "  ✅ aprovado: etapa $e"
    else fal "etapa $e não passou: $(printf '%s\n' "$saida" | grep '❌' | head -2 | sed 's/\x1b\[[0-9;]*m//g')"; fi
  done
  for l in 1 2 3; do
    saida=$(make --no-print-directory conferir l="$l" 2>&1) || fal "o lab $l não passou: $(printf '%s\n' "$saida" | ultima)"
    printf '%s' "$saida" | grep -q '⚠' && fal "o lab $l ainda tem lembrete"
  done
  saida=$(make --no-print-directory status 2>&1)
  case "$saida" in *"10 de 10"*) ;; *) fal "make status não mostra 10 de 10" ;; esac
fi

echo
if [ "$falhas" -gt 0 ]; then echo "❌ $falhas problema(s) nas etapas."; exit 1; fi
echo "✅ etapas testadas${S:+ com as soluções}."

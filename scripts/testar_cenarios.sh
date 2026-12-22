#!/usr/bin/env bash
# ==========================================================================
# (manutencao) testa os chamados do dia a dia, do jeito que o aluno faria:
#
#   make testar-cenarios            abre, reprova, pede as 3 dicas e desfaz cada chamado
#   make testar-cenarios s=PASTA    e também, em cada chamado:
#                                     PASTA/<c>.errada*.sh  tem de REPROVAR
#                                     PASTA/<c>.sh          (a solução) tem de APROVAR
#
# As soluções NÃO ficam neste repositório, que é público. O estado do aluno
# (.cenarios/ e chamados/) é guardado antes e devolvido no fim; os chamados que
# estavam abertos voltam ao banco do começo. Precisa do banco no ar (make subir).
# ==========================================================================
set -uo pipefail
cd "$(dirname "$0")/.." && . scripts/comum.sh
S="${1:-}"
if [ -n "$S" ]; then
  S0="$S"
  S=$(cd "$S" 2>/dev/null && pwd) || { echo "A pasta de soluções não existe: $S0" >&2; exit 1; }
fi
no_ar || { echo "❌ o banco não está no ar. Rode: make subir"; exit 1; }
guarda=$(mktemp -d)
for x in .cenarios chamados; do [ -e "$x" ] && cp -a "$x" "$guarda/"; done
falhas=0
# o resumo das provas privadas conta as linhas "aprovado" e "reprovado"
fal() { echo "  ❌ reprovado: $*"; falhas=$((falhas + 1)); }
ultima() { sed 's/\x1b\[[0-9;]*m//g' | grep -v '^make' | grep -v '^\s*$' | tail -1; }

abre() { bash scripts/cenario.sh abrir "$1" 2>&1; }
confere() { bash scripts/cenario.sh conferir "$1" 2>&1; }

bash scripts/cenario.sh abrir 0 >/dev/null
for c in j1 j2 j3 p1 p2 p3 s1 s2 s3; do
  [ -d "cenarios/$c" ] || { fal "$c: falta a pasta cenarios/$c"; continue; }
  for f in chamado.md dica1.md dica2.md dica3.md abrir.sh desfazer.sh conferir.sh; do
    [ -f "cenarios/$c/$f" ] || fal "$c: falta cenarios/$c/$f"
  done
  grep -q '^\*\*De:\*\*' "cenarios/$c/chamado.md" || fal "$c: o chamado.md não tem **De:**"
  confere "$c" >/dev/null && fal "$c: a conferência passou com o chamado fechado"
  if ! saida=$(abre "$c"); then fal "$c: não abriu: $(echo "$saida" | ultima)"; continue; fi
  if saida=$(confere "$c"); then fal "$c: a conferência passou sem resolver"
  else echo "  ✅ $c reprova sem solução: $(echo "$saida" | ultima)"; fi
  for n in 1 2 3; do bash scripts/cenario.sh dica "$c" >/dev/null || fal "$c: make dica falhou na dica $n"; done

  if [ -n "$S" ]; then
    [ -f "$S/$c.sh" ] || { fal "$c: sem solução em $S/$c.sh"; continue; }
    n=0
    for errada in "$S/$c".errada*.sh; do
      [ -f "$errada" ] || continue
      n=$((n + 1))
      abre "$c" >/dev/null || { fal "$c: não reabriu"; continue; }
      ( . "$errada" ) >/dev/null 2>&1
      if saida=$(confere "$c"); then fal "$c: a conferência aceitou a resposta errada $(basename "$errada")"
      else echo "  ✅ $c recusa a $(basename "$errada" .sh): $(echo "$saida" | ultima)"; fi
    done
    [ "$n" -gt 0 ] || fal "$c: nenhuma solução errada em $S/$c.errada*.sh"
    abre "$c" >/dev/null || { fal "$c: não reabriu"; continue; }
    ( . "$S/$c.sh" ) >/dev/null 2>&1
    if saida=$(confere "$c"); then echo "  ✅ aprovado: chamado $c"
    else fal "$c: a solução não passou: $(echo "$saida" | ultima)"; fi
  fi
done
bash scripts/cenario.sh abrir 0 >/dev/null || fal "make cenario c=0 falhou"
sobras=$(sql "SELECT string_agg(datname, ' ') FROM pg_database WHERE datname LIKE 'cham\_%' AND datname <> 'cham_modelo'" postgres)
[ -z "$sobras" ] || fal "ficaram bancos de chamado depois do c=0: $sobras"
sobras=$(sql "SELECT string_agg(rolname, ' ') FROM pg_roles WHERE rolname LIKE 'cham\_%'" postgres)
[ -z "$sobras" ] || fal "ficaram usuários de chamado depois do c=0: $sobras"

rm -rf .cenarios chamados
# item a item: "cp -a $guarda/." trocaria a permissão da raiz do repositório
# pela da pasta temporária, e o servidor deixaria de ler /repo
for x in .cenarios chamados; do [ -e "$guarda/$x" ] && cp -a "$guarda/$x" .; done
rm -rf "$guarda"
bash scripts/cenario.sh reabrir
echo
if [ "$falhas" -gt 0 ]; then echo "❌ $falhas problema(s) nos chamados."; exit 1; fi
echo "✅ chamados testados${S:+ com as soluções}."

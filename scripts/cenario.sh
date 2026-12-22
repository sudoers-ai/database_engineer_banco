#!/usr/bin/env bash
# ==========================================================================
# Os chamados do dia a dia: um problema de verdade, criado no seu ambiente.
#
#   make cenario c=j1     abre o chamado j1 (cria o problema e mostra o pedido)
#   make dica c=j1        a próxima dica (são 3: onde olhar, o que está errado,
#                         como resolver)
#   make conferir c=j1    resolveu? sem estragar o resto?
#   make cenarios         os chamados: abertos, resolvidos e as dicas vistas
#   make cenario c=0      desfaz os chamados abertos (os seus arquivos ficam)
#
# Cada chamado é uma pasta em cenarios/<c>/ (veja cenarios/README.md) e tem o
# seu próprio banco, cham_<c>: o banco_sudoers dos labs nunca é tocado.
# O estado fica em .cenarios/, fora do git. O repositório não sabe de tokens.
# O relógio, o preço das dicas e os tokens de conhecimento são da Jornada.
# ==========================================================================
set -uo pipefail
cd "$(dirname "$0")/.." && . scripts/comum.sh && . scripts/chamados.sh

ORDEM="j1 j2 j3 p1 p2 p3 s1 s2 s3"
mkdir -p "$ESTADO"

# negrito de verdade (bytes), para o sed do md(); \140 é a crase
NB=$(printf '\033[1m'); NF=$(printf '\033[0m'); CRASE=$(printf '\140')

existentes() { local c; for c in $ORDEM; do [ -f "cenarios/$c/chamado.md" ] && echo "$c"; done; return 0; }
ha_chamado() { [ -n "$1" ] && [ -f "cenarios/$1/chamado.md" ]; }
titulo()     { sed -n 's/^# //p' "cenarios/$1/chamado.md" | head -1; }
agora()      { date +%Y-%m-%dT%H:%M:%S; }
md() {   # markdown simples, legível no terminal
  sed -E -e "/^${CRASE}${CRASE}${CRASE}/d" -e '/^<!--.*-->$/d' -e "s/^#+ (.*)/${NB}\1${NF}/" \
         -e "s/\*\*([^*]+)\*\*/${NB}\1${NF}/g" -e 's/^>/│/' -e 's/^/  /' "$1" | tr -d "$CRASE"
}
desconhecido() {
  echo -e "${R}❌ Chamado desconhecido: ${1:-(vazio)}.${F} Os que existem: $(existentes | tr '\n' ' ')"
  exit 1
}

# -------------------------------------------------------------- comandos
abrir() {
  local c="$1" x feitos="" arq ext
  if [ "$c" = 0 ]; then
    for x in $(existentes); do
      [ -f "$ESTADO/$x.aberto" ] || continue
      precisa_banco
      ( chamado "$x"; . "cenarios/$x/desfazer.sh" ) || { echo -e "${R}❌ não consegui desfazer o chamado $x${F}"; exit 1; }
      rm -f "$ESTADO/$x.aberto" "$ESTADO/$x.dados"; feitos="$feitos $x"
    done
    if [ -z "$feitos" ]; then echo "  Nenhum chamado aberto. Para ver todos: make cenarios"; return 0; fi
    echo -e "${V}✅ Desfeito(s):$feitos.${F} Os seus arquivos em chamados/ continuam lá."
    return 0
  fi
  ha_chamado "$c" || desconhecido "$c"
  precisa_banco
  echo -e "  ${C}montando o problema do chamado $c...${F}"
  # primeiro o problema; se algo falhar, o chamado não fica aberto
  rm -f "$ESTADO/$c.aberto" "$ESTADO/$c.resolvido" "$ESTADO/$c.dados"
  ( chamado "$c"; . "cenarios/$c/desfazer.sh" && base_modelo && . "cenarios/$c/abrir.sh" ) || {
    echo -e "${R}❌ não consegui abrir o chamado $c.${F} Veja se o banco está bem (make status, make logs) e tente de novo."
    exit 1
  }
  for arq in cenarios/"$c"/arquivo.*; do
    [ -f "$arq" ] || continue
    ext=${arq##*.}
    mkdir -p chamados
    if [ -f "chamados/$c.$ext" ] && ! cmp -s "chamados/$c.$ext" "$arq"; then
      cp "chamados/$c.$ext" "chamados/$c.anterior.$ext"
      echo -e "  ${C}A versão que você tinha de chamados/$c.$ext ficou em chamados/$c.anterior.$ext${F}"
    fi
    cp "$arq" "chamados/$c.$ext"
    chmod 0644 "chamados/$c.$ext"
  done
  agora > "$ESTADO/$c.aberto"
  echo
  md "cenarios/$c/chamado.md"
  echo
  for arq in cenarios/"$c"/arquivo.*; do
    [ -f "$arq" ] || continue
    echo -e "  ${N}📂 O seu arquivo:${F} $(pwd)/chamados/$c.${arq##*.}"
  done
  echo -e "  ${N}🔎 Investigar:${F} make psql d=cham_$c     ${N}✅ Conferir:${F} make conferir c=$c     ${N}💡 Travou?${F} make dica c=$c"
  echo
  echo -e "${V}✅ Chamado $c aberto.${F}"
}

# (testes) recria no banco o problema dos chamados abertos nesta pasta: os testes
# desfazem tudo, e o aluno que tinha um chamado aberto o encontra de novo
reabrir() {
  local x feitos=""
  for x in $(existentes); do
    [ -f "$ESTADO/$x.aberto" ] || continue
    ( chamado "$x"; . "cenarios/$x/desfazer.sh" && base_modelo && . "cenarios/$x/abrir.sh" ) >/dev/null 2>&1 && feitos="$feitos $x"
  done
  [ -z "$feitos" ] || echo "  (os chamados abertos nesta pasta voltaram ao banco, do começo:$feitos)"
}

dica() {
  local c="$1" n i
  ha_chamado "$c" || desconhecido "$c"
  if [ ! -f "$ESTADO/$c.aberto" ] && [ ! -f "$ESTADO/$c.resolvido" ]; then
    echo -e "${R}❌ Abra o chamado primeiro:${F} make cenario c=$c"; exit 1
  fi
  n=$(cat "$ESTADO/$c.dicas" 2>/dev/null || echo 0)
  if [ "$n" -ge 3 ]; then
    echo "  Você já viu as 3 dicas. Aqui estão de novo:"; echo
    for i in 1 2 3; do md "cenarios/$c/dica$i.md"; echo; done
    return 0
  fi
  n=$((n + 1))
  echo; md "cenarios/$c/dica$n.md"; echo
  echo "$n" > "$ESTADO/$c.dicas"
  if [ "$n" -lt 3 ]; then echo -e "  ${C}(dica $n de 3; a próxima: make dica c=$c)${F}"; else echo -e "  ${C}(dica 3 de 3)${F}"; fi
}

listar() {
  local nivel l nome deste c s d
  echo; echo -e "  ${N}Chamados do dia a dia${F}  ${C}(abra um com: make cenario c=j1)${F}"
  for nivel in "j:🟢 Júnior" "p:🟡 Pleno" "s:🔴 Sênior"; do
    l=${nivel%%:*}; nome=${nivel#*:}; echo
    deste=$(existentes | grep "^$l" || true)
    echo "  $nome"
    for c in $deste; do
      if [ -f "$ESTADO/$c.resolvido" ]; then s="${V}✅ resolvido${F}"
      elif [ -f "$ESTADO/$c.aberto" ]; then s="${A}⏳ aberto${F}"
      else s="${C}—${F}"; fi
      d=$(cat "$ESTADO/$c.dicas" 2>/dev/null || echo 0)
      [ "$d" -gt 0 ] && s="$s ${C}· $d dica(s)${F}"
      echo -e "    $c  $(titulo "$c")  $s"
    done
  done
  echo
}

conferir() {
  local c="$1"
  ha_chamado "$c" || desconhecido "$c"
  if [ ! -f "$ESTADO/$c.aberto" ]; then
    echo -e "${R}❌ O chamado $c não está aberto. Abra com: make cenario c=$c${F}"; exit 1
  fi
  echo; echo -e "  ${N}$c${F} — $(titulo "$c")"
  if ! no_ar; then echo; erro "o banco não está no ar. Rode: make subir"; echo; exit 1; fi
  chamado "$c"
  if ! sql_v "SELECT true" "$DB"; then
    echo; echo -e "${R}❌ Ainda não: o banco $DB não existe mais. Abra o chamado de novo: make cenario c=$c${F}"; exit 1
  fi
  OPCOES_SQL="-c statement_timeout=${LIMITE_SQL}s"
  . "cenarios/$c/conferir.sh"
  echo
  if [ -n "$FALHAS" ]; then echo -e "${R}❌ Ainda não: $FALHAS${F}"; exit 1; fi
  agora > "$ESTADO/$c.resolvido"
  echo -e "${V}✅ Chamado $c resolvido.${F}"
}

case "${1:-}" in
  abrir|conferir) "$1" "$(echo "${2:-}" | tr 'A-Z' 'a-z')" ;;
  dica)    dica "$(echo "${2:-}" | tr 'A-Z' 'a-z')" ;;
  listar)  listar ;;
  reabrir) reabrir ;;
  *) echo "uso: bash scripts/cenario.sh abrir|dica|conferir <c>   |   bash scripts/cenario.sh listar"; exit 2 ;;
esac

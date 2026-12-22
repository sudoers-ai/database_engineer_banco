#!/usr/bin/env bash
# Funcoes e cores usadas pelos outros scripts.
V="\033[92m"; A="\033[93m"; R="\033[91m"; C="\033[90m"; N="\033[1m"; F="\033[0m"
CONTAINER=dbb_producao
# limites de tempo da conferência, em segundos: o que você escreveu (uma função,
# um script) pode ter um laço sem fim, e o make conferir precisa terminar
LIMITE_SQL=${LIMITE_SQL:-30}
LIMITE_SCRIPT=${LIMITE_SCRIPT:-120}

ok()    { echo -e "  ${V}✅${F} $*"; }
aviso() { echo -e "  ${A}⚠️ ${F} $*"; }
erro()  { echo -e "  ${R}❌${F} $*"; }

# estado do container: running, exited, ausente...
# (o tr tira a linha em branco que o docker inspect devolve quando o container
# nao existe: sem isso, "nao criado" era confundido com "desligado")
container() {
  local e
  e=$(docker inspect -f '{{.State.Status}}' "$CONTAINER" 2>/dev/null | tr -d '[:space:]')
  echo "${e:-ausente}"
}

# o nome do projeto do Compose (e o prefixo dos volumes). Normalmente
# database_engineer_banco; muda se voce definir COMPOSE_PROJECT_NAME
projeto() {
  local p
  p=$(docker compose config 2>/dev/null | sed -n 's/^name: *//p' | head -1)
  echo "${p:-database_engineer_banco}"
}

# o PostgreSQL aceita conexoes?
no_ar() { docker exec "$CONTAINER" pg_isready -q -h 127.0.0.1 -U sudoers -d postgres >/dev/null 2>&1; }

# roda uma consulta e devolve so o valor (sem cabecalho). $2 = banco (opcional)
# Sem `docker exec -i`: com -i, o container leria o terminal e engoliria as
# linhas que o aluno colou depois do comando (ex.: make subir + make status)
sql() { docker exec "$CONTAINER" psql -X -q -At -U sudoers -d "${2:-banco_sudoers}" -c "$1" 2>/dev/null; }

# a condicao SQL devolve verdadeiro?
sql_v() { [ "$(sql "$1" "${2:-banco_sudoers}")" = "t" ]; }

# roda um comando com o limite LIMITE_SCRIPT; devolve 124 só quando o tempo acabou
# (um script que sai sozinho com 124 vira 1). O relógio é o do próprio bash: o
# comando timeout é do GNU, e o macOS não o traz
com_limite() {
  local ini=$SECONDS rc pid fim=""
  "$@" &
  pid=$!
  # em segundo plano o comando não recebe o Ctrl-C: quem o encerra é o trap
  trap 'kill "$pid" 2>/dev/null; exit 130' INT TERM
  {   # o 2>/dev/null cala o aviso do bash sobre o processo encerrado
    while kill -0 "$pid"; do
      # SECONDS só conta segundos inteiros: com -gt, nunca corta antes da hora
      if [ $((SECONDS - ini)) -gt "$LIMITE_SCRIPT" ]; then
        if [ -z "$fim" ]; then kill "$pid" && fim=$((SECONDS + 5))
        elif [ "$SECONDS" -ge "$fim" ]; then kill -9 "$pid"
        fi
      fi
      sleep 0.2
    done
    wait "$pid"; rc=$?
  } 2>/dev/null
  trap - INT TERM
  [ -z "$fim" ] || return 124
  [ "$rc" != 124 ] || rc=1
  return "$rc"
}

# comando dentro do container, como usuario postgres
no_container() { docker exec -u postgres "$CONTAINER" bash -c "$1" 2>/dev/null; }

# o que a Liga restaurou para quem faltou (make ponto-de-partida): o numero de
# cada etapa que ainda nao passava antes, um por linha. O make conferir e o make
# status leem a mesma marca; o make limpar apaga o volume /cofre, e ela junto.
MARCA=/cofre/ponto_de_partida

# ------------------------------------------------------ cada ✅ e cada ❌
# usados pelo make conferir (etapas e chamados); a primeira falha vira o resumo
FALHAS=""
N_FALHAS=0
N_AVISOS=0
passou()   { ok "$*"; }
falhou()   { erro "$*"; N_FALHAS=$((N_FALHAS + 1)); [ -n "$FALHAS" ] || FALHAS="$*"; }
lembrete() { aviso "$*"; N_AVISOS=$((N_AVISOS + 1)); }
existe()   { docker exec "$CONTAINER" test -e "$1" 2>/dev/null; }

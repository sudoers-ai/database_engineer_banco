#!/usr/bin/env bash
# ==========================================================================
# Espera o PostgreSQL aceitar conexoes. Evita o erro classico de rodar um
# comando com o banco ainda subindo.
# ==========================================================================
set -uo pipefail
cd "$(dirname "$0")/.." && . scripts/comum.sh
LIMITE=180
inicio=$(date +%s)
avisou=0
while true; do
  estado=$(container)
  if [ "$estado" = "ausente" ]; then
    erro "o container $CONTAINER não existe. Rode: make subir"; exit 1
  fi
  if [ "$estado" != "running" ]; then
    echo
    # quem já tinha o curso no PostgreSQL 17 e ficou sem a linha no .env (ou
    # clonou de novo) cai no 16, que não abre os dados do 17
    if docker logs --tail 20 "$CONTAINER" 2>&1 | grep -q "initialized by PostgreSQL version 17"; then
      erro "o seu banco foi criado com o PostgreSQL 17, e o curso agora usa o 16."
      echo "     Nada foi apagado: os seus dados continuam guardados."
      echo "     Para continuar com eles, deixe a linha da imagem no arquivo .env assim e rode make subir:"
      echo
      echo "       IMAGEM_POSTGRES=postgres:17"
      echo
      echo "     Para recomeçar no PostgreSQL 16, apagando o banco: docs/faq.md"
      exit 1
    fi
    erro "o container $CONTAINER parou (estado: $estado). O PostgreSQL não conseguiu subir."
    echo "     Últimas linhas do log:"
    docker logs --tail 15 "$CONTAINER" 2>&1 | sed 's/^/       /'
    echo "     Consulte docs/faq.md"
    exit 1
  fi
  if no_ar && sql_v "SELECT true"; then
    [ "$avisou" = 1 ] && echo -e "\r  ${V}✅${F} producao pronto                         "
    break
  fi
  agora=$(date +%s)
  if [ $((agora - inicio)) -ge "$LIMITE" ]; then
    echo
    erro "o banco não ficou pronto em ${LIMITE}s. Veja o motivo com: make logs"
    exit 1
  fi
  avisou=1
  echo -ne "\r  ${A}⏳${F} esperando o banco ... ${C}$((agora - inicio))s${F}   "
  sleep 1
done

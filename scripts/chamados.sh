#!/usr/bin/env bash
# ==========================================================================
# O que os scripts de cada chamado (cenarios/<c>/abrir.sh, desfazer.sh e
# conferir.sh) usam, além do scripts/comum.sh.
#
# Cada chamado trabalha só no seu banco (cham_<c>), com os seus usuários
# (cham_<c>_*) e a sua pasta em /backup/chamados/<c>.
# ==========================================================================
ESTADO=.cenarios

# prepara as variáveis do chamado
chamado() {
  CHAMADO=$1
  DB="cham_$1"
  DADOS="$ESTADO/$1.dados"   # o que o abrir.sh anota para o conferir.sh
  PASTA_BACKUP="/backup/chamados/$1"
}

precisa_banco() {
  no_ar && return 0
  echo -e "  ${R}❌${F} o banco não está no ar. Rode: make subir"; exit 1
}

# opções de conexão do psql; o make conferir põe aqui o limite de tempo
OPCOES_SQL=""
# SQL pela entrada padrão, como administrador, parando no primeiro erro
q()    { docker exec -i -e PGOPTIONS="$OPCOES_SQL" "$CONTAINER" psql -X -q -At -v ON_ERROR_STOP=1 -U sudoers -d "${1:-$DB}"; }
# o mesmo, conectado como outro usuário (as configurações dele valem)
como() { docker exec -i -e PGOPTIONS="$OPCOES_SQL" "$CONTAINER" psql -X -q -At -v ON_ERROR_STOP=1 -U "$1" -d "$DB"; }
# uma consulta no banco do chamado: o valor, ou verdadeiro/falso
val() { sql "$1" "$DB"; }
sim() { [ "$(val "$1")" = t ]; }

# o banco-modelo dos chamados: o mesmo schema do Lab 1, com uma carga pequena.
# Refeito quando algum dos arquivos muda.
base_modelo() {
  local arquivos="labs/1_modelagem/sql/01_schema.sql labs/1_modelagem/sql/02_transferencia.sql cenarios/base.sql labs/1_modelagem/sql/04_indices.sql"
  local versao
  # shellcheck disable=SC2086
  versao=$(cat $arquivos | cksum | tr -d ' ')
  [ "$(sql "SELECT shobj_description(oid, 'pg_database') FROM pg_database WHERE datname = 'cham_modelo'" postgres)" = "$versao" ] && return 0
  q postgres <<'SQL' || return 1
SET client_min_messages = warning;
DROP DATABASE IF EXISTS cham_modelo WITH (FORCE);
CREATE DATABASE cham_modelo;
SQL
  # sem o ALTER DATABASE do Lab 1, que é do banco dos labs
  { sed '/^ALTER DATABASE/d' labs/1_modelagem/sql/01_schema.sql
    cat labs/1_modelagem/sql/02_transferencia.sql cenarios/base.sql labs/1_modelagem/sql/04_indices.sql
  } | q cham_modelo >/dev/null || return 1
  sql "COMMENT ON DATABASE cham_modelo IS '$versao'" postgres >/dev/null
}

banco_novo() {   # o banco do chamado, do zero
  q postgres <<SQL
SET client_min_messages = warning;
DROP DATABASE IF EXISTS $DB WITH (FORCE);
CREATE DATABASE $DB TEMPLATE cham_modelo;
ALTER DATABASE $DB SET search_path = banco, public;
SQL
}

apaga_banco() {  # apaga_banco [nome]
  q postgres <<SQL
SET client_min_messages = warning;
DROP DATABASE IF EXISTS "${1:-$DB}" WITH (FORCE);
SQL
}

apaga_papel() {  # apaga_papel usuario...  (depois dos bancos onde ele tinha acesso)
  local p
  for p in "$@"; do
    q postgres <<SQL
SET client_min_messages = warning;
DROP ROLE IF EXISTS $p;
SQL
  done
}

papel() {        # papel usuario: cria um usuário com login e sem privilégio nenhum
  q postgres <<SQL
CREATE ROLE $1 LOGIN PASSWORD '$1' NOSUPERUSER NOCREATEDB NOCREATEROLE;
SQL
}

limpa_backup() { docker exec "$CONTAINER" rm -rf "$PASTA_BACKUP" </dev/null; }

# Uma sessão que fica aberta no banco do chamado, como a de um programa
# esquecido: sessao usuario nome-do-programa "SQL"
# O psql recebe o SQL e fica parado esperando mais, até o encerra_sessoes
# soltar. Nada é morto com `kill`: no contêiner o PostgreSQL é o processo 1, e
# um processo órfão que ele herda e que morre por sinal derruba o servidor.
sessao() {
  local usuario=$1 nome=$2 comandos=$3
  docker exec -d -e PGAPPNAME="$nome" -e SQL="$comandos" -e MARCA="$DB" "$CONTAINER" bash -c '
    solta=$(mktemp -u "/tmp/$MARCA.solta.XXXXXX") && mkfifo "$solta" || exit 0
    { printf "%s\n" "$SQL"; read -r _ < "$solta"; } | psql -X -q -U "$0" -d "$MARCA" >/dev/null 2>&1
    rm -f "$solta"
    exit 0
  ' "$usuario" </dev/null
}

encerra_sessoes() {   # solta as sessões que o sessao() abriu para este chamado
  docker exec -e MARCA="$DB" "$CONTAINER" bash -c '
    for f in /tmp/"$MARCA".solta.*; do
      [ -p "$f" ] || continue
      timeout 3 bash -c "echo > \"$f\"" 2>/dev/null
      rm -f "$f"
    done
    exit 0
  ' </dev/null
  return 0
}

# espera (até ${2:-20} tentativas) uma condição SQL ficar verdadeira
espera_sql() {
  local i
  for i in $(seq 1 "${2:-20}"); do sim "$1" && return 0; sleep 0.3; done
  return 1
}

anota() { echo "$1=$2" >> "$DADOS"; }           # anota chave valor
dado()  { sed -n "s/^$1=//p" "$DADOS" 2>/dev/null | tail -1; }

# as 4 invariantes financeiras fecham no banco do chamado?
auditoria_fecha() { sim "SELECT bool_and(ok) FROM banco.auditoria()"; }

# a transferência continua certa (débito e crédito, repetição, saldo)?
# tudo numa transação que é desfeita no fim
transferencia_certa() {
  local r
  r=$(docker exec -i -e PGOPTIONS="$OPCOES_SQL" "$CONTAINER" psql -X -q -U sudoers -d "$DB" 2>&1 <<'SQL' | grep -oE 'RESULTADO:[a-z]*|statement timeout' | head -1
DO $$
DECLARE a bigint; b bigint; s0 numeric; s1 numeric; id1 bigint; id2 bigint; k uuid := gen_random_uuid();
BEGIN
  SET LOCAL lock_timeout = '5s';
  SELECT id INTO a FROM banco.contas WHERE status = 'ativa' AND saldo > 100 ORDER BY id DESC LIMIT 1;
  SELECT id INTO b FROM banco.contas WHERE status = 'ativa' AND id <> a ORDER BY id LIMIT 1;
  SELECT saldo INTO s0 FROM banco.contas WHERE id = a;
  id1 := banco.transferir(k, a, b, 10.00);
  id2 := banco.transferir(k, a, b, 10.00);
  SELECT saldo INTO s1 FROM banco.contas WHERE id = a;
  IF id1 <> id2 OR s1 <> s0 - 10 THEN RAISE EXCEPTION 'RESULTADO:idempotencia'; END IF;
  BEGIN
    PERFORM banco.transferir(gen_random_uuid(), a, b, s1 + 1);
    RAISE EXCEPTION 'RESULTADO:saldo';
  EXCEPTION WHEN OTHERS THEN
    IF SQLERRM LIKE 'RESULTADO:%' THEN RAISE; END IF;
  END;
  IF (SELECT saldo FROM banco.contas WHERE id = a) <> s1 THEN RAISE EXCEPTION 'RESULTADO:rollback'; END IF;
  RAISE EXCEPTION 'RESULTADO:ok';
END $$;
SQL
)
  [ "$r" != "statement timeout" ] || falhou "banco.transferir não terminou em $LIMITE_SQL s: há um laço sem fim na função?"
  [ "$r" = RESULTADO:ok ]
}

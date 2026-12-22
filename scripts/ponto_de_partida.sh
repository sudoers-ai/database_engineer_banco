#!/usr/bin/env bash
# ==========================================================================
# PONTO DE PARTIDA para quem faltou a uma aula: a Liga restaura o banco do fim
# do lab indicado, rodando os mesmos arquivos e comandos dos roteiros (sem o
# incidente do Lab 2). Depois, siga o proximo lab normalmente.
#
#   scripts/ponto_de_partida.sh 1   modelo, transferencia, carga e indices
#   scripts/ponto_de_partida.sh 2   + backup cifrado, copia isolada, TLS e renda cifrada
#   scripts/ponto_de_partida.sh 3   + perfis, visao do atendimento
#
# Cada lab so e restaurado se ainda nao foi feito: pode rodar de novo, mesmo
# depois de cair no meio. ANTES de mexer no banco, o script avisa quais etapas
# sem entregavel (2, 4, 5, 6 e 9) deixam de contar e as anota em
# /cofre/ponto_de_partida: elas nao contam no make conferir nem no make status.
# O que o aluno ja tinha feito continua contando: o que passava fica anotado em
# /cofre/ponto_de_partida_suas, e no incidente do Lab 2 a etapa 2 segue dele.
# ==========================================================================
set -euo pipefail
cd "$(dirname "$0")/.." && . scripts/comum.sh
l="${1:-}"
case "$l" in 1|2|3) ;; *) echo "uso: make ponto-de-partida l=1   (1, 2 ou 3)"; exit 1 ;; esac
no_ar || { erro "o banco não está no ar. Rode: make subir"; exit 1; }

passo() { echo -e "\n${N}▶ $*${F}"; }
rodar_sql() { docker exec "$CONTAINER" psql -X -q -v ON_ERROR_STOP=1 -U sudoers -d banco_sudoers -f "/repo/$1" >/dev/null; }
pg() { docker exec -u postgres "$CONTAINER" bash -eo pipefail -c "$1"; }

lab1_feito() {
  [ "$(sql "SELECT count(*) FROM pg_tables WHERE schemaname = 'banco'")" -ge 4 ] 2>/dev/null &&
  [ "$(sql "SELECT count(*) >= 800000 FROM banco.lancamentos")" = t ] &&
  [ "$(sql "SELECT count(*) FROM pg_indexes WHERE indexname = 'idx_lancamentos_conta_data'")" = 1 ]
}

# a etapa ja passa no banco, pela mesma regra do make conferir (sem a marca)
passa() { bash scripts/conferir.sh banco "$1" >/dev/null 2>&1; }
renda_cifrada() {
  sql_v "SELECT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_schema = 'banco' AND table_name = 'clientes' AND column_name = 'renda_cifrada')
         AND NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_schema = 'banco' AND table_name = 'clientes' AND column_name = 'renda_mensal')"
}
lab2_feito() { passa 4 && passa 5 && passa 6 && renda_cifrada; }
lab3_feito() { passa 9; }

# ------------------------------------------------------------- a anotacao
# o que sera restaurado (recriar o Lab 1 apaga o schema, entao refaz os outros)
r1=""; r2=""; r3=""
lab1_feito || r1=1
if [ "$l" -ge 2 ] && { [ -n "$r1" ] || ! lab2_feito; }; then r2=1; fi
if [ "$l" = 3 ] && { [ -n "$r1" ] || ! lab3_feito; }; then r3=1; fi

# depois do incidente do Lab 2 o extrato some, mas a carga e as funcoes que o
# aluno criou continuam la: a etapa 2 ja era dele
depois_do_incidente() {
  sql_v "SELECT to_regclass('banco.lancamentos') IS NULL
         AND to_regprocedure('banco.transferir(uuid,bigint,bigint,numeric,text)') IS NOT NULL
         AND to_regprocedure('banco.auditoria()') IS NOT NULL" &&
  [ "$(sql "SELECT count(*) >= 400000 FROM banco.transferencias")" = t ]
}
incidente=""
if [ -n "$r1" ] && depois_do_incidente; then incidente=1; fi

# das etapas do que sera restaurado: as que ainda nao passam deixam de contar; as
# que passam ficam anotadas como do aluno, para um corte no meio nao as tirar
SUAS="${MARCA}_suas"
faltam=""; suas=""
falta() {
  no_container "grep -qx $1 $MARCA $SUAS" && return      # ja decidida antes
  if passa "$1"; then suas="$suas $1"; else faltam="$faltam $1"; fi
}
if [ -n "$incidente" ]; then suas=" 2"; elif [ -n "$r1" ]; then falta 2; fi
[ -z "$r2" ] || { falta 4; falta 5; falta 6; }
[ -z "$r3" ] || falta 9
# recriar o Lab 1 devolve a producao de quem parou depois do incidente do Lab 2:
# a etapa 4 passaria sem a recuperacao dele
if [ -n "$r1" ] && [ -z "$r2" ]; then
  if [ -n "$incidente" ] || { existe /backup/dumps/globais.sql && sql_v "SELECT true" banco_restaurado; }; then
    falta 4
  fi
fi

# o aviso vem ANTES de qualquer mudanca no banco
if [ -n "$faltam" ]; then
  lista=$(echo $faltam | sed 's/ /, /g; s/\(.*\), /\1 e /')
  case "$lista" in
    *" e "*) deixam="as etapas $lista deixam de contar" ;;
    *)       deixam="a etapa $lista deixa de contar" ;;
  esac
  echo
  aviso "Antes de restaurar: $deixam, porque o que a Liga restaura não é trabalho seu."
fi

# gravada ANTES de restaurar: se cair no meio, ela ja esta la
anota() { pg "touch $1; for e in ${*:2}; do grep -qx \$e $1 || echo \$e >> $1; done"; }
[ -z "$suas" ] || anota "$SUAS" $suas
[ -z "$faltam" ] || anota "$MARCA" $faltam

restaurado() {  # restaurado roteiro-seguinte: a despedida
  echo
  [ -z "$1" ] || echo "  A Liga restaurou o banco do fim do laboratório anterior para você seguir."
  echo "  Siga em $2"; echo
}

# ------------------------------------------------------------------- lab 1
if [ -z "$r1" ]; then
  ok "Lab 1 já está feito: o modelo, a carga e os índices existem"
else
  passo "Lab 1: recriando o modelo do zero (o schema banco é apagado e recriado)"
  for f in 01_schema 02_transferencia 03_carga 04_indices; do
    echo "  make sql f=labs/1_modelagem/sql/$f.sql"
    rodar_sql "labs/1_modelagem/sql/$f.sql"
  done
  ok "Lab 1 pronto"
fi
[ "$l" = 1 ] && { restaurado "$r1" labs/2_backup_criptografia/README.md; exit 0; }

# ------------------------------------------------------------------- lab 2
if [ -z "$r2" ]; then
  ok "Lab 2 já está feito: o backup cifrado, a cópia isolada e o TLS existem"
else
passo "Lab 2: backups (/backup) e chave do backup (/cofre)"
pg '
mkdir -p /backup/dumps
[ -f /cofre/chave_backup ] || { openssl rand -base64 32 > /cofre/chave_backup; chmod 600 /cofre/chave_backup; }
pg_dumpall -U sudoers --globals-only -f /backup/dumps/globais.sql
pg_dump -U sudoers -d banco_sudoers -Fc \
  | gpg --batch --yes -q --symmetric --cipher-algo AES256 --compress-algo none \
        --passphrase-file /cofre/chave_backup -o /backup/dumps/banco_sudoers.dump.gpg
rm -f /backup/dumps/banco_sudoers.dump'
ok "backup cifrado em /backup/dumps/banco_sudoers.dump.gpg"

passo "Lab 2: restaurando o backup cifrado na cópia isolada banco_restaurado"
pg '
dropdb -U sudoers --if-exists banco_restaurado
createdb -U sudoers banco_restaurado
gpg --batch -q --decrypt --passphrase-file /cofre/chave_backup /backup/dumps/banco_sudoers.dump.gpg \
  | pg_restore -U sudoers -d banco_restaurado'
ok "cópia isolada restaurada"

# quem parou no meio da secao 2.10 tem o ssl ligado sem a regra que recusa
if ! passa 6; then
  passo "Lab 2: AC de treinamento, certificado do servidor e TLS obrigatório"
  pg '
mkdir -p /cofre/ac && cd /cofre/ac
[ -f ac.key ] || openssl req -quiet -x509 -newkey rsa:2048 -nodes -days 90 \
  -subj "/CN=AC de Treinamento - Banco Sudoers" -keyout ac.key -out ac.crt 2>/dev/null
mkdir -p "$PGDATA/tls" && cd "$PGDATA/tls"
openssl req -quiet -newkey rsa:2048 -nodes -subj "/CN=producao" -keyout servidor.key -out servidor.csr 2>/dev/null
printf "subjectAltName=DNS:producao,DNS:localhost\n" > san.txt
openssl x509 -req -in servidor.csr -CA /cofre/ac/ac.crt -CAkey /cofre/ac/ac.key -CAcreateserial \
  -days 90 -extfile san.txt -out servidor.crt 2>/dev/null
chmod 600 servidor.key
grep -q "^hostnossl" "$PGDATA/pg_hba.conf" || {
  sed -i "1i hostssl   all all all scram-sha-256" "$PGDATA/pg_hba.conf"
  sed -i "1i hostnossl all all all reject" "$PGDATA/pg_hba.conf"
  sed -i "1i # Lab 2: conexoes pela rede so com TLS" "$PGDATA/pg_hba.conf"
}'
  sql "ALTER SYSTEM SET ssl = on" >/dev/null
  sql "ALTER SYSTEM SET ssl_cert_file = 'tls/servidor.crt'" >/dev/null
  sql "ALTER SYSTEM SET ssl_key_file = 'tls/servidor.key'" >/dev/null
  sql "SELECT pg_reload_conf()" >/dev/null
  sleep 1
fi
ok "TLS ligado e obrigatório pela rede"

if sql_v "SELECT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_schema = 'banco' AND table_name = 'clientes' AND column_name = 'renda_mensal')"; then
  passo "Lab 2: cifrando a renda dos clientes com a chave dos campos (/cofre)"
  pg '[ -f /cofre/chave_campos ] || { openssl rand -base64 32 > /cofre/chave_campos; chmod 600 /cofre/chave_campos; }'
  docker exec -i "$CONTAINER" psql -X -q -v ON_ERROR_STOP=1 -U sudoers -d banco_sudoers >/dev/null <<'EOF'
\set chave `cat /cofre/chave_campos`
CREATE EXTENSION IF NOT EXISTS pgcrypto;
ALTER TABLE banco.clientes ADD COLUMN IF NOT EXISTS renda_cifrada bytea;
UPDATE banco.clientes SET renda_cifrada = pgp_sym_encrypt(renda_mensal::text, :'chave', 'cipher-algo=aes256')
WHERE renda_mensal IS NOT NULL;
ALTER TABLE banco.clientes DROP COLUMN renda_mensal;
VACUUM FULL banco.clientes;
EOF
fi
ok "renda guardada cifrada"
ok "Lab 2 pronto"
fi
[ "$l" = 2 ] && { restaurado "$r1$r2" labs/3_governanca/README.md; exit 0; }

# ------------------------------------------------------------------- lab 3
if [ -z "$r3" ]; then
  ok "Lab 3 já está feito: os perfis e a visão do atendimento existem"
else
passo "Lab 3: perfis de acesso e visão do atendimento"
for f in 01_perfis 02_visao_atendimento; do
  echo "  make sql f=labs/3_governanca/sql/$f.sql"
  rodar_sql "labs/3_governanca/sql/$f.sql"
done
ok "Lab 3 pronto (os entregáveis em entregas/ continuam com você)"
fi
echo

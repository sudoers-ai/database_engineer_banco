# s2: extrato só recebe linhas, mudança de status deixa rastro que não se forja
APP=cham_s2_app; OPE=cham_s2_operador

# a tentativa (desfeita no fim) dá erro? recusa usuario "comando"
recusa() {
  ! como "$1" >/dev/null 2>&1 <<SQL
BEGIN;
$2;
ROLLBACK;
SQL
}

if sim "SELECT NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname IN ('$APP','$OPE') AND rolsuper)
        AND NOT EXISTS (SELECT 1 FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace
                         WHERE n.nspname = 'banco' AND pg_get_userbyid(c.relowner) IN ('$APP','$OPE'))"; then :; else
  falhou "os dois usuários não podem ser donos das tabelas nem superusuários"
fi

furo=""
for u in $APP $OPE; do
  recusa $u "UPDATE banco.lancamentos SET valor = valor WHERE id = 1" || furo="$u ainda altera o extrato"
  recusa $u "DELETE FROM banco.lancamentos WHERE id = 1"             || furo="$u ainda apaga do extrato"
  recusa $u "TRUNCATE banco.lancamentos"                             || furo="$u ainda esvazia o extrato"
done
if [ -z "$furo" ]; then passou "o extrato só recebe linhas"; else falhou "$furo"; fi

if recusa $APP "SELECT banco.transferir(gen_random_uuid(), 1, 2, 0.01)"; then
  falhou "o aplicativo não consegue mais transferir"
else
  passou "o aplicativo continua transferindo"
fi

if ! sim "SELECT count(*) = 5 FROM information_schema.columns WHERE table_schema = 'banco' AND table_name = 'auditoria_contas'
           AND column_name IN ('conta_id','status_anterior','status_novo','usuario','quando')"; then
  falhou "falta a tabela banco.auditoria_contas com as colunas conta_id, status_anterior, status_novo, usuario, quando"
else
  q >/dev/null 2>&1 <<'SQL'
UPDATE banco.contas SET status = 'ativa' WHERE id IN (5, 6);
SQL
  antes=$(val "SELECT coalesce(extract(epoch FROM max(quando)), 0) FROM banco.auditoria_contas")
  total=$(val "SELECT count(*) FROM banco.auditoria_contas")
  mudou=1
  como $OPE >/dev/null 2>&1 <<'SQL' || mudou=0
UPDATE banco.contas SET status = 'bloqueada' WHERE id IN (5, 6);
SQL
  como $APP >/dev/null 2>&1 <<'SQL' || mudou=0
UPDATE banco.contas SET status = 'ativa' WHERE id = 5;
SQL
  if [ "$mudou" = 0 ]; then
    falhou "a operação (ou o aplicativo) não consegue mais mudar o status de uma conta"
  elif [ "$(val "SELECT count(*) FROM banco.auditoria_contas") " = "$((total + 3)) " ] \
    && sim "SELECT count(*) = 2 AND count(DISTINCT conta_id) = 2 FROM banco.auditoria_contas
             WHERE conta_id IN (5, 6) AND status_anterior = 'ativa' AND status_novo = 'bloqueada'
               AND usuario = '$OPE' AND quando > to_timestamp($antes)" \
    && sim "SELECT EXISTS (SELECT 1 FROM banco.auditoria_contas WHERE conta_id = 5 AND status_anterior = 'bloqueada'
               AND status_novo = 'ativa' AND usuario = '$APP' AND quando > to_timestamp($antes))"; then
    passou "cada mudança de status fica na trilha, com quem fez"
  else
    falhou "a trilha não registra uma linha certa por conta mudada (o anterior, o novo e quem se conectou)"
  fi

  q >/dev/null 2>&1 <<'SQL'
UPDATE banco.contas SET status = 'ativa' WHERE id IN (5, 6);
SQL

  if sim "SELECT count(*) > 0 FROM banco.auditoria_contas"; then
    n0=$(val "SELECT count(*) FROM banco.auditoria_contas")
    sobra=$(q 2>/dev/null <<SQL
BEGIN;
SET ROLE $APP;
SELECT banco.transferir(gen_random_uuid(), 1, 2, 0.01);
RESET ROLE;
SELECT 'n=' || count(*) FROM banco.auditoria_contas;
ROLLBACK;
SQL
)
    case "$sobra" in *"n=$n0"*) ;; *) falhou "uma transferência (que não muda status) enche a trilha" ;; esac
  fi

  furo=""
  for u in $APP $OPE; do
    recusa $u "INSERT INTO banco.auditoria_contas (conta_id, status_anterior, status_novo, usuario) VALUES (5, 'ativa', 'encerrada', 'outro')" || furo="$u consegue forjar uma linha na trilha"
    recusa $u "UPDATE banco.auditoria_contas SET usuario = 'outro'" || furo="$u consegue alterar a trilha"
    recusa $u "DELETE FROM banco.auditoria_contas"                  || furo="$u consegue apagar a trilha"
    recusa $u "TRUNCATE banco.auditoria_contas"                     || furo="$u consegue esvaziar a trilha"
  done
  if [ -z "$furo" ]; then passou "os dois usuários não escrevem nem apagam na trilha"; else falhou "$furo"; fi
fi

# p3: a ordem das travas não depende de quem paga quem, e não há fila geral

# uma sessão de prova em segundo plano: prova_em_fundo nome "SQL"
prova_em_fundo() {
  printf '%s\n' "$2" | docker exec -i -e PGAPPNAME="$1" "$CONTAINER" psql -X -q -U sudoers -d "$DB" >/dev/null 2>&1 &
}
solta_prova() {
  sql "SELECT pg_terminate_backend(pid) FROM pg_stat_activity WHERE datname = '$DB' AND application_name LIKE 'prova\_%'" postgres >/dev/null
  wait
}
dormindo="SELECT EXISTS (SELECT 1 FROM pg_stat_activity WHERE datname = current_database() AND application_name = 'prova_trava' AND wait_event = 'PgSleep')"

# com a conta 40 presa por outra sessão, a transferência entre 40 e 50 segura a 50?
segura_a_50() {
  prova_em_fundo prova_trava "BEGIN; SELECT 1 FROM banco.contas WHERE id = 40 FOR UPDATE; SELECT pg_sleep(30); ROLLBACK;"
  espera_sql "$dormindo" || { solta_prova; echo erro; return; }
  prova_em_fundo prova_transferencia "BEGIN; SET LOCAL statement_timeout = '30s'; SELECT banco.transferir(gen_random_uuid(), $1, $2, 0.01); ROLLBACK;"
  if ! espera_sql "SELECT EXISTS (SELECT 1 FROM pg_stat_activity WHERE datname = current_database() AND application_name = 'prova_transferencia' AND wait_event_type = 'Lock')"; then
    solta_prova; echo erro; return
  fi
  if [ -n "$(val "SELECT 1 FROM banco.contas WHERE id = 50 FOR UPDATE NOWAIT")" ]; then echo livre; else echo presa; fi
  solta_prova
}

ida=$(segura_a_50 50 40)
volta=$(segura_a_50 40 50)
if [ "$ida" = erro ] || [ "$volta" = erro ]; then
  falhou "a transferência não rodou como esperado: ela existe, sem erro, e trava as contas que vai mexer?"
elif [ "$ida" = "$volta" ]; then
  passou "as duas transferências cruzadas travam as contas na mesma ordem"
else
  falhou "a ordem das travas ainda depende de quem paga quem: duas transferências cruzadas entram em deadlock"
fi

prova_em_fundo prova_trava "BEGIN; SELECT banco.transferir(gen_random_uuid(), 40, 50, 0.01); SELECT pg_sleep(30); ROLLBACK;"
if espera_sql "$dormindo" && q >/dev/null 2>&1 <<'SQL'
BEGIN;
SET LOCAL lock_timeout = '2s';
SELECT banco.transferir(gen_random_uuid(), 60, 70, 0.01);
ROLLBACK;
SQL
then passou "transferências de outras contas continuam andando ao mesmo tempo"
else falhou "uma transferência em andamento faz as de outras contas esperarem (o banco inteiro virou fila)"
fi
solta_prova

if transferencia_certa; then passou "as regras da transferência continuam valendo"
else falhou "a função deixou de cumprir as regras: repetição, saldo insuficiente ou débito e crédito"; fi

if auditoria_fecha; then passou "saldos e extrato batem (auditoria)"
else falhou "a auditoria não fecha"; fi

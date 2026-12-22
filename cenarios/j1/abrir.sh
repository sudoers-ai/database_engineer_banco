# j1: uma transação esquecida segura a conta 10, com um relatório legítimo ao lado
banco_novo || return 1
apaga_papel cham_j1_app cham_j1_relatorio
papel cham_j1_app || return 1
papel cham_j1_relatorio || return 1
q <<'SQL' || return 1
GRANT USAGE ON SCHEMA banco TO cham_j1_app, cham_j1_relatorio;
GRANT SELECT ON ALL TABLES IN SCHEMA banco TO cham_j1_app, cham_j1_relatorio;
GRANT UPDATE ON banco.contas TO cham_j1_app;
GRANT INSERT ON banco.transferencias, banco.lancamentos TO cham_j1_app;
SQL
sessao cham_j1_relatorio relatorio-fechamento \
  "BEGIN TRANSACTION READ ONLY; SELECT count(*), pg_sleep(86400) FROM banco.lancamentos;"
sessao cham_j1_app app-mobile "BEGIN; UPDATE banco.contas SET saldo = saldo WHERE id = 10;"
espera_sql "SELECT EXISTS (SELECT 1 FROM pg_stat_activity WHERE datname = current_database() AND state = 'idle in transaction')" || return 1
sessao cham_j1_app app-mobile "SELECT banco.transferir(md5('cham-j1-cliente')::uuid, 10, 11, 1.00);"
espera_sql "SELECT EXISTS (SELECT 1 FROM pg_stat_activity WHERE datname = current_database() AND wait_event_type = 'Lock')" || return 1
espera_sql "SELECT EXISTS (SELECT 1 FROM pg_stat_activity WHERE datname = current_database() AND application_name = 'relatorio-fechamento')" || return 1

# p1: autovacuum desligado na tabela e um retrato antigo esquecido aberto
banco_novo || return 1
q <<'SQL' || return 1
ALTER TABLE banco.contas SET (autovacuum_enabled = false);
SQL
sessao sudoers conciliacao-mensal \
  "BEGIN ISOLATION LEVEL REPEATABLE READ; SELECT count(*) FROM banco.contas;"
espera_sql "SELECT EXISTS (SELECT 1 FROM pg_stat_activity WHERE datname = current_database() AND state = 'idle in transaction')" || return 1
# 25 rodadas de atualização: as versões antigas não podem ser removidas
for _ in $(seq 25); do echo "UPDATE banco.contas SET saldo = saldo;"; done | q >/dev/null || return 1
anota filenode "$(val "SELECT pg_relation_filenode('banco.contas')")"

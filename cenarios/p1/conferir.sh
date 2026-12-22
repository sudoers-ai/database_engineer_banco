# p1: nada segura a limpeza, ela volta a ser automática e o lixo saiu
if sim "SELECT NOT EXISTS (SELECT 1 FROM pg_stat_activity WHERE datname = current_database() AND state LIKE 'idle in transaction%')"; then
  passou "nenhum retrato antigo segurando a limpeza"
else
  falhou "ainda há uma transação aberta e parada: enquanto ela existir, o VACUUM não remove nada"
fi

if sim "SELECT NOT EXISTS (SELECT 1 FROM pg_class c, pg_options_to_table(c.reloptions) o
          WHERE c.oid = 'banco.contas'::regclass AND o.option_name = 'autovacuum_enabled' AND NOT o.option_value::boolean)"; then
  passou "a tabela voltou a ser limpa sozinha"
else
  falhou "a limpeza automática continua desligada em banco.contas"
fi

q <<'SQL' >/dev/null 2>&1
CREATE EXTENSION IF NOT EXISTS pgstattuple;
SQL
if sim "SELECT dead_tuple_percent < 5 FROM pgstattuple('banco.contas')"; then
  passou "as versões mortas saíram"
else
  falhou "a tabela ainda está cheia de versões mortas de linhas"
fi

if [ "$(val "SELECT pg_relation_filenode('banco.contas')")" = "$(dado filenode)" ]; then
  passou "a tabela não foi reescrita: o aplicativo não parou"
else
  falhou "a tabela foi reescrita (VACUUM FULL ou CLUSTER travam o aplicativo): abra o chamado de novo"
fi

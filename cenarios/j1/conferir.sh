# j1: a fila andou, o relatório continua de pé e o banco se protege sozinho
if sim "SELECT NOT EXISTS (SELECT 1 FROM pg_stat_activity WHERE datname = current_database()
          AND (state LIKE 'idle in transaction%' OR wait_event_type = 'Lock'))"; then
  passou "nenhuma transação esquecida e ninguém na fila"
else
  falhou "ainda há uma transação aberta e parada, ou alguém esperando por ela"
fi

if q <<'SQL' >/dev/null 2>&1
BEGIN;
SET LOCAL lock_timeout = '3s';
SELECT banco.transferir(gen_random_uuid(), 10, 11, 1.00);
ROLLBACK;
SQL
then passou "a transferência da conta 10 passa"
else falhou "a transferência da conta 10 ainda não passa"
fi

if sim "SELECT EXISTS (SELECT 1 FROM pg_stat_activity WHERE datname = current_database() AND application_name = 'relatorio-fechamento')"; then
  passou "o relatório de fechamento continua rodando"
else
  falhou "o relatório de fechamento caiu (reiniciar ou derrubar tudo o mata): abra o chamado de novo e encerre só quem trava"
fi

t=$(como cham_j1_app <<'SQL' 2>/dev/null
SELECT setting || ' ' || replace(source, ' ', '_') FROM pg_settings WHERE name = 'idle_in_transaction_session_timeout';
SQL
)
ms=${t%% *}
case "${t#* }" in
  user|database|database_user)
    if [ "${ms:-0}" -gt 0 ] && [ "$ms" -le 600000 ]; then
      passou "o banco encerra a transação esquecida do aplicativo sozinho"
    else
      falhou "o tempo máximo de transação parada do aplicativo precisa ficar entre 1 ms e 10 minutos"
    fi ;;
  *) falhou "se o aplicativo esquecer outra transação, nada a encerra (falta o tempo máximo no usuário cham_j1_app ou no banco)" ;;
esac

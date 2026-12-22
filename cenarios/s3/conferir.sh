# s3: a migração roda com o aplicativo no ar, sem derrubar nenhum pedido
if [ ! -f chamados/s3.sh ]; then
  falhou "não encontrei chamados/s3.sh (abra o chamado de novo: make cenario c=s3)"
  return 0
fi
banco_novo && q >/dev/null <<'SQL' || { falhou "não consegui recriar o banco do chamado"; return 0; }
-- anota com que trava cada índice foi criado
CREATE TABLE public.migracao_indices (travas text);
CREATE FUNCTION public.anota_indice() RETURNS event_trigger LANGUAGE plpgsql SECURITY DEFINER AS $$
BEGIN
  INSERT INTO public.migracao_indices
  SELECT string_agg(mode, ',') FROM pg_locks
   WHERE pid = pg_backend_pid() AND relation = 'banco.transferencias'::regclass;
END $$;
CREATE EVENT TRIGGER anota_indice ON ddl_command_end WHEN TAG IN ('CREATE INDEX') EXECUTE FUNCTION public.anota_indice();
SQL

echo -e "  ${C}ligando o aplicativo, abrindo uma transação demorada e rodando o seu script (até 2 minutos)...${F}"
resultado=$(mktemp)
docker exec "$CONTAINER" rm -f /tmp/cham_s3.fim </dev/null

# uma transação de 6 segundos, já aberta quando a migração começa
printf '%s\n' "BEGIN; SELECT banco.transferir(gen_random_uuid(), 3, 4, 0.01); SELECT pg_sleep(6); COMMIT;" \
  | docker exec -i -e PGAPPNAME=prova_demorada "$CONTAINER" psql -X -q -U sudoers -d "$DB" >/dev/null 2>&1 &
espera_sql "SELECT EXISTS (SELECT 1 FROM pg_stat_activity WHERE datname = current_database() AND wait_event = 'PgSleep')"

# o aplicativo: um pedido atrás do outro, cada um desiste se esperar 1,5 s
docker exec "$CONTAINER" bash -c '
  falhas=0; total=0; fim=$((SECONDS + 150))
  while [ ! -f /tmp/cham_s3.fim ] && [ $SECONDS -lt $fim ]; do
    psql -X -q -v ON_ERROR_STOP=1 -U sudoers -d cham_s3 -c "SET lock_timeout = 1500" \
      -c "SELECT banco.transferir(gen_random_uuid(), 1, 2, 0.01)" >/dev/null 2>&1 || falhas=$((falhas + 1))
    total=$((total + 1)); sleep 0.1
  done
  echo "$falhas $total"' </dev/null > "$resultado" &
app=$!

saida=$(com_limite docker exec -u postgres -e BANCO="$DB" "$CONTAINER" bash /repo/chamados/s3.sh </dev/null 2>&1); rc=$?
sleep 1
docker exec "$CONTAINER" touch /tmp/cham_s3.fim </dev/null
wait "$app"
wait
docker exec "$CONTAINER" rm -f /tmp/cham_s3.fim </dev/null
read -r falhas total < "$resultado"
rm -f "$resultado"

if [ "$rc" = 124 ]; then
  falhou "o seu script não terminou em $LIMITE_SCRIPT s: há um laço ou uma espera sem fim? Ele continua rodando no servidor: corrija o arquivo e rode make consertar"
elif [ "$rc" = 0 ]; then passou "o script terminou sem erro"
else falhou "o seu script terminou com erro: $(printf '%s\n' "$saida" | grep . | tail -1 | cut -c1-120)"; fi

if [ "${total:-0}" -gt 0 ] && [ "${falhas:-1}" = 0 ]; then
  passou "nenhum dos $total pedidos do aplicativo falhou durante a migração"
else
  falhou "${falhas:-?} de ${total:-?} pedidos do aplicativo falharam esperando uma trava da migração"
fi

if sim "SELECT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_schema = 'banco' AND table_name = 'transferencias'
          AND column_name = 'canal' AND data_type = 'text' AND is_nullable = 'NO' AND column_default LIKE '''app''%')"; then
  passou "a coluna canal existe: text, obrigatória, padrão 'app'"
else
  falhou "falta a coluna canal como pedida (text NOT NULL, padrão 'app')"
fi

if sim "SELECT EXISTS (SELECT 1 FROM pg_constraint WHERE conrelid = 'banco.transferencias'::regclass AND contype = 'c'
          AND convalidated AND pg_get_constraintdef(oid) LIKE '%canal%')" \
   && ! q >/dev/null 2>&1 <<'SQL'
BEGIN;
UPDATE banco.transferencias SET canal = 'fax' WHERE id = 1;
ROLLBACK;
SQL
then passou "só entram os três canais, e a restrição está validada"
else falhou "a restrição dos canais não está criada e validada"
fi

if sim "SELECT EXISTS (SELECT 1 FROM pg_index i WHERE i.indrelid = 'banco.transferencias'::regclass AND i.indisvalid
          AND pg_get_indexdef(i.indexrelid) LIKE '%(canal, solicitada_em)%')"; then
  passou "o índice em (canal, solicitada_em) está válido"
else
  falhou "falta um índice válido em (canal, solicitada_em)"
fi

if sim "SELECT NOT EXISTS (SELECT 1 FROM public.migracao_indices WHERE travas ~ '(^|,)ShareLock(,|$)')
        AND EXISTS (SELECT 1 FROM public.migracao_indices)"; then
  passou "o índice foi criado sem bloquear quem grava"
else
  falhou "o índice não foi criado com CREATE INDEX CONCURRENTLY: do jeito comum ele bloqueia quem grava"
fi

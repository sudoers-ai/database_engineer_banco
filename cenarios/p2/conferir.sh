# p2: as repetições saíram, o dinheiro voltou e não acontece de novo
repetidas=$(dado repetidas); maior=$(dado maior_id); linhas=$(dado linhas)
n_rep=$(echo "$repetidas" | tr ',' '\n' | grep -c .)

if sim "SELECT NOT EXISTS (SELECT 1 FROM banco.transferencias GROUP BY chave_idempotencia HAVING count(*) > 1)"; then
  passou "cada chave tem uma transferência só"
else
  falhou "ainda há chaves com a mesma transferência repetida"
fi

if [ "$(val "SELECT count(*) FROM banco.transferencias WHERE id <= $maior")" = $((linhas - n_rep)) ] \
   && sim "SELECT NOT EXISTS (SELECT 1 FROM banco.transferencias WHERE id IN ($repetidas))"; then
  passou "saíram só as repetições: os pedidos verdadeiros e o histórico continuam"
else
  falhou "deveriam sair só as $n_rep repetições (a primeira de cada chave e o resto do histórico ficam)"
fi

if [ "$(val "SELECT string_agg(id::text, ',' ORDER BY id) FROM banco.duplicatas_p2")" = "$repetidas" ]; then
  passou "a cópia das apagadas está em banco.duplicatas_p2"
else
  falhou "falta a cópia, em banco.duplicatas_p2, exatamente das transferências apagadas"
fi

if auditoria_fecha; then passou "saldos e extrato batem (auditoria)"
else falhou "a auditoria não fecha: saldos, extrato e transferências não batem"; fi

# os saldos, descontado o que foi transferido depois de o chamado abrir
agora_saldos=$(val "SELECT md5(string_agg(c.id || ':' || (c.saldo - coalesce(m.v, 0))::numeric(15,2), ',' ORDER BY c.id))
  FROM banco.contas c LEFT JOIN (
    SELECT conta, sum(v) AS v FROM (
      SELECT conta_destino_id AS conta, valor AS v FROM banco.transferencias WHERE id > $maior
      UNION ALL SELECT conta_origem_id, -valor FROM banco.transferencias WHERE id > $maior) x GROUP BY conta) m
    ON m.conta = c.id")
if [ "$agora_saldos" = "$(dado saldos)" ]; then
  passou "o dinheiro das repetições voltou para quem pagou duas vezes"
else
  falhou "os saldos não são os de quem pagou uma vez só"
fi

if sim "SELECT EXISTS (SELECT 1 FROM pg_index i JOIN pg_attribute a ON a.attrelid = i.indrelid AND a.attnum = i.indkey[0]
          WHERE i.indrelid = 'banco.transferencias'::regclass AND i.indisunique AND i.indisvalid AND i.indnkeyatts = 1
            AND i.indpred IS NULL AND a.attname = 'chave_idempotencia')"; then
  passou "a chave de idempotência voltou a ser única"
else
  falhou "o banco ainda aceita duas linhas com a mesma chave (falta a restrição UNIQUE)"
fi

if transferencia_certa; then
  passou "o pedido repetido devolve a mesma transferência"
  # duas repetições ao mesmo tempo
  k=$(val "SELECT gen_random_uuid()")
  q >/dev/null 2>&1 <<SQL &
BEGIN;
SELECT banco.transferir('$k', 90, 91, 0.01);
SELECT pg_sleep(2);
COMMIT;
SQL
  primeiro=$!
  sleep 0.8
  if q >/dev/null 2>&1 <<SQL
SET lock_timeout = '10s';
SELECT banco.transferir('$k', 90, 91, 0.01);
SQL
  then ok2=0; else ok2=1; fi
  wait "$primeiro"; ok1=$?
  if [ "$ok1" = 0 ] && [ "$ok2" = 0 ] && [ "$(val "SELECT count(*) FROM banco.transferencias WHERE chave_idempotencia = '$k'")" = 1 ]; then
    passou "duas repetições ao mesmo tempo: uma transferência só, sem erro"
  else
    falhou "quando as duas repetições chegam juntas, uma dá erro ou debita de novo (olhe o ON CONFLICT)"
  fi
else
  falhou "a função transferir não trata o pedido repetido como o mesmo pedido"
fi

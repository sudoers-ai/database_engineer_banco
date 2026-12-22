# p2: sem a restrição única, e a função sem a conferência de repetição
banco_novo || return 1
q <<'SQL' || return 1
ALTER TABLE banco.transferencias DROP CONSTRAINT transferencias_chave_idempotencia_key;
SQL
q < cenarios/p2/arquivo.sql >/dev/null || return 1
# os pedidos verdadeiros
q >/dev/null <<'SQL' || return 1
SELECT banco.transferir(md5('cham-p2-' || n)::uuid, 10 + n, 30 + n, 15.00 * n, 'pedido do app') FROM generate_series(1, 8) n;
SQL
saldos=$(val "SELECT md5(string_agg(id || ':' || saldo, ',' ORDER BY id)) FROM banco.contas")
# as repetições que a rede provocou
q >/dev/null <<'SQL' || return 1
SELECT banco.transferir(md5('cham-p2-' || n)::uuid, 10 + n, 30 + n, 15.00 * n, 'pedido do app') FROM unnest(ARRAY[2, 3, 5, 7, 8]) n;
SELECT banco.transferir(md5('cham-p2-5')::uuid, 15, 35, 75.00, 'pedido do app');
SQL
anota saldos "$saldos"
anota maior_id "$(val "SELECT max(id) FROM banco.transferencias")"
anota linhas "$(val "SELECT count(*) FROM banco.transferencias")"
anota repetidas "$(val "SELECT string_agg(id::text, ',' ORDER BY id) FROM banco.transferencias t
  WHERE EXISTS (SELECT 1 FROM banco.transferencias o WHERE o.chave_idempotencia = t.chave_idempotencia AND o.id < t.id)")"

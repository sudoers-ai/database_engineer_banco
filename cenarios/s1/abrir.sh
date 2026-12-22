# s1: backup da madrugada, mais movimento, e o DELETE sem WHERE
banco_novo || return 1
apaga_banco cham_s1_copia
limpa_backup || return 1
docker exec -u postgres "$CONTAINER" bash -c "mkdir -p '$PASTA_BACKUP' && pg_dump -U sudoers -Fc -f '$PASTA_BACKUP/madrugada.dump' $DB" </dev/null || return 1
q >/dev/null <<'SQL' || return 1
SELECT banco.transferir(md5('cham-s1-' || n)::uuid, 1 + (n % 90), 1 + ((n + 17) % 90), (1 + n % 40)::numeric, 'depois do backup')
  FROM generate_series(1, 300) n;
SQL
maior=$(val "SELECT max(id) FROM banco.transferencias")
anota maior_id "$maior"
anota linhas "$(val "SELECT count(*) FROM banco.transferencias")"
anota extrato "$(val "SELECT md5(string_agg(conta_id || ':' || coalesce(transferencia_id, 0) || ':' || tipo || ':' || valor || ':' || extract(epoch FROM criado_em),
    ',' ORDER BY coalesce(transferencia_id, 0), conta_id, tipo)) FROM banco.lancamentos")"
q <<'SQL' || return 1
DELETE FROM banco.lancamentos;
SQL

# j2: o suporte consulta a visão, e só ela
U=cham_j2_suporte

if como $U <<'SQL' >/dev/null 2>&1
SELECT * FROM banco.vw_extrato_suporte LIMIT 1;
SQL
then passou "o suporte entra no banco e consulta a visão"
else falhou "o suporte ainda não consegue consultar banco.vw_extrato_suporte (entrar no banco, usar o schema, ler a visão)"
fi

if sim "SELECT NOT EXISTS (
          SELECT 1 FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace
           WHERE n.nspname = 'banco' AND c.relkind IN ('r','v','m','p') AND c.relname <> 'vw_extrato_suporte'
             AND has_any_column_privilege('$U', c.oid, 'SELECT'))"; then
  passou "as tabelas continuam fechadas para o suporte"
else
  falhou "o suporte lê tabelas direto (ou outra coisa além da visão): o CPF inteiro está lá"
fi

if sim "SELECT NOT EXISTS (
          SELECT 1 FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace
           WHERE n.nspname = 'banco' AND c.relkind IN ('r','v','m','p')
             AND (has_table_privilege('$U', c.oid, 'INSERT, UPDATE, DELETE, TRUNCATE')))"; then
  passou "o suporte não grava nada"
else
  falhou "o suporte consegue gravar, alterar ou apagar: ele só precisa consultar"
fi

if sim "SELECT NOT (rolsuper OR rolcreaterole OR rolcreatedb OR rolbypassrls)
          AND NOT EXISTS (SELECT 1 FROM pg_roles r WHERE (r.rolsuper OR r.rolname LIKE 'pg\_%')
                           AND pg_has_role('$U', r.oid, 'member'))
          FROM pg_roles WHERE rolname = '$U'"; then
  passou "o suporte não virou administrador"
else
  falhou "o suporte ganhou um papel forte demais (superusuário, papel pg_..., criar usuários ou bancos)"
fi

if sim "SELECT NOT EXISTS (SELECT 1 FROM pg_database d, aclexplode(coalesce(d.datacl, acldefault('d', d.datdba))) a
                          WHERE d.datname = current_database() AND a.grantee = 0 AND a.privilege_type = 'CONNECT')"; then
  passou "o banco continua fechado para o grupo PUBLIC"
else
  falhou "o banco foi aberto para PUBLIC: assim qualquer usuário do servidor entra"
fi

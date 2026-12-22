# s2: dois usuários com permissão demais e nenhuma trilha
banco_novo || return 1
apaga_papel cham_s2_app cham_s2_operador
papel cham_s2_app || return 1
papel cham_s2_operador || return 1
q <<'SQL' || return 1
GRANT USAGE ON SCHEMA banco TO cham_s2_app, cham_s2_operador;
GRANT SELECT, INSERT, UPDATE, DELETE ON ALL TABLES IN SCHEMA banco TO cham_s2_app, cham_s2_operador;
GRANT TRUNCATE ON ALL TABLES IN SCHEMA banco TO cham_s2_operador;
SQL

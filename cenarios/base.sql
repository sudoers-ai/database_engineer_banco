-- ==========================================================================
-- A carga PEQUENA dos bancos dos chamados (cham_<c>): 500 clientes, 600
-- contas e 20 mil transferências. Tudo sintético, como no 03_carga.sql.
-- As contas 1 a 96 estão sempre ativas (os chamados e os testes usam algumas).
-- ==========================================================================
\set ON_ERROR_STOP on
SET client_min_messages = warning;
SET search_path = banco, public;
SELECT setseed(0.42);

INSERT INTO clientes (nome, cpf, email, telefone, data_nascimento, renda_mensal, criado_em)
SELECT (ARRAY['Ana','Bruno','Carla','Diego','Eduarda','Felipe','Gabriela','Heitor','Isabela','Joao'])[1 + g % 10]
         || ' ' || (ARRAY['Silva','Santos','Oliveira','Souza','Rodrigues','Ferreira','Alves','Pereira','Lima'])[1 + g % 9],
       lpad((100000000 + g * 37)::text, 9, '0') || '00',
       'cliente' || g || '@exemplo.com',
       '(00) 9' || lpad((g * 13 % 10000)::text, 4, '0') || '-' || lpad((g * 29 % 10000)::text, 4, '0'),
       date '1960-01-01' + (g * 23 % 15000),
       1500 + (g * 97 % 20000),
       now() - interval '420 days'
FROM generate_series(1, 500) g;

INSERT INTO contas (cliente_id, agencia, numero, status, aberta_em)
SELECT 1 + (g - 1) % 500, (ARRAY['0001','0002','0003','0104'])[1 + g % 4], lpad((100000 + g * 7)::text, 6, '0'),
       CASE WHEN g % 97 = 0 THEN 'bloqueada' ELSE 'ativa' END,
       now() - interval '400 days'
FROM generate_series(1, 600) g;

INSERT INTO lancamentos (conta_id, tipo, valor, criado_em)
SELECT id, 'C', round((20000 + random() * 80000)::numeric, 2), aberta_em FROM contas ORDER BY id;

INSERT INTO transferencias (chave_idempotencia, conta_origem_id, conta_destino_id, valor, descricao, solicitada_em)
SELECT md5('cham-' || g)::uuid, o, 1 + (o + floor(random() * 599)::int) % 600,
       round((1 + random() * 499)::numeric, 2),
       (ARRAY['aluguel','mercado','presente','reembolso',NULL])[1 + floor(random() * 5)::int],
       now() - interval '365 days' + g * interval '25 minutes'
FROM (SELECT g, 1 + floor(random() * 600)::int AS o FROM generate_series(1, 20000) g) s
ORDER BY g;

INSERT INTO lancamentos (conta_id, transferencia_id, tipo, valor, criado_em)
SELECT conta_id, transferencia_id, tipo, valor, criado_em
FROM (SELECT conta_origem_id AS conta_id, id AS transferencia_id, 'D' AS tipo, valor, solicitada_em AS criado_em FROM transferencias
      UNION ALL
      SELECT conta_destino_id, id, 'C', valor, solicitada_em FROM transferencias) x
ORDER BY criado_em, transferencia_id, tipo DESC;

UPDATE contas c SET saldo = l.s
FROM (SELECT conta_id, sum(CASE tipo WHEN 'C' THEN valor ELSE -valor END) AS s FROM lancamentos GROUP BY conta_id) l
WHERE l.conta_id = c.id;

ANALYZE clientes, contas, transferencias, lancamentos;

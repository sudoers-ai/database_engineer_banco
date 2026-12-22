# j2: o usuário do suporte existe, a visão também, e não há nenhuma permissão
banco_novo || return 1
apaga_papel cham_j2_suporte
papel cham_j2_suporte || return 1
q <<'SQL' || return 1
REVOKE CONNECT, TEMPORARY ON DATABASE cham_j2 FROM PUBLIC;
CREATE VIEW banco.vw_extrato_suporte AS
SELECT ct.agencia, ct.numero AS conta, cl.nome AS cliente,
       '***.' || substr(cl.cpf, 4, 3) || '.***-**' AS cpf_mascarado,
       l.criado_em, l.tipo, l.valor
  FROM banco.lancamentos l
  JOIN banco.contas ct   ON ct.id = l.conta_id
  JOIN banco.clientes cl ON cl.id = ct.cliente_id;
SQL

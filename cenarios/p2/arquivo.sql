-- A função transferir que está no ar no chamado p2.
-- Corrija e aplique:  make sql f=chamados/p2.sql d=cham_p2
\set ON_ERROR_STOP on
SET client_min_messages = warning;

CREATE OR REPLACE FUNCTION banco.transferir(
  p_chave      uuid,
  p_origem     bigint,
  p_destino    bigint,
  p_valor      numeric,          -- sem (15,2) de proposito: ver o passo 1
  p_descricao  text DEFAULT NULL
) RETURNS bigint
LANGUAGE plpgsql
SET search_path = banco, pg_temp
AS $$
DECLARE
  v_id      bigint;
  v_origem  contas%ROWTYPE;
  v_destino contas%ROWTYPE;
BEGIN
  -- 1. Validar o valor. Um parametro numeric(15,2) ARREDONDARIA 10.005 para
  --    10.01 em silencio; aqui o valor chega como veio e e recusado.
  IF p_valor IS NULL OR p_valor <= 0 THEN
    RAISE EXCEPTION 'valor inválido: % (precisa ser maior que zero)', p_valor
      USING ERRCODE = 'check_violation';
  END IF;
  IF p_valor <> round(p_valor, 2) THEN
    RAISE EXCEPTION 'valor com mais de 2 casas decimais: %', p_valor
      USING ERRCODE = 'check_violation';
  END IF;
  IF p_origem = p_destino THEN
    RAISE EXCEPTION 'origem e destino são a mesma conta (%)', p_origem
      USING ERRCODE = 'check_violation';
  END IF;

  -- 2. Travar as duas contas, SEMPRE na ordem do id. Duas transferencias
  --    cruzadas (A->B e B->A) travam na mesma ordem e nao dao deadlock.
  PERFORM 1 FROM contas WHERE id IN (p_origem, p_destino) ORDER BY id FOR UPDATE;
  SELECT * INTO v_origem  FROM contas WHERE id = p_origem;
  SELECT * INTO v_destino FROM contas WHERE id = p_destino;
  IF v_origem.id IS NULL OR v_destino.id IS NULL THEN
    RAISE EXCEPTION 'conta inexistente: %', CASE WHEN v_origem.id IS NULL THEN p_origem ELSE p_destino END
      USING ERRCODE = 'foreign_key_violation';
  END IF;

  -- 3. Registra a solicitação.
  --    (numa "otimização" recente, tiraram daqui a conferência de repetição)
  INSERT INTO transferencias (chave_idempotencia, conta_origem_id, conta_destino_id, valor, descricao)
  VALUES (p_chave, p_origem, p_destino, p_valor, p_descricao)
  RETURNING id INTO v_id;

  -- 4. Regras de negocio. Qualquer RAISE desfaz TUDO, inclusive o INSERT
  --    do passo 3: a transacao e uma coisa so.
  IF v_origem.status <> 'ativa' THEN
    RAISE EXCEPTION 'conta de origem % está %', p_origem, v_origem.status;
  END IF;
  IF v_destino.status <> 'ativa' THEN
    RAISE EXCEPTION 'conta de destino % está %', p_destino, v_destino.status;
  END IF;
  IF v_origem.saldo < p_valor THEN
    RAISE EXCEPTION 'saldo insuficiente na conta %: saldo %, valor %', p_origem, v_origem.saldo, p_valor;
  END IF;

  -- 5. Debito e credito, no saldo e no extrato.
  UPDATE contas SET saldo = saldo - p_valor WHERE id = p_origem;
  UPDATE contas SET saldo = saldo + p_valor WHERE id = p_destino;
  INSERT INTO lancamentos (conta_id, transferencia_id, tipo, valor)
  VALUES (p_origem, v_id, 'D', p_valor),
         (p_destino, v_id, 'C', p_valor);

  RETURN v_id;
END;
$$;

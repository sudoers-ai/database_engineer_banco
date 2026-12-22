-- A função transferir que está no ar no chamado p3.
-- Corrija e aplique:  make sql f=chamados/p3.sql d=cham_p3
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
  v_antiga  transferencias%ROWTYPE;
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

  -- 2. Travar as duas contas: primeiro a origem, depois o destino.
  SELECT * INTO v_origem  FROM contas WHERE id = p_origem  FOR UPDATE;
  SELECT * INTO v_destino FROM contas WHERE id = p_destino FOR UPDATE;
  IF v_origem.id IS NULL OR v_destino.id IS NULL THEN
    RAISE EXCEPTION 'conta inexistente: %', CASE WHEN v_origem.id IS NULL THEN p_origem ELSE p_destino END
      USING ERRCODE = 'foreign_key_violation';
  END IF;

  -- 3. Idempotencia: registra a solicitacao. Se a chave ja existe, a
  --    transferencia ja foi feita: devolve a mesma, sem mexer em saldo.
  INSERT INTO transferencias (chave_idempotencia, conta_origem_id, conta_destino_id, valor, descricao)
  VALUES (p_chave, p_origem, p_destino, p_valor, p_descricao)
  ON CONFLICT (chave_idempotencia) DO NOTHING
  RETURNING id INTO v_id;

  IF v_id IS NULL THEN
    SELECT * INTO v_antiga FROM transferencias WHERE chave_idempotencia = p_chave;
    IF (v_antiga.conta_origem_id, v_antiga.conta_destino_id, v_antiga.valor)
       IS DISTINCT FROM (p_origem, p_destino, p_valor) THEN
      RAISE EXCEPTION 'chave % já usada na transferência % com outros dados', p_chave, v_antiga.id
        USING ERRCODE = 'unique_violation';
    END IF;
    RAISE NOTICE 'solicitação repetida: é a transferência % (nada foi debitado de novo)', v_antiga.id;
    RETURN v_antiga.id;
  END IF;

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

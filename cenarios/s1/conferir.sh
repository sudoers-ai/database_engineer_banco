# s1: o extrato voltou igual, sem perder o que veio depois do backup
maior=$(dado maior_id)

if [ "$(val "SELECT count(*) FROM banco.transferencias WHERE id <= $maior")" = "$(dado linhas)" ]; then
  passou "nenhuma transferência se perdeu"
else
  falhou "sumiram transferências (as feitas depois do backup?): abra o chamado de novo e não restaure por cima do banco"
fi

extrato=$(val "SELECT md5(string_agg(conta_id || ':' || coalesce(transferencia_id, 0) || ':' || tipo || ':' || valor || ':' || extract(epoch FROM criado_em),
    ',' ORDER BY coalesce(transferencia_id, 0), conta_id, tipo))
  FROM banco.lancamentos WHERE transferencia_id IS NULL OR transferencia_id <= $maior")
if [ "$extrato" = "$(dado extrato)" ]; then
  passou "o extrato voltou igual ao de antes do incidente"
else
  quantos=$(val "SELECT count(*) FROM banco.lancamentos WHERE transferencia_id IS NULL")
  if [ "$quantos" != 600 ]; then
    falhou "o extrato não é o de antes: os aportes não estão certos (há $quantos; só o backup os tem)"
  else
    falhou "o extrato ainda não é o de antes (falta o que veio depois do backup, ou há linha a mais, a menos ou com outra data)"
  fi
fi

if auditoria_fecha; then passou "saldos e extrato batem (auditoria)"
else falhou "a auditoria não fecha: saldos, extrato e transferências não batem"; fi

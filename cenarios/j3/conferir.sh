# j3: o arquivo volta inteiro, e a falha aparece como falha
script=chamados/j3.sh
resumo_sql="SELECT (SELECT count(*) FROM banco.clientes) || ',' || (SELECT count(*) FROM banco.contas) || ',' ||
  (SELECT count(*) FROM banco.transferencias) || ',' || (SELECT count(*) FROM banco.lancamentos) || ',' ||
  (SELECT sum(saldo) FROM banco.contas)"

# roda o script do aluno dentro do servidor: rodar BANCO PASTA
rodar_backup() {
  com_limite docker exec -u postgres -e BANCO="$1" -e DESTINO="$2" "$CONTAINER" bash /repo/chamados/j3.sh </dev/null 2>&1
}

if [ ! -f "$script" ]; then
  falhou "não encontrei $script (abra o chamado de novo: make cenario c=j3)"
else
  docker exec "$CONTAINER" rm -rf "$PASTA_BACKUP/prova" "$PASTA_BACKUP/falha" </dev/null
  saida=$(rodar_backup "$DB" "$PASTA_BACKUP/prova"); rc=$?
  if [ "$rc" = 124 ]; then
    falhou "o script não terminou em $LIMITE_SCRIPT s: há um laço ou uma espera sem fim? Ele continua rodando no servidor: corrija o arquivo e rode make consertar"
    return 0
  elif [ "$rc" = 0 ]; then
    passou "o script roda sem erro com o banco bom"
  else
    falhou "o script falhou com o banco bom: $(printf '%s\n' "$saida" | tail -1)"
  fi

  if ! existe "$PASTA_BACKUP/prova/noturno.dump"; then
    falhou "o script não gravou \$DESTINO/noturno.dump (use as variáveis BANCO e DESTINO)"
  else
    apaga_banco cham_j3_prova
    sql "CREATE DATABASE cham_j3_prova TEMPLATE template0" postgres >/dev/null
    if docker exec -u postgres "$CONTAINER" pg_restore -U sudoers --exit-on-error -d cham_j3_prova "$PASTA_BACKUP/prova/noturno.dump" </dev/null >/dev/null 2>&1; then
      orig=$(val "$resumo_sql"); volta=$(sql "$resumo_sql" cham_j3_prova)
      if [ -n "$orig" ] && [ "$orig" = "$volta" ] \
         && [ "$(sql "SELECT to_regprocedure('banco.transferir(uuid,bigint,bigint,numeric,text)') IS NOT NULL" cham_j3_prova)" = t ]; then
        passou "restaurado num banco vazio, volta tudo: dados e funções"
      else
        falhou "a restauração não traz o banco inteiro de volta (faltam tabelas, linhas ou funções)"
      fi
    else
      falhou "o arquivo não restaura num banco vazio (o formato é -Fc e o banco é copiado inteiro?)"
    fi
    apaga_banco cham_j3_prova
  fi

  # a falha precisa aparecer: um banco que não existe
  saida=$(rodar_backup cham_j3_nao_existe "$PASTA_BACKUP/falha"); rc=$?
  if [ "$rc" = 124 ]; then
    falhou "com um banco que não existe, o script não terminou em $LIMITE_SCRIPT s: quando a cópia falha, ele tem de terminar com erro. Ele continua rodando no servidor: corrija o arquivo e rode make consertar"
  elif [ "$rc" = 0 ]; then
    falhou "com um banco que não existe, o script terminou como se tivesse dado certo"
  elif printf '%s\n' "$saida" | grep -qw "OK"; then
    falhou "o script falha, mas continua dizendo OK"
  else
    passou "quando a cópia falha, o script termina com erro e não diz OK"
  fi
  docker exec "$CONTAINER" rm -rf "$PASTA_BACKUP/prova" "$PASTA_BACKUP/falha" </dev/null
fi

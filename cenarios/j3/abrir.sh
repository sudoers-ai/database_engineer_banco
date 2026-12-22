# j3: um script de backup que diz OK e não copia nada
banco_novo || return 1
apaga_banco cham_j3_prova
limpa_backup || return 1
docker exec -u postgres "$CONTAINER" mkdir -p "$PASTA_BACKUP" </dev/null || return 1

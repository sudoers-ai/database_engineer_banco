#!/usr/bin/env bash
# ==========================================================================
# make conferir e=N - "fiz certo?" UMA etapa da trilha (1 a 11)
# make conferir l=N - o lab inteiro (1, 2 ou 3): as etapas dele, em seguida
#
# Confere olhando o ESTADO do banco e dos arquivos (e não o que você digitou).
# Não altera nada: os testes que transferem dinheiro rodam numa transação que
# é desfeita no fim.
#
#   ✅ feito e certo
#   ❌ falta ou está diferente: o texto entre parênteses diz a seção do roteiro
#   ⚠️  lembrete (só no l=N): um entregável por preencher não impede de seguir
#
# No e=N, o entregável da etapa conta: sem ele preenchido, a etapa não passa.
# ==========================================================================
set -uo pipefail
cd "$(dirname "$0")/.." && . scripts/comum.sh && . scripts/etapas.sh

uso="uso: make conferir e=N (a etapa, de 1 a 11)   ou   make conferir l=N (o lab, 1, 2 ou 3)"
modo="${1:-}"
n="${2:-}"
case "$modo" in
  etapa) [ -n "$(campo_etapa "$n" 1)" ] || { echo "$uso"; exit 1; } ;;
  lab)   case "$n" in 1|2|3) ;; *) echo "$uso"; exit 1 ;; esac ;;
  *)     echo "$uso"; exit 1 ;;
esac

# ------------------------------------------------------------- entregáveis
# entregável pendente: na etapa conta como falta; no lab é só um lembrete
pendente() { if [ "$modo" = etapa ]; then falhou "$*"; else lembrete "$*"; fi; }

# o texto sem as linhas de instrução (>)
corpo() { grep -v '^>' "$1"; }
# um trecho do ADR: antes (1 a 5) ou a partir (6) da seção 6
antes_da_6() { awk '/^## 6\./ { exit } { print }'; }
a_secao_6()  { awk '/^## 6\./ { s = 1 } s { print }'; }
letras() { sed 's/(preencha)//g' | tr -d '[:space:]|-' | wc -c | tr -d ' '; }

# entrega arquivo "descricao" [filtro] [minimo de letras além do template]
entrega() {
  local arq="entregas/$1" modelo="templates/$1" filtro="${3:-cat}" minimo="${4:-200}" texto
  if [ ! -f "$arq" ]; then
    pendente "entregável: falta $arq ($2). Copie de templates/ e preencha"
    return
  fi
  texto=$(corpo "$arq" | $filtro)
  if printf '%s\n' "$texto" | grep -q "(preencha)"; then
    pendente "entregável: $arq ainda tem campos (preencha)"
  elif printf '%s\n' "$texto" | grep '^|' | grep -v '^|[[:space:]|]*$' | grep -vxF -f "$modelo" | grep -q '|[[:space:]]*|'; then
    pendente "entregável: $arq tem célula de tabela em branco (escreva algo, nem que seja \"não se aplica\")"
  elif [ -f "$modelo" ] && [ $(( $(printf '%s\n' "$texto" | letras) - $(corpo "$modelo" | $filtro | letras) )) -lt "$minimo" ]; then
    pendente "entregável: $arq está quase igual ao modelo em branco: escreva as suas respostas"
  else
    passou "entregável: $arq"
  fi
}

# o DBML sem comentários nem espaços, para comparar
dbml_limpo() { sed -e 's://.*$::' "$1" | tr -d '[:space:]' | tr 'A-Z' 'a-z'; }

meu_modelo() {
  local m=entregas/meu_modelo.dbml tabelas
  if [ ! -f "$m" ]; then
    pendente "o seu modelo: falta $m (seção 1.2: o DBML que você desenhou)"
    return
  fi
  tabelas=$(sed -e 's://.*$::' "$m" | grep -ciE '^[[:space:]]*table[[:space:]]')
  if [ "$tabelas" -lt 4 ]; then
    pendente "o seu modelo: $m tem $tabelas tabela(s); os requisitos pedem pelo menos 4 (seção 1.2)"
  elif [ "$(sed -e 's://.*$::' "$m" | grep -oiE 'ref *:' | wc -l | tr -d ' ')" -lt 2 ]; then
    pendente "o seu modelo: $m não liga as tabelas (faltam os relacionamentos, \"ref:\") (seção 1.2)"
  elif [ "$(dbml_limpo "$m")" = "$(dbml_limpo modelo/banco_sudoers.dbml)" ]; then
    pendente "o seu modelo: $m é uma cópia do modelo de referência; o que vale é o SEU desenho (seção 1.2)"
  else
    passou "o seu modelo: $m, com $tabelas tabelas"
  fi
}

# ------------------------------------------------------------------- banco
# o modelo do lab 1 existe? (quase tudo depende dele)
modelo_ok() {
  [ "$(sql "SELECT count(*) FROM pg_tables WHERE schemaname = 'banco'
            AND tablename IN ('clientes','contas','transferencias','lancamentos')")" = 4 ]
}

auditoria_ok() {  # auditoria_ok banco rotulo
  local r
  r=$(sql "SELECT string_agg(regra, '; ') FILTER (WHERE NOT ok) || '' , count(*) FILTER (WHERE NOT ok) FROM banco.auditoria()" "$1")
  if [ -z "$r" ]; then
    falhou "$2: banco.auditoria() não roda (falta tabela ou função?)"
  elif [ "${r##*|}" = 0 ]; then
    passou "$2: as 4 invariantes financeiras fecham"
  else
    falhou "$2: invariantes quebradas: ${r%|*}"
  fi
}

# ------------------------------------------------------------------ etapas
etapa_1() {
  meu_modelo
  if modelo_ok; then passou "modelo criado: clientes, contas, transferencias, lancamentos"
  else falhou "faltam tabelas no schema banco (seção 1.4: 01_schema.sql)"; fi

  if sql_v "SELECT to_regprocedure('banco.transferir(uuid,bigint,bigint,numeric,text)') IS NOT NULL
            AND to_regprocedure('banco.auditoria()') IS NOT NULL"; then
    passou "funções transferir() e auditoria() criadas"
  else
    falhou "faltam as funções (seção 1.5: 02_transferencia.sql)"
  fi

  if modelo_ok; then
    if sql_v "SELECT count(*) >= 3 FROM pg_constraint WHERE conrelid = 'banco.contas'::regclass AND contype IN ('c','u','f')
              AND EXISTS (SELECT 1 FROM pg_constraint WHERE conrelid = 'banco.transferencias'::regclass AND contype = 'u')"; then
      passou "as regras do banco: chave de idempotência única, contas com CHECK e chave estrangeira"
    else
      falhou "faltam restrições no modelo (seção 1.4: rode o 01_schema.sql de novo)"
    fi
  fi
}

etapa_2() {
  local q r
  q=$(sql "SELECT count(*) FROM banco.lancamentos")
  if [ "${q:-0}" -ge 800000 ] 2>/dev/null; then passou "carga sintética: $q lançamentos"
  else falhou "carga não encontrada: ${q:-0} lançamentos (seção 1.6: 03_carga.sql)"; fi

  if ! modelo_ok; then falhou "o modelo não existe (seção 1.4)"; return; fi
  auditoria_ok banco_sudoers "produção"

  r=$(docker exec -i "$CONTAINER" psql -X -q -U sudoers -d banco_sudoers 2>&1 <<'EOF' | grep -o 'RESULTADO:[a-z]*' | head -1
DO $$
DECLARE a bigint; b bigint; s0 numeric; s1 numeric; id1 bigint; id2 bigint; k uuid := gen_random_uuid();
BEGIN
  SET LOCAL client_min_messages = warning;
  SELECT id INTO a FROM banco.contas WHERE status = 'ativa' AND saldo > 100 ORDER BY id LIMIT 1;
  SELECT id INTO b FROM banco.contas WHERE status = 'ativa' AND id <> a ORDER BY id LIMIT 1;
  SELECT saldo INTO s0 FROM banco.contas WHERE id = a;
  id1 := banco.transferir(k, a, b, 10.00);
  id2 := banco.transferir(k, a, b, 10.00);
  SELECT saldo INTO s1 FROM banco.contas WHERE id = a;
  IF id1 <> id2 OR s1 <> s0 - 10 THEN RAISE EXCEPTION 'RESULTADO:idempotencia'; END IF;
  BEGIN
    PERFORM banco.transferir(gen_random_uuid(), a, b, s1 + 1);
    RAISE EXCEPTION 'RESULTADO:saldo';
  EXCEPTION WHEN OTHERS THEN
    IF SQLERRM LIKE 'RESULTADO:%' THEN RAISE; END IF;
  END;
  IF (SELECT saldo FROM banco.contas WHERE id = a) <> s1 THEN RAISE EXCEPTION 'RESULTADO:rollback'; END IF;
  RAISE EXCEPTION 'RESULTADO:ok';   -- desfaz tudo o que o teste fez
END $$;
EOF
)
  case "$r" in
    RESULTADO:ok)           passou "transferência: débito e crédito, repetição ignorada e rollback no saldo insuficiente" ;;
    RESULTADO:idempotencia) falhou "a mesma chave transferiu duas vezes (ou o saldo não bateu) (seção 1.5)" ;;
    RESULTADO:saldo)        falhou "a transferência sem saldo foi aceita (seção 1.5)" ;;
    RESULTADO:rollback)     falhou "a transferência recusada deixou o saldo alterado (seção 1.5)" ;;
    *)                      falhou "não consegui testar a transferência (rode 02_transferencia.sql de novo, seção 1.5)" ;;
  esac
}

etapa_3() {
  if sql_v "SELECT EXISTS (SELECT 1 FROM pg_index i JOIN pg_attribute a
              ON a.attrelid = i.indrelid AND a.attnum = i.indkey[0]
            WHERE i.indrelid = 'banco.lancamentos'::regclass AND a.attname = 'conta_id')"; then
    passou "índice para o extrato (lancamentos começando por conta_id)"
  else
    falhou "falta um índice em lancamentos que comece por conta_id (seção 1.9: 04_indices.sql)"
  fi
  entrega adr.md "o ADR das decisões, seções 1 a 5" antes_da_6 300
}

etapa_4() {
  modelo_ok || { falhou "o modelo do Lab 1 não existe. Quem faltou: make gabarito l=1"; return; }
  existe /backup/dumps/globais.sql && passou "usuários e senhas: /backup/dumps/globais.sql" \
    || falhou "falta /backup/dumps/globais.sql (seção 2.2)"
  if sql_v "SELECT true" banco_restaurado; then
    auditoria_ok banco_restaurado "cópia isolada banco_restaurado"
  else
    falhou "a cópia isolada banco_restaurado não existe (seções 2.5 e 2.9)"
  fi
  auditoria_ok banco_sudoers "produção (depois do incidente)"
}

etapa_5() {
  if existe /backup/dumps/banco_sudoers.dump.gpg; then
    passou "backup cifrado: /backup/dumps/banco_sudoers.dump.gpg"
    if no_container "gpg --batch -q --decrypt --passphrase-file /cofre/chave_backup /backup/dumps/banco_sudoers.dump.gpg | pg_restore -l >/dev/null"; then
      passou "a chave do cofre abre o backup cifrado"
    else
      falhou "a chave /cofre/chave_backup não abre o backup cifrado (seção 2.8)"
    fi
  else
    falhou "falta o backup cifrado /backup/dumps/banco_sudoers.dump.gpg (seção 2.8)"
  fi
  existe /backup/dumps/banco_sudoers.dump \
    && pendente "a cópia EM CLARO /backup/dumps/banco_sudoers.dump ainda está no storage (seção 2.8)"
  if existe /cofre/chave_backup && [ -z "$(no_container "find /backup -name 'chave*'")" ]; then
    passou "chave no cofre (/cofre), longe das cópias (/backup)"
  else
    falhou "a chave do backup deveria estar só em /cofre/chave_backup (seção 2.8)"
  fi
}

etapa_6() {
  if sql_v "SELECT current_setting('ssl') = 'on'"; then passou "TLS ligado no servidor (ssl = on)"
  else falhou "o TLS está desligado (seção 2.10)"; fi
  if sql_v "SELECT EXISTS (SELECT 1 FROM pg_hba_file_rules WHERE type = 'hostnossl' AND auth_method = 'reject')"; then
    passou "conexão pela rede sem TLS é recusada (pg_hba.conf)"
  else
    falhou "falta a regra 'hostnossl ... reject' no pg_hba.conf (seção 2.10)"
  fi
  if no_container "psql 'host=producao dbname=banco_sudoers user=sudoers sslmode=verify-full sslrootcert=/cofre/ac/ac.crt' -Atc 'SELECT 1'" >/dev/null; then
    passou "conexão com verify-full: certificado e nome do servidor validados"
  else
    falhou "a conexão com sslmode=verify-full falhou (seção 2.10)"
  fi
}

etapa_7() {
  if sql_v "SELECT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_schema = 'banco' AND table_name = 'clientes' AND column_name = 'renda_cifrada')
            AND NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_schema = 'banco' AND table_name = 'clientes' AND column_name = 'renda_mensal')"; then
    if [ -n "$(no_container "psql -U sudoers -d banco_sudoers -Atc \"SELECT pgp_sym_decrypt(renda_cifrada, '\$(cat /cofre/chave_campos)') FROM banco.clientes WHERE renda_cifrada IS NOT NULL LIMIT 1\"")" ]; then
      passou "renda guardada cifrada (renda_cifrada) e a chave do cofre abre"
    else
      falhou "renda_cifrada existe, mas /cofre/chave_campos não abre (seção 2.11)"
    fi
  else
    falhou "a renda ainda está em claro: falta renda_cifrada no lugar de renda_mensal (seção 2.11)"
  fi
  entrega relatorio_lab2.md "tempos, perda observada e controles" cat 300
  entrega estrategia_backup.md "a estratégia desenhada na Aula 03" cat 300
}

etapa_8() {
  local arq=entregas/inventario.md secao campo falta=""
  entrega inventario.md "o inventário dos dados"
  [ -f "$arq" ] || return
  secao=$(corpo "$arq" | awk '/^## O invent/ { s = 1; next } /^## / { s = 0 } s')
  for campo in clientes.id clientes.nome clientes.email clientes.telefone clientes.data_nascimento clientes.renda \
               clientes.criado_em contas. transferencias. lancamentos; do
    printf '%s\n' "$secao" | grep '^|' | grep -q "$campo" || falta="$falta $campo"
  done
  if [ -z "$falta" ]; then passou "o inventário cobre os campos de clientes e as outras três tabelas"
  else falhou "o inventário (entregas/inventario.md) não tem linha para:$falta (seção 3.2)"; fi
}

etapa_9() {
  local q T
  q=$(sql "SELECT count(*) FROM pg_roles WHERE (rolname LIKE 'perfil\_%' AND NOT rolcanlogin)
                                          OR (rolname LIKE 'usr\_%' AND rolcanlogin AND NOT rolsuper)")
  if [ "${q:-0}" -ge 7 ]; then passou "3 perfis sem login e 4 usuários com login (nenhum superusuário)"
  else falhou "faltam perfis ou usuários (seção 3.3: 01_perfis.sql)"; fi

  confere_priv() {  # confere_priv "condicao" "o que significa"
    if sql_v "SELECT $1"; then passou "$2"; else falhou "$2 — NÃO confere (seção 3.3)"; fi
  }
  if [ "${q:-0}" -ge 7 ]; then
    T="'banco.transferir(uuid,bigint,bigint,numeric,text)'"
    confere_priv "NOT has_database_privilege('usr_estagiario', 'banco_sudoers', 'CONNECT')" \
      "usuário sem perfil não conecta no banco"
    confere_priv "has_function_privilege('usr_app', $T, 'EXECUTE')
                  AND (SELECT prosecdef FROM pg_proc WHERE oid = $T::regprocedure)" \
      "app transfere pela função (SECURITY DEFINER)"
    confere_priv "NOT has_table_privilege('usr_app', 'banco.contas', 'UPDATE')
                  AND NOT has_table_privilege('usr_app', 'banco.lancamentos', 'DELETE')" \
      "app não altera saldo nem extrato direto"
    confere_priv "has_column_privilege('usr_app', 'banco.clientes', 'nome', 'SELECT')
                  AND NOT has_column_privilege('usr_app', 'banco.clientes', 'cpf', 'SELECT')" \
      "app lê o nome do cliente, mas não o CPF"
    confere_priv "NOT has_function_privilege('usr_atendimento', $T, 'EXECUTE')
                  AND NOT has_table_privilege('usr_atendimento', 'banco.clientes', 'SELECT')" \
      "atendimento não transfere e não lê as tabelas"
    confere_priv "NOT (SELECT rolcreaterole OR rolsuper FROM pg_roles WHERE rolname = 'usr_admin')" \
      "admin altera o schema, mas não cria usuários nem é superusuário"
  fi

  if sql_v "SELECT to_regclass('banco.vw_atendimento_transferencias') IS NOT NULL"; then
    confere_priv "has_table_privilege('usr_atendimento', 'banco.vw_atendimento_transferencias', 'SELECT')" \
      "atendimento consulta a visão"
    if sql_v "SELECT NOT EXISTS (SELECT 1 FROM information_schema.columns
                WHERE table_schema = 'banco' AND table_name = 'vw_atendimento_transferencias'
                  AND column_name ~ 'email|telefone|nascimento|renda')"; then
      passou "a visão não expõe e-mail, telefone, nascimento nem renda"
    else
      falhou "a visão expõe colunas que o atendimento não precisa (seção 3.4)"
    fi
  else
    falhou "falta a visão banco.vw_atendimento_transferencias (seção 3.4)"
  fi
}

etapa_10() {
  local arq=entregas/checklist_controles.md i falta=""
  entrega checklist_controles.md "requisito, controle, evidência e pendência" cat 300
  if [ -f "$arq" ]; then
    for i in $(seq 1 13); do grep -qE "^\| *$i *\|" "$arq" || falta="$falta $i"; done
    [ -z "$falta" ] || falhou "o checklist perdeu a(s) linha(s) do(s) controle(s):$falta (seção 3.6)"
  fi
  entrega adr.md "a seção 6 do ADR, revisada com o que mudou nos labs 2 e 3" a_secao_6 80
}

# o extra: a demonstração de PITR deixa o log da recuperação em /backup
etapa_11() {
  local log=/backup/pitr_demo.log
  if ! existe "$log"; then
    falhou "não encontrei o registro da sua recuperação em $log (demonstração de PITR, seção D.5)"
  elif no_container "grep -q 'starting point-in-time recovery' $log && grep -q 'recovery stopping before' $log"; then
    passou "a recuperação parou antes do incidente, como o PITR promete"
  else
    falhou "o registro não mostra uma recuperação que parou antes do incidente (seção D.5)"
  fi
}

# ----------------------------------------------------------------- execução
titulo_lab() {
  case "$1" in
    1) echo "Modelagem e implementação" ;;
    2) echo "Backup, recuperação e criptografia" ;;
    3) echo "Governança, acessos e consolidação" ;;
  esac
}

if [ "$modo" = etapa ]; then
  lab=$(campo_etapa "$n" 2)
  nome="a etapa $n - $(campo_etapa "$n" 4)"
  [ "$(campo_etapa "$n" 3)" = extra ] && nome="$nome (extra)"
  lista=$n
else
  lab=$n
  nome="o Lab $n - $(titulo_lab "$n")"
  lista=$(printf '%s\n' "$ETAPAS" | awk -F'|' -v l="$n" '$2 == l { print $1 }')
fi
echo; echo -e "${N}Conferindo ${nome}${F}"; echo

if ! no_ar; then
  echo; erro "o banco não está no ar. Rode: make subir"; echo; exit 1
fi

for e in $lista; do "etapa_$e"; done

roteiro=$(roteiro_lab "$lab")
if [ "$modo" = etapa ]; then
  ok_msg="Etapa $n conferida."
  if [ "$n" = 10 ] || [ "$n" = 11 ]; then
    seguinte="Depois da trilha, os chamados do dia a dia: make cenarios"
  else
    seguinte="Próxima: make conferir e=$((n + 1))   (roteiro: $(roteiro_lab "$(campo_etapa $((n + 1)) 2)"))"
  fi
else
  ok_msg="Lab $n conferido."
  case "$n" in
    1) seguinte="Roteiro seguinte: labs/2_backup_criptografia/README.md" ;;
    2) seguinte="Roteiro seguinte: labs/3_governanca/README.md" ;;
    3) seguinte="Fim dos labs. Próximo passo: a apresentação da equipe (seção 3.7)" ;;
  esac
fi

# Quando falha, a ÚLTIMA linha é a do resultado: é ela que a Jornada mostra ao
# aluno. Os lembretes (⚠️) ficam acima, junto dos itens.
echo
if [ "$N_FALHAS" -gt 0 ]; then
  [ "$N_FALHAS" = 1 ] && itens="1 item" || itens="$N_FALHAS itens"
  echo -e "${R}${itens} a corrigir.${F} O texto entre parênteses diz qual seção do roteiro resolve ($roteiro)."
  echo; exit 1
fi
if [ "$N_AVISOS" -gt 0 ]; then
  [ "$N_AVISOS" = 1 ] && lembretes="Falta 1 lembrete acima (⚠️)." || lembretes="Faltam $N_AVISOS lembretes acima (⚠️)."
  echo -e "${V}✅ Lab $n conferido no banco.${F} ${A}${lembretes}${F}"
else
  echo -e "${V}✅ ${ok_msg}${F}"
fi
echo -e "   ${C}${seguinte}${F}"
echo

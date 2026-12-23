#!/usr/bin/env bash
# ==========================================================================
# make status - "onde eu parei?"
#
# Mostra o banco, as etapas da trilha (as que contam e as extras; ✅ feito,
# ⬜ falta), os chamados do dia a dia e, na linha com ➡️, o próximo passo.
# É o resumo rápido: no banco, olha se cada peça EXISTE (o make conferir e=N
# testa); nos entregáveis, vale a mesma regra do conferir (scripts/entregas.sh).
# O que a Liga restaurou (make ponto-de-partida) também não conta aqui.
# Só lê: não altera nada.
# ==========================================================================
set -uo pipefail
cd "$(dirname "$0")/.." && . scripts/comum.sh && . scripts/etapas.sh && . scripts/entregas.sh
marca() { if [ "$1" = t ]; then echo -ne "${V}✅${F}"; else echo -ne "${C}⬜${F}"; fi; }

echo
estado=$(container)
if [ "$estado" = "ausente" ]; then
  # depois do make derruba o container some, mas os volumes (os dados) ficam
  if docker volume inspect "$(projeto)_pg_producao" >/dev/null 2>&1; then
    echo -e "  producao   ${R}desligado${F} (make subir: o banco, os backups e as chaves estão guardados)"
  else
    echo -e "  producao   ${C}não criado${F} (make subir)"
  fi
  echo; exit 0
elif [ "$estado" != "running" ]; then
  echo -e "  producao   ${R}desligado${F} (make subir)"; echo; exit 0
elif ! no_ar; then
  echo -e "  producao   ${A}iniciando...${F} (espere ou veja make logs)"; echo; exit 0
fi
versao=$(sql "SHOW server_version" | cut -d' ' -f1)
tam=$(sql "SELECT pg_size_pretty(pg_database_size('banco_sudoers'))")
echo -e "  ${N}producao${F}   ${V}no ar${F}   PostgreSQL $versao   banco_sudoers: $tam   porta ${PORTA_PRODUCAO:-$(grep -s PORTA_PRODUCAO .env | cut -d= -f2)}"
echo

tem_modelo=$(sql "SELECT count(*) = 4 FROM pg_tables WHERE schemaname = 'banco' AND tablename IN ('clientes','contas','transferencias','lancamentos')")
v() { [ "$tem_modelo" = t ] && sql "$1" || echo f; }
tem()  { existe "$1" && echo t || echo f; }
e_t()  { [ "$1" = t ] && [ "$2" = t ] && echo t || echo f; }
vale() { [ -z "$(motivo_entrega "$1")" ] && echo t || echo f; }   # a mesma regra do make conferir

fn=$(sql "SELECT to_regprocedure('banco.transferir(uuid,bigint,bigint,numeric,text)') IS NOT NULL")
s1=$([ -z "$(motivo_modelo)" ] && e_t "$tem_modelo" "$fn" || echo f)
s2=$(v "SELECT count(*) >= 800000 FROM banco.lancamentos")
s3=$(e_t "$(v "SELECT EXISTS (SELECT 1 FROM pg_index i JOIN pg_attribute a ON a.attrelid = i.indrelid AND a.attnum = i.indkey[0]
            WHERE i.indrelid = 'banco.lancamentos'::regclass AND a.attname = 'conta_id')")" "$(vale adr)")
s4=$(e_t "$(tem /backup/dumps/globais.sql)" "$(sql "SELECT true" banco_restaurado || echo f)")
s5=$(tem /backup/dumps/banco_sudoers.dump.gpg)
s6=$(sql "SELECT current_setting('ssl') = 'on'")
s7=$(e_t "$(v "SELECT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_schema = 'banco' AND column_name = 'renda_cifrada')")" "$(e_t "$(vale relatorio)" "$(vale estrategia)")")
s8=$(vale inventario)
s9=$(e_t "$(sql "SELECT count(*) >= 3 FROM pg_roles WHERE rolname LIKE 'perfil\_%'")" "$(v "SELECT to_regclass('banco.vw_atendimento_transferencias') IS NOT NULL")")
s10=$(e_t "$(vale checklist)" "$(vale adr6)")
s11=$(tem /backup/pitr_demo.log)
# o que a Liga restaurou não conta, como no make conferir (a mesma marca)
restauradas=" $(no_container "cat $MARCA" | tr '\n' ' ')"
for e in $restauradas; do printf -v "s$e" f; done

feitas=0; total=0; proxima=""; pulada=""; lab_ant=""
for e in $(numeros_etapas); do
  lab=$(campo_etapa "$e" 2); tipo=$(campo_etapa "$e" 3); var="s$e"; feito=${!var}
  if [ "$lab" != "$lab_ant" ]; then
    case "$lab" in
      1) echo -e "  ${N}Lab 1${F}  Modelagem e implementação" ;;
      2) echo -e "  ${N}Lab 2${F}  Backup, recuperação e criptografia" ;;
      3) echo -e "  ${N}Lab 3${F}  Governança, acessos e consolidação" ;;
      *) echo -e "  ${N}Extras${F} (opcionais, não contam)" ;;
    esac
    lab_ant=$lab
  fi
  motivo=""
  [[ $restauradas != *" $e "* ]] || motivo="   ${A}(restaurada pela Liga, não conta)${F}"
  printf '    %s  etapa %-2s  %-6s %s%b\n' "$(marca "$feito")" "$e" "$tipo" "$(campo_etapa "$e" 4)" "$motivo"
  if [ "$tipo" = conta ]; then
    total=$((total + 1))
    # o próximo passo não volta a uma etapa restaurada: segue adiante
    if [ "$feito" = t ]; then feitas=$((feitas + 1))
    elif [[ $restauradas == *" $e "* ]]; then pulada=${pulada:-$e}
    elif [ -z "$proxima" ]; then proxima=$e
    fi
  fi
done
proxima=${proxima:-$pulada}
echo
echo -e "  Etapas que contam: ${N}$feitas de $total${F}"
bash scripts/cenario.sh listar

if [ "$feitas" = 0 ] && [ -n "${restauradas// /}" ] && [ "$tem_modelo" = t ]; then
  # nada conta ainda, mas a Liga restaurou o banco: o roteiro é o do lab seguinte
  lab=2
  [[ $restauradas != *" 5 "* && $restauradas != *" 6 "* && $restauradas != *" 9 "* ]] || lab=3
  echo -e "  ${N}➡️  Siga no Lab $lab:${F} $(roteiro_lab "$lab")"
elif [ "$feitas" = 0 ]; then
  echo -e "  ${N}➡️  Você está no começo da trilha.${F} Abra o roteiro do Lab 1: labs/1_modelagem/README.md"
elif [ -n "$proxima" ]; then
  lab=$(campo_etapa "$proxima" 2)
  echo -e "  ${N}➡️  Continue na etapa $proxima - $(campo_etapa "$proxima" 4):${F} $(roteiro_lab "$lab")"
else
  echo -e "  ${V}🏁 As etapas que contam estão feitas.${F} Agora, os chamados: make cenario c=j1"
fi
echo -e "  ${C}O detalhe de uma etapa: make conferir e=${proxima:-1}   (ou de um lab inteiro: make conferir l=1)${F}"
echo

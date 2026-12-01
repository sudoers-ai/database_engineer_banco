#!/usr/bin/env bash
# ==========================================================================
# make status - "onde eu parei?"
#
# Mostra o banco, o que ja foi feito em cada lab (✅ feito, ⬜ falta) e, na
# linha com ➡️, qual e o proximo lab e qual roteiro abrir. E o comando do
# comeco de cada aula. So le: nao altera nada.
#
# O detalhe de um lab, item por item: make conferir l=N
# ==========================================================================
set -uo pipefail
cd "$(dirname "$0")/.." && . scripts/comum.sh
marca() { if [ "$1" = t ]; then echo -ne "${V}✅${F}"; else echo -ne "${C}⬜${F}"; fi; }

echo
estado=$(container)
if [ "$estado" = "ausente" ]; then
  # depois do make derruba o container some, mas os volumes (os dados) ficam
  if docker volume inspect database_engineer_banco_pg_producao >/dev/null 2>&1; then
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
existe() { docker exec "$CONTAINER" test -e "$1" 2>/dev/null && echo t || echo f; }

# cada marca do resumo: t = feito
m1=$tem_modelo
t1=$(v "SELECT to_regprocedure('banco.transferir(uuid,bigint,bigint,numeric,text)') IS NOT NULL")
c1=$(v "SELECT count(*) >= 800000 FROM banco.lancamentos")
i1=$(v "SELECT count(*) > 0 FROM pg_indexes WHERE schemaname = 'banco' AND indexname LIKE 'idx_lancamentos%'")

d2=$(existe /backup/dumps/globais.sql)
r2=$(sql "SELECT true" banco_restaurado || echo f)
g2=$(existe /backup/dumps/banco_sudoers.dump.gpg)
s2=$(sql "SELECT current_setting('ssl') = 'on'")
x2=$(v "SELECT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_schema = 'banco' AND column_name = 'renda_cifrada')")

p3=$(sql "SELECT count(*) >= 3 FROM pg_roles WHERE rolname LIKE 'perfil\_%'")
v3=$(v "SELECT to_regclass('banco.vw_atendimento_transferencias') IS NOT NULL")
n3=$([ -f entregas/inventario.md ] && echo t || echo f)
k3=$([ -f entregas/checklist_controles.md ] && echo t || echo f)

echo -e "  ${N}Lab 1${F}  $(marca "$m1") modelo   $(marca "$t1") transferência   $(marca "$c1") carga   $(marca "$i1") índices"
echo -e "  ${N}Lab 2${F}  $(marca "$d2") dump   $(marca "$r2") cópia isolada   $(marca "$g2") backup cifrado   $(marca "$s2") TLS   $(marca "$x2") renda cifrada"
echo -e "  ${N}Lab 3${F}  $(marca "$p3") perfis   $(marca "$v3") visão do atendimento   $(marca "$n3") inventário   $(marca "$k3") checklist"
echo

# O proximo lab a fazer = o primeiro, na ordem, que ainda tem um ⬜.
todos()  { local x; for x in "$@"; do [ "$x" = t ] || return 1; done; }
nenhum() { local x; for x in "$@"; do [ "$x" = t ] && return 1; done; return 0; }
if nenhum "$m1" "$t1" "$c1" "$i1" "$d2" "$r2" "$g2" "$s2" "$x2" "$p3" "$v3"; then
  proximo=1
  echo -e "  ${N}➡️  Você está no começo da trilha.${F} Abra o roteiro do Lab 1: labs/1_modelagem/README.md"
elif ! todos "$m1" "$t1" "$c1" "$i1"; then
  proximo=1
  echo -e "  ${N}➡️  Continue no Lab 1 - Modelagem e implementação:${F} labs/1_modelagem/README.md"
elif ! todos "$d2" "$r2" "$g2" "$s2" "$x2"; then
  proximo=2
  echo -e "  ${N}➡️  Continue no Lab 2 - Backup, recuperação e criptografia:${F} labs/2_backup_criptografia/README.md"
elif ! todos "$p3" "$v3" "$n3" "$k3"; then
  proximo=3
  echo -e "  ${N}➡️  Continue no Lab 3 - Governança, acessos e consolidação:${F} labs/3_governanca/README.md"
else
  proximo=3
  echo -e "  ${V}🏁 Os três labs estão feitos.${F} Os entregáveis de cada um aparecem no make conferir (l=1, 2 e 3)."
fi
echo -e "  ${C}O detalhe de um lab, item por item: make conferir l=$proximo   (1, 2 ou 3)${F}"
echo

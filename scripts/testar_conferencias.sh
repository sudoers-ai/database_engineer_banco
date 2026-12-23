#!/usr/bin/env bash
# ==========================================================================
# (manutencao) tenta enganar o make conferir e o make status. APAGA o banco,
# os backups e as chaves do curso: só roda no CI (CI=true) ou com SIM=1.
#
#   make testar-conferencias SIM=1
#
# Monta os três labs com o make ponto-de-partida (o banco fica pronto, sem nenhum
# entregável) e confere que o que falta é sempre o trabalho da pessoa: modelo
# intocado ou só sem os marcadores, campo por preencher, linha de tabela fora
# do formato, função ou script com laço sem fim. Nenhuma solução fica aqui.
# As suas pastas entregas/, chamados/ e .cenarios/ são guardadas e devolvidas.
# ==========================================================================
set -uo pipefail
cd "$(dirname "$0")/.." && . scripts/comum.sh
if [ "${CI:-}" != "true" ] && [ "${SIM:-}" != "1" ]; then
  echo "Este teste APAGA o banco, os backups e as chaves deste curso. Nada foi feito."
  echo "Rode só numa cópia de teste: make testar-conferencias SIM=1"
  exit 1
fi

guarda=$(mktemp -d)
mkdir -p "$guarda/entregas"
for x in .cenarios chamados; do [ -e "$x" ] && mv "$x" "$guarda/"; done
find entregas -mindepth 1 -maxdepth 1 ! -name README.md -exec mv {} "$guarda/entregas/" \;
devolve() {
  find entregas -mindepth 1 -maxdepth 1 ! -name README.md -exec rm -rf {} +
  find "$guarda/entregas" -mindepth 1 -maxdepth 1 -exec cp -a {} entregas/ \;
  rm -rf .cenarios chamados
  for x in .cenarios chamados; do [ -e "$guarda/$x" ] && cp -a "$guarda/$x" .; done
  rm -rf "$guarda"
}
trap devolve EXIT

falhas=0; certos=0
passa() { echo "  ✅ $*"; certos=$((certos + 1)); }
fal()   { echo "  ❌ reprovado: $*"; falhas=$((falhas + 1)); }
limpo() { sed 's/\x1b\[[0-9;]*m//g'; }
alvo()  { make --no-print-directory "$@" 2>&1 | limpo; }
marcada() { printf '%s\n' "$STATUS" | grep -E "etapa $1 +conta" | grep -q '✅'; }

# nao_vale "situação" etapas...   o conferir reprova e o status não marca
nao_vale() {
  local quando=$1 e; shift
  STATUS=$(alvo status)
  for e in "$@"; do
    if alvo conferir e="$e" >/dev/null; then fal "conferir: etapa $e passou $quando"
    else passa "conferir: etapa $e reprova $quando"; fi
    if marcada "$e"; then fal "status: etapa $e marcada como feita $quando"
    else passa "status: etapa $e não conta $quando"; fi
  done
}
vale() {
  local quando=$1 e saida; shift
  STATUS=$(alvo status)
  for e in "$@"; do
    if saida=$(alvo conferir e="$e"); then passa "conferir: etapa $e aprova $quando"
    else fal "conferir: etapa $e não passou $quando: $(printf '%s\n' "$saida" | grep '❌' | head -1)"; fi
    if marcada "$e"; then passa "status: etapa $e conta $quando"
    else fal "status: etapa $e não marcada $quando"; fi
  done
}

make --no-print-directory limpar SIM=1 >/dev/null || exit 1
make --no-print-directory subir >/dev/null || exit 1
echo "  montando os três labs com make ponto-de-partida (leva um minuto)..."
# renda   a coluna renda_mensal deu lugar a renda_cifrada?
renda() {
  sql_v "SELECT count(*) = 1 AND bool_and(column_name = 'renda_cifrada') FROM information_schema.columns
         WHERE table_schema = 'banco' AND table_name = 'clientes' AND column_name LIKE 'renda%'"
}
prerequisito() {
  if alvo conferir l="$1" >/dev/null; then passa "conferir: l=$1 (pré-requisito) passa $2"
  else fal "conferir: l=$1 (pré-requisito) não passa $2"; fi
}

echo; echo "  Ponto de partida que cai no meio do Lab 2 (na cifragem da renda)"
make --no-print-directory ponto-de-partida l=1 >/dev/null || { echo "❌ make ponto-de-partida l=1 falhou"; exit 1; }
sql "ALTER TABLE banco.clientes ADD CONSTRAINT corte_de_teste CHECK (false) NOT VALID" >/dev/null
if alvo ponto-de-partida l=2 >/dev/null; then fal "a restauração cortada deveria falhar"
else passa "a restauração cortada falha"; fi
sql "ALTER TABLE banco.clientes DROP CONSTRAINT corte_de_teste" >/dev/null
make --no-print-directory ponto-de-partida l=2 >/dev/null || { echo "❌ rodar de novo depois do corte falhou"; exit 1; }
if renda; then passa "rodar de novo completa a cifragem da renda"
else fal "depois do corte, a renda não ficou cifrada"; fi
nao_vale "depois de uma restauração cortada" 2 4 5 6
prerequisito 1 "depois do corte"
prerequisito 2 "depois do corte"

echo; echo "  make status e conferir com o banco do ponto de partida"
make --no-print-directory ponto-de-partida l=3 >/dev/null || { echo "❌ make ponto-de-partida l=3 falhou"; exit 1; }
nao_vale "com o banco do ponto de partida" 2 4 5 6 9
prerequisito 3 "com o banco do ponto de partida"

echo; echo "  Lab 2 feito pela metade (parou na seção 2.10)"
# como o aluno deixaria: 2.2 a 2.9 prontas, o TLS ligado sem a regra que recusa
docker exec -u postgres "$CONTAINER" rm -f "$MARCA"
sql "ALTER TABLE banco.clientes ADD COLUMN renda_mensal numeric(12,2) DEFAULT 1000" >/dev/null
sql "ALTER TABLE banco.clientes DROP COLUMN renda_cifrada" >/dev/null
docker exec -u postgres "$CONTAINER" bash -c 'sed -i "/^hostnossl/d" "$PGDATA/pg_hba.conf"'
sql "SELECT pg_reload_conf()" >/dev/null
make --no-print-directory ponto-de-partida l=2 >/dev/null || { echo "❌ make ponto-de-partida l=2 falhou"; exit 1; }
if renda; then passa "o Lab 2 pela metade fica com a renda cifrada"
else fal "o Lab 2 pela metade ficou sem a renda cifrada"; fi
vale "para quem fez antes de parar na seção 2.10" 4 5
nao_vale "para quem parou na seção 2.10" 6
prerequisito 2 "para quem parou na seção 2.10"

# daqui em diante o teste engana a conferencia, e nao o ponto de partida
docker exec -u postgres "$CONTAINER" rm -f "$MARCA"

COM_ENTREGA="1 3 7 8 10"
modelos() {
  cp templates/*.md entregas/
  cp modelo/banco_sudoers.dbml entregas/meu_modelo.dbml
}
# preenche TEXTO: troca cada (preencha) pelo texto; os (preencha: ...) ficam
preenche() {
  local f
  modelos
  for f in entregas/*.md; do [ "$f" = entregas/README.md ] || sed -i "s/(preencha)/$1/g" "$f"; done
  # um desenho qualquer, só para passar na estrutura: 4 tabelas ligadas
  printf 'Table t%s {\n  id int\n}\n' 1 2 3 4 > entregas/meu_modelo.dbml
  printf 'Ref: t1.id > t2.id\nRef: t3.id > t4.id\n' >> entregas/meu_modelo.dbml
}

echo; echo "  Modelos (etapas com entregável)"
modelos
nao_vale "com o modelo intocado" $COM_ENTREGA
for f in entregas/*.md; do [ "$f" = entregas/README.md ] || sed -i -E 's/\(preencha[^)]*\)//g' "$f"; done
sed -i 's://.*$::' entregas/meu_modelo.dbml
nao_vale "com o modelo só sem os marcadores" $COM_ENTREGA
for f in entregas/*.md; do [ "$f" = entregas/README.md ] || : > "$f"; done
: > entregas/meu_modelo.dbml
nao_vale "com os arquivos vazios" $COM_ENTREGA
preenche x
nao_vale "com uma letra no lugar de cada marcador" 3 7 8 10

echo; echo "  Campos por preencher e tabelas"
preenche "resposta inventada para o teste da conferencia, escrita so para dar volume ao texto desta prova"
nao_vale "com um campo (preencha: ...) esquecido" 3 7 10
for f in entregas/*.md; do [ "$f" = entregas/README.md ] || sed -i -E 's/\(preencha:[^)]*\)/resposta inventada/g' "$f"; done
vale "com tudo preenchido" $COM_ENTREGA
for f in entregas/*.md; do [ "$f" = entregas/README.md ] || sed -i -E '/^\|/ s/\|[[:space:]]*$//' "$f"; done
vale "com as linhas de tabela sem a barra no fim" $COM_ENTREGA
STATUS=$(alvo status)
case "$STATUS" in *"10 de 10"*"Chamados do dia a dia"*) passa "status: inteiro, 10 de 10" ;; *) fal "make status não mostra 10 de 10 com os chamados" ;; esac

echo; echo "  As formas de escrever um relacionamento no DBML"
# desenho "relacionamentos"   quatro tabelas e o trecho dado
desenho() {
  printf 'Table t%s {\n  id int\n}\n' 1 2 3 4 > entregas/meu_modelo.dbml
  printf '%s\n' "$1" >> entregas/meu_modelo.dbml
}
desenho $'Ref fk_a: t1.id > t2.id\nRef "fk b": t3.id > t4.id'
vale "com relacionamentos com nome" 1
desenho $'Ref {\n  t1.id > t2.id\n  t3.id > t4.id\n}'
vale "com o bloco Ref { }" 1
desenho $'Ref ligacoes {\n  t1.id - t2.id [delete: cascade]\n  t3.id <> t4.id\n}'
vale "com o bloco Ref nome { }" 1
desenho $'Table t5 {\n  t1_id int [ref: > t1.id]\n}\nRef "fk": t3.id < t4.id'
vale "com um no campo e outro com nome" 1
desenho $'Ref {\n  t1.id > t2.id\n}'
nao_vale "com um só relacionamento, em bloco" 1
desenho $'Ref {\n}\nRef vazio {\n}'
nao_vale "com blocos Ref vazios" 1
desenho $'Table t5 {\n  ref text [note: "x"]\n  ref_id int [pk]\n}'
nao_vale "com colunas chamadas ref e nenhum relacionamento" 1

echo; echo "  Número de etapa torto"
for x in 01 1.0 +2 1e0; do
  if saida=$(alvo conferir e="$x"); then fal "conferir: e=$x deu etapa conferida"
  else
    case "$saida" in
      *"uso: make conferir"*) passa "conferir: e=$x é recusado com o uso certo" ;;
      *) fal "conferir: e=$x sem a linha de uso: $(printf '%s\n' "$saida" | grep . | tail -1)" ;;
    esac
  fi
done
# numa cópia dos scripts, uma etapa entra na lista sem a sua função de conferência
copia=$(mktemp -d)
cp -a scripts "$copia/"
sed -i "s/^ETAPAS='/&12|0|extra|Etapa sem conferência\n/" "$copia/scripts/etapas.sh"
if saida=$(bash "$copia/scripts/conferir.sh" etapa 12 2>&1 | limpo); then fal "conferir: etapa sem função de conferência passou"
elif printf '%s\n' "$saida" | grep -q '❌.*não sabe conferir a etapa 12'; then
  passa "conferir: etapa sem função de conferência reprova"
else fal "conferir: etapa sem função: $(printf '%s\n' "$saida" | grep . | tail -1)"; fi
rm -rf "$copia"

echo; echo "  Laço sem fim (os limites de tempo)"
export LIMITE_SQL=5 LIMITE_SCRIPT=10
mkdir -p chamados
# a função do curso com um laço sem fim logo no começo
com_laco() { sed '0,/^BEGIN$/s//BEGIN\n  LOOP PERFORM pg_sleep(0.1); END LOOP;/' "$1" > "chamados/$2"; }
solta_funcao() {
  sql "SELECT pg_terminate_backend(pid) FROM pg_stat_activity WHERE pid <> pg_backend_pid() AND query LIKE '%transferir%'" postgres >/dev/null
}
# termina "o que é" "texto esperado" comando...   responde a tempo, reprova e diz por quê
termina() {
  local oque=$1 texto=$2 saida rc; shift 2
  saida=$(timeout 400 env "$@" 2>&1 | limpo); rc=$?
  if [ "$rc" = 124 ]; then fal "$oque: a conferência não terminou"
  elif [ "$rc" = 0 ]; then fal "$oque: a conferência passou"
  elif printf '%s\n' "$saida" | grep '❌' | grep -q "$texto"; then passa "$oque: reprova e diz que não terminou"
  else fal "$oque: mensagem sem \"$texto\": $(printf '%s\n' "$saida" | grep . | tail -1)"; fi
  SAIDA=$saida
}

com_laco labs/1_modelagem/sql/02_transferencia.sql laco.sql
make --no-print-directory sql f=chamados/laco.sql >/dev/null 2>&1 || fal "não apliquei a função com laço na etapa 2"
termina "etapa 2 com laço na função" "não terminou" timeout 60 make --no-print-directory conferir e=2
solta_funcao
make --no-print-directory sql f=labs/1_modelagem/sql/02_transferencia.sql >/dev/null 2>&1 || fal "não devolvi a função do lab"

for c in p2 p3; do
  alvo cenario c="$c" >/dev/null || fal "$c não abriu"
  com_laco "cenarios/$c/arquivo.sql" "$c.sql"
  make --no-print-directory sql f="chamados/$c.sql" d="cham_$c" >/dev/null 2>&1 || fal "$c: não apliquei a função com laço"
  termina "$c com laço na função" "não terminou" timeout 60 make --no-print-directory conferir c="$c"
  solta_funcao
done

alvo cenario c=j3 >/dev/null || fal "j3 não abriu"
printf 'while :; do sleep 1; done\n' > chamados/j3.sh
termina "j3 com laço no script" "não terminou" make --no-print-directory conferir c=j3
# só trava quando o banco não existe: travar não é "terminar com erro"
printf '%s\n' 'psql -U sudoers -d "$BANCO" -c "SELECT 1" >/dev/null 2>&1 || while :; do sleep 1; done' > chamados/j3.sh
termina "j3 que trava quando a cópia falha" "não terminou" make --no-print-directory conferir c=j3
if printf '%s\n' "$SAIDA" | grep -q '❌ com um banco que não existe, o script não terminou'; then
  passa "j3: travar não conta como terminar com erro"
else fal "j3: travar contou como terminar com erro"; fi

alvo cenario c=s3 >/dev/null || fal "s3 não abriu"
printf 'while :; do sleep 1; done\n' > chamados/s3.sh
termina "s3 com laço no script" "não terminou" make --no-print-directory conferir c=s3

# os scripts em laço continuam rodando no servidor: o comando que a mensagem manda
make --no-print-directory consertar >/dev/null 2>&1 || fal "make consertar falhou"
if docker top "$CONTAINER" -eo pid,cmd | grep -q 'chamados/'; then fal "make consertar não parou os scripts em laço"
else passa "make consertar para os scripts em laço"; fi
unset LIMITE_SQL LIMITE_SCRIPT

echo; echo "  Os 9 chamados: modelo intocado e sem os comentários"
rm -rf .cenarios chamados
for c in j1 j2 j3 p1 p2 p3 s1 s2 s3; do
  alvo cenario c="$c" >/dev/null || { fal "$c não abriu"; continue; }
  if alvo conferir c="$c" >/dev/null; then fal "$c passou com o modelo intocado"
  else passa "$c reprova com o modelo intocado"; fi
  for arq in cenarios/"$c"/arquivo.*; do
    [ -f "$arq" ] || continue
    ext=${arq##*.}
    case "$ext" in
      sql) sed -i '/^[[:space:]]*--/d' "chamados/$c.sql"
           make --no-print-directory sql f="chamados/$c.sql" d="cham_$c" >/dev/null 2>&1 || fal "$c: o arquivo sem comentários não aplica" ;;
      sh)  sed -i '/^#[^!]/d; /^#$/d' "chamados/$c.sh" ;;
    esac
    if alvo conferir c="$c" >/dev/null; then fal "$c passou com o modelo sem os comentários"
    else passa "$c reprova com o modelo sem os comentários"; fi
  done
done
alvo cenario c=0 >/dev/null || fal "make cenario c=0 falhou"

echo; echo "  Ponto de partida depois do incidente do Lab 2, para quem fez o Lab 1"
make --no-print-directory limpar SIM=1 >/dev/null || exit 1
make --no-print-directory subir >/dev/null || exit 1
for f in 01_schema 02_transferencia 03_carga 04_indices; do
  make --no-print-directory sql f="labs/1_modelagem/sql/$f.sql" >/dev/null || fal "não apliquei o $f do Lab 1"
done
sql "DROP TABLE banco.lancamentos" >/dev/null
make --no-print-directory ponto-de-partida l=1 >/dev/null || fal "make ponto-de-partida l=1 falhou depois do incidente"
# a cópia e os usuários feitos depois: sem a proteção, a etapa 4 passaria
docker exec -u postgres "$CONTAINER" bash -eo pipefail -c '
mkdir -p /backup/dumps
pg_dumpall -U sudoers --globals-only -f /backup/dumps/globais.sql
createdb -U sudoers banco_restaurado
pg_dump -U sudoers -d banco_sudoers -Fc | pg_restore -U sudoers -d banco_restaurado' >/dev/null || fal "não fiz a cópia isolada"
vale "para quem fez o Lab 1 antes do incidente" 2
nao_vale "sem a recuperação do aluno" 4

echo
echo "  $certos certos, $falhas problema(s)."
if [ "$falhas" -gt 0 ]; then echo "❌ $falhas problema(s) nas conferências."; exit 1; fi
echo "✅ conferências testadas."

# ==========================================================================
# O que vale como entregável preenchido. Uma regra só, usada pelo make conferir
# e pelo make status: o que já vem no modelo não conta como o seu trabalho.
# ==========================================================================

# o texto sem as linhas de instrução (>)
corpo() { grep -v '^>' "$1"; }
# um trecho do ADR: antes (1 a 5) ou a partir (6) da seção 6
antes_da_6() { awk '/^## 6\./ { exit } { print }'; }
a_secao_6()  { awk '/^## 6\./ { s = 1 } s { print }'; }
letras() { sed 's/(preencha)//g' | tr -d '[:space:]|-' | wc -c | tr -d ' '; }
# as linhas de tabela num formato só: sem os espaços em volta das barras e sem a
# barra que fecha a linha (ela é opcional)
linhas_de_tabela() { grep '^|' | sed -E 's/[[:space:]]*\|[[:space:]]*/|/g; s/[[:space:]]+$//; s/\|$//'; }

# as regras de cada entregável: arquivo|o que é|trecho|letras além do modelo
regra_entrega() {
  case "$1" in
    adr)        echo "adr.md|o ADR das decisões, seções 1 a 5|antes_da_6|300" ;;
    adr6)       echo "adr.md|a seção 6 do ADR, revisada com o que mudou nos labs 2 e 3|a_secao_6|80" ;;
    relatorio)  echo "relatorio_lab2.md|tempos, perda observada e controles|cat|300" ;;
    estrategia) echo "estrategia_backup.md|a estratégia desenhada na Aula 03|cat|300" ;;
    inventario) echo "inventario.md|o inventário dos dados|cat|200" ;;
    checklist)  echo "checklist_controles.md|requisito, controle, evidência e pendência|cat|300" ;;
  esac
}

# motivo_entrega chave   escreve o que falta no entregável; nada, se ele vale
motivo_entrega() {
  local nome descricao filtro minimo arq modelo texto
  IFS='|' read -r nome descricao filtro minimo <<<"$(regra_entrega "$1")"
  arq="entregas/$nome" modelo="templates/$nome"
  if [ ! -f "$arq" ]; then
    echo "entregável: falta $arq ($descricao). Copie de templates/ e preencha"
    return
  fi
  texto=$(corpo "$arq" | $filtro)
  # "(preencha" sem fechar: os campos com recado, "(preencha: ...)", também contam
  if printf '%s\n' "$texto" | grep -q "(preencha"; then
    echo "entregável: $arq ainda tem campos (preencha)"
  elif printf '%s\n' "$texto" | linhas_de_tabela | grep -v '^|[|]*$' \
       | grep -vxF -f <(linhas_de_tabela < "$modelo") | grep -qE '\|\||\|$'; then
    echo "entregável: $arq tem célula de tabela em branco (escreva algo, nem que seja \"não se aplica\")"
  elif [ $(( $(printf '%s\n' "$texto" | letras) - $(corpo "$modelo" | $filtro | letras) )) -lt "$minimo" ]; then
    echo "entregável: $arq está quase igual ao modelo em branco: escreva as suas respostas"
  fi
}

# ------------------------------------------------------------ o seu modelo
MEU_MODELO=entregas/meu_modelo.dbml
# o DBML sem comentários nem espaços, para comparar
dbml_limpo() { sed -e 's://.*$::' "$1" | tr -d '[:space:]' | tr 'A-Z' 'a-z'; }
tabelas_do_modelo() { sed -e 's://.*$::' "$MEU_MODELO" | grep -ciE '^[[:space:]]*table[[:space:]]'; }
# quantos relacionamentos o DBML declara, em qualquer das formas: no campo
# ([ref: > t.id]), numa linha (Ref: a.x > b.y, Ref nome: ..., Ref "nome": ...)
# e em bloco (Ref { ... }, Ref nome { ... }), onde conta cada linha com > < ou -
relacionamentos_do_modelo() {
  sed -e 's://.*$::' "$MEU_MODELO" | awk '
    { l = tolower($0) }
    !bloco && l ~ /^[[:space:]]*ref([[:space:]]+("[^"]*"|[^[:space:]:{[]+))?[[:space:]]*[{]/ {
      bloco = 1; sub(/^[^{]*[{]/, "", l)
    }
    bloco {
      fim = index(l, "}")
      if (fim) { l = substr(l, 1, fim - 1); bloco = 0 }
      if (l ~ /[<>-]/) n++
      next
    }
    l ~ /^[[:space:]]*ref[[:space:]]+("[^"]*"|[^[:space:]:{[]+)[[:space:]]*:/ { n++; next }
    { n += gsub(/ref *:/, "", l) }
    END { print n + 0 }'
}

motivo_modelo() {
  local m=$MEU_MODELO tabelas
  if [ ! -f "$m" ]; then
    echo "o seu modelo: falta $m (seção 1.2: o DBML que você desenhou)"
    return
  fi
  tabelas=$(tabelas_do_modelo)
  if [ "$tabelas" -lt 4 ]; then
    echo "o seu modelo: $m tem $tabelas tabela(s); os requisitos pedem pelo menos 4 (seção 1.2)"
  elif [ "$(relacionamentos_do_modelo)" -lt 2 ]; then
    echo "o seu modelo: $m não liga as tabelas (faltam os relacionamentos, \"ref:\") (seção 1.2)"
  elif [ "$(dbml_limpo "$m")" = "$(dbml_limpo modelo/banco_sudoers.dbml)" ]; then
    echo "o seu modelo: $m é uma cópia do modelo de referência; o que vale é o SEU desenho (seção 1.2)"
  fi
}

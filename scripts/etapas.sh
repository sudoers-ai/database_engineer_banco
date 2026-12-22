# ==========================================================================
# As etapas da trilha: uma lista só, usada pelo make conferir e pelo make status.
#
#   numero|lab|tipo|titulo
#
# tipo: conta = vale no passo a passo; extra = opcional, não conta.
# ==========================================================================
ETAPAS='1|1|conta|O seu modelo e a transferência
2|1|conta|A carga e a transferência atômica
3|1|conta|O extrato rápido e o ADR
4|2|conta|O backup, o incidente e a recuperação
5|2|conta|O backup cifrado e a chave no cofre
6|2|conta|A conexão com TLS
7|2|conta|A renda cifrada e o relatório
8|3|conta|O inventário dos dados
9|3|conta|Os perfis, a visão e os testes de acesso
10|3|conta|O checklist e o ADR revisado
11|0|extra|Recuperação até um instante (PITR)'

# o número é comparado como TEXTO: como número, "01", "1.0", "+2" e "1e0" casariam
campo_etapa() { printf '%s\n' "$ETAPAS" | etapa="$1" awk -F'|' -v c="$2" '$1 "" == ENVIRON["etapa"] { print $c }'; }
numeros_etapas() { printf '%s\n' "$ETAPAS" | cut -d'|' -f1; }
roteiro_lab() {
  case "$1" in
    1) echo labs/1_modelagem/README.md ;;
    2) echo labs/2_backup_criptografia/README.md ;;
    3) echo labs/3_governanca/README.md ;;
    *) echo demos/pitr/README.md ;;
  esac
}

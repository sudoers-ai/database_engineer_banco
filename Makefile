# ==========================================================================
# Banco Sudoers - Database Engineering (Bloco B5) - atalhos
#
#   make ajuda      lista tudo
#
# Nada aqui e obrigatorio: todo `make` corresponde a um comando `docker`
# que esta escrito em docs/comandos.md. O Makefile so poupa digitacao.
# ==========================================================================
.DEFAULT_GOAL := ajuda
SHELL := /bin/bash
DC    := docker compose
d     ?= banco_sudoers
t     ?= 30
r     ?= 20

# Cria o .env na primeira vez (so para voce poder trocar uma porta ocupada).
$(shell [ -f .env ] || cp .env.example .env 2>/dev/null)

.PHONY: ajuda verificar preflight instalar subir status derruba limpar logs consertar \
        diagnostico psql bash sql carga conferir ponto-de-partida cenario dica cenarios \
        testar-cenarios testar-trilha testar-conferencias testar-docs guarda-apagar testar-sem-solucao testar-com-solucao

ajuda:  ## mostra esta ajuda
	@echo ""
	@echo "  Banco Sudoers - Database Engineering (Bloco B5)"
	@echo "  ---------------------------------------------------------------"
	@grep -E '^[a-zA-Z0-9_-]+:.*?## .*$$' $(MAKEFILE_LIST) \
	  | awk 'BEGIN {FS = ":.*?## "}; {printf "  \033[1m%-14s\033[0m %s\n", $$1, $$2}'
	@echo ""

# ---------------------------------------------------------------- ambiente
verificar:   ## confere Docker, porta e memoria ANTES de subir
	@bash scripts/verificar.sh

preflight:   ## ANTES DA 1a AULA: verifica, baixa a imagem, sobe e testa as ferramentas
	@bash scripts/verificar.sh
	$(DC) up -d
	@bash scripts/esperar.sh
	@bash scripts/preflight.sh

instalar:    ## baixa a imagem do banco (família de imagens da Liga, veja liga.versao)
	$(DC) pull

subir:       ## sobe o banco e espera ele ficar pronto (retoma de onde parou)
	$(DC) up -d
	@bash scripts/esperar.sh
	@echo ""
	@echo "  Tudo no ar. Veja onde voce parou com: make status"
	@echo ""

status:      ## onde eu parei? o banco, as etapas (as que contam e as extras), os chamados e o proximo passo
	@bash scripts/status.sh

derruba:     ## para o container (MANTEM dados, backups e chaves)
	$(DC) down

limpar:      ## APAGA tudo deste repositorio (banco, backups e chaves) e recomeca
	@bash scripts/limpar.sh

logs:        ## segue o log do PostgreSQL
	$(DC) logs -f --tail 50 producao

consertar:   ## recria o container (NAO apaga os dados)
	$(DC) up -d --force-recreate
	@bash scripts/esperar.sh

diagnostico: ## junta tudo que o instrutor precisa para te ajudar
	@bash scripts/diagnostico.sh

# ------------------------------------------------------------------- banco
psql:        ## abre o psql (make psql d=banco_restaurado para a copia) - saia com \q
	@bash scripts/psql.sh $(d)

bash:        ## abre um terminal DENTRO do servidor, como usuario postgres (saia com exit)
	@docker exec -it -u postgres dbb_producao bash

sql:         ## roda um arquivo .sql do repositorio (make sql f=labs/1_modelagem/sql/01_schema.sql)
	@test -n "$(f)" || (echo "uso: make sql f=caminho/do/arquivo.sql" && exit 1)
	@test -f "$(f)" || (echo "arquivo nao encontrado: $(f)" && exit 1)
	@docker exec dbb_producao psql -X -v ON_ERROR_STOP=1 -P pager=off -U sudoers -d $(d) -f /repo/$(f)

carga:       ## simula transferencias pelo app (make carga t=30 r=20: 30 s, 20 por segundo)
	@echo "Simulando transferencias por $(t)s, $(r) por segundo..."
	@set -o pipefail; docker exec dbb_producao pgbench -n -U sudoers -d banco_sudoers -T $(t) -c 2 -R $(r) -P 5 \
	  -f /repo/carga/transferencias.sql 2>&1 | grep -E "^progress|^number of transactions actually|^tps|^pgbench: error|ERROR"

# ------------------------------------------------------------- conferencia
conferir:    ## fiz certo? uma etapa (e=1), um chamado (c=j1) ou um lab inteiro (l=1)
	@if [ -n "$(c)" ]; then bash scripts/cenario.sh conferir "$(c)"; \
	 elif [ -n "$(e)" ]; then bash scripts/conferir.sh etapa "$(e)"; \
	 else bash scripts/conferir.sh lab "$(l)"; fi

ponto-de-partida: ## para quem faltou: a Liga restaura o banco do fim do lab (make ponto-de-partida l=1)
	@test -n "$(l)" || (echo "uso: make ponto-de-partida l=1   (o lab que voce perdeu: 1 ou 2)" && exit 1)
	@bash scripts/ponto_de_partida.sh $(l)

# ------------------------------------------------------ chamados do dia a dia
cenario:     ## abre um chamado do dia a dia (make cenario c=j1); c=0 desfaz os abertos
	@test -n "$(c)" || (echo "uso: make cenario c=j1   (c=0 desfaz os abertos; a lista: make cenarios)" && exit 1)
	@bash scripts/cenario.sh abrir "$(c)"

dica:        ## a proxima dica de um chamado (make dica c=j1)
	@test -n "$(c)" || (echo "uso: make dica c=j1" && exit 1)
	@bash scripts/cenario.sh dica "$(c)"

cenarios:    ## os chamados do dia a dia: abertos, resolvidos e as dicas vistas
	@bash scripts/cenario.sh listar

# ---------------------------------------------------------------- manutencao
testar-cenarios: ## (manutencao) abre, reprova e desfaz cada chamado; s=PASTA testa tambem as solucoes
	@bash scripts/testar_cenarios.sh $(s)

testar-trilha: ## (manutencao) APAGA o banco: etapas reprovam sem solucao; s=PASTA confere que aprovam (CI ou SIM=1)
	@bash scripts/testar_trilha.sh $(s)

testar-conferencias: ## (manutencao) APAGA o banco: tenta enganar o conferir e o status (CI ou SIM=1)
	@bash scripts/testar_conferencias.sh

testar-docs: ## (manutencao) sentinela dos textos: links, comandos, familia e imagem fixadas, palavras proibidas
	@python3 tests/conferir_docs.py
	@python3 tests/testar_ponto_de_partida.py
	@python3 tests/testar_bash32.py
	@python3 tests/testar_sem_timeout.py
	@bash scripts/testar_docs.sh

# A prova apaga o banco e refaz o seu trabalho para testar do zero: so no CI (CI=true)
# ou com SIM=1; sem isso explica e sai sem apagar nada.
guarda-apagar:
	@if [ "$${CI:-}" = "true" ] || [ "$(SIM)" = "1" ]; then exit 0; fi; \
	  echo "Esta prova APAGA o banco, os backups e as chaves deste curso."; \
	  echo "Nada foi apagado. Rode só numa cópia de teste, com SIM=1 (make testar-sem-solucao SIM=1)."; \
	  exit 1

testar-sem-solucao: guarda-apagar subir ## (prova publica) a trilha e os chamados reprovam sem solucao + os textos
	@$(MAKE) --no-print-directory testar-trilha SIM=1
	@$(MAKE) --no-print-directory testar-cenarios
	@$(MAKE) --no-print-directory testar-conferencias SIM=1
	@$(MAKE) --no-print-directory testar-docs

testar-com-solucao: guarda-apagar subir ## (prova privada) com as solucoes tudo aprova: SOLUCOES=<pasta>
	@test -n "$(SOLUCOES)" || { echo "uso: make testar-com-solucao SOLUCOES=<pasta das solucoes>"; exit 1; }
	@test -d "$(SOLUCOES)" || { echo "A pasta de soluções não existe: $(SOLUCOES)"; exit 1; }
	@$(MAKE) --no-print-directory testar-trilha s="$(SOLUCOES)" SIM=1
	@$(MAKE) --no-print-directory testar-cenarios s="$(SOLUCOES)"

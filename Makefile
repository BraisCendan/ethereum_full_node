COMPOSE := docker compose
MON     := $(COMPOSE) --profile monitoring

.DEFAULT_GOAL := help

.PHONY: help init up up-all down logs status ps update config clean

help: ## Muestra esta ayuda
	@grep -E '^[a-zA-Z_-]+:.*?## ' $(MAKEFILE_LIST) | awk 'BEGIN {FS = ":.*?## "}; {printf "  \033[36m%-10s\033[0m %s\n", $$1, $$2}'

init: ## Crea .env a partir de .env.example
	@test -f .env && echo ".env ya existe, no se sobrescribe" || (cp .env.example .env && echo ".env creado: revísalo antes de arrancar")

up: ## Arranca el nodo (Geth + Lighthouse)
	$(COMPOSE) up -d

up-all: ## Arranca el nodo y la monitorización
	$(MON) up -d

down: ## Detiene todos los servicios (los datos se conservan)
	$(MON) down

logs: ## Sigue los logs de ambos clientes
	$(COMPOSE) logs -f --tail=100 geth lighthouse

status: ## Estado de sincronización y peers
	@./scripts/status.sh

ps: ## Lista los contenedores y su estado
	$(MON) ps

update: ## Descarga las versiones fijadas en .env y reinicia
	$(MON) pull
	$(MON) up -d

config: ## Valida y muestra la configuración resultante
	$(MON) config

clean: ## BORRA los datos de la cadena (pide confirmación)
	@read -p "Esto elimina los volúmenes con la cadena sincronizada. ¿Seguro? [s/N] " ans; \
	[ "$$ans" = "s" ] && $(MON) down -v || echo "Cancelado"

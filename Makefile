# Makefile — Atajos de operación para el proyecto ITAC
# Uso: make <target>

SHELL := /bin/bash
COMPOSE := docker compose -f docker/docker-compose.yml --env-file .env

.PHONY: help setup deploy down restart logs ps backup restore monitor harden clean status

help: ## Muestra esta ayuda
	@echo "Proyecto ITAC — Targets disponibles:"
	@grep -E '^[a-zA-Z_-]+:.*?## .*$$' $(MAKEFILE_LIST) | \
		awk 'BEGIN {FS = ":.*?## "}; {printf "  \033[36m%-12s\033[0m %s\n", $$1, $$2}'

setup: ## Ambienta el host (instala paquetes, configura RAID/LVM, usuarios y hardening)
	sudo bash scripts/setup-host.sh

deploy: ## Levanta todos los contenedores con healthchecks
	sudo bash scripts/deploy.sh

down: ## Detiene todos los contenedores
	sudo $(COMPOSE) down

restart: ## Reinicia todos los contenedores
	sudo $(COMPOSE) restart

logs: ## Muestra logs en vivo (Ctrl+C para salir)
	sudo $(COMPOSE) logs -f --tail=100

ps: ## Lista estado de los contenedores
	sudo $(COMPOSE) ps

status: ## Estado completo (contenedores + RAID + LVM + disco)
	@echo "=== Contenedores ==="
	@sudo $(COMPOSE) ps
	@echo ""
	@echo "=== RAID ==="
	@sudo cat /proc/mdstat
	@echo ""
	@echo "=== LVM ==="
	@sudo vgs vg_itac 2>/dev/null
	@sudo lvs vg_itac 2>/dev/null
	@echo ""
	@echo "=== Disco ==="
	@df -h /srv/itac/* 2>/dev/null

backup: ## Ejecuta backup manual de Postgres y Samba
	sudo bash scripts/backup.sh

restore: ## Restaura desde un backup (uso: make restore ARGS="--db archivo.sql.gz")
	sudo bash scripts/restore.sh $(ARGS)

monitor: ## Ejecuta chequeo de monitoreo (una sola vez)
	sudo bash scripts/monitor.sh

harden: ## Aplica reglas de seguridad (UFW, fail2ban, permisos)
	sudo bash scripts/harden.sh

clean: ## Detiene contenedores y elimina volúmenes nominados (¡cuidado!)
	@echo "ADVERTENCIA: esto elimina contenedores y volúmenes nominados."
	@read -p "¿Continuar? [s/N] " ans; \
	[ "$$ans" = "s" ] && sudo $(COMPOSE) down -v || echo "Cancelado."

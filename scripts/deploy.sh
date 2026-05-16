#!/usr/bin/env bash
# Despliega el stack Docker de ITAC con healthchecks.

set -Eeuo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
source "$SCRIPT_DIR/lib/common.sh"

require_root
banner "ITAC — Despliegue del stack Docker"

COMPOSE_FILE="$REPO_DIR/docker/docker-compose.yml"
ENV_FILE="$REPO_DIR/.env"

# ---------- 1. Pre-condiciones ----------
log_step "Validando pre-condiciones"
require_cmd docker
docker compose version >/dev/null || die "docker compose plugin no instalado"
[[ -f "$COMPOSE_FILE" ]] || die "No se encuentra $COMPOSE_FILE"

if [[ ! -f "$ENV_FILE" ]]; then
  log_warn ".env no existe; copiando desde .env.example"
  cp "$REPO_DIR/.env.example" "$ENV_FILE"
  log_warn "EDITA $ENV_FILE para cambiar contraseñas y vuelve a ejecutar."
  exit 1
fi
log_ok "Compose: $COMPOSE_FILE"
log_ok ".env:    $ENV_FILE"

# ---------- 2. Validar sintaxis ----------
log_step "Validando docker-compose.yml"
docker compose --env-file "$ENV_FILE" -f "$COMPOSE_FILE" config -q
log_ok "Sintaxis correcta"

# ---------- 3. Pull + Up ----------
log_step "Descargando imágenes"
docker compose --env-file "$ENV_FILE" -f "$COMPOSE_FILE" pull

log_step "Levantando contenedores"
docker compose --env-file "$ENV_FILE" -f "$COMPOSE_FILE" up -d

# ---------- 4. Esperar healthchecks ----------
log_step "Esperando que los servicios reporten healthy (hasta 120s)"

# Lista de nombres reales de contenedores (no IDs de servicio de compose).
SERVICES=$(docker compose --env-file "$ENV_FILE" -f "$COMPOSE_FILE" ps -a --format '{{.Name}}')

deadline=$((SECONDS + 120))
all_ok=0
while (( SECONDS < deadline )); do
  pending=0
  for c in $SERVICES; do
    status=$(docker inspect --format='{{if .State.Health}}{{.State.Health.Status}}{{else}}{{.State.Status}}{{end}}' "$c" 2>/dev/null || echo "missing")
    case "$status" in
      healthy|running) ;;
      *) pending=$((pending+1));;
    esac
  done
  if (( pending == 0 )); then
    all_ok=1
    break
  fi
  printf "."
  sleep 3
done
echo
[[ "$all_ok" -eq 1 ]] && log_ok "Todos los servicios en estado saludable" \
                     || log_warn "Algunos servicios no llegaron a healthy en 120s (ver 'sudo make logs')"

# ---------- 5. Mostrar estado ----------
log_step "Estado actual"
docker compose --env-file "$ENV_FILE" -f "$COMPOSE_FILE" ps

# ---------- 6. URLs ----------
banner "Stack desplegado"
HOST_IP="${ITAC_HOST_IP:-192.168.56.20}"
cat <<EOF
Accede desde el host físico (red 192.168.56.0/24):

  Dashboard ITAC     http://$HOST_IP/
  Grafana            http://$HOST_IP/grafana   (admin / GRAFANA_ADMIN_PASSWORD)
  Prometheus         http://$HOST_IP:9090/
  PostgreSQL admin   psql -h $HOST_IP -p 5432 -U \$POSTGRES_USER
  SSH contenedor     ssh -p 2223 itac@$HOST_IP
  Samba              smbclient -L //$HOST_IP -U dev01
  NTP                ntpdate -q $HOST_IP

Logs en vivo:        sudo make logs
Estado completo:     sudo make status
EOF

#!/usr/bin/env bash
# Monitoreo básico: disco, memoria, contenedores, ping a IPs ITACNET, top procesos.
# Append a /srv/itac/logs/monitor.log. Idempotente; pensado para cron */5 min.

set -Eeuo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$SCRIPT_DIR/lib/common.sh"

LOG_FILE="$ITAC_LOG_DIR/monitor.log"
ensure_dir "$(dirname "$LOG_FILE")"
touch "$LOG_FILE"

TS=$(date -Iseconds)

{
  echo "=================================================================="
  echo "[$TS] ITAC monitor snapshot"
  echo "=================================================================="

  echo ""
  echo "--- Uptime y carga ---"
  uptime

  echo ""
  echo "--- Memoria (MB) ---"
  free -m

  echo ""
  echo "--- Disco /srv/itac ---"
  df -h "$ITAC_ROOT" "$ITAC_DATA_DIR" "$ITAC_BACKUP_DIR" "$ITAC_LOG_DIR" 2>/dev/null || true

  echo ""
  echo "--- RAID ---"
  cat /proc/mdstat 2>/dev/null || echo "RAID no disponible"

  echo ""
  echo "--- Contenedores Docker ---"
  if command -v docker >/dev/null 2>&1; then
    docker ps --format "table {{.Names}}\t{{.Status}}\t{{.Ports}}" 2>/dev/null \
      || echo "docker no respondió"
  fi

  echo ""
  echo "--- Conectividad ITACNET ---"
  for ip in 172.20.0.10 172.20.0.11 172.20.0.20 172.20.0.30 172.20.0.40 \
            172.20.0.50 172.20.0.60 172.20.0.61; do
    if ping -c 1 -W 1 "$ip" >/dev/null 2>&1; then
      echo "  $ip  OK"
    else
      echo "  $ip  FAIL"
    fi
  done

  echo ""
  echo "--- Top 5 procesos por CPU ---"
  ps -eo pid,user,%cpu,%mem,comm --sort=-%cpu | head -n 6

  echo ""
  echo "--- Top 5 procesos por RAM ---"
  ps -eo pid,user,%cpu,%mem,comm --sort=-%mem | head -n 6

  echo ""
} >> "$LOG_FILE" 2>&1

# Rotación simple: si el log supera 10 MB, mover y empezar de nuevo
if [[ $(stat -c%s "$LOG_FILE") -gt $((10*1024*1024)) ]]; then
  mv "$LOG_FILE" "$LOG_FILE.$(date +%Y%m%d-%H%M%S)"
  : > "$LOG_FILE"
fi

# Si se invoca interactivamente, mostrar el último snapshot
if [[ -t 1 ]]; then
  tail -n 80 "$LOG_FILE"
fi

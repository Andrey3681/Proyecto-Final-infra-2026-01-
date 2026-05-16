#!/usr/bin/env bash
# Backup completo: pg_dumpall + tar.gz de shares Samba. Rotación 7 días.

set -Eeuo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
source "$SCRIPT_DIR/lib/common.sh"

require_root
load_env "$REPO_DIR/.env"

TS=$(date +%Y%m%d-%H%M%S)
DB_DIR="$ITAC_BACKUP_DIR/db"
FILES_DIR="$ITAC_BACKUP_DIR/files"
LOG_FILE="$ITAC_LOG_DIR/backup.log"
RETENTION_DAYS=7

ensure_dir "$DB_DIR"    "root:root" "0750"
ensure_dir "$FILES_DIR" "root:root" "0750"
ensure_dir "$(dirname "$LOG_FILE")"

# Función para registrar eventos en formato JSON line.
log_event() {
  local level="$1" event="$2" detail="${3:-}"
  printf '{"ts":"%s","level":"%s","event":"%s","detail":"%s"}\n' \
    "$(date -Iseconds)" "$level" "$event" "$detail" >> "$LOG_FILE"
}

banner "ITAC — Backup $TS"

# ---------- 1. Backup PostgreSQL ----------
log_step "Backup de PostgreSQL"
DB_FILE="$DB_DIR/itac-db-$TS.sql.gz"
if docker ps --format '{{.Names}}' | grep -q '^itac-postgres$'; then
  if docker exec itac-postgres pg_dumpall -U "${POSTGRES_USER:-itac}" \
       | gzip > "$DB_FILE"; then
    chmod 0640 "$DB_FILE"
    size=$(du -h "$DB_FILE" | cut -f1)
    log_ok "DB respaldada: $DB_FILE ($size)"
    log_event "info" "db_backup_ok" "$DB_FILE size=$size"
  else
    log_err "Falló pg_dumpall"
    log_event "error" "db_backup_failed" "$DB_FILE"
    exit 2
  fi
else
  log_warn "Contenedor itac-postgres no está corriendo; se omite backup DB"
  log_event "warn" "db_backup_skipped" "container_not_running"
fi

# ---------- 2. Backup de shares Samba ----------
log_step "Backup de archivos Samba"
FILES_BACKUP="$FILES_DIR/itac-shares-$TS.tgz"
if [[ -d "$ITAC_DATA_DIR/shares" ]]; then
  if tar -czf "$FILES_BACKUP" -C "$ITAC_DATA_DIR" shares 2>/dev/null; then
    chmod 0640 "$FILES_BACKUP"
    size=$(du -h "$FILES_BACKUP" | cut -f1)
    log_ok "Shares respaldados: $FILES_BACKUP ($size)"
    log_event "info" "files_backup_ok" "$FILES_BACKUP size=$size"
  else
    log_err "Falló tar de shares"
    log_event "error" "files_backup_failed" "$FILES_BACKUP"
    exit 3
  fi
else
  log_warn "$ITAC_DATA_DIR/shares no existe; se omite"
  log_event "warn" "files_backup_skipped" "shares_dir_missing"
fi

# ---------- 3. Rotación ----------
log_step "Rotación: borrando archivos > $RETENTION_DAYS días"
deleted=0
while IFS= read -r f; do
  rm -f "$f" && deleted=$((deleted+1))
  log_event "info" "rotation_delete" "$f"
done < <(find "$DB_DIR" "$FILES_DIR" -type f \( -name '*.sql.gz' -o -name '*.tgz' \) -mtime +$RETENTION_DAYS 2>/dev/null)
log_ok "Archivos eliminados por rotación: $deleted"

# ---------- 4. Listado final ----------
log_step "Backups vigentes"
ls -lh "$DB_DIR"    2>/dev/null | tail -n +2 || true
echo
ls -lh "$FILES_DIR" 2>/dev/null | tail -n +2 || true

banner "Backup completado a las $(date +%H:%M:%S)"
log_event "info" "backup_finished" "ok"

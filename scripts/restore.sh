#!/usr/bin/env bash
# Restaura un backup específico. Uso:
#   restore.sh --db <archivo.sql.gz>
#   restore.sh --files <archivo.tgz>
#   restore.sh --db a.sql.gz --files b.tgz

set -Eeuo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
source "$SCRIPT_DIR/lib/common.sh"

require_root
load_env "$REPO_DIR/.env"

DB_FILE=""
FILES_ARCHIVE=""

usage() {
  cat <<EOF
Uso: $0 [--db <archivo.sql.gz>] [--files <archivo.tgz>]

  --db <archivo>     Restaura PostgreSQL desde un dump comprimido.
  --files <archivo>  Restaura los shares Samba (extracción en $ITAC_DATA_DIR).
  -h | --help        Muestra esta ayuda.

Ejemplos:
  $0 --db $ITAC_BACKUP_DIR/db/itac-db-20260516-020001.sql.gz
  $0 --files $ITAC_BACKUP_DIR/files/itac-shares-20260516-020001.tgz
EOF
  exit 0
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --db)    DB_FILE="${2:-}"; shift 2;;
    --files) FILES_ARCHIVE="${2:-}"; shift 2;;
    -h|--help) usage;;
    *) die "Argumento desconocido: $1";;
  esac
done

[[ -z "$DB_FILE" && -z "$FILES_ARCHIVE" ]] && usage

banner "ITAC — Restauración"

# ---------- 1. DB ----------
if [[ -n "$DB_FILE" ]]; then
  [[ -f "$DB_FILE" ]] || die "No existe $DB_FILE"
  log_warn "Vas a SOBRESCRIBIR la base de datos PostgreSQL con $DB_FILE"
  confirm "¿Confirmas?" || die "Cancelado por el usuario"

  log_step "Restaurando PostgreSQL"
  docker ps --format '{{.Names}}' | grep -q '^itac-postgres$' \
    || die "Contenedor itac-postgres no está corriendo"

  zcat "$DB_FILE" | docker exec -i itac-postgres psql -U "${POSTGRES_USER:-itac}"
  log_ok "DB restaurada desde $DB_FILE"
fi

# ---------- 2. Files ----------
if [[ -n "$FILES_ARCHIVE" ]]; then
  [[ -f "$FILES_ARCHIVE" ]] || die "No existe $FILES_ARCHIVE"
  log_warn "Vas a SOBRESCRIBIR $ITAC_DATA_DIR/shares con el contenido de $FILES_ARCHIVE"
  confirm "¿Confirmas?" || die "Cancelado por el usuario"

  log_step "Restaurando shares Samba"
  tar -xzf "$FILES_ARCHIVE" -C "$ITAC_DATA_DIR"
  log_ok "Shares restaurados"
fi

banner "Restauración completada"

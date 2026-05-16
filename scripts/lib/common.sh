#!/usr/bin/env bash
# Librería común para scripts ITAC: logging coloreado, helpers de validación.
# No ejecutar directamente; cargar con: source "$(dirname "$0")/lib/common.sh"

set -Eeuo pipefail

# Colores
readonly C_RESET='\033[0m'
readonly C_RED='\033[0;31m'
readonly C_GREEN='\033[0;32m'
readonly C_YELLOW='\033[0;33m'
readonly C_BLUE='\033[0;34m'
readonly C_CYAN='\033[0;36m'
readonly C_BOLD='\033[1m'

ITAC_ROOT="${ITAC_ROOT:-/srv/itac}"
ITAC_LOG_DIR="${ITAC_LOG_DIR:-$ITAC_ROOT/logs}"
ITAC_BACKUP_DIR="${ITAC_BACKUP_DIR:-$ITAC_ROOT/backups}"
ITAC_DATA_DIR="${ITAC_DATA_DIR:-$ITAC_ROOT/data}"

log_info()  { printf "${C_BLUE}[INFO]${C_RESET}  %s\n" "$*"; }
log_ok()    { printf "${C_GREEN}[ OK ]${C_RESET}  %s\n" "$*"; }
log_warn()  { printf "${C_YELLOW}[WARN]${C_RESET}  %s\n" "$*" >&2; }
log_err()   { printf "${C_RED}[ERR ]${C_RESET}  %s\n" "$*" >&2; }
log_step()  { printf "\n${C_CYAN}${C_BOLD}==>${C_RESET} ${C_BOLD}%s${C_RESET}\n" "$*"; }

die() { log_err "$*"; exit 1; }

require_root() {
  [[ $EUID -eq 0 ]] || die "Este script debe ejecutarse como root (usa sudo)."
}

require_cmd() {
  for cmd in "$@"; do
    command -v "$cmd" >/dev/null 2>&1 || die "Comando requerido no encontrado: $cmd"
  done
}

confirm() {
  local prompt="${1:-¿Continuar?}"
  read -rp "$prompt [s/N] " ans
  [[ "$ans" =~ ^[sSyY]$ ]]
}

# Carga variables del .env si existe.
load_env() {
  local env_file="${1:-/opt/itac/.env}"
  if [[ -f "$env_file" ]]; then
    set -a
    # shellcheck disable=SC1090
    source "$env_file"
    set +a
    log_info "Variables cargadas de $env_file"
  else
    log_warn ".env no encontrado en $env_file; se usarán defaults"
  fi
}

# Crea directorio si no existe, con dueño y permisos opcionales.
ensure_dir() {
  local dir="$1" owner="${2:-root:root}" mode="${3:-0755}"
  [[ -d "$dir" ]] || mkdir -p "$dir"
  chown "$owner" "$dir"
  chmod "$mode" "$dir"
}

# Devuelve 0 si el paquete está instalado.
pkg_installed() {
  dpkg-query -W -f='${Status}' "$1" 2>/dev/null | grep -q "install ok installed"
}

# Instala paquetes apt sólo si faltan.
apt_install_missing() {
  local missing=()
  for p in "$@"; do
    pkg_installed "$p" || missing+=("$p")
  done
  if (( ${#missing[@]} > 0 )); then
    log_info "Instalando: ${missing[*]}"
    DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends "${missing[@]}"
  else
    log_info "Paquetes ya instalados: $*"
  fi
}

# Imprime un banner ASCII.
banner() {
  local msg="$1"
  local line
  line="$(printf '%*s' "${#msg}" '' | tr ' ' '=')"
  printf "\n${C_BOLD}${C_CYAN}%s\n%s\n%s${C_RESET}\n\n" "$line" "$msg" "$line"
}

# Trap default para errores.
on_error() {
  local exit_code=$?
  log_err "Falló en línea $1 (código $exit_code)."
  exit $exit_code
}
trap 'on_error $LINENO' ERR

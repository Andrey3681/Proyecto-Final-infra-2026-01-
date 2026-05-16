#!/usr/bin/env bash
# Ambienta la VM Ubuntu Server 24.04 con todo lo necesario:
# paquetes, Docker, chrony, RAID+LVM, usuarios, hardening, SSH.

set -Eeuo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
source "$SCRIPT_DIR/lib/common.sh"

require_root
banner "ITAC — Ambientación del host"

# ---------- 1. Actualizar sistema ----------
log_step "Actualizando índice de paquetes"
DEBIAN_FRONTEND=noninteractive apt-get update -y
log_step "Actualizando paquetes instalados"
DEBIAN_FRONTEND=noninteractive apt-get upgrade -y

# ---------- 2. Instalar paquetes base ----------
log_step "Instalando paquetes base"
apt_install_missing \
  ca-certificates curl gnupg lsb-release jq git htop net-tools \
  ufw fail2ban chrony \
  mdadm lvm2 \
  samba-client smbclient \
  python3 python3-pip

# ---------- 3. Instalar Docker (engine + compose plugin) ----------
log_step "Instalando Docker Engine"
if ! command -v docker >/dev/null 2>&1; then
  install -m 0755 -d /etc/apt/keyrings
  curl -fsSL https://download.docker.com/linux/ubuntu/gpg \
    | gpg --dearmor -o /etc/apt/keyrings/docker.gpg
  chmod a+r /etc/apt/keyrings/docker.gpg

  codename=$(. /etc/os-release; echo "${VERSION_CODENAME}")
  echo "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/docker.gpg] \
    https://download.docker.com/linux/ubuntu $codename stable" \
    > /etc/apt/sources.list.d/docker.list

  apt-get update -y
  apt_install_missing docker-ce docker-ce-cli containerd.io \
                       docker-buildx-plugin docker-compose-plugin
  log_ok "Docker instalado"
else
  log_info "Docker ya estaba instalado"
fi

systemctl enable --now docker
log_ok "Servicio Docker activo"

# ---------- 4. chrony (NTP en host) ----------
log_step "Configurando chrony (NTP del host)"
if [[ -f /etc/chrony/chrony.conf ]]; then
  if ! grep -q "^pool pool.ntp.org" /etc/chrony/chrony.conf; then
    echo "pool pool.ntp.org iburst" >> /etc/chrony/chrony.conf
  fi
fi
systemctl enable --now chrony
timedatectl set-ntp true
log_ok "chrony activo. Hora actual: $(date)"

# ---------- 5. Usuario itacadmin (si no existe) ----------
log_step "Asegurando usuario itacadmin"
if ! id -u itacadmin >/dev/null 2>&1; then
  useradd -m -s /bin/bash -G sudo,docker itacadmin
  log_warn "Usuario itacadmin creado SIN contraseña. Defínela con: passwd itacadmin"
else
  usermod -aG docker itacadmin
  log_ok "itacadmin ya existe; añadido al grupo docker"
fi

# ---------- 6. Configurar SSH del host ----------
log_step "Aplicando configuración SSH del host"
if [[ -f "$REPO_DIR/config/ssh/sshd_config" ]]; then
  cp /etc/ssh/sshd_config /etc/ssh/sshd_config.bak.$(date +%Y%m%d-%H%M%S)
  install -m 0644 "$REPO_DIR/config/ssh/sshd_config" /etc/ssh/sshd_config

  # Si el usuario que ejecuta sudo NO es itacadmin, añadirlo a AllowUsers
  # para no quedarnos sin acceso por SSH.
  CURRENT_USER="${SUDO_USER:-}"
  if [[ -n "$CURRENT_USER" && "$CURRENT_USER" != "itacadmin" ]]; then
    sed -i "s/^AllowUsers itacadmin$/AllowUsers itacadmin $CURRENT_USER/" /etc/ssh/sshd_config
    log_warn "Añadido '$CURRENT_USER' a AllowUsers además de itacadmin"
  fi

  # Validar antes de reiniciar
  sshd -t && systemctl restart ssh
  log_ok "SSH escuchando en puerto 2222"
  log_warn "IMPORTANTE: la próxima conexión SSH debe usar el puerto 2222"
else
  log_warn "No se encontró config/ssh/sshd_config; se omite"
fi

# ---------- 7. UFW base ----------
log_step "Aplicando reglas UFW"
ufw --force reset >/dev/null
ufw default deny incoming
ufw default allow outgoing
# Acceso administrativo solo desde host-only
ufw allow from 192.168.56.0/24 to any port 2222 proto tcp comment 'SSH host'
ufw allow from 192.168.56.0/24 to any port 2223 proto tcp comment 'SSH contenedor'
ufw allow from 192.168.56.0/24 to any port 80   proto tcp comment 'Dashboard'
ufw allow from 192.168.56.0/24 to any port 9090 proto tcp comment 'Prometheus'
ufw allow from 192.168.56.0/24 to any port 5432 proto tcp comment 'PostgreSQL admin'
ufw allow from 192.168.56.0/24 to any port 139  proto tcp comment 'Samba'
ufw allow from 192.168.56.0/24 to any port 445  proto tcp comment 'Samba'
ufw allow 123/udp comment 'NTP ofrecido'
ufw --force enable
ufw status verbose

# ---------- 8. Subscripts ----------
log_step "Configurando RAID + LVM"
bash "$SCRIPT_DIR/setup-raid-lvm.sh"

log_step "Configurando usuarios, grupos y permisos"
bash "$SCRIPT_DIR/users-permissions.sh"

log_step "Aplicando hardening"
bash "$SCRIPT_DIR/harden.sh"

# ---------- 9. Cron jobs ----------
log_step "Instalando cron jobs"
if [[ -d "$REPO_DIR/scripts/cron" ]]; then
  install -m 0644 "$REPO_DIR/scripts/cron/itac-backup.cron"  /etc/cron.d/itac-backup
  install -m 0644 "$REPO_DIR/scripts/cron/itac-monitor.cron" /etc/cron.d/itac-monitor
  log_ok "Cron jobs instalados en /etc/cron.d/"
fi

# ---------- 10. Mensaje final ----------
banner "Ambientación completada"
cat <<EOF
Siguientes pasos:
  1. Reinicia la VM para confirmar que RAID y LVM montan al boot:
       sudo reboot
  2. Después del reinicio, copia y edita .env:
       cd /opt/itac
       cp .env.example .env
       nano .env
  3. Despliega el stack:
       sudo bash scripts/deploy.sh

Accesos esperados (desde el host físico):
  • Dashboard: http://192.168.56.20/
  • Grafana:   http://192.168.56.20/grafana
  • SSH host:  ssh -p 2222 itacadmin@192.168.56.20
EOF

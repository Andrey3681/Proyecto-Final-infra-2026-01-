#!/usr/bin/env bash
# Aplica hardening: UFW (refresca), fail2ban, permisos sensibles.

set -Eeuo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
source "$SCRIPT_DIR/lib/common.sh"

require_root
banner "ITAC — Hardening del sistema"

# ---------- 1. fail2ban ----------
log_step "Configurando fail2ban"
apt_install_missing fail2ban
if [[ -f "$REPO_DIR/config/fail2ban/jail.local" ]]; then
  install -m 0644 "$REPO_DIR/config/fail2ban/jail.local" /etc/fail2ban/jail.local
  log_ok "jail.local instalado"
fi
systemctl enable --now fail2ban
systemctl restart fail2ban
fail2ban-client status | sed 's/^/  /'

# ---------- 2. Endurecer kernel (sysctl) ----------
log_step "Aplicando sysctl seguros"
cat > /etc/sysctl.d/99-itac-hardening.conf <<'EOF'
# Bloqueo de IP spoofing y respuestas a pings broadcast
net.ipv4.conf.all.rp_filter = 1
net.ipv4.conf.default.rp_filter = 1
net.ipv4.icmp_echo_ignore_broadcasts = 1
net.ipv4.icmp_ignore_bogus_error_responses = 1
# No aceptar source routing
net.ipv4.conf.all.accept_source_route = 0
net.ipv4.conf.default.accept_source_route = 0
# Ignorar redirects ICMP
net.ipv4.conf.all.accept_redirects = 0
net.ipv4.conf.default.accept_redirects = 0
# Log de paquetes marcianos
net.ipv4.conf.all.log_martians = 1
# Sintomas de SYN flood
net.ipv4.tcp_syncookies = 1
EOF
sysctl --system >/dev/null
log_ok "Parámetros sysctl aplicados"

# ---------- 3. Permisos de /srv/itac ----------
log_step "Bloqueando acceso a /srv/itac"
chown root:root "$ITAC_ROOT"
chmod 0755      "$ITAC_ROOT"
chown -R root:root "$ITAC_BACKUP_DIR"
chmod -R 0750      "$ITAC_BACKUP_DIR"
chmod 0755         "$ITAC_LOG_DIR"

# ---------- 4. Bloquear módulos no usados ----------
log_step "Listando módulos del kernel no necesarios"
cat > /etc/modprobe.d/itac-blacklist.conf <<'EOF'
# Módulos típicamente innecesarios en servidor — comentar si interfieren
blacklist firewire-core
blacklist thunderbolt
blacklist bluetooth
EOF

# ---------- 5. Refrescar UFW ----------
log_step "Refrescando reglas UFW (idempotente)"
ufw status verbose | head -n 1 | grep -q "Status: active" || ufw --force enable
ufw reload >/dev/null

# ---------- 6. Resumen ----------
log_step "Resumen de seguridad"
echo "  • UFW:        $(ufw status | head -1)"
echo "  • Fail2ban:   $(systemctl is-active fail2ban)"
echo "  • SSH:        $(systemctl is-active ssh)"
echo "  • Docker:     $(systemctl is-active docker)"
echo

banner "Hardening completado"

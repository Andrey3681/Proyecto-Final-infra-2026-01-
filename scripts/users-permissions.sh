#!/usr/bin/env bash
# Crea grupos, usuarios demo y aplica permisos especiales (SETUID, SETGID, sticky).

set -Eeuo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$SCRIPT_DIR/lib/common.sh"

require_root
banner "ITAC — Usuarios, grupos y permisos especiales"

# ---------- 1. Grupos ----------
log_step "Creando grupos"
for g in itac_dev itac_ops itac_audit; do
  if ! getent group "$g" >/dev/null; then
    groupadd "$g"
    log_ok "Grupo $g creado"
  else
    log_info "Grupo $g ya existía"
  fi
done

# ---------- 2. Usuarios demo ----------
log_step "Creando usuarios demo"
declare -A USERS=(
  [dev01]="itac_dev:/bin/bash"
  [ops01]="itac_ops:/bin/bash"
  [audit01]="itac_audit:/bin/rbash"
)
for u in "${!USERS[@]}"; do
  IFS=':' read -r grupo shell <<<"${USERS[$u]}"
  if ! id -u "$u" >/dev/null 2>&1; then
    useradd -m -g "$grupo" -s "$shell" "$u"
    # Contraseña inicial = usuario (forzar cambio en primer login)
    echo "$u:$u" | chpasswd
    chage -d 0 "$u"
    log_ok "Usuario $u creado (grupo $grupo, shell $shell)"
  else
    log_info "Usuario $u ya existía"
  fi
done

# ops01 también en docker para ver contenedores
usermod -aG docker ops01 2>/dev/null || true

# ---------- 3. Shell restringido para audit01 ----------
log_step "Restringiendo shell de audit01"
mkdir -p /home/audit01/bin
for cmd in ls cat less tail head df free ps uptime; do
  target="/usr/bin/$cmd"
  [[ -x "$target" ]] || target="/bin/$cmd"
  [[ -x "$target" ]] && ln -sf "$target" "/home/audit01/bin/$cmd"
done
chown -R audit01:itac_audit /home/audit01/bin
chmod 755 /home/audit01/bin
# .bashrc forzando PATH limitado
cat > /home/audit01/.bashrc <<'EOF'
PATH=$HOME/bin
export PATH
echo "Sesión de auditoría — solo lectura. Comandos disponibles en ~/bin/"
EOF
chown audit01:itac_audit /home/audit01/.bashrc
chmod 444 /home/audit01/.bashrc

# ---------- 4. Permisos sobre /srv/itac/data/shares ----------
log_step "Aplicando bits especiales en directorios compartidos"

# Sticky bit — todos pueden crear pero solo el dueño borra
chown nobody:nogroup "$ITAC_DATA_DIR/shares/comun"
chmod 1777            "$ITAC_DATA_DIR/shares/comun"
log_ok "Sticky bit aplicado a $ITAC_DATA_DIR/shares/comun (1777)"

# SETGID — archivos creados heredan el grupo del directorio
chown root:itac_dev   "$ITAC_DATA_DIR/shares/dev"
chmod 2770            "$ITAC_DATA_DIR/shares/dev"
log_ok "SETGID aplicado a $ITAC_DATA_DIR/shares/dev (2770 root:itac_dev)"

chown root:itac_ops   "$ITAC_DATA_DIR/shares/ops"
chmod 2770            "$ITAC_DATA_DIR/shares/ops"
log_ok "SETGID aplicado a $ITAC_DATA_DIR/shares/ops (2770 root:itac_ops)"

chown root:itac_audit "$ITAC_DATA_DIR/shares/audit"
chmod 2750            "$ITAC_DATA_DIR/shares/audit"
log_ok "SETGID aplicado a $ITAC_DATA_DIR/shares/audit (2750 root:itac_audit)"

# ---------- 5. SETUID — wrapper de docker ps para ops ----------
log_step "Instalando wrapper SETUID itac-status para ops"
cat > /usr/local/bin/itac-status <<'EOF'
#!/bin/sh
# Wrapper minimal: muestra estado de contenedores Docker.
# Diseñado para ejecutarse con SETUID y permitir a operadores
# ver contenedores sin pertenecer al grupo docker ni usar sudo.
exec /usr/bin/docker ps --format "table {{.Names}}\t{{.Status}}\t{{.Ports}}"
EOF
chown root:itac_ops /usr/local/bin/itac-status
chmod 4750          /usr/local/bin/itac-status
log_ok "SETUID aplicado a /usr/local/bin/itac-status (4750 root:itac_ops)"

# ---------- 6. Permisos del repositorio ----------
log_step "Ajustando permisos del repositorio"
if [[ -d /opt/itac ]]; then
  chown -R itacadmin:itacadmin /opt/itac
  find /opt/itac/scripts -type f -name '*.sh' -exec chmod 0755 {} \;
  log_ok "Permisos aplicados a /opt/itac"
fi

# ---------- 7. Resumen ----------
log_step "Resumen final"
echo
echo "Grupos ITAC:"
for g in itac_dev itac_ops itac_audit; do
  getent group "$g" | awk -F: '{printf "  %-12s GID=%s  miembros=%s\n", $1, $3, $4}'
done
echo
echo "Permisos especiales:"
ls -ld "$ITAC_DATA_DIR/shares/"* 2>/dev/null
ls -la /usr/local/bin/itac-status
echo
banner "Configuración de usuarios y permisos completada"

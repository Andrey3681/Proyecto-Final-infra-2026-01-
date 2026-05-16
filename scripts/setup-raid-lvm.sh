#!/usr/bin/env bash
# Crea RAID 1 sobre /dev/sdb + /dev/sdc, monta LVM encima y prepara /srv/itac/*.
# Idempotente: si ya está creado, valida y sale.

set -Eeuo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$SCRIPT_DIR/lib/common.sh"

RAID_DEVICE="/dev/md0"
RAID_DISKS=(/dev/sdb /dev/sdc)
VG_NAME="vg_itac"
declare -A LV_SIZES=(
  ["lv_data"]="4.5G"
  ["lv_backups"]="2.5G"
  ["lv_logs"]="500M"
)
declare -A LV_MOUNTS=(
  ["lv_data"]="$ITAC_DATA_DIR"
  ["lv_backups"]="$ITAC_BACKUP_DIR"
  ["lv_logs"]="$ITAC_LOG_DIR"
)

require_root
banner "ITAC — Configuración de RAID 1 + LVM"

# ---------- 1. Paquetes ----------
log_step "Verificando paquetes mdadm y lvm2"
apt_install_missing mdadm lvm2

# ---------- 2. Validar discos ----------
log_step "Validando discos físicos"
for d in "${RAID_DISKS[@]}"; do
  [[ -b "$d" ]] || die "No se encuentra el dispositivo $d. Revisa la VM."
  # Si ya tiene firma de filesystem y no es miembro del RAID actual, abortar.
  if blkid "$d" >/dev/null 2>&1 && ! mdadm --examine "$d" >/dev/null 2>&1; then
    die "$d tiene datos. Aborta para no destruir información."
  fi
  log_ok "$d disponible"
done

# ---------- 3. Crear o validar RAID ----------
log_step "Configurando RAID 1 en $RAID_DEVICE"
if [[ -b "$RAID_DEVICE" ]] && mdadm --detail "$RAID_DEVICE" >/dev/null 2>&1; then
  log_ok "RAID ya existe; saltando creación"
else
  log_info "Creando RAID 1..."
  mdadm --create "$RAID_DEVICE" --level=1 --raid-devices=2 \
        --metadata=1.2 "${RAID_DISKS[@]}" --run
  log_info "Esperando a que el array reporte estado limpio..."
  for _ in {1..30}; do
    state=$(mdadm --detail "$RAID_DEVICE" | awk -F: '/State :/{gsub(/ /,"",$2); print $2; exit}')
    [[ "$state" =~ clean|active ]] && break
    sleep 2
  done
  log_ok "RAID listo (estado: $state)"
fi

# ---------- 4. Persistir RAID ----------
log_step "Persistiendo configuración del RAID"
mkdir -p /etc/mdadm
MD_CONF=/etc/mdadm/mdadm.conf
if ! grep -q "ARRAY $RAID_DEVICE" "$MD_CONF" 2>/dev/null; then
  mdadm --detail --scan | grep "$RAID_DEVICE" >> "$MD_CONF"
  log_ok "Entrada añadida a $MD_CONF"
fi
update-initramfs -u
log_ok "initramfs actualizado"

# ---------- 5. LVM ----------
log_step "Creando PV/VG/LVs"
if ! pvs "$RAID_DEVICE" >/dev/null 2>&1; then
  pvcreate -y "$RAID_DEVICE"
  log_ok "PV creado sobre $RAID_DEVICE"
else
  log_info "PV ya existía"
fi

if ! vgs "$VG_NAME" >/dev/null 2>&1; then
  vgcreate "$VG_NAME" "$RAID_DEVICE"
  log_ok "VG $VG_NAME creado"
else
  log_info "VG $VG_NAME ya existía"
fi

for lv in "${!LV_SIZES[@]}"; do
  if lvs "$VG_NAME/$lv" >/dev/null 2>&1; then
    log_info "LV $lv ya existía"
  else
    lvcreate -y -L "${LV_SIZES[$lv]}" -n "$lv" "$VG_NAME"
    log_ok "LV $lv creado (${LV_SIZES[$lv]})"
  fi
done

# ---------- 6. Filesystems y montaje ----------
log_step "Formateando y montando volúmenes"
for lv in "${!LV_MOUNTS[@]}"; do
  dev="/dev/$VG_NAME/$lv"
  mountp="${LV_MOUNTS[$lv]}"
  # Si no tiene filesystem, formatear ext4
  if ! blkid "$dev" >/dev/null 2>&1; then
    mkfs.ext4 -L "$lv" "$dev"
    log_ok "Formateado $dev como ext4"
  fi
  ensure_dir "$mountp" "root:root" "0755"
  if ! mountpoint -q "$mountp"; then
    mount "$dev" "$mountp"
    log_ok "Montado $dev en $mountp"
  fi
  # /etc/fstab
  uuid=$(blkid -s UUID -o value "$dev")
  if ! grep -q "$uuid" /etc/fstab; then
    echo "UUID=$uuid  $mountp  ext4  defaults,nofail  0  2" >> /etc/fstab
    log_ok "fstab actualizado para $mountp"
  fi
done

# ---------- 7. Subdirectorios estándar ----------
log_step "Creando subdirectorios estándar"
ensure_dir "$ITAC_DATA_DIR/postgres"       "999:999"     "0700"   # postgres uid en imagen alpine
ensure_dir "$ITAC_DATA_DIR/shares"         "root:root"   "0755"
ensure_dir "$ITAC_DATA_DIR/shares/comun"   "nobody:nogroup" "1777"
ensure_dir "$ITAC_DATA_DIR/shares/dev"     "root:root"   "0775"
ensure_dir "$ITAC_DATA_DIR/shares/ops"     "root:root"   "0775"
ensure_dir "$ITAC_DATA_DIR/shares/audit"   "root:root"   "0775"
ensure_dir "$ITAC_DATA_DIR/prometheus"     "65534:65534" "0755"   # nobody
ensure_dir "$ITAC_DATA_DIR/grafana"        "472:0"       "0755"   # grafana uid
ensure_dir "$ITAC_BACKUP_DIR/db"           "root:root"   "0750"
ensure_dir "$ITAC_BACKUP_DIR/files"        "root:root"   "0750"
ensure_dir "$ITAC_LOG_DIR/nginx"           "root:root"   "0755"
ensure_dir "$ITAC_LOG_DIR/postgres"        "root:root"   "0755"
ensure_dir "$ITAC_LOG_DIR/samba"           "root:root"   "0755"

# ---------- 8. Resumen ----------
log_step "Resumen"
echo
mdadm --detail "$RAID_DEVICE" | head -n 12
echo
vgs "$VG_NAME"
echo
lvs "$VG_NAME"
echo
df -h "$ITAC_DATA_DIR" "$ITAC_BACKUP_DIR" "$ITAC_LOG_DIR"
echo
banner "RAID 1 + LVM listos en $ITAC_ROOT"

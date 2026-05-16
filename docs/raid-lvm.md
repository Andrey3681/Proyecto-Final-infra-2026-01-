# RAID 1 + LVM

## Esquema

```
  /dev/sdb (8 GB)   /dev/sdc (8 GB)     ← VDIs adicionales en VirtualBox
        \             /
         \           /
        mdadm RAID 1 (mirror)
                │
            /dev/md0 (8 GB efectivos)
                │
               PV
                │
            VG: vg_itac
        ┌───────┼────────────┐
   lv_data   lv_backups   lv_logs
   (4.5 GB)   (2.5 GB)     (500 MB)
        │         │            │
    /srv/itac   /srv/itac    /srv/itac
       /data    /backups      /logs
```

## Comandos ejecutados (referencia)

```bash
# Crear RAID 1
sudo mdadm --create /dev/md0 --level=1 --raid-devices=2 \
           --metadata=1.2 /dev/sdb /dev/sdc

# Persistir
sudo mdadm --detail --scan >> /etc/mdadm/mdadm.conf
sudo update-initramfs -u

# Crear LVM encima
sudo pvcreate /dev/md0
sudo vgcreate vg_itac /dev/md0
sudo lvcreate -L 4.5G -n lv_data    vg_itac
sudo lvcreate -L 2.5G -n lv_backups vg_itac
sudo lvcreate -L 500M -n lv_logs    vg_itac

# Filesystem y montaje
sudo mkfs.ext4 /dev/vg_itac/lv_data
sudo mkfs.ext4 /dev/vg_itac/lv_backups
sudo mkfs.ext4 /dev/vg_itac/lv_logs

sudo mkdir -p /srv/itac/{data,backups,logs}
sudo mount /dev/vg_itac/lv_data    /srv/itac/data
sudo mount /dev/vg_itac/lv_backups /srv/itac/backups
sudo mount /dev/vg_itac/lv_logs    /srv/itac/logs
```

Todo lo anterior está automatizado en
[`scripts/setup-raid-lvm.sh`](../scripts/setup-raid-lvm.sh).

## Verificación

```bash
cat /proc/mdstat
sudo mdadm --detail /dev/md0
sudo pvs
sudo vgs vg_itac
sudo lvs vg_itac
df -h /srv/itac/*
```

Salida esperada de `cat /proc/mdstat`:

```
Personalities : [raid1]
md0 : active raid1 sdc[1] sdb[0]
      8380416 blocks super 1.2 [2/2] [UU]
      bitmap: 0/1 pages [0KB], 65536KB chunk

unused devices: <none>
```

## Justificación técnica

### ¿Por qué RAID 1 (espejo)?
- **Tolerancia a fallos**: si un disco virtual falla, el otro mantiene la
  operación sin interrupción. El estudiante puede demostrarlo en vivo con
  `mdadm --fail` y `--add`.
- **Lectura paralela** que mejora ligeramente el rendimiento de I/O en cargas
  read-heavy.
- **Simplicidad**: 2 discos, configuración mínima. RAID 5 y 10 exigen más
  discos sin un beneficio extra para los volúmenes pequeños del proyecto.

### ¿Por qué LVM encima del RAID?
- **Redimensionamiento en caliente**: si `lv_data` queda corto, puedo
  `lvextend -L +500M /dev/vg_itac/lv_data && resize2fs ...` sin reparticionar.
- **Snapshots**: `lvcreate --snapshot -L 200M -n snap_data /dev/vg_itac/lv_data`
  permite hacer backups consistentes de la base de datos.
- **Separación lógica**: datos, backups y logs viven en LVs independientes;
  un proceso descontrolado en logs no llena el espacio de la base de datos.

### Trade-off de capacidad
- 2 × 8 GB físicos = 16 GB.
- Efectivos tras espejo = 8 GB.
- Sacrificamos 50% del espacio por **disponibilidad**, decisión coherente con
  el objetivo académico de "alta disponibilidad".

## Demostración de recuperación ante fallo

```bash
# Simular fallo del disco /dev/sdb
sudo mdadm --fail /dev/md0 /dev/sdb
cat /proc/mdstat
# El array continúa operativo en modo degraded.

# Reintroducir el disco
sudo mdadm --remove /dev/md0 /dev/sdb
sudo mdadm --add    /dev/md0 /dev/sdb
cat /proc/mdstat
# Reconstrucción en curso. Al final vuelve a [UU].
```

## Demostración de snapshot LVM (uso para backup)

```bash
# Crear snapshot temporal antes de un backup
sudo lvcreate --snapshot -L 200M -n snap_data /dev/vg_itac/lv_data

# Montar el snapshot, copiar archivos a un tar.gz
sudo mkdir -p /mnt/snap
sudo mount /dev/vg_itac/snap_data /mnt/snap
sudo tar -czf /srv/itac/backups/files/snapshot-$(date +%F).tgz -C /mnt/snap .

# Limpiar
sudo umount /mnt/snap
sudo lvremove -y /dev/vg_itac/snap_data
```

# Verificaciones post-instalación

Lista de comprobación que debe pasar antes de la demo / sustentación.

## 1. Red

```bash
ip -br a                     # enp0s8 con 192.168.56.20/24
ping -c 2 8.8.8.8            # Internet OK (NAT)
ping -c 2 192.168.56.1       # Host físico responde
```

Desde el host físico:

```bash
ping 192.168.56.20
ssh -p 2222 itacadmin@192.168.56.20
```

## 2. Discos y RAID

```bash
lsblk
cat /proc/mdstat
sudo mdadm --detail /dev/md0
```

Debe mostrar:

```
md0 : active raid1 sdc[1] sdb[0]
      8380416 blocks super 1.2 [2/2] [UU]
```

## 3. LVM

```bash
sudo pvs
sudo vgs vg_itac
sudo lvs vg_itac
df -h /srv/itac/*
```

## 4. Docker

```bash
sudo systemctl is-active docker
sudo docker compose -f docker/docker-compose.yml ps
sudo docker network inspect ITACNET | grep -E '"Name"|"IPv4Address"'
```

Todos los servicios deben aparecer como `running (healthy)`.

## 5. Conectividad de servicios (desde el host físico)

```bash
curl -I http://192.168.56.20/                       # Dashboard
curl -I http://192.168.56.20/grafana/api/health     # Grafana
curl http://192.168.56.20:9090/-/healthy            # Prometheus
nc -zv 192.168.56.20 5432                           # PostgreSQL
nc -zv 192.168.56.20 445                            # Samba
nc -zv -u 192.168.56.20 123                         # NTP
```

## 6. Seguridad

```bash
sudo ufw status verbose
sudo fail2ban-client status
sudo systemctl status fail2ban
```

Bits especiales:

```bash
ls -la /srv/itac/data/shares/
# comun debe tener t  (sticky)
# dev   debe tener s  (SETGID, grupo itac_dev)
ls -la /usr/local/bin/itac-status
# permisos -rwsr-x---  (SETUID, grupo itac_ops)
```

## 7. Backups

```bash
sudo bash scripts/backup.sh
ls -lh /srv/itac/backups/db/
ls -lh /srv/itac/backups/files/
```

## 8. Monitoreo

```bash
sudo bash scripts/monitor.sh
tail -n 30 /srv/itac/logs/monitor.log
journalctl -u docker --no-pager -n 50
```

Desde el host físico, abrir `http://192.168.56.20/grafana` (usuario `admin` y
la contraseña de `.env`). Los 3 dashboards (Host, Docker, PostgreSQL) deben
mostrar datos.

## 9. Demo de fallo (para video)

```bash
# Simular caída de servicio:
sudo docker stop itac-postgres
sleep 10
sudo docker ps   # debe haber arrancado automáticamente (restart unless-stopped)

# Simular fallo de disco RAID:
sudo mdadm --fail /dev/md0 /dev/sdb
sudo cat /proc/mdstat   # array degraded pero operativo
sudo mdadm --add  /dev/md0 /dev/sdb
sudo cat /proc/mdstat   # reconstruyendo
```

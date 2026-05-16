# Operaciones cotidianas

Manual rápido para administrar la infraestructura ITAC. Asume que ya está
desplegada (`setup-host.sh` ejecutado, reinicio realizado, `deploy.sh`
corrido).

## Comandos esenciales

| Acción | Comando |
|---|---|
| Estado completo | `sudo make status` |
| Levantar todo | `sudo make deploy` |
| Detener todo | `sudo make down` |
| Reiniciar todos los contenedores | `sudo make restart` |
| Logs en vivo | `sudo make logs` |
| Backup manual | `sudo make backup` |
| Restaurar backup | `sudo make restore ARGS="--db archivo.sql.gz"` |
| Monitor snapshot | `sudo make monitor` |
| Aplicar hardening | `sudo make harden` |

## Acceso a los servicios (desde el host físico)

| Servicio | Comando / URL |
|---|---|
| Dashboard ITAC | `http://192.168.56.20/` |
| Grafana | `http://192.168.56.20/grafana` (admin / `.env`) |
| Prometheus | `http://192.168.56.20:9090/` |
| SSH host | `ssh -p 2222 itacadmin@192.168.56.20` |
| SSH contenedor | `ssh -p 2223 itac@192.168.56.20` |
| Samba | `smbclient -L //192.168.56.20 -U dev01` |
| PostgreSQL | `psql -h 192.168.56.20 -p 5432 -U itac itac_db` |
| NTP | `ntpdate -q 192.168.56.20` |

## Monitoreo en vivo (en la VM)

```bash
# Procesos y uso de recursos
htop                # interactivo
top                 # tradicional
uptime              # carga promedio

# Logs del sistema y de Docker
sudo journalctl -u docker -f
sudo journalctl -u ssh --since "1 hour ago"

# Logs de un contenedor específico
sudo docker logs -f itac-postgres

# Snapshot generado por monitor.sh
tail -n 60 /srv/itac/logs/monitor.log
```

## Disco, RAID y LVM

```bash
df -h /srv/itac/*
sudo lsblk
cat /proc/mdstat
sudo vgs vg_itac
sudo lvs vg_itac
```

### Extender lv_data en caliente

```bash
sudo lvextend -L +500M /dev/vg_itac/lv_data
sudo resize2fs /dev/vg_itac/lv_data
df -h /srv/itac/data
```

## Backups

- **Automáticos**: cron en `/etc/cron.d/itac-backup` corre `backup.sh` a las
  02:00 todos los días.
- **Manuales**: `sudo make backup` o `sudo bash scripts/backup.sh`.
- **Rotación**: archivos con más de 7 días se eliminan.
- **Ubicación**: `/srv/itac/backups/{db,files}/`.
- **Restauración**: `sudo make restore ARGS="--db ruta/al/archivo.sql.gz"`.

## Resolución de problemas

### El dashboard responde 502 Bad Gateway
- Verificar que `web-dashboard` esté corriendo: `sudo docker ps | grep dashboard`.
- Revisar logs: `sudo docker logs itac-dashboard`.

### Las gráficas en /metrics están vacías
- Confirmar que Prometheus tiene targets UP:
  `curl http://192.168.56.20:9090/api/v1/targets`.
- Verificar exporters: `sudo docker logs itac-node-exporter`.

### Postgres no inicia
- Confirmar permisos del volumen: `sudo ls -la /srv/itac/data/postgres`.
  Debe pertenecer a UID 999 (postgres dentro de la imagen alpine).
- Si está corrupto, restaurar desde backup:
  `sudo make restore ARGS="--db /srv/itac/backups/db/<archivo>"`.

### RAID degraded
- `sudo mdadm --detail /dev/md0` muestra qué disco falta.
- Reincorporar: `sudo mdadm --add /dev/md0 /dev/sdb`.
- Esperar reconstrucción con `watch cat /proc/mdstat`.

## Mantenimiento

| Tarea | Frecuencia | Comando |
|---|---|---|
| Pull de imágenes nuevas | mensual | `sudo docker compose -f docker/docker-compose.yml pull && deploy.sh` |
| Update SO | trimestral | `sudo apt update && sudo apt upgrade` |
| Verificar backups | semanal | `ls -lh /srv/itac/backups/db/` |
| Probar restauración | mensual | `sudo make restore ARGS="--db <archivo>"` (en VM de prueba) |
| Revisar UFW y fail2ban | mensual | `sudo ufw status; sudo fail2ban-client status` |

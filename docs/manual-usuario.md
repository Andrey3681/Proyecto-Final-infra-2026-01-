# Manual de usuario — Profesor / Evaluador

Guía corta para evaluar la infraestructura ITAC sin entrar al detalle técnico.

## Pre-requisitos

- VirtualBox 7.x instalado.
- Acceso a la VM previamente desplegada (ya sea importada desde un OVA o
  desplegada manualmente siguiendo [SETUP.md](../infra/virtualbox/SETUP.md)).
- Equipo del host físico en la misma red Host-Only (192.168.56.0/24).

## 1. Arrancar la VM

Abrir VirtualBox → seleccionar `ITAC-Server` → Start (Normal).

Esperar ~30 s a que termine el boot. La VM no requiere login interactivo:
todos los servicios arrancan automáticamente (Docker → contenedores con
`restart: unless-stopped`).

## 2. Acceder al dashboard

Desde el navegador del host físico:

```
http://192.168.56.20/
```

Verás el **Panel de Infraestructura ITAC** con:

- KPIs (servicios, CPU, RAM, disco, uptime).
- Tarjetas de salud de los 11 contenedores.
- Reloj en vivo.

## 3. Recorrido sugerido

### a) Resumen (`/`)
Verifica que las 11 tarjetas estén en verde. Si alguna está en amarillo o
rojo, click en **Servicios** para ver detalle.

### b) Servicios (`/services`)
Tabla con estado, health, IP y puertos de cada contenedor. Botón "logs" en
cada fila para inspeccionar.

### c) Métricas (`/metrics/`)
6 gráficas en vivo generadas con Chart.js consumiendo Prometheus:

- CPU del host
- RAM del host
- Disco `/srv/itac/data`
- Tráfico de red recibido
- CPU por contenedor
- Memoria por contenedor

Cambia el rango (5m / 15m / 1h / 3h) en el selector superior.

### d) Grafana (`/grafana-embed`)
Iframe a Grafana con tres dashboards pre-aprovisionados:

1. **ITAC — Host (Node Exporter)**
2. **ITAC — Contenedores Docker (cAdvisor)**
3. **ITAC — PostgreSQL**

Login (si lo pide): usuario `admin`, contraseña según `.env`.

### e) Logs (`/logs`)
Últimas 300 líneas de `/srv/itac/logs/monitor.log`, alimentado por el cron
`monitor.sh` cada 5 min.

### f) Backups (`/backups`)
Lista los backups vigentes de la base de datos y de los compartidos Samba.
Para ejecutar uno manualmente, conectarse por SSH:

```bash
ssh -p 2222 itacadmin@192.168.56.20
sudo make backup
```

## 4. Verificar los servicios obligatorios

```bash
# SSH
ssh -p 2222 itacadmin@192.168.56.20            # host
ssh -p 2223 itac@192.168.56.20                 # contenedor

# Samba
smbclient -L //192.168.56.20 -U dev01

# Base de datos
psql -h 192.168.56.20 -p 5432 -U itac itac_db -c "SELECT * FROM itac.empleados;"

# NTP
ntpdate -q 192.168.56.20

# Web
curl -I http://192.168.56.20/
```

## 5. Demostración de fallo (resiliencia)

En la VM (`ssh -p 2222 itacadmin@192.168.56.20`):

```bash
# Caída de un servicio
sudo docker stop itac-postgres
# Esperar 10 s
sudo docker ps      # debe haberse re-levantado solo

# Caída de un disco RAID
sudo mdadm --fail /dev/md0 /dev/sdb
cat /proc/mdstat     # array degraded pero operativo
sudo mdadm --add  /dev/md0 /dev/sdb
cat /proc/mdstat     # reconstruyendo
```

## 6. Demostración de permisos especiales

```bash
ls -ld /srv/itac/data/shares/*
# comun  → 1777   (t = sticky)
# dev    → 2770   (s = SETGID, grupo itac_dev)
# ops    → 2770   (s = SETGID, grupo itac_ops)

ls -la /usr/local/bin/itac-status
# -rwsr-x---  (s = SETUID, grupo itac_ops)

# Probar SETUID como usuario ops01
su - ops01
itac-status         # lista contenedores Docker sin sudo
exit
```

## 7. ¿Algo falla?

Ver [operaciones.md](operaciones.md) → sección "Resolución de problemas".

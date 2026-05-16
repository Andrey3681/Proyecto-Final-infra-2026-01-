# Guía de ejecución paso a paso

Documento operativo. Asume que **ya tienes la VM creada** con Ubuntu Server
24.04 LTS, los 2 discos extra de 8 GB para RAID y la red Host-Only configurada
(ver [infra/virtualbox/SETUP.md](../infra/virtualbox/SETUP.md) si aún no).

Al final, tendrás los 11 contenedores corriendo, las gráficas funcionando en
el dashboard y todos los servicios accesibles desde tu equipo físico.

> ⏱ Tiempo estimado: **15–25 minutos**, dependiendo de tu conexión a internet
> (la primera vez baja ~1 GB en imágenes de Docker).

---

## ☑ Pre-requisitos antes de empezar

Dentro de la VM, conectado por SSH **al puerto 22** (el de por defecto, antes
de que el script lo cambie a 2222) o por la consola de VirtualBox:

```bash
# 1. La VM debe ver internet (necesario para apt update y docker pull)
ping -c 2 8.8.8.8

# 2. La IP host-only debe ser 192.168.56.20 (o la que hayas decidido)
ip -br a show enp0s8

# 3. lsblk debe mostrar tres discos: sda 30G, sdb 8G, sdc 8G
lsblk
```

Si alguno falla, vuelve a [infra/virtualbox/SETUP.md](../infra/virtualbox/SETUP.md).

---

## Paso 1 — Clonar el repositorio en `/opt/itac`

```bash
sudo apt update
sudo apt install -y git
sudo git clone https://github.com/<tu-usuario>/Proyecto-Final-infra-2026-01- /opt/itac
sudo chown -R "$USER":"$USER" /opt/itac
cd /opt/itac
```

> Si ya está clonado en otra ruta (por ejemplo `~/Proyecto-Final...`), muévelo:
> `sudo mv ~/Proyecto-Final-infra-2026-01- /opt/itac && sudo chown -R "$USER":"$USER" /opt/itac`

Verifica:

```bash
ls /opt/itac
# Debe listar: README.md  docs/  scripts/  docker/  web-dashboard/  monitoring/  ...
```

---

## Paso 2 — Crear y editar el archivo `.env`

```bash
cd /opt/itac
cp .env.example .env
nano .env       # o vim, o tu editor preferido
```

**Cambia obligatoriamente** estas contraseñas (no dejes los placeholders):

| Variable | Sugerencia |
|---|---|
| `POSTGRES_PASSWORD` | una contraseña fuerte para el admin de Postgres |
| `POSTGRES_EXPORTER_PASSWORD` | otra distinta para el exporter |
| `GRAFANA_ADMIN_PASSWORD` | la que usarás para entrar a Grafana |
| `SSH_PASSWORD` | clave del usuario SSH en el contenedor |
| `SAMBA_PASSWORD` | clave para dev01, ops01, audit01 en Samba |
| `DASHBOARD_SECRET_KEY` | aleatoria; genérala con `openssl rand -hex 32` |

Si quieres una clave aleatoria rápida:

```bash
openssl rand -hex 32
```

Guarda y sal (`Ctrl+O`, `Enter`, `Ctrl+X` en nano).

---

## Paso 3 — Ejecutar el script de ambientación

Este único script hace **todo lo siguiente**: actualiza el sistema, instala
Docker y todas las dependencias, configura chrony, crea el usuario
`itacadmin`, endurece SSH, aplica UFW, configura el RAID 1 + LVM, monta los
volúmenes, crea usuarios y grupos con los permisos especiales, y aplica
fail2ban.

```bash
sudo bash /opt/itac/scripts/setup-host.sh
```

**Qué esperar durante la ejecución:**

1. `apt update && apt upgrade` (puede pedir confirmaciones de configuración —
   acepta los defaults con Enter).
2. Descarga e instalación de Docker (1–2 min).
3. `setup-raid-lvm.sh` se invoca automáticamente: crea `/dev/md0`, `vg_itac`
   y los 3 LVs. **El script avisa que sincroniza el RAID** (cuestión de
   segundos para 8 GB).
4. `users-permissions.sh` crea dev01, ops01, audit01 con contraseña igual al
   nombre de usuario (deben cambiarla en su primer login).
5. `harden.sh` aplica fail2ban, sysctl, UFW.
6. Al final imprime un banner con instrucciones.

⚠️ **Importante**: después de este script, **SSH ya no escucha en el puerto 22**
sino en **2222**. Tu sesión actual sigue conectada, pero las próximas
conexiones tienen que usar `-p 2222`.

---

## Paso 4 — Reiniciar la VM

Para verificar que `/srv/itac/*` montan al boot y que todos los servicios del
sistema arrancan limpios:

```bash
sudo reboot
```

Espera 30–60 s y vuelve a entrar **al puerto nuevo**:

```bash
# Desde tu host físico:
ssh -p 2222 itacadmin@192.168.56.20

# (si el script añadió tu usuario porque no era itacadmin, también funciona:)
ssh -p 2222 <tu-usuario>@192.168.56.20
```

Verifica que RAID y LVM están montados:

```bash
cat /proc/mdstat               # md0 activo, [UU]
df -h /srv/itac/data /srv/itac/backups /srv/itac/logs
sudo lvs vg_itac
```

Deberías ver los tres montajes y los tres LVs.

---

## Paso 5 — Desplegar el stack Docker

```bash
cd /opt/itac
sudo bash scripts/deploy.sh
```

**Qué hace este script:**

1. Verifica que `.env` exista.
2. Valida la sintaxis del `docker-compose.yml`.
3. `docker compose pull` → descarga las 10 imágenes (~700 MB en total).
4. Build local del contenedor `web-dashboard` (~1 min): descarga Chart.js
   durante el build.
5. `docker compose up -d` levanta los 11 servicios en la red `ITACNET`.
6. Espera hasta 120 s a que cada uno reporte healthy.
7. Imprime una tabla con todas las URLs.

**Si el build del dashboard falla por falta de internet**: vuelve a
verificar `ping 8.8.8.8` desde la VM.

Verifica el estado:

```bash
sudo make status
# o:
sudo docker compose -f docker/docker-compose.yml ps
```

Debes ver 11 contenedores con `running (healthy)` o solo `running`
(los exporters y NTP no tienen healthcheck).

---

## Paso 6 — Acceder a los servicios desde tu equipo físico

Abre tu navegador en el equipo físico y entra a:

| Servicio | URL | Credenciales |
|---|---|---|
| **Dashboard ITAC** | http://192.168.56.20/ | (sin login) |
| **Grafana** | http://192.168.56.20/grafana | `admin` / la del `.env` |
| **Prometheus** | http://192.168.56.20:9090/ | (sin login) |

### Recorrido recomendado para verificar todo

1. **Dashboard `/`** — debe mostrar 11 tarjetas en verde y los KPIs (CPU,
   RAM, disco, uptime) con valores.
2. **Dashboard `/services`** — tabla con los 11 contenedores, todos
   `running`.
3. **Dashboard `/metrics/`** — espera 30 s a que Prometheus tenga muestras y
   refresca: 6 gráficas Chart.js con datos.
4. **Dashboard `/grafana-embed`** — Grafana embebido, debe pedir login y
   luego mostrar los 3 dashboards aprovisionados.
5. **Dashboard `/logs`** — primera vez aparece vacío; espera al primer
   cron de `monitor.sh` (5 min) o ejecuta `sudo make monitor` en la VM.
6. **Dashboard `/backups`** — vacío hasta el primer cron de las 02:00
   o hasta que ejecutes `sudo make backup` en la VM.

---

## Paso 7 — Verificar los demás servicios (desde el host físico)

```bash
# SSH del host
ssh -p 2222 itacadmin@192.168.56.20

# SSH del contenedor
ssh -p 2223 itac@192.168.56.20      # contraseña: la de SSH_PASSWORD

# Samba
smbclient -L //192.168.56.20 -U dev01     # contraseña: la de SAMBA_PASSWORD

# PostgreSQL (necesita cliente psql)
psql -h 192.168.56.20 -p 5432 -U itac itac_db
# Una vez dentro:
SELECT * FROM itac.empleados;
\q

# NTP
ntpdate -q 192.168.56.20
# o:
chronyc -h 192.168.56.20 sources
```

---

## Paso 8 — Probar el backup manual

En la VM (`ssh -p 2222 itacadmin@192.168.56.20`):

```bash
sudo make backup
```

Verás el log JSON y al final una lista de archivos en
`/srv/itac/backups/db/` y `/srv/itac/backups/files/`. Recarga la página
**Backups** del dashboard para verlos listados.

---

## Paso 9 — Verificar el cron de monitoreo

```bash
sudo cat /etc/cron.d/itac-backup
sudo cat /etc/cron.d/itac-monitor
```

Forzar una ejecución manual de monitor:

```bash
sudo make monitor
tail -n 60 /srv/itac/logs/monitor.log
```

---

## Paso 10 — Demostraciones para el video / sustentación

### Tolerancia a fallo de un contenedor

```bash
sudo docker stop itac-postgres
sleep 10
sudo docker ps | grep postgres   # debe haberse re-levantado solo
```

### Tolerancia a fallo de un disco RAID

```bash
sudo mdadm --fail /dev/md0 /dev/sdb
cat /proc/mdstat            # array degraded pero operativo
sudo mdadm --remove /dev/md0 /dev/sdb
sudo mdadm --add    /dev/md0 /dev/sdb
watch -n 1 cat /proc/mdstat # reconstrucción en vivo
```

### Permisos especiales

```bash
ls -ld /srv/itac/data/shares/*
# comun  → drwxrwxrwt  (sticky)
# dev    → drwxrws---  (SETGID grupo itac_dev)
# ops    → drwxrws---  (SETGID grupo itac_ops)
# audit  → drwxr-s---  (SETGID grupo itac_audit)

ls -la /usr/local/bin/itac-status
# -rwsr-x---  (SETUID, grupo itac_ops)

# Probar SETUID como ops01
sudo su - ops01
itac-status                  # lista contenedores Docker sin sudo
```

### Firewall en acción

```bash
sudo ufw status verbose
sudo fail2ban-client status
sudo fail2ban-client status sshd
```

---

## Solución de problemas

### El dashboard responde 502 Bad Gateway
- `sudo docker logs itac-dashboard` para ver el error.
- Reinicia: `sudo docker compose -f docker/docker-compose.yml restart web-dashboard`.

### Las gráficas en `/metrics/` están vacías
- Espera 1 minuto: Prometheus aún no tiene muestras.
- Revisa targets: http://192.168.56.20:9090/targets — todos deben estar UP.
- Verifica exporters: `sudo docker logs itac-node-exporter`.

### Grafana muestra "No data" en los dashboards
- Verifica que el datasource Prometheus aparezca como configurado:
  http://192.168.56.20/grafana/connections/datasources
- Espera 1 minuto a que se recopilen muestras y refresca.

### Postgres no inicia
- Permisos del volumen: `sudo ls -lan /srv/itac/data/postgres` debe ser UID 999.
- Si está corrupto: borrar `/srv/itac/data/postgres/*` y `docker compose up -d`
  (recreará el cluster con `init.sql`).

### Me quedé sin acceso por SSH
- Conéctate por la **consola de VirtualBox** (login itacadmin) y revisa
  `/etc/ssh/sshd_config`. El campo `AllowUsers` debe incluir tu usuario.
- Si el puerto cambió pero UFW no permitió 2222 desde tu IP, ajusta UFW
  desde la consola: `sudo ufw allow from <tu-ip> to any port 2222 proto tcp`.

### El RAID dice degraded
- Normal después de un `mdadm --fail` manual.
- Reincorporar: `sudo mdadm --add /dev/md0 /dev/sdb`.
- Espera la reconstrucción: `watch -n1 cat /proc/mdstat`.

### Docker no levanta tras un reboot
- `sudo systemctl status docker` → ver el error.
- Verifica que `/srv/itac/data/*` están montados (los contenedores que
  esperan esas rutas pueden fallar si LVM no montó):
  `df -h /srv/itac/*`.

---

## Resumen rápido — los comandos esenciales en orden

```bash
# Una sola vez tras crear la VM:
sudo apt update && sudo apt install -y git
sudo git clone <repo> /opt/itac
sudo chown -R "$USER":"$USER" /opt/itac
cd /opt/itac
cp .env.example .env && nano .env

sudo bash scripts/setup-host.sh
sudo reboot

# Tras el reboot:
ssh -p 2222 itacadmin@192.168.56.20
cd /opt/itac
sudo bash scripts/deploy.sh

# Operación diaria:
sudo make status
sudo make logs
sudo make backup
sudo make monitor
```

---

## Lista de chequeo final (todo debe estar ✅ antes de la sustentación)

- [ ] `cat /proc/mdstat` muestra `md0 : active raid1 ... [UU]`
- [ ] `sudo lvs vg_itac` muestra `lv_data`, `lv_backups`, `lv_logs`
- [ ] `df -h /srv/itac/*` muestra los 3 mountpoints montados
- [ ] `sudo docker compose -f docker/docker-compose.yml ps` lista 11 contenedores up
- [ ] http://192.168.56.20/ carga el dashboard con todas las tarjetas verdes
- [ ] http://192.168.56.20/grafana pide login y muestra los 3 dashboards
- [ ] http://192.168.56.20:9090/targets muestra todos UP
- [ ] `ssh -p 2222` y `ssh -p 2223` funcionan
- [ ] `smbclient -L //192.168.56.20 -U dev01` lista los compartidos
- [ ] `psql` desde el host físico ejecuta SELECT sobre `itac.empleados`
- [ ] `ntpdate -q 192.168.56.20` responde
- [ ] `sudo ufw status` muestra las reglas activas
- [ ] `ls -ld /srv/itac/data/shares/*` y `ls -la /usr/local/bin/itac-status` muestran los bits especiales correctamente
- [ ] `sudo make backup` crea archivos en `/srv/itac/backups/db/` y `/srv/itac/backups/files/`
- [ ] `sudo make monitor` añade un snapshot a `/srv/itac/logs/monitor.log`
- [ ] El cron está instalado: `ls /etc/cron.d/itac-*`
- [ ] Demostración de fallo: `docker stop itac-postgres` → se re-levanta solo
- [ ] Demostración RAID: `mdadm --fail` y `--add` reconstruyen el array

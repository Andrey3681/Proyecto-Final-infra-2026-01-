# Seguridad

Documenta las decisiones, configuraciones y demostraciones de seguridad
aplicadas en la infraestructura ITAC.

## 1. Firewall (UFW)

La política base es **deny incoming / allow outgoing** y sólo se exceptúan los
puertos estrictamente necesarios. Todas las excepciones de servicios
administrativos se limitan a la red Host-Only (192.168.56.0/24); sólo NTP
123/udp está abierto a cualquier origen porque por diseño NTP debe ser
alcanzable.

Ver detalle en [config/ufw/rules.md](../config/ufw/rules.md). Aplicación:
[scripts/setup-host.sh](../scripts/setup-host.sh) y refresco en
[scripts/harden.sh](../scripts/harden.sh).

Verificación:

```bash
sudo ufw status verbose
```

## 2. Fail2ban

Configurado en [config/fail2ban/jail.local](../config/fail2ban/jail.local).
Bloquea automáticamente IPs con intentos repetidos de SSH o ataques al nginx.

```bash
sudo fail2ban-client status sshd
```

## 3. SSH endurecido

`sshd_config` ([config/ssh/sshd_config](../config/ssh/sshd_config)):

- Puerto **2222** (no 22).
- `PermitRootLogin no`.
- `PasswordAuthentication no` — sólo claves.
- `AllowUsers itacadmin`.
- `MaxAuthTries 3`, `LoginGraceTime 30`.

## 4. Usuarios y grupos

| Usuario | Grupos | Shell | Propósito |
|---|---|---|---|
| `itacadmin` | sudo, docker | bash | Administrador principal |
| `dev01` | itac_dev | bash | Demo de permisos de desarrollo |
| `ops01` | itac_ops, docker | bash | Demo de permisos de operaciones |
| `audit01` | itac_audit | **rbash** | Demo de acceso solo-lectura (PATH limitado a ~/bin) |

`audit01` corre `rbash` con un `$HOME/bin` que sólo contiene `ls cat less tail
head df free ps uptime`. Demuestra una sesión confinada.

## 5. SETUID / SETGID / sticky bit

| Bit | Ruta | Permisos | Justificación |
|---|---|---|---|
| **SETUID** | `/usr/local/bin/itac-status` | `4750 root:itac_ops` | Permite a operadores ver `docker ps` sin ser miembros del grupo docker ni usar sudo. Es un wrapper minimalista. |
| **SETGID** | `/srv/itac/data/shares/dev` | `2770 root:itac_dev` | Archivos creados heredan el grupo `itac_dev`, garantizando colaboración entre miembros del equipo dev. |
| **SETGID** | `/srv/itac/data/shares/ops` | `2770 root:itac_ops` | Igual para el equipo de operaciones. |
| **SETGID** | `/srv/itac/data/shares/audit` | `2750 root:itac_audit` | Auditores leen sin escribir; herencia de grupo asegurada. |
| **Sticky** | `/srv/itac/data/shares/comun` | `1777` | Todos pueden crear archivos pero sólo el dueño (o root) puede borrarlos. Modelo `/tmp`. |

Verificación:

```bash
ls -ld /srv/itac/data/shares/*
ls -la /usr/local/bin/itac-status
```

Caracteres clave en la primera columna de `ls`:

- `s` en lugar de `x` del owner → SETUID
- `s` en lugar de `x` del group → SETGID
- `t` en la posición de los others → sticky

## 6. Hardening Docker

En [docker/docker-compose.yml](../docker/docker-compose.yml):

- Todos los contenedores: `security_opt: [no-new-privileges:true]`.
- Ninguno corre `privileged: true`.
- Imágenes pinneadas a versión específica.
- Socket Docker montado **read-only** solo en `web-dashboard`.
- `restart: unless-stopped` en todos para tolerancia a fallos.
- Volúmenes hostpath con propietarios y permisos correctos
  (postgres con UID 999, grafana 472, prometheus 65534).

## 7. Sysctl

[scripts/harden.sh](../scripts/harden.sh) escribe
`/etc/sysctl.d/99-itac-hardening.conf` con:

- `rp_filter=1` (anti spoofing)
- `accept_source_route=0`
- `accept_redirects=0`
- `tcp_syncookies=1`
- `icmp_echo_ignore_broadcasts=1`
- `log_martians=1`

## 8. Auditoría y trazabilidad

- Logs de Nginx en `/srv/itac/logs/nginx/`.
- Logs de servicios via `docker logs <contenedor>`.
- Logs del sistema con `journalctl -u docker`, `journalctl -u ssh`.
- Snapshots de monitoreo cada 5 min en `/srv/itac/logs/monitor.log`.
- Log estructurado de backups en `/srv/itac/logs/backup.log` (JSON lines).

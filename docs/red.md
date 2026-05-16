# Diseño de red

## Zonas lógicas

| Zona | Subred | Propósito | Interfaz |
|---|---|---|---|
| LAN Host (Host-Only) | 192.168.56.0/24 | Administración desde el equipo físico | vboxnet0 ↔ enp0s8 |
| NAT VirtualBox | 10.0.2.0/24 | Salida a internet (apt, docker pulls) | enp0s3 |
| Docker ITACNET | 172.20.0.0/24 | Comunicación inter-contenedores | docker0 bridge |

## Direccionamiento IP en ITACNET

| Servicio | IP estática | Puerto interno | Publicado a host |
|---|---|---|---|
| nginx | 172.20.0.10 | 80 | 80 |
| web-dashboard (Flask) | 172.20.0.11 | 5000 | — (vía nginx) |
| postgres | 172.20.0.20 | 5432 | 127.0.0.1:5432 |
| ssh-server (contenedor) | 172.20.0.30 | 22 | 2223 |
| ntp | 172.20.0.40 | 123/udp | 123/udp |
| samba | 172.20.0.50 | 139, 445 | 139, 445 |
| prometheus | 172.20.0.60 | 9090 | 9090 |
| grafana | 172.20.0.61 | 3000 | — (vía nginx /grafana) |
| node-exporter | 172.20.0.62 | 9100 | — |
| cadvisor | 172.20.0.63 | 8080 | — |
| postgres-exporter | 172.20.0.64 | 9187 | — |

> El SSH **del host** (no del contenedor) corre en el puerto **2222** del host.

## Topología (descripción ASCII)

```
   Host físico
       │  192.168.56.x
       │
   ┌───┴───────────┐
   │ enp0s8        │ 192.168.56.20  ← UFW filtra entradas
   │ VM Ubuntu     │
   │ enp0s3 NAT    │ 10.0.2.x  → internet (apt, pulls)
   │               │
   │  docker0 ──── ITACNET 172.20.0.0/24
   │       │
   │       ├── nginx (10) ── 80/tcp ↔ host
   │       ├── flask (11) ───┐
   │       ├── grafana (61) ─┤ ← proxy de nginx
   │       ├── postgres (20)
   │       ├── ssh (30)
   │       ├── ntp (40)  ── 123/udp ↔ host
   │       ├── samba (50)
   │       ├── prometheus (60)
   │       └── exporters (62-64)
   └────────────────────────
```

## Definición de roles de servidores

Aunque toda la infraestructura corre sobre **una sola VM física**, cada
contenedor cumple un **rol de servidor** claramente delimitado. Esta tabla
expone esos roles como si fueran servidores independientes (vista lógica), lo
que facilita razonar sobre responsabilidades, dependencias y caminos de
ataque.

### Vista resumida

| # | Rol del servidor | Componente | Capa | Hostname interno | IP ITACNET | Puertos | Depende de |
|---|---|---|---|---|---|---|---|
| 1 | Frontal HTTP / Reverse Proxy | nginx | Presentación | `nginx` | 172.20.0.10 | 80 | web-dashboard, grafana |
| 2 | Servidor de aplicación | web-dashboard (Flask + gunicorn) | Aplicación | `web-dashboard` | 172.20.0.11 | 5000 | prometheus, docker.sock |
| 3 | Servidor de base de datos | PostgreSQL 15 | Datos | `postgres` | 172.20.0.20 | 5432 | — |
| 4 | Servidor de acceso remoto | OpenSSH (linuxserver) | Acceso | `ssh-server` | 172.20.0.30 | 22 → 2223 | — |
| 5 | Servidor de tiempo (NTP) | cturra/ntp | Infraestructura | `ntp` | 172.20.0.40 | 123/udp | pool.ntp.org |
| 6 | Servidor de archivos | Samba (dperson/samba) | Datos | `samba` | 172.20.0.50 | 139, 445 | — |
| 7 | Servidor de métricas (TSDB) | Prometheus | Observabilidad | `prometheus` | 172.20.0.60 | 9090 | exporters 1-3 |
| 8 | Servidor de visualización | Grafana | Observabilidad | `grafana` | 172.20.0.61 | 3000 | prometheus |
| 9 | Exporter de host | node_exporter | Observabilidad | `node-exporter` | 172.20.0.62 | 9100 | — |
| 10 | Exporter de contenedores | cAdvisor | Observabilidad | `cadvisor` | 172.20.0.63 | 8080 | docker daemon |
| 11 | Exporter de base de datos | postgres_exporter | Observabilidad | `postgres-exporter` | 172.20.0.64 | 9187 | postgres |

### Detalle por rol

#### 1. Servidor frontal HTTP (Reverse Proxy) — `nginx`
- **Responsabilidad**: único punto de entrada HTTP a la infraestructura.
  Recibe peticiones en :80 y enruta a Flask (`/`) o Grafana (`/grafana/`).
- **Por qué existe**: centraliza logs de acceso, oculta puertos internos,
  permite cambiar el backend sin afectar la URL pública, y facilita añadir
  TLS en el futuro.
- **Dependencias**: `web-dashboard` y `grafana` deben estar arriba.
- **Datos persistentes**: solo logs en `/srv/itac/logs/nginx/`.

#### 2. Servidor de aplicación — `web-dashboard` (Flask)
- **Responsabilidad**: panel de gestión visible para administradores y
  evaluadores. Consume la API de Prometheus y el socket Docker (read-only)
  para mostrar el estado de la infraestructura.
- **Tecnología**: Python 3.12, Flask, gunicorn con 2 workers, Chart.js
  servido localmente.
- **Dependencias**: lee de `prometheus` (HTTP API) y de `docker.sock`.
- **Datos persistentes**: ninguno (es stateless).

#### 3. Servidor de base de datos — `postgres`
- **Responsabilidad**: persistir datos transaccionales de la empresa ITAC.
  Esquema demo `itac` con tablas `empleados`, `activos`, `bitacora`.
- **Tecnología**: PostgreSQL 15 sobre Alpine. Usuario administrador `itac`,
  usuario read-only `exporter` para métricas.
- **Datos persistentes**: `/srv/itac/data/postgres/` (sobre `lv_data`, RAID 1).
- **Acceso**: 5432/tcp limitado a la red host-only por UFW.

#### 4. Servidor de acceso remoto — `ssh-server` (contenedor) + sshd nativo
- **Doble capa**:
  - `sshd` del **host** en puerto **2222** para administración real
    (`itacadmin`, sólo claves, sin root).
  - `ssh-server` en **contenedor** en puerto **2223** como demo segura;
    expone `/srv/itac/data/shares` para mostrar sftp limitado.
- **Por qué dos**: el del host garantiza acceso aunque Docker falle; el del
  contenedor cumple literalmente el requisito "servicio dockerizado".

#### 5. Servidor de tiempo — `ntp` (cturra/ntp)
- **Responsabilidad**: ofrecer NTP a la red 192.168.56.0/24 y validar la
  sincronización del entorno.
- **Estrategia híbrida**: el host usa `chrony` para mantener su reloj preciso;
  el contenedor cumple el requisito de servicio dockerizado y publica
  123/udp. Detalle en [docker/ntp/README.md](../docker/ntp/README.md).

#### 6. Servidor de archivos — `samba`
- **Responsabilidad**: compartidos de archivos para los equipos `dev`, `ops`,
  `audit` y un compartido `comun` público.
- **Compartidos**: `comun` (sticky 1777), `dev` (SETGID 2770 grupo
  itac_dev), `ops` (SETGID 2770 itac_ops), `audit` (lectura para auditores).
- **Datos persistentes**: `/srv/itac/data/shares/` (RAID 1).
- **Acceso**: 139/tcp y 445/tcp limitados a host-only.

#### 7. Servidor de métricas (TSDB) — `prometheus`
- **Responsabilidad**: scrape cada 15 s a los 5 jobs definidos en
  [prometheus.yml](../monitoring/prometheus/prometheus.yml) y almacenar las
  series temporales 15 días.
- **Reglas de alerta**: definidas en
  [alerts.yml](../monitoring/prometheus/rules/alerts.yml).
- **Datos persistentes**: `/srv/itac/data/prometheus/`.

#### 8. Servidor de visualización — `grafana`
- **Responsabilidad**: panel ejecutivo con 3 dashboards aprovisionados (Host,
  Docker, PostgreSQL). Datasource único: Prometheus.
- **Configuración**: provisionada por código en
  [monitoring/grafana/provisioning/](../monitoring/grafana/provisioning/),
  cero clicks manuales.
- **Acceso**: vía nginx en `/grafana/`. Login `admin` con clave de `.env`.

#### 9–11. Exporters (`node-exporter`, `cadvisor`, `postgres-exporter`)
- **Responsabilidad**: traducir métricas del host, los contenedores y la base
  de datos al formato Prometheus.
- **No exponen puertos al host**: solo Prometheus (dentro de ITACNET) los
  consume, lo que reduce la superficie de ataque.
- Patrón típico de "agente local" en arquitecturas modernas de observabilidad.

### Roles agrupados por capa

| Capa | Servidores |
|---|---|
| Presentación (HTTP público) | nginx |
| Aplicación | web-dashboard |
| Datos | postgres, samba |
| Acceso / Identidad | ssh-server (contenedor), sshd del host |
| Infraestructura (servicios cross) | ntp, chrony (host) |
| Observabilidad | prometheus, grafana, node-exporter, cadvisor, postgres-exporter |
| Seguridad perimetral | UFW (host), fail2ban, no es un "servidor" sino una capa de control |

### Matriz de dependencias

```
nginx ──► web-dashboard ──► prometheus ──► node-exporter
   │                            │      └─► cadvisor
   └──► grafana ────────────────┘      └─► postgres-exporter ──► postgres
                                       └─► grafana
samba (independiente)         ssh-server (independiente)
ntp (independiente)           chrony (host, independiente)
```

Lectura: una flecha `A ──► B` significa "A consume datos/servicio de B". Si B
cae, A pierde funcionalidad parcial; si A cae, B sigue operando.

## Justificación de una sola red Docker

El requisito explícito del usuario fue conectar todos los servicios a la misma
red `ITACNET`. Esto:

- Simplifica el diagrama y el debugging (todo el tráfico ocurre en una /24).
- No sacrifica seguridad porque **UFW** filtra qué puertos pueden ser
  alcanzados desde la red host-only, y los exporters internos jamás se
  publican.
- A nivel lógico, las "zonas" del diseño tradicional (DMZ, interna,
  administración) quedan representadas por las **tres interfaces** que ve la
  VM: NAT (internet), Host-Only (admin) e ITACNET (servicios internos).

## Diagramas

Los diagramas en alta resolución viven en [diagrams/](diagrams/). Fuentes
editables en `*.drawio` (draw.io). Exportar a PNG con:

```
draw.io desktop → File → Export as → PNG (zoom 200%)
```

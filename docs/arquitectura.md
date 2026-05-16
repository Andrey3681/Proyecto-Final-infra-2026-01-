# Arquitectura general

## Visión

La infraestructura ITAC entrega los servicios requeridos por la rúbrica
(Web, BD, SSH, NTP, Archivos, Monitoreo) sobre **una sola VM** Ubuntu Server
24.04 LTS hospedada en VirtualBox. Todos los servicios corren en
**contenedores Docker** conectados a una red bridge interna `ITACNET`. Encima
del almacenamiento físico se monta **RAID 1 + LVM** para garantizar
disponibilidad y administración flexible del espacio.

## Capas

```
┌──────────────────────────────────────────────────────────────┐
│  Host físico (Mac/Windows/Linux)                             │
│  - Navega http://192.168.56.20/  →  Dashboard ITAC           │
│  - SSH puerto 2222                                            │
│  - VirtualBox (Host-Only vboxnet0 → enp0s8 192.168.56.20)    │
└──────────────────────────────────────────────────────────────┘
                              │
┌──────────────────────────────────────────────────────────────┐
│  VM Ubuntu Server 24.04 LTS                                   │
│  ┌────────────────────────────────────────────────────────┐  │
│  │ Docker daemon  ───  red bridge ITACNET (172.20.0.0/24) │  │
│  │ ┌──────────┬───────────┬──────────┬─────────────────┐  │  │
│  │ │ nginx 10 │ flask 11  │postgres20│ ssh 30  ntp 40   │  │  │
│  │ │ samba 50 │ prom 60   │ grafana61│ exporters 62-64  │  │  │
│  │ └──────────┴───────────┴──────────┴─────────────────┘  │  │
│  └────────────────────────────────────────────────────────┘  │
│  ┌────────────────────────────────────────────────────────┐  │
│  │ /srv/itac/data  ── lv_data    (ext4 sobre LVM)         │  │
│  │ /srv/itac/backups ── lv_backups                         │  │
│  │ /srv/itac/logs  ── lv_logs                              │  │
│  │           ▲                                              │  │
│  │ VG vg_itac                                              │  │
│  │           ▲                                              │  │
│  │ PV /dev/md0  (RAID 1 software md)                       │  │
│  │           ▲          ▲                                   │  │
│  │  /dev/sdb (8G)  /dev/sdc (8G)  ← VirtualBox VDIs        │  │
│  └────────────────────────────────────────────────────────┘  │
└──────────────────────────────────────────────────────────────┘
```

## Decisiones de diseño

| Decisión | Motivación |
|---|---|
| 1 sola VM | Suficiente para cubrir toda la rúbrica; reduce complejidad y consumo de host |
| Todo dockerizado | Cumple requisito obligatorio; aislamiento, fácil despliegue |
| Una sola red `ITACNET` | Petición explícita del usuario; simplifica el diagrama |
| Ubuntu Server 24.04 LTS | Soporte hasta 2029, repositorios estables |
| RAID 1 + LVM | Redundancia + redimensionamiento + snapshots |
| Prometheus + Grafana | Estándar de facto; provisionables por código |
| Dashboard Flask propio | Consume Prometheus y embebe Grafana — cumple "página web para gestionar" |
| HTTP-only en :80 | Entorno académico; sin necesidad de cert público |
| NTP híbrido | chrony en host (precisión) + contenedor cturra/ntp (cumple Docker) |

## Componentes principales

### Reverse proxy (Nginx)
Único punto de entrada HTTP. Termina en :80 y enruta a la app Flask o a Grafana.

### Aplicación web (Flask + Chart.js)
Consume la API HTTP de Prometheus y el socket Docker (read-only).
Renderiza tarjetas de salud, gráficas propias con Chart.js, listado de
contenedores, logs y backups.

### Servicios obligatorios
- **PostgreSQL** con esquema demo precargado y usuario read-only para exporter.
- **SSH** del host (puerto 2222 endurecido) y SSH contenedor de demo (2223).
- **NTP** servido por contenedor `cturra/ntp` en 123/udp.
- **Samba** con compartidos `comun` (sticky), `dev` (SETGID), `ops`, `audit`.

### Observabilidad
- **node_exporter** métricas del host.
- **cAdvisor** métricas de contenedores.
- **postgres_exporter** métricas de Postgres.
- **Prometheus** scrape cada 15 s.
- **Grafana** datasource + 3 dashboards aprovisionados por código.

### Almacenamiento
- 2 discos virtuales de 8 GB → RAID 1 (mdadm) → PV → VG `vg_itac` →
  LVs `lv_data` (4.5 GB), `lv_backups` (2.5 GB), `lv_logs` (500 MB).

## Referencias internas

- [Diseño de red](red.md)
- [RAID y LVM](raid-lvm.md)
- [Seguridad](seguridad.md)
- [Operaciones](operaciones.md)
- [Alta disponibilidad](alta-disponibilidad.md)

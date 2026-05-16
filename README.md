# Proyecto Final — Infraestructura TI ITAC (2026-01)

Infraestructura completa para la empresa **ITAC**: una sola VM Ubuntu Server 24.04 LTS
sobre VirtualBox aloja todos los servicios en contenedores Docker conectados a la red
`ITACNET`. El almacenamiento descansa sobre **RAID 1 + LVM** y un panel web propio
en **Flask + Chart.js** consume Prometheus y embebe Grafana para gestión visual.

## Servicios

| Servicio | Implementación |
|---|---|
| Web (proxy) | Nginx 1.27-alpine |
| Aplicación | Flask + Chart.js (`web-dashboard/`) |
| Base de datos | PostgreSQL 15-alpine |
| Acceso remoto | OpenSSH (host puerto 2222) + contenedor SSH (puerto 2223) |
| Sincronización horaria | chrony en host + contenedor `cturra/ntp` |
| Archivos | Samba (`dperson/samba`) |
| Monitoreo | Prometheus + Grafana + node_exporter + cAdvisor + postgres_exporter |

## Quickstart en la VM

```bash
sudo apt install -y git
sudo git clone <url-repo> /opt/itac
cd /opt/itac
cp .env.example .env       # editar contraseñas
sudo bash scripts/setup-host.sh
sudo reboot
cd /opt/itac
sudo bash scripts/deploy.sh
```

📘 **Guía paso a paso completa**: [docs/ejecucion-paso-a-paso.md](docs/ejecucion-paso-a-paso.md)

Luego desde el host físico:

- Dashboard ITAC: `http://192.168.56.20/`
- Grafana: `http://192.168.56.20/grafana`
- Prometheus: `http://192.168.56.20:9090`

## Estructura

```
.
├── docs/                  Documentación técnica y diagramas
├── infra/virtualbox/      Pasos para crear VM y discos
├── scripts/               Bash: ambientación, despliegue, backups, monitoreo, hardening
├── docker/                docker-compose.yml + configs por servicio
├── web-dashboard/         Aplicación Flask del panel
├── monitoring/            Prometheus + Grafana provisioning
└── config/                Configs auxiliares (UFW, fail2ban, SSH, Samba)
```

## Documentación

- [Ejecución paso a paso](docs/ejecucion-paso-a-paso.md) ⭐ empezar aquí
- [Arquitectura](docs/arquitectura.md)
- [Diseño de red](docs/red.md)
- [RAID y LVM](docs/raid-lvm.md)
- [Seguridad](docs/seguridad.md)
- [Operaciones](docs/operaciones.md)
- [Manual de usuario](docs/manual-usuario.md)
- [Alta disponibilidad](docs/alta-disponibilidad.md)
- [Justificación técnica](docs/justificacion-tecnica.md)
- [Bitácora](docs/bitacora.md)

## Licencia

MIT — ver [LICENSE](LICENSE).

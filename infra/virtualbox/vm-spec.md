# Especificación de la VM ITAC

Documento de referencia rápida para reproducir el entorno desde cero.

## Hardware virtual

| Atributo | Valor | Justificación |
|---|---|---|
| Hipervisor | VirtualBox 7.x | Estándar académico, multiplataforma, gratuito |
| SO invitado | Ubuntu Server 24.04 LTS | Soporte hasta abril 2029, repositorios estables |
| vCPU | 2 | Suficiente para 11 contenedores ligeros |
| RAM | 4096–6144 MB | 4 GB es el mínimo viable con todos los servicios |
| Tipo de virtualización | VT-x/AMD-V con paginación anidada | Rendimiento |

## Almacenamiento

| Disco | Tamaño | Tipo | Dispositivo Linux | Uso |
|---|---|---|---|---|
| `itac-os.vdi` | 30 GB | VDI dinámico | /dev/sda | Sistema operativo (/, /boot, swap) |
| `itac-raid-1.vdi` | 8 GB | VDI dinámico | /dev/sdb | Miembro RAID 1 |
| `itac-raid-2.vdi` | 8 GB | VDI dinámico | /dev/sdc | Miembro RAID 1 |

**Total disco RAID útil**: ~8 GB (efectivo tras espejo).

## Red

| Adaptador | Tipo | Interfaz invitada | Propósito |
|---|---|---|---|
| 1 | NAT | enp0s3 (DHCP 10.0.2.15) | Salida a internet (apt, docker pulls) |
| 2 | Host-only `vboxnet0` | enp0s8 (estática 192.168.56.20/24) | Acceso administrativo desde el host físico |

Adicionalmente Docker crea su propia red bridge `ITACNET`
(172.20.0.0/24) para comunicación inter-contenedores.

## Usuarios del sistema

| Usuario | Grupos | Propósito |
|---|---|---|
| `itacadmin` | sudo, docker | Administrador principal (creado en instalación) |
| `dev01` | itac_dev | Demo de permisos de desarrollo |
| `ops01` | itac_ops, docker | Demo de permisos de operaciones |
| `audit01` | itac_audit | Demo de acceso solo-lectura (rbash) |

## Servicios expuestos al host (192.168.56.20)

| Puerto | Protocolo | Servicio |
|---|---|---|
| 2222 | TCP | SSH del host |
| 2223 | TCP | SSH del contenedor |
| 80 | TCP | Nginx → Dashboard y Grafana |
| 5432 | TCP | PostgreSQL (admin) |
| 139, 445 | TCP | Samba |
| 123 | UDP | NTP |
| 9090 | TCP | Prometheus |

Resto bloqueado por UFW.

## Snapshots recomendados

| Momento | Snapshot |
|---|---|
| Tras instalar Ubuntu | `01-base-ubuntu` |
| Tras `setup-host.sh` y reboot | `02-host-configurado` |
| Tras `deploy.sh` operativo | `03-stack-operativo` |

Permite revertir si algo se rompe durante la presentación.

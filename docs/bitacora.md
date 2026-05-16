# Bitácora del proyecto

Registro cronológico de avances. Cada entrada incluye fecha, autor y cambio
principal.

| Fecha | Autor | Cambio |
|---|---|---|
| 2026-05-16 | Andrés Correa | Creación del repositorio, plan inicial y estructura base. |
| 2026-05-16 | Andrés Correa | Documentación VirtualBox (`infra/virtualbox/`). |
| 2026-05-16 | Andrés Correa | Scripts Bash: ambientación, RAID/LVM, deploy, backup, restore, monitor, harden, users-permissions. |
| 2026-05-16 | Andrés Correa | `docker-compose.yml` con los 11 servicios en `ITACNET`. |
| 2026-05-16 | Andrés Correa | Web dashboard Flask + Chart.js con 6 rutas funcionales. |
| 2026-05-16 | Andrés Correa | Monitoreo: Prometheus + Grafana provisionados con 3 dashboards. |
| 2026-05-16 | Andrés Correa | Configuraciones auxiliares (UFW, fail2ban, sshd_config, Samba). |
| 2026-05-16 | Andrés Correa | Documentación técnica completa (`docs/`). |
| 2026-05-16 | Andrés Correa | Expandida "Definición de roles de servidores" en `docs/red.md`. |
| 2026-05-16 | Andrés Correa | Guía operativa paso a paso en `docs/ejecucion-paso-a-paso.md`. |
| 2026-05-16 | Andrés Correa | Fixes de robustez: `web-dashboard` con `user: 0:0` para leer docker.sock; `setup-host.sh` preserva al usuario sudo en AllowUsers; `deploy.sh` lista contenedores con `--format '{{.Name}}'` (más portátil). |

## Problemas encontrados y soluciones

> Esta sección se actualiza durante la implementación real en la VM.
> Plantilla:

### Problema: <descripción corta>
- **Fecha**: YYYY-MM-DD
- **Síntoma**: Lo que se observaba.
- **Causa**: La raíz del problema.
- **Solución**: Pasos aplicados.
- **Lección**: Qué se aprendió.

### Ejemplo (a reemplazar tras pruebas reales)
- **Síntoma**: Postgres no inicia tras montar `/srv/itac/data/postgres`.
- **Causa**: El directorio no pertenecía a UID 999 (postgres en alpine).
- **Solución**: `sudo chown -R 999:999 /srv/itac/data/postgres`.
- **Lección**: Validar UID/GID de imágenes Alpine al montar volúmenes hostpath.

## Próximos hitos (post-entrega)

- [ ] Implementar TLS con Let's Encrypt (en producción real).
- [ ] Migrar a 2 VMs con HAProxy + keepalived ([alta-disponibilidad.md](alta-disponibilidad.md)).
- [ ] Añadir streaming replication de PostgreSQL.
- [ ] Configurar alertmanager + notificaciones a Slack/correo.
- [ ] Centralizar logs (Loki o ELK).

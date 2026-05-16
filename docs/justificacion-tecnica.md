# Justificación técnica de decisiones

Resumen razonado de las elecciones tomadas durante el diseño. Sirve como
respaldo en la sustentación.

## Sistema operativo: Ubuntu Server 24.04 LTS

- Soporte de seguridad gratuito hasta abril **2029**.
- Disponible en repositorios oficiales de VirtualBox.
- Repositorios de paquetes recientes (`docker-ce`, `lvm2`, `mdadm`).
- Curva de aprendizaje conocida por el equipo y la comunidad académica.

## Arquitectura: 1 VM con todos los servicios

- Cubre toda la rúbrica con recursos mínimos (4 GB RAM, 30 GB disco principal).
- Reduce complejidad de operación y permite que el video demo sea más
  contundente (todo en un solo "lugar").
- Sigue siendo evolucionable a 2 VMs (ver [alta-disponibilidad.md](alta-disponibilidad.md)).

## Docker Engine + docker-compose plugin

- Estándar de facto para orquestación local.
- `docker compose` (plugin v2) reemplaza al antiguo `docker-compose` y se
  integra con la CLI principal.
- Imágenes pinneadas a versiones específicas: reproducibilidad y aislamiento
  de cambios externos.

## Red única `ITACNET` (172.20.0.0/24)

- Petición explícita del usuario.
- A nivel pedagógico es más claro presentar UNA red en el diagrama.
- La segmentación lógica está cubierta por las 3 interfaces de la VM (NAT,
  Host-Only e ITACNET) más las reglas UFW que limitan qué puertos cruzan
  desde la red host-only.

## Stack web propio: Python Flask + Chart.js

- Cumple el requisito "página web para gestionar y graficar".
- Python es transversal en el equipo; menos código que un equivalente JS.
- Chart.js es ligero, no requiere build pipeline y se sirve localmente.
- El dashboard consume:
  - **API HTTP de Prometheus** (`/api/v1/query_range`).
  - **Socket Docker** (read-only) para listar contenedores.
  - **Iframe a Grafana** para los dashboards profesionales.

## RAID 1 + LVM

Detallado en [raid-lvm.md](raid-lvm.md). Resumen:

- RAID 1: redundancia ante fallo de un disco (demostración en vivo posible).
- LVM: redimensionamiento, snapshots para backups consistentes, separación
  de datasets.

## NTP: chrony en host + contenedor cturra/ntp

- **chrony en host**: mantiene la hora del kernel precisa (impacta a todos los
  contenedores).
- **Contenedor `cturra/ntp`**: cumple literalmente el requisito de "servicio
  NTP en Docker" y sirve la hora a la red 192.168.56.0/24.
- Trade-off documentado en [docker/ntp/README.md](../docker/ntp/README.md).

## HTTP-only en puerto 80

- Entorno académico, sin necesidad de un certificado público.
- Generar un autofirmado ofrece valor educativo limitado y se elimina el
  warning del navegador en la demo.
- En producción real se añadiría Let's Encrypt o un cert corporativo.

## Prometheus + Grafana + exporters

- Stack de observabilidad **completo** que satisface el item "Opcional:
  Prometheus, Grafana" de la rúbrica, elevándolo a parte central.
- `node_exporter` para host, `cadvisor` para contenedores y
  `postgres_exporter` para la base de datos: tres niveles de detalle.
- 3 dashboards aprovisionados por código (Host, Docker, Postgres).
- Reglas de alerta en `alerts.yml` para demostrar la lógica de notificación.

## Política de contraseñas

- Todas las contraseñas se definen en un único archivo `.env` (no versionado).
- Plantilla en `.env.example` documenta todas las variables.
- Los scripts de despliegue rechazan continuar si `.env` no existe.

## Permisos especiales SETUID, SETGID, sticky bit

- Cumple la mención explícita de la rúbrica.
- Se eligieron casos **reales y justificables**:
  - SETUID para un wrapper de `docker ps` accesible a operadores sin sudo.
  - SETGID en carpetas compartidas para herencia de grupo.
  - Sticky bit en una carpeta común estilo `/tmp`.

## Idioma del dashboard: español

- Audiencia académica de habla hispana.
- Coherente con el resto de la documentación.

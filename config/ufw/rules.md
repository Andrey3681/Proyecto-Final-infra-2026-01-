# Reglas UFW aplicadas por `scripts/setup-host.sh`

| # | Origen | Destino | Puerto/Proto | Acción | Justificación |
|---|---|---|---|---|---|
| — | any | any | — | default **deny** incoming | Postura segura por defecto |
| — | any | any | — | default **allow** outgoing | apt, docker pulls, NTP cliente |
| 1 | 192.168.56.0/24 | host | 2222/tcp  | allow | SSH del host (admin) |
| 2 | 192.168.56.0/24 | host | 2223/tcp  | allow | SSH del contenedor |
| 3 | 192.168.56.0/24 | host | 80/tcp    | allow | Dashboard y Grafana via nginx |
| 4 | 192.168.56.0/24 | host | 9090/tcp  | allow | Prometheus UI |
| 5 | 192.168.56.0/24 | host | 5432/tcp  | allow | PostgreSQL administrativo |
| 6 | 192.168.56.0/24 | host | 139/tcp   | allow | Samba (legacy) |
| 7 | 192.168.56.0/24 | host | 445/tcp   | allow | Samba (CIFS) |
| 8 | any | host | 123/udp | allow | NTP ofrecido a la red |
| ∞ | any | any | resto | deny  | Implícito por defecto |

## Verificación

```bash
sudo ufw status verbose
sudo ufw status numbered
```

## Justificación general

- Toda la administración pasa por la red **Host-Only** 192.168.56.0/24, así que
  por defecto sólo esa red puede llegar a puertos sensibles.
- El **único puerto** abierto a cualquier red es **123/udp (NTP)**, porque el
  servicio NTP por diseño debe ser alcanzable.
- HTTPS no se expone porque acordamos servir solo HTTP en este entorno
  académico (sin certificados públicos).
- La política por defecto **deny incoming + allow outgoing** evita exposiciones
  accidentales si se levantan nuevos servicios sin actualizar la lista.

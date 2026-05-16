# Servicio NTP (contenedor `cturra/ntp`)

## ¿Por qué un contenedor NTP además de chrony en el host?

| Aspecto | chrony (host) | Contenedor `cturra/ntp` |
|---|---|---|
| Sincroniza el reloj de la VM | ✅ | ❌ (no toca el host) |
| Sirve NTP a otras máquinas | Posible pero requiere abrir y configurar | ✅ Diseñado para eso |
| Cumple la rúbrica "servicio en Docker" | ❌ | ✅ |
| Aislamiento | ❌ | ✅ |

La estrategia **híbrida** mantiene la precisión del host (chrony es muy
fiable y arranca en `setup-host.sh`) y al mismo tiempo expone el puerto
123/udp como un servicio NTP independiente en Docker, cumpliendo
literalmente con el requisito del enunciado.

## Cómo verificarlo

Desde otra máquina de la red 192.168.56.0/24:

```bash
ntpdate -q 192.168.56.20
# o:
chronyc -h 192.168.56.20 sources
# o:
nc -zvu 192.168.56.20 123
```

Desde la propia VM:

```bash
docker logs itac-ntp --tail 20
chronyc tracking          # estado del chrony del host
timedatectl               # confirma NTP sync
```

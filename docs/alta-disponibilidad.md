# Alta disponibilidad

## 1. Lo que ya implementamos (prácticas básicas)

| Medida | Dónde |
|---|---|
| Healthchecks por contenedor | [docker-compose.yml](../docker/docker-compose.yml) |
| `restart: unless-stopped` en todos los servicios | docker-compose.yml |
| RAID 1 sobre los dos discos virtuales | [setup-raid-lvm.sh](../scripts/setup-raid-lvm.sh) |
| Backups diarios automáticos con rotación | [backup.sh](../scripts/backup.sh) + cron |
| Snapshots LVM opcionales antes del backup | Documentado en [raid-lvm.md](raid-lvm.md) |
| Monitoreo cada 5 min con alertas Prometheus | [alerts.yml](../monitoring/prometheus/rules/alerts.yml) |

### Demostraciones para el video

```bash
# Tolerancia a fallo de un contenedor
sudo docker stop itac-postgres
sleep 10
sudo docker ps | grep postgres   # debe estar arriba nuevamente

# Tolerancia a fallo de un disco RAID
sudo mdadm --fail /dev/md0 /dev/sdb
cat /proc/mdstat                  # array degraded, pero operativo
sudo mdadm --add  /dev/md0 /dev/sdb
watch cat /proc/mdstat            # reconstrucción
```

## 2. Diseño conceptual a 2 VMs (para la rúbrica)

Cuando la organización ITAC crezca, la arquitectura natural es replicar la VM
y poner un balanceador delante. Topología propuesta:

```
              Internet
                 │
       ┌─────────┴─────────┐
       │ HAProxy + keepalived
       │ VIP 192.168.56.100
       └─────────┬─────────┘
       active────┴────passive (failover ARP)
        │                   │
   ┌────┴────┐         ┌────┴────┐
   │ VM-A    │         │ VM-B    │
   │ nginx   │         │ nginx   │
   │ flask   │         │ flask   │
   │ postgres│ ◄─────► │ postgres │  (streaming replication)
   │ samba   │ ◄──rsync──► samba │
   │ exporters│         │ exporters│
   └─────────┘         └─────────┘
        ▲                   ▲
        │                   │
    Prometheus  ── HA via federation  ── Grafana
```

### Componentes

| Componente | Modo |
|---|---|
| HAProxy | activo-pasivo con keepalived (VIP `192.168.56.100`) |
| Nginx | corre en ambas VMs; HAProxy elige una |
| PostgreSQL | primario en VM-A, **streaming replication** a réplica en VM-B |
| Samba | rsync nocturno; en failover se monta el snapshot |
| Prometheus | uno por VM, ambos hacen scrape y federan al Grafana central |
| Grafana | corre en una VM con datasources de ambos Prometheus |

### RTO / RPO objetivos

| Falla | RPO (datos perdidos) | RTO (tiempo de recuperación) |
|---|---|---|
| Caída de un contenedor | 0 (sin pérdida) | ~10 s (restart automático) |
| Caída de un disco RAID | 0 | 0 (degradado pero operativo) |
| Caída de VM-A completa | ≤ tiempo desde último commit a la réplica (segundos) | ~5–10 s (failover VIP) |
| Pérdida de ambas VMs | ≤ 24 h (último backup nocturno) | minutos (restaurar en VM nueva) |

### Pasos para evolucionar a esta topología

1. Clonar la VM actual con VirtualBox → "Linked Clone".
2. Cambiar IP estática a 192.168.56.21 y hostname `itac-server-b`.
3. Instalar HAProxy y keepalived en ambas VMs:
   ```bash
   sudo apt install -y haproxy keepalived
   ```
4. Configurar streaming replication de PostgreSQL: cambiar `wal_level=replica`
   en VM-A y `pg_basebackup` desde VM-B.
5. Configurar `rsync` nocturno bidireccional para `/srv/itac/data/shares`.
6. Apuntar el dashboard de Grafana a los dos datasources federados.

## 3. Pruebas de recuperación

Lista de chequeo trimestral:

- [ ] Restaurar un backup de DB en un contenedor de prueba.
- [ ] Verificar que el array RAID reconstruye tras `--fail`.
- [ ] Comprobar que el dashboard sigue accesible al reiniciar la VM.
- [ ] Probar `make deploy` desde cero en una VM nueva clonada del snapshot
      `01-base-ubuntu`.
- [ ] Validar que las alertas de Prometheus disparan al detener un servicio.

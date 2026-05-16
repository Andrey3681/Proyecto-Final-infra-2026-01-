# Configuración de VirtualBox para la VM ITAC

Esta guía detalla la creación de la máquina virtual y los discos adicionales
necesarios para implementar RAID 1 + LVM. Se asume VirtualBox 7.x.

## 1. Especificaciones objetivo

| Recurso | Valor |
|---|---|
| Sistema operativo | Ubuntu Server 24.04 LTS |
| vCPU | 2 |
| RAM | 4096 MB (mínimo) — 6144 MB recomendado |
| Disco principal | 30 GB (VDI dinámico) — sistema operativo |
| Disco RAID 1 | 2 × 8 GB (VDI dinámico) — datos, backups, logs |
| Adaptador 1 | NAT (salida a internet) |
| Adaptador 2 | Host-Only (`vboxnet0`) para administración |

## 2. Crear la red Host-Only

> Solo si no existe ya.

1. Abrir VirtualBox → **Archivo → Herramientas → Network Manager**.
2. Pestaña **Host-only Networks** → **Create**.
3. Nombre: `vboxnet0`.
4. IPv4 address: `192.168.56.1` / máscara `255.255.255.0`.
5. **DHCP Server**: deshabilitado (vamos a usar IP estática).
6. Guardar.

## 3. Crear la máquina virtual

1. **Machine → New** (modo experto).
2. Nombre: `ITAC-Server`.
3. Tipo: **Linux**, Versión: **Ubuntu (64-bit)**.
4. Memoria: **4096 MB**.
5. Disco duro: **Create a virtual hard disk now** → Next.
6. Tipo: **VDI**.
7. Almacenamiento físico: **Dinámicamente asignado**.
8. Tamaño: **30 GB**.
9. Nombre del archivo: `itac-os.vdi`.
10. **Create**.

## 4. Crear los dos discos adicionales para RAID 1

1. Seleccionar la VM → **Settings → Storage**.
2. En el controlador **SATA**, clic en el icono **Add Hard Disk**.
3. **Create new disk** → VDI → Dynamically allocated → **8 GB** → nombre `itac-raid-1.vdi`.
4. Repetir el paso anterior para crear `itac-raid-2.vdi` de 8 GB.
5. El árbol debe quedar así:

   ```
   SATA Controller
     ├── itac-os.vdi      (30 GB)  → /dev/sda
     ├── itac-raid-1.vdi  (8 GB)   → /dev/sdb
     └── itac-raid-2.vdi  (8 GB)   → /dev/sdc
   ```

## 5. Configurar adaptadores de red

1. **Settings → Network**.
2. **Adapter 1**:
   - Habilitado.
   - Attached to: **NAT**.
   - Advanced → Promiscuous Mode: Deny.
3. **Adapter 2**:
   - Habilitado.
   - Attached to: **Host-only Adapter**.
   - Name: `vboxnet0`.
   - Cable Connected: Sí.

## 6. Montar ISO e instalar Ubuntu Server 24.04

1. **Settings → Storage** → controlador IDE/SATA → seleccionar el lector óptico vacío.
2. Click en el icono del disco → **Choose a disk file** → seleccionar el ISO de
   `ubuntu-24.04.x-live-server-amd64.iso`.
3. **Start** la VM.
4. Durante la instalación:
   - Idioma: English (o Español).
   - Layout: el de tu teclado.
   - **Important**: en "Guided storage configuration" seleccionar **Custom storage layout**
     o usar el por defecto pero **solo sobre `sda`**. Los discos `sdb` y `sdc` deben
     quedar **sin tocar** (los configurará el script `setup-raid-lvm.sh`).
   - Profile setup:
     - Your name: `Itac Admin`
     - Server name: `itac-server`
     - Username: `itacadmin`
     - Password: el que tú decidas (anótalo).
   - **Install OpenSSH server**: ✅ sí.
   - Featured snaps: ninguno.
5. Esperar que termine la instalación → **Reboot Now** → quitar el ISO.

## 7. Configurar IP estática en la interfaz Host-Only

Después del primer login (`itacadmin`):

```bash
ip a    # Verifica nombres de interfaces
```

Verás algo como:

- `enp0s3` → NAT (DHCP)
- `enp0s8` → Host-only (sin IP por ahora)

Crear/editar el archivo de netplan:

```bash
sudo nano /etc/netplan/50-cloud-init.yaml
```

Contenido sugerido (si tus interfaces tienen otro nombre, ajustar):

```yaml
network:
  version: 2
  renderer: networkd
  ethernets:
    enp0s3:
      dhcp4: true
    enp0s8:
      dhcp4: false
      addresses: [192.168.56.20/24]
```

Aplicar:

```bash
sudo chmod 600 /etc/netplan/50-cloud-init.yaml
sudo netplan apply
ip a show enp0s8     # Debe mostrar 192.168.56.20/24
```

Probar desde el host físico:

```bash
ping 192.168.56.20
ssh itacadmin@192.168.56.20
```

## 8. Verificar discos antes de configurar RAID

```bash
lsblk
```

Debes ver:

```
NAME    SIZE TYPE MOUNTPOINTS
sda      30G disk
├─sda1 ...      (particiones del sistema)
sdb       8G disk
sdc       8G disk
```

Si `sdb` y `sdc` no están vacíos, **detente** y consulta antes de continuar.

## 9. Clonar el repositorio en la VM

```bash
sudo apt update
sudo apt install -y git
sudo git clone <URL-del-repo> /opt/itac
sudo chown -R itacadmin:itacadmin /opt/itac
cd /opt/itac
```

## 10. Siguiente paso

```bash
cp .env.example .env
nano .env              # Cambiar todas las contraseñas
sudo bash scripts/setup-host.sh
```

Tras finalizar `setup-host.sh`, reiniciar la VM:

```bash
sudo reboot
```

Después del reinicio, ya puedes desplegar el stack:

```bash
cd /opt/itac
sudo bash scripts/deploy.sh
```

---

Continúa en [post-install-checks.md](post-install-checks.md) para verificar
que todo quedó operativo.

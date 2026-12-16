# 01 · Preparar el servidor Ubuntu

## Actualizar y dejar la base lista

```bash
sudo -i
apt update && apt upgrade -y
timedatectl set-timezone America/Argentina/Buenos_Aires
apt install -y openssh-server curl wget tcpdump snmp
systemctl enable --now ssh
ip a
```

Con `ip a` se confirma la IP (en este lab, `172.17.50.109`). Desde la PC: `ssh usuario@172.17.50.109`.

> Si da **timeout** (y no *connection refused*), el problema está en la red entre subredes, no en SSH. Ver la regla de forward en [11-troubleshooting.md](11-troubleshooting.md#habilitar-tráfico-entre-subredes-en-el-mikrotik-winbox).

## Ampliar el disco (LVM)

El instalador de Ubuntu suele crear el volumen lógico con solo la mitad del disco. Primero ver si hay espacio libre:

```bash
df -h /
lsblk
vgs        # columna VFree: espacio sin asignar
lvs
```

Si `VFree` muestra espacio, extender volumen y sistema de archivos de una vez:

```bash
lvextend -r -l +100%FREE /dev/mapper/ubuntu--vg-ubuntu--lv
df -h /
```

> Si `lvextend` no se encuentra (pasó en este lab), usar el subcomando directo:
> `lvm lvextend -r -l +100%FREE /dev/ubuntu-vg/ubuntu-lv`
> Si el `-r` falla, extender sin `-r` y luego `resize2fs /dev/mapper/ubuntu--vg-ubuntu--lv` (o `xfs_growfs /` si es XFS).

Si `VFree` es 0, el disco virtual es realmente chico: agrandarlo desde VMware y después:

```bash
growpart /dev/sda 3
pvresize /dev/sda3
lvextend -r -l +100%FREE /dev/mapper/ubuntu--vg-ubuntu--lv
```

Confirmar disco y número de partición con `lsblk` antes de ejecutar `growpart`.

**Siguiente:** [02 · Instalación de Wazuh](02-instalacion-wazuh.md)

# 02 · Wazuh 4.14 (instalación todo en uno)

## Instalación

```bash
cd /home/USUARIO
curl -sO https://packages.wazuh.com/4.14/wazuh-install.sh
bash ./wazuh-install.sh -a
```

Instala indexer, manager, Filebeat y dashboard (5 a 15 minutos). Al final muestra el usuario `admin` y su contraseña. Log completo: `/var/log/wazuh-install.log`.

> No interrumpir la instalación. Si queda trabada en *"Updating the internal users"* más de unos minutos, casi seguro el disco se llenó (ver abajo).

## Acceso al panel y contraseñas

- Abrir `https://IP-DEL-SERVIDOR` y aceptar el certificado autofirmado.
- Usuario `admin`. Para recuperar la contraseña:

```bash
cd /home/USUARIO
tar -O -xvf wazuh-install-files.tar wazuh-install-files/wazuh-passwords.txt
```

> `wazuh-install-files.tar` contiene certificados y **todas** las contraseñas. Guardarlo fuera del repo (ya está en `.gitignore`).

## Verificación de servicios

```bash
systemctl status wazuh-indexer wazuh-manager wazuh-dashboard filebeat --no-pager
ss -tlnp | grep -E ':443|:9200|:1514|:1515|:55000'
curl -k -u admin:TU_PASSWORD "https://localhost:9200/_cluster/health?pretty"
```

El cluster debe estar en `green` o `yellow` (con un solo nodo, `yellow` es normal).

## Problemas reales y cómo se resolvieron

### a) Instalación colgada y disco lleno

**Síntoma:** el instalador queda en *"Updating the internal users"*; en el log del indexer aparece `java.io.IOException: No space left on device`.

```bash
df -h /
du -xh / --max-depth=2 2>/dev/null | sort -rh | head -15
du -xh /var/ossec --max-depth=3 2>/dev/null | sort -rh | head -15
ls -lhS /var/ossec/tmp | head
```

`/var/ossec/tmp` ocupaba 11 GB por el feed de vulnerabilidades. Se borra con el manager detenido:

```bash
systemctl stop wazuh-manager
rm -f /var/ossec/tmp/vd_*.tar
df -h /
```

Después agrandar el disco ([01](01-preparar-servidor.md#ampliar-el-disco-lvm)) para que el manager pueda volver a descomprimir el feed.

### b) El indexer no arranca: `AccessDeniedException` en `/etc/wazuh-indexer/backup`

El directorio quedó con dueño `root` y permisos `600` porque la instalación se cortó:

```bash
ls -ld /etc/wazuh-indexer /etc/wazuh-indexer/backup
chown -R wazuh-indexer:wazuh-indexer /etc/wazuh-indexer/backup
chmod 750 /etc/wazuh-indexer/backup
chown -R wazuh-indexer:wazuh-indexer /var/lib/wazuh-indexer /var/log/wazuh-indexer
systemctl reset-failed wazuh-indexer
systemctl start wazuh-indexer
```

### c) Índices en solo lectura después de llenar el disco

Al superar el 95% de disco, el indexer marca los índices como solo lectura y no los libera solo. Con espacio libre (o usando [`scripts/wazuh-unlock-indices.sh`](../scripts/wazuh-unlock-indices.sh)):

```bash
curl -k -u admin:TU_PASSWORD -X PUT "https://localhost:9200/_all/_settings" \
  -H 'Content-Type: application/json' \
  -d '{"index.blocks.read_only_allow_delete": null}'
```

Debe responder `{"acknowledged":true}`. Luego, en orden:

```bash
systemctl start wazuh-manager
systemctl restart wazuh-dashboard
sleep 60
ss -tlnp | grep 443
```

> Si el estado queda inconsistente después de varios intentos, lo más limpio es reinstalar con el disco ya agrandado: `bash ./wazuh-install.sh -u` y luego `bash ./wazuh-install.sh -a`. El `-u` borra todo.

**Siguiente:** [03 · Zabbix 7.0 LTS](03-instalacion-zabbix.md)

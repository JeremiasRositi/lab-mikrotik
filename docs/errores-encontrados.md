# Lab-mikrotik
Lab hecho para practicar Mikrotik-Wazuh-Zabbix


# Errores encontrados y cómo se resolvieron
 
Registro de los problemas reales que aparecieron al armar el laboratorio con **Wazuh**, **Zabbix** y un router **MikroTik** (administrado con WinBox) sobre VMware. Cada entrada tiene el síntoma, la causa, la solución y qué aprendí.
 
> Las IP que aparecen son direcciones privadas de ejemplo del laboratorio:
> servidor `172.17.50.109`, MikroTik `172.17.50.107`.
 
## Índice
 
| # | Problema | Área |
|---|----------|------|
| 1 | La instalación de Wazuh se cuelga en "Updating the internal users" | Wazuh |
| 2 | El disco tiene espacio sin asignar y `lvextend` no se encuentra | Linux / LVM |
| 3 | El indexer no arranca: `AccessDeniedException` en `/etc/wazuh-indexer/backup` | Wazuh |
| 4 | Índices del indexer en solo lectura | Wazuh |
| 5 | El dashboard de Wazuh no abre el puerto 443 | Wazuh |
| 6 | Sin acceso al panel ni por SSH entre subredes (timeout) | Red |
| 7 | La consola de VMware no deja copiar y pegar | VMware |
| 8 | `/zabbix` devuelve `{"statusCode":401...}` | Zabbix |
| 9 | Apache de Zabbix compite con Wazuh por el puerto 443 | Zabbix |
| 10 | El asistente de Zabbix usa `root` como usuario de la base | Zabbix |
| 11 | No se puede entrar a Zabbix con `Admin` | Zabbix |
| 12 | El MikroTik casi no manda logs a Wazuh | MikroTik |
| 13 | La regla `PORTSCAN` genera demasiadas líneas | MikroTik |
| 14 | `bad command name backup-diario` en el scheduler | MikroTik |
| 15 | La VPN WireGuard no responde porque el MikroTik no es el gateway | MikroTik |
| 16 | IP pública, CGNAT y DDNS para la VPN | Red |
 
---
 
## 1. La instalación de Wazuh se cuelga en "Updating the internal users"
 
**Síntoma**
El instalador (`bash ./wazuh-install.sh -a`) avanza bien, pero se queda varios minutos en el último paso. En el estado del indexer aparece:
 
```
java.io.IOException: No space left on device
```
 
**Causa**
El disco de 24 GB se llenó. El módulo de detección de vulnerabilidades descomprimió el feed en `/var/ossec/tmp` y ese archivo temporal ocupó 11 GB.
 
**Cómo se diagnosticó**
 
```bash
df -h /
du -xh / --max-depth=2 2>/dev/null | sort -rh | head -15
du -xh /var/ossec --max-depth=3 2>/dev/null | sort -rh | head -15
ls -lhS /var/ossec/tmp | head
```
 
**Solución**
Con el manager detenido, borrar el archivo temporal y agrandar el disco (ver problema 2):
 
```bash
systemctl stop wazuh-manager
rm -f /var/ossec/tmp/vd_*.tar
df -h /
```
 
**Lección**
Wazuh todo en uno necesita bastante más disco que lo mínimo en un laboratorio: 50 GB es un valor cómodo. Los logs del indexer eran chicos, así que el problema no estaba en los logs sino en `/var/ossec/tmp`.
 
---
 
## 2. Espacio sin asignar en el disco y `lvextend` no se encuentra
 
**Síntoma**
`df -h /` mostraba 24 GB, pero `vgs` indicaba que quedaban 24 GB libres (`VFree`). Al correr `lvextend` apareció:
 
```
Command 'lvextend' not found, did you mean: command 'lvextend' from deb lvm2
```
 
**Causa**
El instalador de Ubuntu había creado el volumen lógico con solo la mitad del disco. Además, el enlace del comando `lvextend` no estaba disponible aunque `lvm2` figuraba instalado.
 
**Solución**
Llamar al subcomando a través de `lvm`:
 
```bash
vgs
lvs
lvm lvextend -r -l +100%FREE /dev/ubuntu-vg/ubuntu-lv
df -h /
```
 
Si el `-r` falla, extender el volumen sin `-r` y después `resize2fs /dev/mapper/ubuntu--vg-ubuntu--lv` (o `xfs_growfs /` si el sistema es XFS).
 
**Lección**
Antes de agrandar el disco desde VMware, revisar `vgs`: puede que el espacio ya exista y solo falte extender el volumen.
 
---
 
## 3. El indexer no arranca: `AccessDeniedException`
 
**Síntoma**
Con el disco ya liberado, `systemctl restart wazuh-indexer` falla. En el log:
 
```
AccessDeniedException: /etc/wazuh-indexer/backup
```
 
**Causa**
La carpeta `backup` quedó con dueño `root` y permisos `600` porque la instalación se cortó justo en el paso donde se usa. El usuario `wazuh-indexer` no podía leerla.
 
**Cómo se diagnosticó**
 
```bash
ls -ld /etc/wazuh-indexer /etc/wazuh-indexer/backup
```
 
**Solución**
 
```bash
chown -R wazuh-indexer:wazuh-indexer /etc/wazuh-indexer/backup
chmod 750 /etc/wazuh-indexer/backup
chown -R wazuh-indexer:wazuh-indexer /var/lib/wazuh-indexer /var/log/wazuh-indexer
systemctl reset-failed wazuh-indexer
systemctl start wazuh-indexer
```
 
**Lección**
Mirar el error real en `journalctl -u wazuh-indexer`. Un log viejo (un apagado limpio anterior) puede confundir si no se revisa la fecha y hora.
 
---
 
## 4. Índices del indexer en solo lectura
 
**Síntoma**
En el log del indexer: `flood stage disk watermark [95%] exceeded ... all indices on this node will be marked read-only`.
 
**Causa**
Cuando el disco supera el 95%, OpenSearch bloquea los índices y no los libera solo al recuperar espacio.
 
**Solución**
Con espacio libre y el indexer arriba:
 
```bash
curl -k -u admin:TU_PASSWORD -X PUT "https://localhost:9200/_all/_settings" \
  -H 'Content-Type: application/json' \
  -d '{"index.blocks.read_only_allow_delete": null}'
```
 
Tiene que responder `{"acknowledged":true}`.
 
**Lección**
Liberar espacio no alcanza: hay que quitar el bloqueo a mano.
 
---
 
## 5. El dashboard de Wazuh no abre el puerto 443
 
**Síntoma**
`systemctl status wazuh-dashboard` mostraba `active (running)` con pocos segundos de vida, pero `ss -tlnp | grep 443` no devolvía nada.
 
**Causa**
El dashboard tarda uno o dos minutos en abrir el puerto, y además depende del indexer. Con el indexer caído por el disco lleno, no terminaba de arrancar.
 
**Solución**
Arreglar primero el indexer (problemas 1 a 4) y levantar los servicios en orden:
 
```bash
systemctl restart wazuh-indexer
sleep 30
systemctl start wazuh-manager
systemctl restart wazuh-dashboard
sleep 60
ss -tlnp | grep 443
```
 
**Lección**
Si el tiempo de actividad del servicio sigue en "5s ago", se está reiniciando: hay que mirar los logs en vez de esperar.
 
---
 
## 6. Sin acceso al panel ni por SSH entre subredes
 
**Síntoma**
Desde la PC, `ssh` daba `Connection timed out` y `Test-NetConnection` fallaba en los puertos 22 y 443, tanto el ping como el TCP.
 
**Datos**
La PC estaba en `172.1.1.x` y la VM en `172.17.50.x`. En la VM, SSH escuchaba en `0.0.0.0:22` y `ufw` estaba inactivo.
 
**Causa**
Un **timeout** (y no "connection refused") indica que los paquetes se pierden en el camino. Como la VM y su servicio estaban bien, el problema era el enrutamiento o el firewall entre subredes.
 
**Solución**
Verificar que el tráfico entre ambas subredes esté permitido. Si el router las enruta, agregar reglas de `forward` (en WinBox: IP -> Firewall -> Filter Rules) que permitan la subred de administración hacia la del laboratorio y las respuestas `established, related`, ubicadas por encima de cualquier `drop`. Alternativas: usar un equipo en la misma VLAN o un túnel SSH.
 
**Lección**
Diferenciar "timeout" de "connection refused" ahorra tiempo: el primero apunta a la red, el segundo al servicio.
 
---
 
## 7. La consola de VMware no deja copiar y pegar
 
**Síntoma**
En la consola de texto de la VM no se veía el mouse y no se podían copiar comandos ni salidas.
 
**Solución**
Conectarse por SSH desde la PC, con una terminal normal:
 
```bash
ssh usuario@IP-DE-LA-VM
sudo -i
```
 
Para guardar una salida larga: `comando > salida.txt 2>&1` y leerla con `less salida.txt`.
 
---
 
## 8. `/zabbix` devuelve `{"statusCode":401,"error":"Unauthorized"}`
 
**Síntoma**
Al abrir `172.17.50.109/zabbix` el navegador mostraba un JSON de error `Authentication required`.
 
**Causa**
Ese JSON lo devuelve el **dashboard de Wazuh**, no Zabbix. El navegador completó la dirección con `https://` y fue al puerto 443, que es de Wazuh. Zabbix (Apache) escuchaba en el puerto 80.
 
**Solución**
Escribir el protocolo y el puerto completos: `http://IP/zabbix` o, ya con HTTPS, `https://IP:8443/zabbix`.
 
---
 
## 9. Apache de Zabbix compite con Wazuh por el puerto 443
 
**Causa**
Al activar SSL en Apache, el módulo quiere escuchar en el 443, que ya usa el dashboard de Wazuh.
 
**Solución**
Usar el puerto 8443 para Zabbix y comentar los `Listen 443` en `/etc/apache2/ports.conf`:
 
```apache
Listen 80
Listen 8443
 
<IfModule ssl_module>
    #Listen 443
</IfModule>
 
<IfModule mod_gnutls.c>
    #Listen 443
</IfModule>
```
 
Después, certificado autofirmado, un `VirtualHost *:8443` y, cuando funciona el HTTPS, comentar también `Listen 80`.
 
```bash
apache2ctl configtest
systemctl restart apache2
ss -tlnp | grep -E ':80|:443|:8443'
```
 
El aviso `AH00558 ... ServerName` es inofensivo.
 
---
 
## 10. El asistente de Zabbix usa `root` como usuario de la base
 
**Síntoma**
En el paso "Configurar la conexión de BD", el campo **Usuario** venía con `root`.
 
**Solución**
Cambiarlo por el usuario que se creó para Zabbix (`zabbix`) y usar su contraseña. La misma contraseña tiene que estar en `DBPassword` de `/etc/zabbix/zabbix_server.conf`. Para comprobar que el esquema se importó:
 
```bash
mysql -uzabbix -p zabbix -e "show tables;" | head
```
 
---
 
## 11. No se puede entrar a Zabbix con `Admin`
 
**Síntoma**
"Nombre de usuario o contraseña incorrectos o la cuenta está bloqueada temporalmente."
 
**Causa**
Usuario mal escrito (es `Admin`, con A mayúscula) o cuenta bloqueada por varios intentos fallidos (se libera sola en unos 30 segundos).
 
**Solución**
Esperar y reintentar con `Admin` / `zabbix`. Si no entra, resetear la contraseña desde la base de datos:
 
```bash
HASH=$(htpasswd -bnBC 10 "" 'TU_NUEVA_PASSWORD' | tr -d ':\n')
mysql -uroot zabbix -e \
  "update users set passwd='${HASH}', attempt_failed=0 where username='Admin';"
mysql -uroot zabbix -e "select userid, username from users;"
```
 
Cambiar la contraseña por defecto apenas se entra.
 
---
 
## 12. El MikroTik casi no manda logs a Wazuh
 
**Síntoma**
Con una acción de logging hacia Wazuh, llegaban muy pocos mensajes.
 
**Causa**
En RouterOS, una regla de logging con varios topics juntos (`system,account,firewall`) solo matchea los mensajes que tienen **todos** esos topics a la vez.
 
**Solución (WinBox)**
Crear **una regla por topic**: System -> Logging -> pestaña Rules -> `+`, con Topics `system`, `account`, `firewall`, `critical`, `error` y `warning`, todas con la acción `wazuh` (tipo `remote`, puerto 514).
 
En Wazuh, habilitar el receptor de syslog con `<allowed-ips>` del router y agregar reglas locales (IDs 100100 en adelante) para que los eventos generen alertas. Para probar una línea antes de reiniciar:
 
```bash
/var/ossec/bin/wazuh-logtest
```
 
**Lección**
Que los logs lleguen no significa que haya alertas: sin decoder o regla para RouterOS quedan solo en `archives`.
 
---
 
## 13. La regla `PORTSCAN` genera demasiadas líneas
 
**Síntoma**
Un solo `nmap` produjo decenas de líneas `PORTSCAN` seguidas en el Log del router.
 
**Solución (WinBox)**
En la regla de firewall (pestaña Extra, sección Limit) poner un límite de 5 por minuto con burst 5. Así se registra lo suficiente para que Wazuh lo vea, sin inundar el log ni el disco.
 
**Lección**
Con syslog y `logall` activado, el volumen de logs puede volver a llenar el disco. Activar `logall` solo para probar.
 
---
 
## 14. `bad command name backup-diario` en el scheduler
 
**Síntoma**
En el Log del MikroTik:
 
```
(scheduler:backup-diario) bad command name backup-diario. (line 1 column 1)
```
 
**Causa**
El campo **On Event** del scheduler espera un comando, no el nombre de un script. Había quedado escrito solo `backup-diario`.
 
**Solución (WinBox)**
System -> Scheduler -> abrir `backup-diario` -> **On Event**:
 
```
/system script run backup-diario
```
 
Para probar sin esperar: System -> Scripts -> seleccionar el script -> **Run Script**, y verificar en Files que aparece el `.backup`. Alternativa más simple: poner directamente `/system backup save name=backup-auto` en On Event.
 
---
 
## 15. La VPN WireGuard no responde porque el MikroTik no es el gateway
 
**Síntoma / contexto**
El MikroTik recibía su IP por DHCP (la dirección aparecía con la marca `D` en IP -> Addresses), o sea que era un cliente más de la subred y no su gateway. Quien se conecta por la VPN usa una IP del túnel (`10.99.0.x`); la VM le respondía al gateway real y la respuesta se perdía.
 
**Solución (WinBox)**
Enmascarar el tráfico de la VPN en el MikroTik, así la VM le responde al router:
 
1. IP -> Firewall -> pestaña **NAT** -> `+`.
2. General: Chain `srcnat`, Src. Address `10.99.0.0/24`, Out. Interface la interfaz de la dirección de la subred (en este caso `ether1` o la que muestre IP -> Addresses; no `lo` ni `wg-lab`).
3. Action: `masquerade`.
 
Además, la regla `forward` con In. Interface `wg-lab` tiene que estar por encima de cualquier `drop`.
 
**Consecuencia**
En los logs de Wazuh y Zabbix el tráfico de la VPN aparece con la IP del router y no con la del cliente.
 
**Lección**
Conviene reservar la IP del MikroTik en el DHCP del otro router: de ella dependen SNMP, syslog y el reenvío de puertos.
 
---
 
## 16. IP pública, CGNAT y DDNS para la VPN
 
**Contexto**
Para conectar desde afuera, el cliente necesita el `Endpoint` (IP pública o nombre) y el puerto UDP `13231` redirigido hacia el MikroTik.
 
**Puntos a verificar**
 
- **CGNAT:** comparar la IP que ve el navegador con la IP de WAN del router del proveedor. Si difieren, o la de WAN es privada o del rango `100.64.0.0/10`, hay CGNAT y no se pueden abrir puertos.
- **Reenvío de puertos:** en el router del proveedor, UDP 13231 hacia la IP del MikroTik.
- **IP -> Cloud (DDNS):** los campos **DNS Name** y **Public Address** no se escriben: se completan solos después de **Apply** y **Force Update**, cuando el router llega a internet. Dejar destildado **Use Local Address**.
- **CHR gratuita:** en una CHR con licencia Free los servicios de IP -> Cloud no están disponibles, así que no sirve el DDNS de MikroTik.
- **Prueba:** hacerla desde afuera de la red (por ejemplo, datos móviles). Si el peer muestra `latest handshake`, la VPN conectó.
 
---
 
## Errores menores
 
- **Typo en un comando:** `journalctl --vacum-size=100M` (falta una "u"). El comando correcto es `--vacuum-size`. Además, el vacuum liberó 0 B porque el espacio no estaba en el journal.
- **Pantalla cortada con `head`:** un `systemctl status ... | head -20` cortó la salida antes de mostrar el servicio que interesaba (`zabbix-server`). Conviene filtrar por servicio.
- **`ss | grep 443` sin resultado:** no siempre es un error; puede ser que el servicio todavía esté arrancando.
 
---
 
## Lecciones generales
 
1. **Mirar el disco primero** (`df -h /` y `du`) cuando algo falla sin motivo claro.
2. **Leer el error real** en el log del servicio y revisar la hora de cada línea.
3. **Diferenciar el tipo de fallo de red:** timeout apunta a la red o al firewall, "refused" al servicio.
4. **No mezclar puertos:** si dos servicios usan HTTPS en la misma VM, asignar puertos distintos y comprobarlo con `ss -tlnp`.
5. **Sacar una snapshot** antes de cada cambio grande y **probar con Safe Mode** al tocar el firewall del router.
6. **No subir secretos** al repositorio: contraseñas, tokens, claves, `wazuh-passwords.txt`, IP públicas ni backups del router.
7. **Dimensionar el laboratorio:** 50 GB de disco y 6 a 8 GB de RAM para Wazuh y Zabbix en la misma VM.

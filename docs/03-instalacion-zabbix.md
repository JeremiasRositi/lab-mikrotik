# 03 · Zabbix 7.0 LTS (Apache + MariaDB, HTTPS en el 8443)

> Se usa la rama **7.0 LTS**. Si la URL del repositorio da 404, copiala desde la página de descargas de zabbix.com (Ubuntu 24.04, Server, MySQL, Apache).

## Repositorio y paquetes

```bash
sudo -i
. /etc/os-release
URL=https://repo.zabbix.com/zabbix/7.0/ubuntu/pool/main/z/zabbix-release
wget "$URL/zabbix-release_latest_7.0+ubuntu${VERSION_ID}_all.deb"
dpkg -i "zabbix-release_latest_7.0+ubuntu${VERSION_ID}_all.deb"
apt update
apt install -y zabbix-server-mysql zabbix-frontend-php zabbix-apache-conf \
  zabbix-sql-scripts zabbix-agent2 mariadb-server
```

## Base de datos

```bash
mysql -uroot
```

```sql
create database zabbix character set utf8mb4 collate utf8mb4_bin;
create user 'zabbix'@'localhost' identified by 'TU_PASSWORD_SEGURA';
grant all privileges on zabbix.* to 'zabbix'@'localhost';
set global log_bin_trust_function_creators = 1;
quit;
```

Importar el esquema (pide la contraseña del usuario `zabbix`):

```bash
zcat /usr/share/zabbix-sql-scripts/mysql/server.sql.gz | \
  mysql --default-character-set=utf8mb4 -uzabbix -p zabbix
mysql -uroot -e "set global log_bin_trust_function_creators = 0;"
```

> Si el archivo no está en esa ruta: `dpkg -L zabbix-sql-scripts | grep server.sql`.
> Comprobar: `mysql -uzabbix -p zabbix -e "show tables;" | head`.

## Configurar y arrancar

En `/etc/zabbix/zabbix_server.conf`:

```ini
DBPassword=TU_PASSWORD_SEGURA
```

```bash
systemctl restart zabbix-server zabbix-agent2 apache2
systemctl enable zabbix-server zabbix-agent2 apache2
systemctl status zabbix-server --no-pager
tail -n 20 /var/log/zabbix/zabbix_server.log
```

## Asistente web

Abrir `http://IP-DEL-SERVIDOR/zabbix` (al principio por HTTP en el 80).

| Pantalla | Valor |
|---|---|
| Requisitos previos | Todo en OK |
| Tipo de base de datos | MySQL (sirve para MariaDB) |
| Servidor / puerto | `localhost` / `0` |
| Nombre de la base | `zabbix` |
| Usuario | `zabbix` (no `root`) |
| Contraseña | La creada antes |
| Ajustes | Zona horaria `America/Argentina/Buenos_Aires` |

Login inicial: `Admin` / `zabbix`. **Cambiarla enseguida** en *Users → Users → Admin*.

> Si al abrir `/zabbix` aparece `{"statusCode":401,"error":"Unauthorized"...}`, estás llegando al panel de **Wazuh** (443). Escribí protocolo y puerto completos: `http://IP/zabbix` o, con HTTPS, `https://IP:8443/zabbix`.

## Resetear la contraseña de Admin

El bloqueo por intentos fallidos se libera solo en ~30 s. Para forzar una contraseña nueva usar [`scripts/reset-zabbix-admin.sh`](../scripts/reset-zabbix-admin.sh) o:

```bash
HASH=$(htpasswd -bnBC 10 "" 'TU_NUEVA_PASSWORD' | tr -d ':\n')
mysql -uroot zabbix -e \
  "update users set passwd='${HASH}', attempt_failed=0 where username='Admin';"
```

## HTTPS en el puerto 8443 (y cerrar el 80)

Wazuh ya usa el 443, así que Zabbix va por el 8443 con certificado autofirmado.

```bash
a2enmod ssl
mkdir -p /etc/ssl/zabbix
openssl req -x509 -nodes -days 825 -newkey rsa:2048 \
  -keyout /etc/ssl/zabbix/zabbix.key -out /etc/ssl/zabbix/zabbix.crt \
  -subj "/CN=zabbix" -addext "subjectAltName=IP:172.17.50.109"
chgrp www-data /etc/ssl/zabbix/zabbix.key
chmod 640 /etc/ssl/zabbix/zabbix.key
```

Copiar los archivos de [`config/apache/`](../config/apache/):

```bash
cp config/apache/ports.conf /etc/apache2/ports.conf
cp config/apache/zabbix-ssl.conf /etc/apache2/sites-available/zabbix-ssl.conf
a2ensite zabbix-ssl
apache2ctl configtest
systemctl restart apache2
ss -tlnp | grep -E ':80|:443|:8443'
```

Tiene que verse `node` (Wazuh) en el 443 y Apache en el 80 y el 8443. Probar `https://172.17.50.109:8443/zabbix`.

Cuando funcione, **cerrar el HTTP** comentando `Listen 80` en `ports.conf`:

```bash
sed -i 's/^Listen 80$/#Listen 80/' /etc/apache2/ports.conf
apache2ctl configtest && systemctl restart apache2
ss -tlnp | grep -E ':80|:8443'
```

> El aviso `AH00558: Could not reliably determine the server's fully qualified domain name` es inofensivo.

## Configuración inicial dentro de Zabbix

- Idioma español y zona horaria Buenos Aires.
- *Data collection → Hosts*: "Zabbix server" con el icono **ZBX en verde** (si está rojo: `/var/log/zabbix/zabbix_agent2.log`).
- *Monitoring → Latest data*: CPU, memoria y disco entrando.
- Snapshot en VMware.

**Siguiente:** [04 · MikroTik con WinBox](04-mikrotik-winbox.md)

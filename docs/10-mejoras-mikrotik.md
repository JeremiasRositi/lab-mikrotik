# 10 · Mejoras en MikroTik y red (WinBox)

> ⚠️ Todo con **Safe Mode** activado y una sesión de WinBox abierta que no cierres hasta probar.

## Bloqueo automático de quien escanea

En vez de solo registrar el escaneo, el router lista al atacante y descarta su tráfico 10 minutos.

**Regla 1 – detectar y listar**

1. **IP → Firewall → Filter Rules**: deshabilitar la regla `PORTSCAN` anterior (o editarla).
2. General: Chain `input`, Protocol `6 (tcp)`. En Src. Address tildar **!** y poner `172.17.50.106` (tu PC, para no bloquearte).
3. Extra → PSD: `21`, `00:00:03`, `3`, `1`. Sin límite de tasa.
4. Action: `add src to address list`, Address List `scanners`, Timeout `00:10:00`.
5. Tildar **Log**, Log Prefix `PORTSCAN` → OK.

**Regla 2 – descartar a los listados**

1. **+**: Chain `input`, Src. Address List `scanners`, Action `drop` → OK.
2. Arrastrarla a la **primera posición**.

> Si te bloqueás: **IP → Firewall → Address Lists** → seleccionar la entrada de `scanners` → **Remove**.

## Honeypot: puerto trampa

Puertos señuelo que nadie legítimo usa (Telnet 23, RDP 3389).

1. **+**: Chain `input`, Protocol `6 (tcp)`, Dst. Port `23,3389`.
2. Action: `add src to address list`, Address List `honeypot`, Timeout `1d 00:00:00`.
3. Tildar **Log**, Log Prefix `HONEYPOT`, Comment `Puerto trampa` → OK.
4. **+**: Chain `input`, Src. Address List `honeypot`, Action `drop` → OK.
5. Arrastrar el `drop` por encima de la detección.

La regla Wazuh **100104** convierte esa línea en alerta. Prueba: `nc -vz 172.17.50.107 23` desde otro equipo.

**Orden final sugerido de la cadena input**

| Pos. | Regla |
|---|---|
| 1 | drop, Src. Address List `scanners` |
| 2 | drop, Src. Address List `honeypot` |
| 3 | add src to address list `scanners` (PSD, log `PORTSCAN`) |
| 4 | add src to address list `honeypot` (23, 3389, log `HONEYPOT`) |
| 5 | accept UDP 161 desde 172.17.50.109 (SNMP) |
| 6+ | Reglas existentes (established/related, drops, etc.) |

## Hardening del router

1. **System → Packages → Check For Updates** → Download&Install si hay versión nueva.
2. **System → Users → +**: usuario nuevo, Group `full`, contraseña larga. Probar en otra sesión de WinBox; recién ahí **deshabilitar `admin`**.
3. **IP → Services**: deshabilitar `telnet`, `ftp`, `www`, `www-ssl`, `api`, `api-ssl`. En `winbox` y `ssh` poner **Available From** `172.17.50.0/24`.
4. **Tools → MAC Server**: Allowed Interface List `none` (y lo mismo en **MAC WinBox Server**).
5. **IP → Neighbors → Discovery Settings**: Discover Interface List `none`.
6. **IP → SSH**: tildar **Strong Crypto**.

> Con MAC-server y discovery deshabilitados, WinBox ya no encuentra el router por *Neighbors*: conectate por IP.

## VPN con WireGuard

Administrar el lab sin exponer los paneles. Requiere IP pública (con CGNAT no funciona directamente).

**En el router**

1. **WireGuard → WireGuard → +**: Name `wg-lab`, Listen Port `13231`. Anotar la **Public Key**.
2. **IP → Addresses → +**: `10.99.0.1/24`, Interface `wg-lab`.
3. **WireGuard → Peers → +**: Interface `wg-lab`, Public Key del cliente, Allowed Address `10.99.0.2/32`.
4. **IP → Firewall → +**: Chain `input`, UDP, Dst. Port `13231`, `accept`, Comment `WireGuard`.
5. **+**: Chain `forward`, In. Interface `wg-lab`, `accept`, Comment `WireGuard hacia la LAN`.
6. Arrastrar ambas por encima de cualquier `drop`.

**Cliente:** [`config/wireguard/wg-lab-client.conf.example`](../config/wireguard/wg-lab-client.conf.example). El MikroTik debe ser el gateway de `172.17.50.0/24` para que las respuestas vuelvan por el túnel.

## Backups de la configuración

**Manual** (antes de cada cambio grande): **Files → Backup** → nombre (ej. `antes-de-cambios`) y contraseña opcional → **Backup**. Descargar el `.backup` arrastrándolo a la PC.

**Automático diario**

1. **System → Scripts → +**: Name `backup-diario`, Policy `ftp`, `read`, `write`, `policy`, `test`. Source:
   ```
   /system backup save name=backup-auto
   ```
2. **System → Scheduler → +**: Name `backup-diario`, Start Time `03:00:00`, Interval `1d 00:00:00`, On Event:
   ```
   /system script run backup-diario
   ```
   Mismas policies → OK.

> **Corrección.** Si en Log aparece `bad command name backup-diario`, en On Event quedó solo el nombre del script. Tiene que decir `/system script run backup-diario`. Para probar sin esperar: **System → Scripts** → **Run Script**.

> ⚠️ El `.backup` contiene contraseñas y claves. **No subirlo al repo** (`*.backup` está en `.gitignore`).

## Traffic Flow (quién habla con quién)

**Router:** **IP → Traffic Flow**: Enabled, Interfaces `all` → Apply. **Targets → +**: Dst. Address `172.17.50.109`, Port `2055`, Version `9`.

**Servidor:**

```bash
apt install -y nfdump
mkdir -p /var/cache/nfdump
nfcapd -w -D -p 2055 -l /var/cache/nfdump
nfdump -R /var/cache/nfdump -s ip/bytes -n 10
```

Tráfico en vivo desde WinBox: **Tools → Torch**.

## Grafana con el plugin de Zabbix

```bash
apt install -y apt-transport-https software-properties-common wget gpg
mkdir -p /etc/apt/keyrings
wget -q -O - https://apt.grafana.com/gpg.key | gpg --dearmor > /etc/apt/keyrings/grafana.gpg
echo "deb [signed-by=/etc/apt/keyrings/grafana.gpg] https://apt.grafana.com stable main" \
  > /etc/apt/sources.list.d/grafana.list
apt update && apt install -y grafana
grafana-cli plugins install alexanderzobnin-zabbix-app
systemctl enable --now grafana-server
systemctl restart grafana-server
```

1. `http://IP-DEL-SERVIDOR:3000` (admin / admin, pide cambiarla).
2. *Administration → Plugins* → Zabbix → **Enable**.
3. *Connections → Data sources → Add → Zabbix*: URL `https://172.17.50.109:8443/zabbix/api_jsonrpc.php`.
4. Usuario de Zabbix **de solo lectura** (no Admin) y **Skip TLS certificate validation**.
5. Importar los dashboards de ejemplo o armar los propios.

> Grafana suma consumo de RAM: subile memoria a la VM antes si está justa.

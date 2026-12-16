# 08 · Mejoras en Zabbix

## Alertas por Telegram

1. En Telegram, hablar con `@BotFather`, enviar `/newbot` y guardar el **token**.
2. Escribirle cualquier mensaje al bot nuevo y obtener el **chat id** (buscar `"chat":{"id":NUMERO`):
   ```bash
   curl https://api.telegram.org/botTU_TOKEN/getUpdates
   ```
3. *Alerts → Media types → Telegram*: pegar el token en el parámetro **Token** y habilitar.
4. **Test**: chat id en **To** y mandar un mensaje de prueba.
5. *Users → Users → Admin → Media → Add*: Type Telegram, Send to = chat id.
6. *Alerts → Actions → Trigger actions → Create action*: nombre `Problemas a Telegram`, condición *Trigger severity >= Warning*.
7. **Operations**: mensaje al usuario Admin por Telegram. **Recovery operations**: notificar a todos los involucrados.

> El servidor necesita salida a `api.telegram.org`: `curl -I https://api.telegram.org`.

## Triggers propios

*Data collection → Hosts → (host) → Triggers → Create trigger*. Lista también en [`config/zabbix/triggers.md`](../config/zabbix/triggers.md).

| Objetivo | Expresión | Severidad |
|---|---|---|
| Disco `/` casi lleno | `last(/Zabbix server/vfs.fs.size[/,pused])>85` | High |
| CPU alta sostenida | `avg(/Zabbix server/system.cpu.util,5m)>80` | Warning |
| Puerto 443 caído | `last(/Zabbix server/net.tcp.service[tcp,172.17.50.109,443])=0` | High |

> Un trigger de disco al 85% hubiera avisado antes del problema real de este laboratorio. Es el primero que conviene tener.

## Chequeo de servicios y escenarios web

- **Simple check**: *Items → Create item* · Type `Simple check` · Key `net.tcp.service[tcp,172.17.50.109,443]` · Numeric (unsigned) · intervalo `1m`. Devuelve 1 si responde, 0 si no.
- **Escenario web**: *Web → Create web scenario* · nombre `Panel Wazuh` · paso con URL `https://172.17.50.109/` y código requerido `200`. En *Authentication* destildar **SSL verify peer** y **SSL verify host** (certificado autofirmado).

## Descubrimiento automático

1. *Data collection → Discovery → Create discovery rule*: rango `172.17.50.100-120`, intervalo `1h`, chequeo ICMP ping.
2. *Alerts → Actions → Discovery actions → Create action*: condición *Discovery status = Up*.
3. Operaciones: *Add host*, *Add to host groups*, *Link template* (`Linux by Zabbix agent`).

## Vigilar los servicios de Wazuh

En el host "Zabbix server":

1. *Items → Create item*: Type `Zabbix agent` · Key `systemd.unit.info["wazuh-manager.service",ActiveState]` · Type of information `Text`.
2. Repetir para `wazuh-indexer.service` y `wazuh-dashboard.service`.
3. Trigger:
   ```
   last(/Zabbix server/systemd.unit.info["wazuh-manager.service",ActiveState])<>"active"
   ```

## Dashboards y mapas

- *Dashboards → Create dashboard*: widgets *Problems*, *Host availability*, *Top hosts* y un *Graph* de CPU o tráfico.
- *Monitoring → Maps → Create map*: MikroTik, servidor y víctima unidos con links y triggers asociados.
- Capturas a [`img/`](../img/).

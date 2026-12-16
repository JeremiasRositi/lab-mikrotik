# 04 · MikroTik: configuración base con WinBox

Todo lo del router se hace desde **WinBox** (menú de la izquierda), sin terminal. Los nombres corresponden a **RouterOS 7**.

> ⚠️ Antes de tocar firewall o servicios, activá **Safe Mode** (barra superior). Si un cambio te deja sin acceso, RouterOS revierte al cortarse la conexión. Cuando confirmes que todo anda, desactivalo para que los cambios queden guardados.

## Cómo se trabaja en WinBox

- **+** (o New) crea; **Apply** aplica y deja abierta la ventana; **OK** aplica y cierra.
- Tilde / cruz habilitan o deshabilitan; **Remove** borra.
- Las reglas de firewall nuevas van **al final**. Se evalúan de arriba hacia abajo: las que deben ir antes de un `drop` se **arrastran hacia arriba**.
- El casillero **!** niega la condición.
- Los mensajes del router se ven en **Log**.

## 1. SNMP (para Zabbix)

**Habilitar SNMP y la comunidad**

1. **IP → SNMP**: tildar **Enabled** → Apply.
2. **Communities** → doble clic en `public`.
3. Name: `labsnmp` · Addresses: `172.17.50.109/32`.
4. **Read Access** tildado, **Write Access** destildado → OK.

**Permitir SNMP en el firewall** (solo si hay `drop` en la cadena input)

1. **IP → Firewall → Filter Rules → +**
2. General: Chain `input`, Protocol `17 (udp)`, Src. Address `172.17.50.109`, Dst. Port `161`.
3. Action: `accept`. Comment: `SNMP desde Zabbix` → OK.
4. Arrastrar la regla por encima de cualquier `drop` de input.

> SNMP v2c manda la comunidad en texto plano. Alcanza para un lab; en producción, SNMPv3.

## 2. Logs hacia Wazuh (syslog)

**Acción de logging**

1. **System → Logging → Actions → +**
2. Name `wazuh` · Type `remote`.
3. Remote Address `172.17.50.109` · Remote Port `514` · Src. Address `172.17.50.107` → OK.

**Reglas de logging: una por topic**

> **Corrección importante.** Una regla con varios topics juntos (`system,account,firewall`) solo matchea mensajes que tienen **todos** esos topics a la vez, así que casi no envía nada. Hay que crear **una regla por topic**.

**System → Logging → Rules → +** (seis veces):

| # | Topics | Action |
|---|---|---|
| 1 | system | wazuh |
| 2 | account | wazuh |
| 3 | firewall | wazuh |
| 4 | critical | wazuh |
| 5 | error | wazuh |
| 6 | warning | wazuh |

## 3. Detección de escaneo de puertos (PSD)

1. **IP → Firewall → Filter Rules → +**
2. General: Chain `input`, Protocol `6 (tcp)`.
3. Extra → **PSD**: Weight Threshold `21`, Delay Threshold `00:00:03`, Low Port Weight `3`, High Port Weight `1`.
4. Extra → **Limit**: Rate `5/min`, Burst `5`, Mode `packet` (evita inundar el log).
5. Action: `log`, Log Prefix `PORTSCAN` (dejar destildado el casillero Log, si no duplica líneas).
6. Comment `Deteccion de escaneo` → OK, y arrastrarla por encima de cualquier `drop` de input.

> En **input** detecta escaneos al propio router (`nmap -sS 172.17.50.107`). Para escaneos a otros equipos que pasan por el router, crear la misma regla con Chain **forward**.

**Prueba:** `nmap -sS -p 1-1000 172.17.50.107` → en **Log** aparecen líneas `PORTSCAN`.

Resumen y capturas de la configuración final: [config/mikrotik/](../config/mikrotik/README.md).

**Siguiente:** [05 · Integraciones](05-integraciones.md)

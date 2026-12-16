# Configuración del MikroTik (WinBox)

El router se administra solo con **WinBox** (RouterOS 7). Este archivo resume la configuración final; el paso a paso está en [docs/04](../../docs/04-mikrotik-winbox.md) y [docs/10](../../docs/10-mejoras-mikrotik.md).

## Resumen

| Menú de WinBox | Configuración |
|---|---|
| IP → SNMP | Enabled · comunidad `labsnmp` · Addresses `172.17.50.109/32` · solo lectura |
| System → Logging → Actions | `wazuh`: remote → `172.17.50.109:514`, src `172.17.50.107` |
| System → Logging → Rules | Una regla por topic → `wazuh`: system, account, firewall, critical, error, warning |
| IP → Firewall → Filter Rules | Ver tabla de orden abajo |
| IP → Firewall → Address Lists | `scanners` (10 min), `honeypot` (1 día), `wazuh_block` (1 h, la llena Wazuh) |
| System → Users | Usuario propio (full), `admin` deshabilitado, `wazuhbot` con clave SSH |
| IP → Services | Solo `winbox` y `ssh`, Available From `172.17.50.0/24` |
| Tools → MAC Server / Neighbors | Interface List `none` |
| IP → SSH | Strong Crypto |
| System → Scheduler | `backup-diario` 03:00 → `/system script run backup-diario` |
| IP → Traffic Flow | Target `172.17.50.109:2055` v9 (opcional) |

## Orden de reglas de la cadena input

| Pos. | Regla | Comment |
|---|---|---|
| 1 | drop · Src. Address List `wazuh_block` | Bloqueo por Wazuh |
| 2 | drop · Src. Address List `scanners` | |
| 3 | drop · Src. Address List `honeypot` | |
| 4 | add src to address list `scanners` · PSD 21/3s/3/1 · log `PORTSCAN` · src `!172.17.50.106` | Deteccion de escaneo |
| 5 | add src to address list `honeypot` · tcp 23,3389 · log `HONEYPOT` | Puerto trampa |
| 6 | accept · udp 161 desde `172.17.50.109` | SNMP desde Zabbix |
| 7 | accept · udp 13231 | WireGuard |
| 8+ | established/related, drops existentes | |

En **forward**: drop `wazuh_block` arriba de todo y accept de `wg-lab`.

## Capturas

Guardar en [`capturas/`](capturas/) (tapar contraseñas, claves e IP públicas):

- `01-snmp-community.png`
- `02-logging-actions.png`
- `03-logging-rules.png`
- `04-filter-rules.png`
- `05-address-lists.png`
- `06-services.png`
- `07-log-portscan.png`

> No subir `.backup` ni exports con contraseñas.

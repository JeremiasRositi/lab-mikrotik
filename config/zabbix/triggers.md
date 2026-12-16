# Triggers e items propios de Zabbix

## Triggers

| Objetivo | Expresión | Severidad |
|---|---|---|
| Disco `/` casi lleno | `last(/Zabbix server/vfs.fs.size[/,pused])>85` | High |
| CPU alta sostenida | `avg(/Zabbix server/system.cpu.util,5m)>80` | Warning |
| Puerto 443 (Wazuh) caído | `last(/Zabbix server/net.tcp.service[tcp,172.17.50.109,443])=0` | High |
| wazuh-manager caído | `last(/Zabbix server/systemd.unit.info["wazuh-manager.service",ActiveState])<>"active"` | High |
| wazuh-indexer caído | `last(/Zabbix server/systemd.unit.info["wazuh-indexer.service",ActiveState])<>"active"` | High |
| wazuh-dashboard caído | `last(/Zabbix server/systemd.unit.info["wazuh-dashboard.service",ActiveState])<>"active"` | Average |

## Items

| Nombre | Tipo | Key | Tipo de dato |
|---|---|---|---|
| Wazuh dashboard 443 | Simple check | `net.tcp.service[tcp,172.17.50.109,443]` | Numeric (unsigned) |
| Estado wazuh-manager | Zabbix agent | `systemd.unit.info["wazuh-manager.service",ActiveState]` | Text |
| Estado wazuh-indexer | Zabbix agent | `systemd.unit.info["wazuh-indexer.service",ActiveState]` | Text |
| Estado wazuh-dashboard | Zabbix agent | `systemd.unit.info["wazuh-dashboard.service",ActiveState]` | Text |

## Escenario web

- Nombre: `Panel Wazuh` · URL `https://172.17.50.109/` · código requerido `200`
- Authentication: destildar *SSL verify peer* y *SSL verify host*

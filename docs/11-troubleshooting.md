# 11 · Problemas frecuentes y soluciones

| Síntoma | Causa probable | Solución |
|---|---|---|
| Instalación de Wazuh colgada en *"Updating the internal users"* | Disco lleno (`/var/ossec/tmp` con el feed de vulnerabilidades) | Liberar `/var/ossec/tmp` y agrandar disco ([01](01-preparar-servidor.md), [02](02-instalacion-wazuh.md#a-instalación-colgada-y-disco-lleno)) |
| Indexer no arranca: `AccessDeniedException` | `/etc/wazuh-indexer/backup` con dueño root | `chown -R wazuh-indexer:wazuh-indexer` y `chmod 750` ([02](02-instalacion-wazuh.md#b-el-indexer-no-arranca-accessdeniedexception-en-etcwazuh-indexerbackup)) |
| El dashboard no abre el 443 | Indexer caído o dashboard recién reiniciado | Esperar 1–2 min; `ss -tlnp \| grep 443`; logs del indexer |
| Índices en solo lectura | Disco > 95% | `scripts/wazuh-unlock-indices.sh` ([02](02-instalacion-wazuh.md#c-índices-en-solo-lectura-después-de-llenar-el-disco)) |
| `lvextend: command not found` | Falta el enlace en lvm2 | `lvm lvextend -r -l +100%FREE /dev/ubuntu-vg/ubuntu-lv` |
| SSH o panel con timeout desde la PC | Subredes distintas sin ruta o regla | Regla de forward (abajo) o equipo en la misma VLAN |
| `/zabbix` devuelve JSON 401 | Estás en el panel de Wazuh (443) | Usar `https://IP:8443/zabbix` |
| No puedo entrar a Zabbix | `Admin` mal escrito o cuenta bloqueada | Esperar 30 s; `scripts/reset-zabbix-admin.sh` |
| Apache de Zabbix choca con Wazuh | Ambos quieren el 443 | Comentar `Listen 443`, usar 8443 ([03](03-instalacion-zabbix.md#https-en-el-puerto-8443-y-cerrar-el-80)) |
| Llegan pocos logs del MikroTik | Una sola regla con varios topics | Una regla de logging por topic ([04](04-mikrotik-winbox.md#2-logs-hacia-wazuh-syslog)) |
| Wazuh recibe syslog pero no alerta | Sin decoder/regla para RouterOS | Reglas locales 100100–100104 ([05](05-integraciones.md#reglas-propias-para-el-mikrotik)) |
| Host de Zabbix en rojo | Firewall, Hostname distinto o comunidad SNMP mal | Cursor sobre el icono; logs del agente |
| Agente Wazuh en *Never connected* | 1514/1515 bloqueados | `nc -vz IP-SERVIDOR 1514` desde el agente |
| `bad command name backup-diario` en el router | On Event con solo el nombre del script | `/system script run backup-diario` ([10](10-mejoras-mikrotik.md#backups-de-la-configuración)) |

## Habilitar tráfico entre subredes en el MikroTik (WinBox)

1. **IP → Firewall → Filter Rules → +**: Chain `forward`, Src. Address `172.1.1.0/24`, Dst. Address `172.17.50.0/24`, Action `accept`, Comment `Admin hacia lab`.
2. **+**: Chain `forward`, Src. Address `172.17.50.0/24`, Dst. Address `172.1.1.0/24`, Connection State `established`, `related`, Action `accept`, Comment `Respuestas`.
3. Arrastrar ambas por encima de cualquier `drop`.

Ajustar las subredes al caso real. Con Wi-Fi, confirmar que el aislamiento de clientes no esté activado.

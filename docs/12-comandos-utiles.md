# 12 · Comandos útiles

## Servidor

```bash
df -h /                                                   # espacio en disco
free -h                                                   # memoria
du -xh / --max-depth=2 2>/dev/null | sort -rh | head -15  # qué ocupa el disco
ss -tlnp                                                  # puertos TCP en escucha
ss -ulnp                                                  # puertos UDP en escucha
journalctl -u wazuh-indexer -n 50 --no-pager
systemctl status wazuh-manager wazuh-dashboard zabbix-server --no-pager
sudo ./scripts/healthcheck.sh                             # chequeo completo del lab
```

## Wazuh

```bash
/var/ossec/bin/agent_control -l           # agentes conectados
/var/ossec/bin/wazuh-logtest              # probar reglas y decoders
tail -f /var/ossec/logs/alerts/alerts.json
tail -f /var/ossec/logs/ossec.log
tail -f /var/ossec/logs/active-responses.log
tail -f /var/ossec/logs/integrations.log
```

## Zabbix

```bash
tail -f /var/log/zabbix/zabbix_server.log
tail -f /var/log/zabbix/zabbix_agent2.log
snmpwalk -v2c -c labsnmp 172.17.50.107 1.3.6.1.2.1.1
zabbix_server -R config_cache_reload      # recargar configuración
```

## MikroTik (WinBox): dónde mirar cada cosa

| Qué | Dónde |
|---|---|
| Mensajes del router, `PORTSCAN` / `HONEYPOT` | **Log** |
| Reglas de firewall | **IP → Firewall → Filter Rules** |
| IP bloqueadas (`scanners`, `honeypot`, `wazuh_block`) | **IP → Firewall → Address Lists** |
| Envío de logs a Wazuh | **System → Logging** (Actions y Rules) |
| SNMP y comunidad | **IP → SNMP → Communities** |
| Servicios habilitados | **IP → Services** |
| Usuarios y claves SSH | **System → Users** (Users, Groups, SSH Keys) |
| Tráfico en vivo | **Tools → Torch** o columnas Tx/Rx de **Interfaces** |
| Backups | **Files → Backup** |

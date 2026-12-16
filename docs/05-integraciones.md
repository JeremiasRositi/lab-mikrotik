# 05 · Integraciones: Zabbix ↔ MikroTik (SNMP) y MikroTik → Wazuh (syslog)

## Zabbix monitorea al MikroTik

### Probar SNMP desde el servidor

```bash
snmpwalk -v2c -c labsnmp 172.17.50.107 1.3.6.1.2.1.1
```

Si responde con nombre, descripción y uptime del router, SNMP funciona. Si no: revisar comunidad, direcciones permitidas y la regla de firewall de [04](04-mikrotik-winbox.md#1-snmp-para-zabbix).

### Crear el host

1. *Data collection → Hosts → Create host*.
2. Host name `mikrotik` · Host group nuevo `Network devices`.
3. *Interfaces → Add → SNMP*: IP `172.17.50.107`, puerto `161`, SNMPv2, community `labsnmp`.
4. Templates: el de **MikroTik** que coincida con el modelo, o `Network Generic Device by SNMP`.
5. **Add**.

En 1–2 minutos el icono **SNMP** se pone verde y en *Latest data* aparecen CPU, memoria, tráfico y uptime. Si queda rojo, pasar el cursor para ver el error.

## Wazuh recibe los logs del MikroTik

### Receptor de syslog en el manager

Agregar dentro de `<ossec_config>` en `/var/ossec/etc/ossec.conf` (fragmento en [`config/wazuh/ossec-manager-snippets.xml`](../config/wazuh/ossec-manager-snippets.xml)):

```xml
<remote>
  <connection>syslog</connection>
  <port>514</port>
  <protocol>udp</protocol>
  <allowed-ips>172.17.50.107</allowed-ips>
</remote>
```

```bash
systemctl restart wazuh-manager
ss -ulnp | grep 514
```

### Comprobar que los logs llegan

**Opción 1 – paquetes** (reemplazar `ens160` por la interfaz real):

```bash
tcpdump -ni ens160 udp port 514
```

Generar un evento en el router (abrir otra sesión de WinBox) y tienen que pasar paquetes desde `172.17.50.107`.

**Opción 2 – eventos crudos en Wazuh:** en `<global>` poner `<logall>yes</logall>`, reiniciar y:

```bash
tail -f /var/ossec/logs/archives/archives.log
```

> `logall` guarda todo y llena el disco rápido. Activarlo solo para probar y volver a `no`.

### Reglas propias para el MikroTik

Sin reglas propias, los logs llegan pero **no generan alertas**. Las reglas están en [`config/wazuh/local_rules.xml`](../config/wazuh/local_rules.xml):

| ID | Nivel | Qué detecta | MITRE |
|---|---|---|---|
| 100100 | 10 | Escaneo de puertos (`PORTSCAN`) | T1046 |
| 100101 | 4 | Login administrativo | — |
| 100102 | 8 | Login fallido | T1110 |
| 100103 | 12 | 5 logins fallidos en 120 s | T1110 |
| 100104 | 10 | Conexión a puerto trampa (`HONEYPOT`) | T1046 |

```bash
cp config/wazuh/local_rules.xml /var/ossec/etc/rules/local_rules.xml
chown wazuh:wazuh /var/ossec/etc/rules/local_rules.xml
/var/ossec/bin/wazuh-logtest
```

Pegar una línea de [`config/wazuh/logtest-samples.txt`](../config/wazuh/logtest-samples.txt), por ejemplo:

```
firewall,info PORTSCAN input: proto TCP (SYN), 172.17.50.109:44321->172.17.50.107:80
```

Al final tiene que aparecer `Rule id: '100100'`. Si está bien:

```bash
systemctl restart wazuh-manager
tail -f /var/ossec/logs/alerts/alerts.json
```

En el dashboard: *Threat Hunting → Events*, filtro `rule.id: 100100`. Con un nuevo `nmap` aparece la alerta con la técnica **T1046**.

**Siguiente:** [06 · Víctima y agentes](06-victima-y-agentes.md)

# 06 · Máquina víctima y agentes

VM Ubuntu Server nueva (1–2 vCPU, 2 GB RAM, 20 GB disco) en la VLAN 50, con SSH. En esta guía: `172.17.50.110`, nombre `victima01`.

## Agente de Wazuh

1. Dashboard: *Agents → Deploy new agent*.
2. DEB amd64 · Server address `172.17.50.109` · nombre `victima01`.
3. Copiar y ejecutar en la víctima el comando que genera el asistente (misma versión que el manager).

```bash
# En la víctima
systemctl daemon-reload
systemctl enable --now wazuh-agent
systemctl status wazuh-agent --no-pager

# En el servidor
/var/ossec/bin/agent_control -l
```

El agente debe quedar **Active**. Si queda en *Never connected*: `nc -vz 172.17.50.109 1514` desde la víctima.

## Agente de Zabbix

```bash
. /etc/os-release
URL=https://repo.zabbix.com/zabbix/7.0/ubuntu/pool/main/z/zabbix-release
wget "$URL/zabbix-release_latest_7.0+ubuntu${VERSION_ID}_all.deb"
dpkg -i "zabbix-release_latest_7.0+ubuntu${VERSION_ID}_all.deb"
apt update && apt install -y zabbix-agent2
```

En `/etc/zabbix/zabbix_agent2.conf` (ver [`config/zabbix/zabbix_agent2.conf.example`](../config/zabbix/zabbix_agent2.conf.example)):

```ini
Server=172.17.50.109
ServerActive=172.17.50.109
Hostname=victima01
```

```bash
systemctl restart zabbix-agent2
systemctl enable zabbix-agent2
```

## Alta del host en Zabbix

1. *Data collection → Hosts → Create host*.
2. Host name: **exactamente** `victima01` (igual que `Hostname` del agente).
3. Group `Linux servers` · Template `Linux by Zabbix agent`.
4. *Interfaces → Add → Agent*: `172.17.50.110`, puerto `10050` → **Add**.

Al minuto, icono **ZBX** verde. Si queda rojo: firewall, `Hostname` distinto o `/var/log/zabbix/zabbix_agent2.log`.

**Siguiente:** [07 · Escenarios de ataque](07-escenarios-de-ataque.md)

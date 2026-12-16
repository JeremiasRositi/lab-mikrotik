# 00 · Arquitectura, recursos y puertos

## Objetivos

- Servidor con Wazuh y Zabbix funcionando por separado (Wazuh en el 443, Zabbix por HTTPS en el 8443).
- MikroTik monitoreado por Zabbix (SNMP) y enviando sus logs a Wazuh (syslog).
- VM víctima con agentes de Wazuh y Zabbix.
- Escenarios de ataque (escaneo, fuerza bruta, cambios de archivos) con la evidencia de cómo se detectan.
- Mejoras: alertas por Telegram, bloqueo automático, hardening, VPN, backups y Grafana.

## Topología

```mermaid
flowchart TB
    subgraph ADMIN["Red de administración"]
        PC["PC de administración<br/>WinBox + navegador"]
    end
    subgraph ATK["Subred del atacante (ideal)"]
        K["Kali Linux<br/>nmap · hydra"]
    end
    R["MikroTik<br/>172.17.50.107"]
    subgraph LAB["VLAN 50 · 172.17.50.0/24"]
        S["Servidor 172.17.50.109<br/>Wazuh :443 · Zabbix :8443"]
        V["Víctima 172.17.50.110<br/>wazuh-agent · zabbix-agent2"]
    end
    PC --> R
    K -- ataques --> R
    R --> S
    R --> V
    R -. "syslog 514/udp" .-> S
    S -. "SNMP 161/udp" .-> R
    V -. "1514/1515 tcp" .-> S
    S -. "10050 tcp" .-> V
```

| Rol | Equipo | IP | Servicios |
|---|---|---|---|
| Servidor SIEM/NMS | VM Ubuntu Server 24.04 en VMware | 172.17.50.109 | Wazuh (443), Zabbix (8443), SSH (22) |
| Router | MikroTik | 172.17.50.107 | SNMP (161/udp), envía syslog al 514/udp |
| Administración | PC con WinBox / navegador | según la red (ej. 172.17.50.106) | Acceso a paneles y router |
| Víctima | VM Ubuntu | 172.17.50.110 | Agente Wazuh + Zabbix agent2 + SSH |
| Atacante | VM Kali Linux | idealmente otra subred | nmap, hydra |

> **Nota.** Si atacante y víctima están en la misma subred, el tráfico entre ellos no pasa por el MikroTik y el router no puede registrarlo. Para que el router vea los ataques, ponelos en subredes distintas o escaneá al propio MikroTik.

## Recursos del servidor

| Recurso | Mínimo para probar | Recomendado |
|---|---|---|
| CPU | 2 vCPU | 4 vCPU |
| RAM | 4 GB (justo) | 8 GB (Wazuh + Zabbix juntos) |
| Disco | 30 GB | 50 GB o más |
| Red | Una interfaz, IP fija o reserva DHCP | Igual |

> **Lección aprendida.** Con 24 GB de disco, el módulo de detección de vulnerabilidades de Wazuh descomprimió un archivo temporal de ~11 GB y llenó el disco. Con 48 GB no hubo problema. Ver [02-instalacion-wazuh.md](02-instalacion-wazuh.md#problemas-reales-y-cómo-se-resolvieron).

## Puertos

| Puerto | Protocolo | Desde → hacia | Uso |
|---|---|---|---|
| 22 | TCP | PC → servidor / víctima | SSH |
| 443 | TCP | PC → servidor | Panel de Wazuh |
| 8443 | TCP | PC → servidor | Panel de Zabbix (HTTPS) |
| 1514, 1515 | TCP | Agentes → servidor | Wazuh: eventos y registro de agentes |
| 55000 | TCP | Interno | API de Wazuh |
| 9200 | TCP | Solo localhost | Wazuh indexer |
| 514 | UDP | MikroTik → servidor | Syslog hacia Wazuh |
| 161 | UDP | Servidor → MikroTik | SNMP (Zabbix) |
| 10050 | TCP | Servidor → agentes | Zabbix, agente pasivo |
| 10051 | TCP | Agentes → servidor | Zabbix, trapper / agente activo |
| 2055 | UDP | MikroTik → servidor | Traffic Flow / NetFlow (opcional) |
| 3000 | TCP | PC → servidor | Grafana (opcional) |

## Buenas prácticas

- **Snapshot en VMware** antes de cada fase grande.
- Trabajar por **SSH** desde la PC en lugar de la consola de VMware.
- Pruebas de ataque **solo dentro del laboratorio**.
- Controlar disco (`df -h /`) y memoria (`free -h`) cada tanto.
- **Nunca** subir contraseñas, tokens ni `wazuh-passwords.txt` a GitHub (ver `scripts/check-secrets.sh`).

## Orden de trabajo y checklist

1. Servidor listo: Ubuntu actualizado, disco ampliado, snapshot → [01](01-preparar-servidor.md)
2. Wazuh y Zabbix funcionando por separado, Zabbix en HTTPS → [02](02-instalacion-wazuh.md), [03](03-instalacion-zabbix.md)
3. MikroTik: SNMP, logging y PORTSCAN; conectarlo a Zabbix y a Wazuh → [04](04-mikrotik-winbox.md), [05](05-integraciones.md)
4. Víctima con agentes → [06](06-victima-y-agentes.md)
5. Pruebas de ataque y evidencia → [07](07-escenarios-de-ataque.md)
6. Mejoras: Telegram, triggers de disco, FIM, respuesta activa, hardening → [08](08-mejoras-zabbix.md), [09](09-mejoras-wazuh.md), [10](10-mejoras-mikrotik.md)
7. Documentar en `evidencia/`

| Ítem | Cómo verificarlo |
|---|---|
| Disco con margen | `df -h /` por debajo del 70% |
| Wazuh arriba | `https://IP` carga el login; indexer en green o yellow |
| Zabbix por HTTPS | `https://IP:8443/zabbix` carga y el 80 está cerrado |
| MikroTik en Zabbix | Icono SNMP en verde y datos en *Latest data* |
| Logs del MikroTik en Wazuh | `tcpdump` ve el 514 y la regla 100100 alerta con un nmap |
| Víctima con agentes | Agente Wazuh *Active* e icono ZBX verde |
| Alertas | Mensaje de prueba por Telegram y un problema real notificado |
| Contraseñas cambiadas | Admin de Zabbix, usuario del router, claves de prueba |
| Snapshot final | Tomada con todo funcionando |

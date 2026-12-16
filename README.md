# SOC Lab: Wazuh + Zabbix + MikroTik

Laboratorio casero de **monitoreo y detección** que integra un SIEM/XDR (**Wazuh**), una plataforma de monitoreo de disponibilidad (**Zabbix**) y un router **MikroTik** como fuente de logs y punto de bloqueo. El objetivo es practicar tareas de un **SOC Analyst L1**: instalar y mantener las herramientas, integrar fuentes, escribir reglas de detección, simular ataques en un entorno controlado y documentar la evidencia.

> Todas las pruebas de ataque se hacen **solo contra equipos de este laboratorio**.

---

## Arquitectura

```mermaid
flowchart LR
    K["Atacante<br/>Kali Linux<br/>(idealmente otra subred)"] -- "nmap / hydra" --> R
    R["Router MikroTik<br/>172.17.50.107<br/>(WinBox)"]
    V["Víctima Ubuntu<br/>172.17.50.110<br/>agente Wazuh + Zabbix agent2"]
    S["Servidor Ubuntu 24.04<br/>172.17.50.109<br/>Wazuh :443 · Zabbix :8443"]
    R -- "Syslog 514/udp" --> S
    S -- "SNMP 161/udp" --> R
    V -- "1514-1515/tcp (Wazuh)" --> S
    S -- "10050/tcp (Zabbix)" --> V
    R --- V
```

| Rol | Equipo | IP | Servicios |
|---|---|---|---|
| Servidor SIEM/NMS | VM Ubuntu Server 24.04 (VMware) | 172.17.50.109 | Wazuh 4.14 (443), Zabbix 7.0 LTS (8443), SSH |
| Router | MikroTik RouterOS 7 | 172.17.50.107 | SNMP v2c, syslog remoto, firewall |
| Víctima | VM Ubuntu Server | 172.17.50.110 | Agente Wazuh, Zabbix agent2, SSH |
| Atacante | VM Kali Linux | otra subred | nmap, hydra |

Detalle completo en [docs/00-arquitectura.md](docs/00-arquitectura.md).

> 📓 Registro de los errores reales que aparecieron armando el lab y cómo se resolvieron: [docs/errores-encontrados.md](docs/errores-encontrados.md).

---

## Qué incluye

- **Wazuh 4.14** todo en uno (indexer, manager, dashboard) en el puerto 443.
- **Zabbix 7.0 LTS** (Apache + MariaDB) publicado por **HTTPS en el 8443** para convivir con Wazuh.
- **MikroTik** monitoreado por Zabbix vía **SNMP** y enviando **syslog** a Wazuh.
- **Reglas propias de Wazuh** (IDs 100100–100104) para escaneos, logins y honeypot del router, con mapeo a **MITRE ATT&CK**.
- **Escenarios de ataque** con su evidencia: escaneo de puertos, fuerza bruta SSH, login fallido en el router, cambios de archivos (FIM), caída de servicio y carga de CPU.
- **Mejoras**: alertas por Telegram (Zabbix y Wazuh), triggers propios, respuesta activa, **Wazuh bloqueando al atacante en el MikroTik**, honeypot, hardening del router, WireGuard, backups, Traffic Flow y Grafana.

---

## Estructura del repositorio

```
lab-mikrotik/
├── README.md
├── docs/                       Guía paso a paso, en orden
│   ├── 00-arquitectura.md
│   ├── 01-preparar-servidor.md
│   ├── 02-instalacion-wazuh.md
│   ├── 03-instalacion-zabbix.md
│   ├── 04-mikrotik-winbox.md
│   ├── 05-integraciones.md
│   ├── 06-victima-y-agentes.md
│   ├── 07-escenarios-de-ataque.md
│   ├── 08-mejoras-zabbix.md
│   ├── 09-mejoras-wazuh.md
│   ├── 10-mejoras-mikrotik.md
│   ├── 11-troubleshooting.md
│   ├── errores-encontrados.md  Registro de errores reales del lab
│   └── 12-comandos-utiles.md
├── config/
│   ├── wazuh/                  local_rules.xml, fragmentos de ossec.conf, integraciones, active response
│   ├── zabbix/                 agente y triggers
│   ├── apache/                 HTTPS de Zabbix en el 8443
│   ├── mikrotik/               resumen de configuración en WinBox + capturas
│   └── wireguard/              ejemplo de cliente
├── scripts/                    healthcheck, chequeo de secretos y utilidades
├── evidencia/                  un informe por escenario (plantilla + capturas)
└── img/                        diagramas y capturas generales
```

---

## Detecciones y MITRE ATT&CK

| Escenario | Técnica | Detección |
|---|---|---|
| Escaneo de puertos al router | T1046 – Network Service Discovery | PSD en MikroTik (`PORTSCAN`) → regla Wazuh **100100** |
| Fuerza bruta SSH a la víctima | T1110 – Brute Force | Reglas sshd de Wazuh **5760 / 5763** |
| Logins fallidos en el router | T1110 – Brute Force | Reglas Wazuh **100102 / 100103** |
| Conexión a puerto trampa | T1046 – Network Service Discovery | Honeypot en MikroTik (`HONEYPOT`) → regla **100104** |
| Modificación de archivos | T1565.001 – Stored Data Manipulation | Wazuh FIM (**550 / 553 / 554**) |
| Caída de servicio / host | — (disponibilidad) | Zabbix: *agent not available*, interfaz caída |

Reglas en [config/wazuh/local_rules.xml](config/wazuh/local_rules.xml).

---

## Estado del laboratorio

| Fase | Estado |
|---|---|
| Servidor Ubuntu preparado y disco ampliado | ✅ |
| Wazuh instalado | ✅ |
| Zabbix instalado | ✅ |
| Zabbix por HTTPS en el 8443 | ⬜ |
| MikroTik: SNMP + syslog + detección de escaneo | ⬜ |
| Zabbix monitorea el MikroTik | ⬜ |
| Wazuh recibe y alerta logs del MikroTik | ⬜ |
| Víctima con agentes | ⬜ |
| Escenarios de ataque documentados | ⬜ |
| Alertas por Telegram | ⬜ |
| Respuesta activa / bloqueo en MikroTik | ⬜ |
| Hardening del router | ⬜ |

> Actualizá esta tabla a medida que avances (✅ hecho · 🟨 en curso · ⬜ pendiente).

---

## Cómo reproducirlo

1. Leé [docs/00-arquitectura.md](docs/00-arquitectura.md) (recursos, puertos y buenas prácticas).
2. Seguí los documentos de `docs/` en orden numérico.
3. Al terminar cada escenario de ataque, completá su informe en `evidencia/` usando la [plantilla](evidencia/PLANTILLA.md).
4. Verificá el servidor con `sudo ./scripts/healthcheck.sh`.

Orden recomendado y checklist final en [docs/00-arquitectura.md](docs/00-arquitectura.md#orden-de-trabajo-y-checklist).

---

## Seguridad del repositorio

Este repo **no contiene** contraseñas, tokens, claves privadas, IP públicas ni backups del router. Todo valor sensible aparece como `TU_PASSWORD`, `TU_TOKEN`, `TU_CHAT_ID`, etc. Antes de cada `git push`:

```bash
./scripts/check-secrets.sh
```

El `.gitignore` ya excluye `wazuh-passwords.txt`, `wazuh-install-files.tar`, `*.backup`, claves y certificados. Las IP del laboratorio son privadas (RFC 1918).

---

## Tecnologías

`Wazuh` · `Zabbix` · `MikroTik RouterOS / WinBox` · `Ubuntu Server` · `VMware` · `MariaDB` · `Apache` · `SNMP` · `Syslog` · `MITRE ATT&CK` · `nmap` · `hydra` · `Telegram Bot API` · `WireGuard` · `Grafana`

## Autor

**Jeremias Rositi** — estudiante de ciberseguridad · Buenos Aires, Argentina
GitHub: [JeremiasRositi](https://github.com/JeremiasRositi)

## Licencia

[MIT](LICENSE)

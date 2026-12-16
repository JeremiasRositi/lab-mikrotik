# 07 · Pruebas de ataque y detección

> ⚠️ Solo contra equipos de **este laboratorio**. Snapshot de las VM antes de empezar y vigilar `df -h /` mientras se generan eventos.

Cada escenario se documenta en su carpeta de [`evidencia/`](../evidencia/) con la [plantilla](../evidencia/PLANTILLA.md).

| # | Prueba | Dónde se ve | Qué esperar | Evidencia |
|---|---|---|---|---|
| 1 | Escaneo de puertos | Log del MikroTik + Wazuh 100100 | Alerta nivel 10, T1046 | [01-portscan](../evidencia/01-portscan/) |
| 2 | Fuerza bruta SSH | Wazuh → Threat Hunting | Reglas sshd 5760 / 5763 | [02-fuerza-bruta-ssh](../evidencia/02-fuerza-bruta-ssh/) |
| 3 | Login fallido en router | Wazuh 100102 / 100103 | Alerta y, tras 5 intentos, nivel 12 | [03-login-fallido-mikrotik](../evidencia/03-login-fallido-mikrotik/) |
| 4 | Cambio de archivos | Wazuh → FIM | 550 / 553 / 554 | [04-fim](../evidencia/04-fim/) |
| 5 | Caída de servicio | Zabbix → Problems | *agent not available* / interfaz abajo | [05-caida-servicio](../evidencia/05-caida-servicio/) |
| 6 | Carga de CPU | Zabbix → Graphs | Pico y trigger de CPU alta | [06-carga-cpu](../evidencia/06-carga-cpu/) |

## 1. Escaneo de puertos

```bash
# Desde el atacante, contra el MikroTik
sudo apt install -y nmap
sudo nmap -sS -p 1-1000 172.17.50.107
```

- MikroTik → **Log**: líneas `PORTSCAN`.
- Wazuh → *Threat Hunting → Events*, filtro `rule.id: 100100`.

## 2. Fuerza bruta SSH contra la víctima

```bash
# En la víctima: usuario de prueba
sudo useradd -m testuser && echo 'testuser:UnaClaveLarga#2026' | sudo chpasswd

# En el atacante: lista chica
printf 'admin\n123456\npassword\nqwerty\nletmein\nroot\n' > pass.txt
sudo apt install -y hydra
hydra -l testuser -P pass.txt -t 4 ssh://172.17.50.110
```

Wazuh: reglas del grupo `sshd` / `authentication_failures` (5760 autenticación fallida, 5763 fuerza bruta). Filtrar por agente `victima01`.

## 3. Login fallido en el MikroTik

Entrar al router por WinBox o SSH con contraseña incorrecta **cinco veces seguidas**. En **Log** aparece `login failure for user ... from ... via ...` y en Wazuh se disparan **100102** y, a los cinco intentos, **100103**.

## 4. Cambios de archivos (FIM)

Primero activar FIM en tiempo real ([09](09-mejoras-wazuh.md#fim-en-tiempo-real)). Luego, en la víctima:

```bash
mkdir -p /home/ubuntu/importante
echo "dato original" > /home/ubuntu/importante/config.txt
echo "dato modificado" >> /home/ubuntu/importante/config.txt
rm /home/ubuntu/importante/config.txt
```

Wazuh registra archivo agregado (554), modificado (550) y eliminado (553) en el módulo *File Integrity Monitoring*.

## 5. Caída de un servicio o de la víctima

```bash
# En la víctima
sudo systemctl stop zabbix-agent2
```

En unos minutos, *Monitoring → Problems* muestra el agente no disponible. `systemctl start zabbix-agent2` y el problema se resuelve solo. Variante: apagar la VM o deshabilitar una interfaz del MikroTik (WinBox → **Interfaces** → cruz).

## 6. Carga de CPU

```bash
sudo apt install -y stress-ng
stress-ng --cpu 2 --timeout 180s
```

*Monitoring → Hosts → victima01 → Graphs*: pico de CPU; si se sostiene, se activa el trigger de CPU alta.

## Extra: honeypot y bloqueo

- Honeypot del router: `nc -vz 172.17.50.107 23` → regla **100104** ([10](10-mejoras-mikrotik.md#honeypot-puerto-trampa)). Evidencia en [07-honeypot](../evidencia/07-honeypot/).
- Wazuh bloquea al atacante en el MikroTik tras la fuerza bruta ([09](09-mejoras-wazuh.md#proyecto-avanzado-wazuh-bloquea-al-atacante-en-el-mikrotik)). Evidencia en [08-bloqueo-mikrotik](../evidencia/08-bloqueo-mikrotik/).

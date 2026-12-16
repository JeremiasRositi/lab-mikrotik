# 09 · Mejoras en Wazuh

Todos los fragmentos de `ossec.conf` están en [`config/wazuh/`](../config/wazuh/).

## FIM en tiempo real

En la **víctima**, dentro del bloque `<syscheck>` existente de `/var/ossec/etc/ossec.conf` ([`ossec-agent-syscheck.xml`](../config/wazuh/ossec-agent-syscheck.xml)):

```xml
<directories check_all="yes" realtime="yes">/home/ubuntu/importante</directories>
<directories check_all="yes" realtime="yes">/root/.ssh</directories>
```

```bash
systemctl restart wazuh-agent
```

Eventos en *File Integrity Monitoring* y *Threat Hunting* (550 cambio, 553 borrado, 554 archivo nuevo).

## Configuración segura (SCA) y vulnerabilidades

- **SCA**: abrir el agente → *Configuration Assessment*. Resultado contra benchmark CIS y controles que fallan.
- **Vulnerability Detection**: paquetes vulnerables por agente. Usa un feed que se descomprime en el manager.

> El feed necesita mucho espacio temporal (~11 GB en este lab). Agrandar el disco antes de activarlo.

## Respuesta activa: bloquear IP por fuerza bruta

En el **manager** (`firewall-drop` viene definido por defecto):

```xml
<global>
  <white_list>172.17.50.106</white_list>
</global>

<active-response>
  <command>firewall-drop</command>
  <location>local</location>
  <rules_id>5763</rules_id>
  <timeout>600</timeout>
</active-response>
```

`white_list` = IP del equipo de administración, para no bloquearse a uno mismo.

```bash
systemctl restart wazuh-manager
# En la víctima, después de correr hydra:
iptables -L -n | head -20
tail -n 20 /var/ossec/logs/active-responses.log
```

La IP atacante queda bloqueada 600 s y se libera sola.

## Integración con VirusTotal

1. Cuenta gratuita en virustotal.com → copiar API key (4 consultas/min en el plan gratuito).
2. En el manager:
   ```xml
   <integration>
     <name>virustotal</name>
     <api_key>TU_API_KEY</api_key>
     <group>syscheck</group>
     <alert_format>json</alert_format>
   </integration>
   ```

Cuando FIM detecta un archivo nuevo o modificado, Wazuh consulta el hash. Para probar, usar el archivo de prueba **EICAR** en un directorio monitoreado.

## MITRE ATT&CK

Las reglas con `<mitre>` (como 100100 → T1046) alimentan el módulo *MITRE ATT&CK* del dashboard. Muy buena captura para el repo.

## Alertas por Telegram (integración propia)

Reutiliza el bot de [08](08-mejoras-zabbix.md#alertas-por-telegram). Archivos en [`config/wazuh/integrations/`](../config/wazuh/integrations/).

```bash
cp config/wazuh/integrations/custom-telegram* /var/ossec/integrations/
chmod 750 /var/ossec/integrations/custom-telegram*
chown root:wazuh /var/ossec/integrations/custom-telegram*
```

Editar `CHAT_ID` en `custom-telegram.py` (o definir la variable de entorno). En `ossec.conf` del manager:

```xml
<integration>
  <name>custom-telegram</name>
  <hook_url>https://api.telegram.org/botTU_TOKEN/sendMessage</hook_url>
  <level>10</level>
  <alert_format>json</alert_format>
</integration>
```

Reiniciar el manager. Se envían las alertas de nivel ≥ 10. Si no llegan: `/var/ossec/logs/integrations.log`.

## Proyecto avanzado: Wazuh bloquea al atacante en el MikroTik

Cuando Wazuh detecta fuerza bruta SSH en la víctima, el manager agrega la IP atacante a la *address list* `wazuh_block` del router y el router la descarta.

### En el MikroTik (WinBox)

1. **System → Users → Groups → +**: Name `wazuhbot`, Policies `ssh`, `read`, `write`, `test` → OK.
2. **Users → +**: Name `wazuhbot`, Group `wazuhbot`, contraseña larga → OK.
3. **IP → Firewall → Filter Rules → +**: Chain `input`, Src. Address List `wazuh_block`, Action `drop`.
4. **+** igual pero Chain `forward`.
5. Arrastrar ambas reglas arriba de todo.

### En el manager: clave SSH

```bash
apt install -y jq
ssh-keygen -t rsa -b 4096 -f /var/ossec/etc/mikrotik_key -N ""
chmod 600 /var/ossec/etc/mikrotik_key
chown root:wazuh /var/ossec/etc/mikrotik_key
```

Subir la clave pública al router:

1. Copiar `/var/ossec/etc/mikrotik_key.pub` a la PC (scp / WinSCP).
2. WinBox → **Files** → arrastrar `mikrotik_key.pub` (o **Upload**).
3. **System → Users → SSH Keys → Import SSH Key**: archivo `mikrotik_key.pub`, usuario `wazuhbot` → Import.

### Script de respuesta activa

[`config/wazuh/active-response/mikrotik-block.sh`](../config/wazuh/active-response/mikrotik-block.sh) — esta versión **valida que la IP sea IPv4** antes de mandarla al router y la ignora si es la IP de administración.

```bash
cp config/wazuh/active-response/mikrotik-block.sh /var/ossec/active-response/bin/
chmod 750 /var/ossec/active-response/bin/mikrotik-block.sh
chown root:wazuh /var/ossec/active-response/bin/mikrotik-block.sh
```

En `ossec.conf` del manager:

```xml
<command>
  <name>mikrotik-block</name>
  <executable>mikrotik-block.sh</executable>
  <timeout_allowed>no</timeout_allowed>
</command>

<active-response>
  <command>mikrotik-block</command>
  <location>server</location>
  <rules_id>5763</rules_id>
</active-response>
```

Reiniciar el manager y correr hydra contra la víctima. En WinBox, **IP → Firewall → Address Lists** muestra la IP en `wazuh_block` (expira en 1 h). Registro en `/var/ossec/logs/active-responses.log`.

> El bloqueo en el router solo corta tráfico que **pasa por el MikroTik**. Si atacante y víctima están en la misma subred, la regla forward no lo ve.

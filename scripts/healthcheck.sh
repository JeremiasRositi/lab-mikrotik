#!/bin/bash
# Chequeo rápido del servidor del laboratorio (Wazuh + Zabbix).
# Uso: sudo ./scripts/healthcheck.sh
# Opcional: WAZUH_PASS=xxxx para consultar la salud del indexer.

GREEN="\e[32m"; RED="\e[31m"; YELLOW="\e[33m"; NC="\e[0m"
ok()   { echo -e "  ${GREEN}[OK]${NC}   $*"; }
fail() { echo -e "  ${RED}[FAIL]${NC} $*"; }
warn() { echo -e "  ${YELLOW}[WARN]${NC} $*"; }

echo "== Disco =="
USE=$(df --output=pcent / | tail -1 | tr -dc '0-9')
if   [ "$USE" -ge 85 ]; then fail "/ al ${USE}%"
elif [ "$USE" -ge 70 ]; then warn "/ al ${USE}%"
else ok "/ al ${USE}%"; fi

echo "== Memoria =="
free -h | awk '/Mem:/ {print "  usada " $3 " de " $2}'

echo "== Servicios =="
for s in wazuh-indexer wazuh-manager wazuh-dashboard filebeat zabbix-server zabbix-agent2 apache2 mariadb; do
    if systemctl is-active --quiet "$s"; then ok "$s"; else fail "$s"; fi
done

echo "== Puertos =="
check_port() { # proto puerto descripcion
    local flag="-tln"; [ "$1" = udp ] && flag="-uln"
    if ss $flag | awk '{print $4}' | grep -qE "[:.]$2\$"; then ok "$2/$1 $3"; else fail "$2/$1 $3"; fi
}
check_port tcp 443   "Wazuh dashboard"
check_port tcp 8443  "Zabbix HTTPS"
check_port tcp 1514  "Wazuh agentes"
check_port tcp 1515  "Wazuh registro"
check_port tcp 55000 "Wazuh API"
check_port tcp 10051 "Zabbix trapper"
check_port udp 514   "Syslog MikroTik"
if ss -tln | awk '{print $4}' | grep -qE '[:.]80$'; then warn "80/tcp abierto (cerrarlo cuando el 8443 funcione)"; fi

if [ -n "$WAZUH_PASS" ]; then
    echo "== Indexer =="
    STATUS=$(curl -sk -u "admin:$WAZUH_PASS" "https://localhost:9200/_cluster/health" | grep -o '"status":"[a-z]*"' | cut -d'"' -f4)
    case "$STATUS" in
        green|yellow) ok "cluster $STATUS" ;;
        *) fail "cluster '${STATUS:-sin respuesta}'" ;;
    esac
fi

if [ -x /var/ossec/bin/agent_control ]; then
    echo "== Agentes Wazuh =="
    /var/ossec/bin/agent_control -l 2>/dev/null | grep -E "ID:" | sed 's/^/  /'
fi

if command -v snmpwalk >/dev/null; then
    echo "== SNMP MikroTik =="
    if snmpwalk -v2c -c "${SNMP_COMMUNITY:-labsnmp}" -t 2 -r 1 172.17.50.107 1.3.6.1.2.1.1.5 >/dev/null 2>&1; then
        ok "172.17.50.107 responde"
    else
        fail "172.17.50.107 no responde"
    fi
fi

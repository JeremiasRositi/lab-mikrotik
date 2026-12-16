#!/bin/bash
# Respuesta activa de Wazuh: agrega la IP atacante a la address list
# "wazuh_block" del MikroTik por SSH (usuario wazuhbot con clave).
# Destino: /var/ossec/active-response/bin/mikrotik-block.sh
# Requiere: jq, clave /var/ossec/etc/mikrotik_key importada en el router.

ROUTER="172.17.50.107"
ROUTER_USER="wazuhbot"
KEY="/var/ossec/etc/mikrotik_key"
LIST="wazuh_block"
TIMEOUT="1h"
WHITELIST="172.17.50.106 172.17.50.109 172.17.50.107"
LOG="/var/ossec/logs/active-responses.log"

log() { echo "$(date '+%Y/%m/%d %H:%M:%S') mikrotik-block: $*" >> "$LOG"; }

read -r INPUT
ACTION=$(echo "$INPUT" | jq -r '.command // empty')
IP=$(echo "$INPUT" | jq -r '.parameters.alert.data.srcip // empty')

[ "$ACTION" = "add" ] || exit 0

# Validar que sea una IPv4: evita inyectar comandos en el router
if ! [[ "$IP" =~ ^([0-9]{1,3}\.){3}[0-9]{1,3}$ ]]; then
    log "IP inválida o vacía: '$IP' (ignorada)"
    exit 0
fi

for W in $WHITELIST; do
    if [ "$IP" = "$W" ]; then
        log "IP $IP en lista blanca (ignorada)"
        exit 0
    fi
done

if ssh -i "$KEY" -o StrictHostKeyChecking=accept-new -o ConnectTimeout=5 \
    "$ROUTER_USER@$ROUTER" \
    "/ip firewall address-list add list=$LIST address=$IP timeout=$TIMEOUT comment=wazuh"; then
    log "IP $IP agregada a $LIST en $ROUTER por $TIMEOUT"
else
    log "ERROR al agregar $IP en $ROUTER"
fi

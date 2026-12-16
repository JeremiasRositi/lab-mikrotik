#!/bin/bash
# Quita el bloqueo de solo lectura de los índices del Wazuh indexer
# (pasa cuando el disco superó el 95%). Liberar espacio ANTES de correrlo.
# Uso: sudo ./scripts/wazuh-unlock-indices.sh   (pide la contraseña de admin)

read -r -s -p "Contraseña de admin del indexer: " PASS; echo
df -h /
curl -sk -u "admin:$PASS" -X PUT "https://localhost:9200/_all/_settings" \
    -H 'Content-Type: application/json' \
    -d '{"index.blocks.read_only_allow_delete": null}'
echo
systemctl start wazuh-manager
systemctl restart wazuh-dashboard
echo "Esperando 60 s a que levante el dashboard..."
sleep 60
ss -tlnp | grep ':443' || echo "El 443 todavía no responde; revisar journalctl -u wazuh-dashboard"

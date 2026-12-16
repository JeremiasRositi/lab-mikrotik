#!/bin/bash
# Busca secretos antes de hacer git push.
# Uso: ./scripts/check-secrets.sh   (desde la raíz del repo)
# Sale con código 1 si encuentra algo sospechoso.

cd "$(dirname "$0")/.." || exit 1
FOUND=0

echo "== Archivos que no deberían estar =="
while IFS= read -r f; do
    echo "  [!] $f"; FOUND=1
done < <(find . -path ./.git -prune -o -type f \( \
    -name 'wazuh-passwords.txt' -o -name 'wazuh-install-files.tar' -o \
    -name '*.backup' -o -name '*.key' -o -name '*.pem' -o -name 'id_rsa*' -o \
    -name 'mikrotik_key' -o -name '.env' -o -name 'ossec.conf' \) -print)

echo "== Patrones sospechosos en el contenido =="
PATTERNS=(
    '[0-9]{8,10}:[A-Za-z0-9_-]{35}'          # token de bot de Telegram
    'bot[0-9]{8,10}:'                        # token dentro de una URL
    '-----BEGIN [A-Z ]*PRIVATE KEY-----'     # claves privadas
    '<api_key>[a-f0-9]{64}</api_key>'        # API key de VirusTotal
    'PrivateKey *= *[A-Za-z0-9+/]{43}='      # clave privada WireGuard
    'DBPassword=[^T ]'                       # DBPassword con valor real
)
for p in "${PATTERNS[@]}"; do
    if grep -rIEn --exclude-dir=.git --exclude=check-secrets.sh -e "$p" . ; then FOUND=1; fi
done

if [ "$FOUND" -eq 0 ]; then
    echo "OK: no se encontraron secretos."
else
    echo "REVISAR antes de subir."
    exit 1
fi

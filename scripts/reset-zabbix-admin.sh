#!/bin/bash
# Resetea la contraseña del usuario Admin de Zabbix y lo desbloquea.
# Uso: sudo ./scripts/reset-zabbix-admin.sh   (pide la nueva contraseña)
# Requiere: apache2-utils (htpasswd) y acceso root a MariaDB.

command -v htpasswd >/dev/null || { echo "Instalá apache2-utils"; exit 1; }
read -r -s -p "Nueva contraseña para Admin: " NEWPASS; echo
[ ${#NEWPASS} -ge 8 ] || { echo "Usá al menos 8 caracteres"; exit 1; }

HASH=$(htpasswd -bnBC 10 "" "$NEWPASS" | tr -d ':\n')
mysql -uroot zabbix -e \
    "update users set passwd='${HASH}', attempt_failed=0 where username='Admin';"
mysql -uroot zabbix -e "select userid, username, attempt_failed from users;"

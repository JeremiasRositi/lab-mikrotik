#!/usr/bin/env python3
"""
Integración propia de Wazuh -> Telegram.
Destino: /var/ossec/integrations/custom-telegram.py

Wazuh la llama con: <archivo_alerta> <api_key> <hook_url>
El hook_url (con el token del bot) se define en ossec.conf, no acá.
CHAT_ID: editarlo abajo o exportar TELEGRAM_CHAT_ID.
"""
import json
import os
import sys
import urllib.parse
import urllib.request

CHAT_ID = os.environ.get("TELEGRAM_CHAT_ID", "TU_CHAT_ID")
MAX_LOG = 300


def build_message(alert):
    rule = alert.get("rule", {})
    agent = alert.get("agent", {}).get("name", "manager")
    mitre = ", ".join(rule.get("mitre", {}).get("id", [])) or "-"
    return (
        "Wazuh nivel {lvl}\n{desc}\nAgente: {agent}\nRegla: {rid}\nMITRE: {mitre}\n{log}"
    ).format(
        lvl=rule.get("level"),
        desc=rule.get("description"),
        agent=agent,
        rid=rule.get("id"),
        mitre=mitre,
        log=alert.get("full_log", "")[:MAX_LOG],
    )


def main():
    if len(sys.argv) < 4:
        sys.exit("uso: custom-telegram.py <alert_file> <api_key> <hook_url>")
    alert_file, _api_key, hook_url = sys.argv[1], sys.argv[2], sys.argv[3]

    with open(alert_file) as f:
        alert = json.load(f)

    data = urllib.parse.urlencode({"chat_id": CHAT_ID, "text": build_message(alert)}).encode()
    req = urllib.request.Request(hook_url, data=data)
    urllib.request.urlopen(req, timeout=10)


if __name__ == "__main__":
    main()

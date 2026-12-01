#!/usr/bin/env bash
# Copies the lab's custom rules and Windows log collection config into Wazuh,
# checks the rule syntax, and restarts the manager.
# Re-run after every change: sudo bash scripts/wazuh/deploy-rules.sh
set -euo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"

if [[ $EUID -ne 0 ]]; then echo "Run with sudo"; exit 1; fi

install -o wazuh -g wazuh -m 660 "${HERE}/local_rules.xml" /var/ossec/etc/rules/local_rules.xml
install -o wazuh -g wazuh -m 660 "${HERE}/agent.conf" /var/ossec/etc/shared/default/agent.conf

echo "Checking rule syntax..."
if ! /var/ossec/bin/wazuh-analysisd -t; then
  echo "Rule check FAILED. Nothing was restarted. Fix local_rules.xml and re-run."
  exit 1
fi

systemctl restart wazuh-manager
echo "Rules deployed and wazuh-manager restarted."

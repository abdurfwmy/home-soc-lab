#!/usr/bin/env bash
# Builds the Wazuh SIEM server for the home SOC lab (Ubuntu Server 22.04/24.04).
# Usage: sudo bash scripts/wazuh/install-wazuh.sh [IP] [GATEWAY]
# Defaults: IP 10.10.10.10, gateway 10.10.10.2 (VMware NAT gateway on VMnet8)
set -euo pipefail

WAZUH_IP="${1:-10.10.10.10}"
GATEWAY="${2:-10.10.10.2}"
WAZUH_VERSION_PATH="4.14"
REPO_DIR="$(cd "$(dirname "$0")/../.." && pwd)"

if [[ $EUID -ne 0 ]]; then echo "Run with sudo"; exit 1; fi

echo "[1/4] Setting hostname and static IP ${WAZUH_IP}"
hostnamectl set-hostname wazuh
IFACE="$(ip -o -4 route show to default | awk '{print $5}' | head -1)"
if [[ -z "${IFACE}" ]]; then IFACE="$(ip -o link show | awk -F': ' '$2!="lo"{print $2; exit}')"; fi
cat > /etc/netplan/99-soclab.yaml <<EOF
network:
  version: 2
  ethernets:
    ${IFACE}:
      dhcp4: false
      addresses: [${WAZUH_IP}/24]
      routes:
        - to: default
          via: ${GATEWAY}
      nameservers:
        addresses: [${GATEWAY}, 8.8.8.8]
EOF
chmod 600 /etc/netplan/99-soclab.yaml
netplan apply
sleep 5

echo "[2/4] Installing Wazuh all-in-one (server, indexer, dashboard). This takes 10-20 minutes."
cd /root
curl -sO "https://packages.wazuh.com/${WAZUH_VERSION_PATH}/wazuh-install.sh"
# -i skips the 8 GB RAM health check; 5 GB is enough for a 2-agent lab.
bash ./wazuh-install.sh -a -i

echo "[3/4] Deploying lab detection rules and agent log collection"
bash "${REPO_DIR}/scripts/wazuh/deploy-rules.sh"

echo "[4/4] Done."
ADMIN_PASS="$(tar -O -xf /root/wazuh-install-files.tar wazuh-install-files/wazuh-passwords.txt | grep -A1 "'admin'" | tail -1 | awk -F"'" '{print $2}' || true)"
echo "------------------------------------------------------------"
echo " Dashboard: https://${WAZUH_IP}   (accept the certificate warning)"
echo " Username:  admin"
echo " Password:  ${ADMIN_PASS}"
echo " Save this password somewhere safe."
echo "------------------------------------------------------------"

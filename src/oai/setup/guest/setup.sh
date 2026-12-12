#!/usr/bin/env bash
set -euo pipefail

# ==========================================
#          Guest SSH Setup
# ==========================================
# HOST: python3 -m http.server 8000 --bind 0.0.0.0
# Then use VirtualBox NAT gateway address (check ip route in guest vm, usually 10.0.2.2)
# curl -fsS http://10.0.2.2:8000/setup.sh -o setup.sh
# sudo bash ./setup.sh
# Also extract the tools:
# curl -fsS http://10.0.2.2:8000/tools.sh -o tools.sh

SSH_PORT="${SSH_PORT:-22}"

echo "=================================="
echo " Ubuntu VM - SSH Guest Setup"
echo "=================================="

if [[ $EUID -ne 0 ]]; then
    echo "Run using: sudo $0"
    exit 1
fi

echo "[1/4] Updating packages..."
apt-get update

echo "[2/4] Installing OpenSSH Server..."
apt-get install -y openssh-server

echo "[3/4] Enabling SSH..."
systemctl enable --now ssh

echo "[4/4] Configuring firewall..."
if command -v ufw >/dev/null 2>&1 && ufw status | grep -q "Status: active"; then
    ufw allow "${SSH_PORT}/tcp"
    echo "SSH allowed through UFW."
else
    echo "UFW inactive or not installed."
fi

echo
echo "SSH service:"
systemctl is-active ssh

echo "Guest IP addresses:"
hostname -I

echo
echo "=================================="
echo " Guest setup completed!"
echo "=================================="
echo "SSH listens on port: ${SSH_PORT}"
echo "Windows connection:"
echo "ssh <ubuntu_user>@127.0.0.1 -p 2222"

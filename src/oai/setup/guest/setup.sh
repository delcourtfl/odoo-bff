#!/usr/bin/env bash
set -euo pipefail

# ==========================================
#          Guest SSH Setup
# ==========================================
# HOST: python3 -m http.server 8000 --bind 0.0.0.0
# Then use VirtualBox NAT gateway address (check ip route in guest vm, usually 10.0.2.2)
# curl -fsS http://10.0.2.2:8000/setup.sh -o setup.sh
# sudo bash ./setup.sh
# Could also directly clone the helper from github and run its scripts

SSH_PORT="${SSH_PORT:-22}"
HTTP_IP="${HTTP_IP:-10.0.2.2}"
HTTP_PORT="${HTTP_PORT:-8000}"

echo "=================================="
echo " Ubuntu VM - SSH Guest Setup"
echo "=================================="

echo "[1/5] Updating packages..."
sudo apt-get update

echo "[2/5] Setting SSH..."
sudo apt-get install -y openssh-server
sudo systemctl enable --now ssh
echo "SSH service:"
sudo systemctl is-active ssh
echo "Guest IP addresses:"
hostname -I

echo "[3/5] Configuring firewall..."
if command -v ufw >/dev/null 2>&1 && sudo ufw status | grep -q "Status: active"; then
    # Need stricter rule
    sudo ufw allow "${SSH_PORT}/tcp"
    echo "SSH allowed through UFW."
else
    echo "UFW inactive or not installed."
fi

echo "[4/5] Creating setup folder..."
SETUP_USER="${SUDO_USER:-$USER}"
SETUP_HOME=$(getent passwd "$SETUP_USER" | cut -d: -f6)
SETUP_DIR="$SETUP_HOME/setup"
mkdir -p ${SETUP_DIR}
# curl -fsS "http://${HTTP_IP}:${HTTP_PORT}/tools.sh" -o ${SETUP_DIR}/tools.sh
mv "$0" ${SETUP_DIR}/setup.sh

echo "[5/5] Installing folder and tools..."
# TODO Need to fix this to use anotehr color
BASHRC="$SETUP_HOME/.bashrc"
if ! grep -q 'Bash prompt configuration' "$BASHRC" 2>/dev/null; then
    cat >> "$BASHRC" <<'EOF'

# Bash prompt configuration
PS1='${debian_chroot:+($debian_chroot)}\[\033[01;32m\]\u@\h\[\033[00m\]:\[\033[01;34m\]\w\[\033[00m\]\$ '
EOF

    source $BASHRC
fi

echo "Guest IP addresses:"
hostname -I
echo
echo "=================================="
echo " Guest setup completed!"
echo "=================================="
echo "SSH listens on port: ${SSH_PORT}"
echo "Tools are in folder: ${SETUP_DIR}"

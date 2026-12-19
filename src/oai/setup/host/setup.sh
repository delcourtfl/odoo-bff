#!/usr/bin/env bash
set -euo pipefail

# ==========================================
#          Host SSH Setup
# ==========================================

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
echo "$SCRIPT_DIR"
CONFIG_FILE="$SCRIPT_DIR/../config.sh"
if [[ ! -f "$CONFIG_FILE" ]]; then
    echo "ERROR: Configuration file not found: $CONFIG_FILE" >&2
    exit 1
fi
source "$CONFIG_FILE"
HTTP_DIR="$(cd "$(dirname "$CONFIG_FILE")/guest/" && pwd)"

echo "=========================================="
echo " VirtualBox SSH Host Setup"
echo "=========================================="

echo "[1/7] Checking VM..."
if ! "$VBOXMANAGE" list vms | grep -F "\"$VM_NAME\"" >/dev/null; then
    echo "ERROR: VM '$VM_NAME' not found."
    exit 1
fi

echo "[2/7] Checking VM state..."
VM_INFO=$("$VBOXMANAGE" showvminfo "$VM_NAME" --machinereadable)
if grep -q '^VMState="running"' <<< "$VM_INFO"; then
    echo "VM '$VM_NAME' is already running. Can't update settings."
else
    echo "Configuring NAT port forwarding..."
    # Remove existing rule if present
    "$VBOXMANAGE" modifyvm "$VM_NAME" \
        --natpf1 delete "$RULE_NAME" 2>/dev/null || true
    # Add SSH forwarding rule
    "$VBOXMANAGE" modifyvm "$VM_NAME" \
        --natpf1 "$RULE_NAME,tcp,$HOST_IP,$HOST_PORT,,$GUEST_PORT"

    echo "Starting VM for setup '$VM_NAME'..."
    "$VBOXMANAGE" startvm "$VM_NAME" --type gui
fi

echo "[3/7] Checking SSH client..."
if command -v ssh >/dev/null 2>&1; then
    echo "OpenSSH client available."
else
    echo "WARNING: SSH client not found."
    echo "Install OpenSSH Client."
fi

echo "[4/7] Setting git daemon user and group..."
: "${GIT_DAEMON_USER:?GIT_DAEMON_USER is not configured}"
: "${GIT_DAEMON_GROUP:?GIT_DAEMON_GROUP is not configured}"
if ! getent group "$GIT_DAEMON_GROUP" >/dev/null 2>&1; then
    sudo groupadd "$GIT_DAEMON_GROUP"
    echo "Created group: $GIT_DAEMON_GROUP"
fi
if ! id "$GIT_DAEMON_USER" >/dev/null 2>&1; then
    sudo useradd \
        --system \
        --no-create-home \
        --home-dir /nonexistent \
        --shell /usr/sbin/nologin \
        --gid "$GIT_DAEMON_GROUP" \
        "$GIT_DAEMON_USER"

    echo "Created user: $GIT_DAEMON_USER"
else
    echo "$GIT_DAEMON_USER already exists"
fi
CURRENT_USER="$(id -un)"
if ! id -nG "$CURRENT_USER" | tr ' ' '\n' | grep -Fxq "$GIT_DAEMON_GROUP"; then
    sudo usermod -aG "$GIT_DAEMON_GROUP" "$CURRENT_USER"
    echo "Added $CURRENT_USER to group $GIT_DAEMON_GROUP"
    # Note on windows: https://stackoverflow.com/questions/73485958/how-to-correct-git-reporting-detected-dubious-ownership-in-repository-withou
    # Better to use windows for git command in that case
    echo "NOTE: Log out and back in for group membership to take effect."
else
    echo "$CURRENT_USER is already a member of $GIT_DAEMON_GROUP"
fi

echo "[5/7] Starting HTTP server to share guest script..."
HTTP_PID=""
start_http_server() {
    echo "Starting bootstrap HTTP server on port $HOST_PORT..."

    echo "Files served from: $HTTP_DIR"
    find "$HTTP_DIR" -type f -printf '  %P\n' | sort

    python3 -m http.server 8000 \
        --bind "$HOST_IP" \
        --directory "$HTTP_DIR" \
        >/tmp/agent-vm-http.log 2>&1 &

    HTTP_PID=$!

    echo "HTTP server started (PID: $HTTP_PID)"
}
stop_http_server() {
    if [[ -n "${HTTP_PID:-}" ]]; then
        echo "Stopping bootstrap HTTP server..."

        kill "$HTTP_PID" 2>/dev/null || true
        wait "$HTTP_PID" 2>/dev/null || true

        HTTP_PID=""
        echo "HTTP server stopped."
    fi
}

trap stop_http_server EXIT

start_http_server
echo
echo "1. In the Ubuntu guest VM, find the VirtualBox NAT gateway address:"
echo "   ip route | awk '/default/ {print \$3; exit}'"
echo "   It is usually 10.0.2.2."
echo "2. Download the bootstrap script (replace NAT_GATEWAY with the address above):"
echo "   curl -fsS http://NAT_GATEWAY:8000/setup.sh -o setup.sh"
echo "3. Execute the bootstrap script:"
echo "   sudo bash ./setup.sh"
echo
read -r -p "Press ENTER when guest SSH setup is complete..."
stop_http_server

echo "[5/5] Trying to connect by SSH..."
SSH_TARGET="$VM_USER@$HOST_IP"
SSH_OPTIONS=(-p "$HOST_PORT" -o ConnectTimeout=5 "$SSH_TARGET")
if ! ssh "${SSH_OPTIONS[@]}" 'echo "SSH connection OK"'; then
    echo "ERROR: Cannot connect to guest via SSH: $SSH_TARGET" >&2
    exit 1
fi

echo
echo "=========================================="
echo " Configuration completed!"
echo "=========================================="
echo "VM:          $VM_NAME"
echo "Host IP:     $HOST_IP"
echo "Host Port:   $HOST_PORT"
echo "Guest Port:  $GUEST_PORT"
echo
echo "Start your VM and connect using:"
echo
echo "ssh $VM_USER@$HOST_IP -p $HOST_PORT"
echo
echo "=========================================="

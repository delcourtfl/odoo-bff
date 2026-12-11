#!/usr/bin/env bash
set -euo pipefail

# ==========================================
#          Host SSH Setup
# ==========================================
# bash ./host_setup.sh

VM_NAME="agent-vm"
HOST_IP="127.0.0.1"
HOST_PORT=2222
GUEST_PORT=22
RULE_NAME="SSH"
# Windows
VBOX_WIN_PATH="C:\Program Files\Oracle\VirtualBox"
VBOX_WIN_EXE="VBoxManage.exe"
# Linux
VBOXMANAGE="VBoxManage"

echo "Bash path: $(command -v bash)"
echo "OS:       $(uname)"
echo "OSTYPE:   $OSTYPE"
if grep -qiE 'microsoft|wsl' /proc/version 2>/dev/null; then
    echo "Environment: WSL"
    VBOX_WIN_PATH=$(wslpath -u "$VBOX_WIN_PATH")
    if [[ ! -d "$VBOX_WIN_PATH" ]]; then
        echo "ERROR: VirtualBox directory not found: $VBOX_WIN_PATH" >&2
        exit 1
    fi
    VBOXMANAGE="$VBOX_WIN_PATH/$VBOX_WIN_EXE"
    if [[ ! -f "$VBOXMANAGE" ]]; then
        echo "ERROR: VBoxManage.exe not found: $VBOXMANAGE" >&2
        exit 1
    fi
else
    echo "Environment: Native Linux or another Unix-like system"
fi

echo "=========================================="
echo " VirtualBox SSH Host Setup"
echo "=========================================="

echo "[1/4] Checking VM..."
if ! "$VBOXMANAGE" list vms | grep -F "\"$VM_NAME\"" >/dev/null; then
    echo "ERROR: VM '$VM_NAME' not found."
    exit 1
fi

echo "[2/4] Checking VM state..."
VM_INFO=$("$VBOXMANAGE" showvminfo "$VM_NAME" --machinereadable)
if grep -q '^VMState="running"' <<< "$VM_INFO"; then
    echo "ERROR: Shut down the VM before changing NAT settings."
    exit 1
fi

echo "[3/4] Configuring NAT port forwarding..."
# Remove existing rule if present
"$VBOXMANAGE" modifyvm "$VM_NAME" \
    --natpf1 delete "$RULE_NAME" 2>/dev/null || true
# Add SSH forwarding rule
"$VBOXMANAGE" modifyvm "$VM_NAME" \
    --natpf1 "$RULE_NAME,tcp,$HOST_IP,$HOST_PORT,,$GUEST_PORT"

echo "[4/4] Checking SSH client..."
if command -v ssh >/dev/null 2>&1; then
    echo "OpenSSH client available."
else
    echo "WARNING: SSH client not found."
    echo "Install OpenSSH Client."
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
echo "ssh <ubuntu_user>@$HOST_IP -p $HOST_PORT"

echo
echo "=========================================="

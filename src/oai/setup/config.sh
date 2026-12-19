
VM_NAME="agent-vm"
VM_USER="agentic"
HOST_IP="127.0.0.1"
HOST_PORT=2222
GUEST_PORT=22
RULE_NAME="SSH"
# Windows
VBOX_WIN_PATH="C:\Program Files\Oracle\VirtualBox"
VBOX_WIN_EXE="VBoxManage.exe"
# Linux
VBOXMANAGE="VBoxManage"

SSH_PORT=22

GIT_DAEMON_USER="gitdaemon"
GIT_DAEMON_GROUP="odoo"
GIT_DAEMON_PORT=9418

# Host-only network
GIT_HOST_ONLY_INTERFACE="vboxnet0"
GIT_HOST_ONLY_HOST_IP="127.0.0.1"
GIT_HOST_ONLY_GUEST_IP="192.168.56.101"

REPO_PATH=""
GUEST_TOOLS_PATH="~/setup/tools.sh"

GIT_ROOT="/mnt/c/Users/flode/Documents/GitHub"

##################################################################

echo "Bash path: $(command -v bash)"
echo "OS:       $(uname)"
echo "OSTYPE:   $OSTYPE"
if ! command -v $VBOXMANAGE >/dev/null 2>&1 && grep -qiE 'microsoft|wsl' /proc/version 2>/dev/null; then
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
    # Also easier to setup mirrored networking
    if [[ "$(wslinfo --networking-mode)" != "mirrored" ]]; then
        powershell.exe -NoProfile -Command \
            "Set-Content -Path \"\$env:USERPROFILE\.wslconfig\" -Value \"[wsl2]\`nnetworkingMode=mirrored\""
        echo "Mirrored networking configured. Running 'wsl --shutdown', then restart WSL."
        powershell.exe -NoProfile -Command "wsl --shutdown"
        exit 1
    fi
    # Enable Linux ownership and permissions on Windows-mounted drives
    if ! grep -qE '^[[:space:]]*options[[:space:]]*=.*metadata' /etc/wsl.conf 2>/dev/null; then
        if ! grep -q '^\[automount\]' /etc/wsl.conf 2>/dev/null; then
            printf '\n[automount]\noptions = "metadata"\n' | sudo tee -a /etc/wsl.conf >/dev/null
        else
            sudo sed -i '/^\[automount\]/a options = "metadata"' /etc/wsl.conf
        fi
        echo "DrvFs metadata configured. Running 'wsl --shutdown', then restart WSL."
        powershell.exe -NoProfile -Command "wsl --shutdown"
        exit 1
    fi
else
    echo "Environment: Native Linux or another Unix-like system"
fi

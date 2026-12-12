#!/bin/bash
set -e  # Exit on any error

start_vm() {
    local VM="ClaudeVM"
    if ! VBoxManage showvminfo "$VM" >/dev/null 2>&1; then
        echo "Error: VirtualBox VM '$VM' does not exist."
        exit 1
    fi
    if VBoxManage list runningvms | grep -Fq "\"$VM\""; then
        echo "VM '$VM' is already running."
    else
        echo "Starting '$VM' in headless mode..."
        VBoxManage startvm "$VM" --type headless
    fi
    until ssh-keyscan -T 2 -p 3022 127.0.0.1 >/dev/null 2>&1; do
        echo "Waiting for SSH..."
        sleep 2
    done
    ssh -t -p 3022 defl@127.0.0.1 'cd ~/GitHub/odoo && exec bash -l'
    # ssh -t claude-vm 'cd ~/GitHub/odoo && exec bash -l'
}

extract_patch_from_vm() {
    local id="${1:-$(basename "$(dirname "$PWD")")}"
    if [[ -z "$id" ]]; then
        echo "Usage: getpatch <ticket_id>"
        return 1
    fi
    local current_dir="$(basename "$PWD")"
    if [[ "$current_dir" != "odoo" && "$current_dir" != "enterprise" ]]; then
        echo "Error: current directory must be odoo or enterprise"
        return 1
    fi
    local host_path="$(dirname "$PWD")"

    local guest_path="~/GitHub/odoo/worktrees/$id/$current_dir"

    mkdir -p "$host_path"

    local patch="$host_path/claude-$current_dir.patch"
    local i=1

    while [[ -f "$patch" ]]; do
        patch="$host_path/claude-$current_dir-$i.patch"
        ((i++))
    done

    # Get summary as well ?
    ssh -p 3022 defl@127.0.0.1 "cd $guest_path && git diff ." > "$patch"
    # ssh claude-vm "cd $guest_path && git diff ." > "$patch"

    echo "Patch saved to $patch"
}

if [[ $# -lt 1 ]]; then
    echo "Usage: $0 <tag> [<optional parameters>]"
    exit 1
fi

shortcut="$1"
shift

case "$shortcut" in
    my-ip)
        curl -4 -s "https://ifconfig.me"; echo
        ;;
    gitdaemon)
        sudo git daemon --user=gitdaemon --group=gitdaemon --reuseaddr --base-path=/home/odoo/GitHub/odoo --listen=192.168.56.1 --port=9418 --verbose
        ;;
    claude)
        start_vm
        ;;
    kill-claude)
        VBoxManage list runningvms | awk -F'"' '{print $2}' | while read -r vm; do
            VBoxManage controlvm "$vm" poweroff
        done
        ;;
    getpatch)
        extract_patch_from_vm "$1"
        ;;
    *)
        echo "Unknown command: $cmd"
        ;;
esac

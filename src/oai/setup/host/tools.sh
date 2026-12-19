#!/bin/bash
set -e  # Exit on any error

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CONFIG_FILE="$SCRIPT_DIR/../config.sh"
if [[ ! -f "$CONFIG_FILE" ]]; then
    echo "ERROR: Configuration file not found: $CONFIG_FILE" >&2
    exit 1
fi
source "$CONFIG_FILE"

guest() {
    ssh -t "${VM_USER}@${HOST_IP}" -p "$HOST_PORT" "bash ${GUEST_TOOLS_PATH} '$1'" _ "$@"
}

start_vm() {
    if ! "$VBOXMANAGE" showvminfo "$VM_NAME" >/dev/null 2>&1; then
        echo "Error: VirtualBox VM '$VM_NAME' does not exist."
        exit 1
    fi
    if "$VBOXMANAGE" list runningvms | grep -Fq "\"$VM_NAME\""; then
        echo "VM '$VM_NAME' is already running."
    else
        echo "Starting '$VM_NAME' in headless mode..."
        "$VBOXMANAGE" startvm "$VM_NAME" --type headless
    fi
    SSH_TARGET="$VM_USER@$HOST_IP"
    until ssh-keyscan -T 2 -p $HOST_PORT 127.0.0.1 >/dev/null 2>&1; do
        echo "Waiting for SSH..."
        sleep 2
    done
    ssh -t -p $HOST_PORT $SSH_TARGET 'cd ~ && exec bash -l'
}

start_gitdaemon() {
    # sudo git daemon --user=gitdaemon --group=gitdaemon --reuseaddr --base-path=/home/odoo/GitHub/odoo --listen=192.168.56.1 --port=9418 --verbose

    list_gitdaemon_repos() {
        local GIT_ROOT="${GIT_ROOT:-}"
        local COUNT=0

        echo "Repositories available on Git daemon:"
        while IFS= read -r REPO; do
            [[ -f "$REPO/.git/git-daemon-export-ok" ]] || continue

            ((COUNT+=1))
            printf "  %2d. %s\n" "$COUNT" "$(basename "$REPO")"

            OWNER=$(stat -c '%U' "$REPO")
            if [[ "$OWNER" != "$GIT_DAEMON_USER" ]]; then
                echo "  Fixing ownership: $(basename "$REPO")"
                sudo chown "$GIT_DAEMON_USER:$GIT_DAEMON_GROUP" "$REPO"
            fi

        done < <(
            find "$GIT_ROOT" -mindepth 1 -maxdepth 1 \
                -type d -exec test -d '{}/.git' \; -print | sort
        )
        echo "Total: $COUNT shared repositories"
    }
    list_gitdaemon_repos

    echo "Available on $GIT_HOST_ONLY_HOST_IP:$GIT_DAEMON_PORT, port $GUEST_PORT with NAT config"

    sudo git daemon \
        --user=$GIT_DAEMON_USER \
        --group=$GIT_DAEMON_GROUP \
        --reuseaddr \
        --base-path="$GIT_ROOT" \
        --listen="$GIT_HOST_ONLY_HOST_IP" \
        --port="$GIT_DAEMON_PORT" \
        --verbose \
        --enable=upload-pack \
        --disable=receive-pack
}

gitdaemon_share() {
    local REPO="$GIT_ROOT/$1"
    local ACTION="${2:-share}"
    local EXPORT_FILE="$REPO/.git/git-daemon-export-ok"
    if [[ -z "$REPO" || ! -d "$REPO/.git" ]]; then
        echo "Usage: gitdaemon_share <repository-path> [share|cleanup]" >&2
        return 1
    fi

    case "$ACTION" in
        share)
            if ! id "$GIT_DAEMON_USER" &>/dev/null; then
                echo "User $GIT_DAEMON_USER does not exist" >&2
                return 1
            fi
            sudo touch "$EXPORT_FILE"
            sudo chown "$GIT_DAEMON_USER:$GIT_DAEMON_GROUP" "$REPO" "$REPO/.git"
            echo "Git daemon sharing enabled: $REPO"
            ;;
        cleanup)
            sudo chown "$(id -u):$(id -g)" "$REPO" "$REPO/.git"
            if [[ -f "$EXPORT_FILE" ]]; then
                sudo rm -f "$EXPORT_FILE"
            fi
            echo "Ownership restored to $(id -un):$(id -gn): $REPO"
            ;;
        *)
            echo "Unknown action: $ACTION" >&2
            return 1
            ;;
    esac
}

# extract_patch_from_vm() {
#     local id="${1:-$(basename "$(dirname "$PWD")")}"
#     if [[ -z "$id" ]]; then
#         echo "Usage: getpatch <ticket_id>"
#         return 1
#     fi
#     local current_dir="$(basename "$PWD")"
#     if [[ "$current_dir" != "odoo" && "$current_dir" != "enterprise" ]]; then
#         echo "Error: current directory must be odoo or enterprise"
#         return 1
#     fi
#     local host_path="$(dirname "$PWD")"

#     local guest_path="~/GitHub/odoo/worktrees/$id/$current_dir"

#     mkdir -p "$host_path"

#     local patch="$host_path/claude-$current_dir.patch"
#     local i=1

#     while [[ -f "$patch" ]]; do
#         patch="$host_path/claude-$current_dir-$i.patch"
#         ((i++))
#     done

#     # Get summary as well ?
#     ssh -p 3022 defl@127.0.0.1 "cd $guest_path && git diff ." > "$patch"
#     # ssh claude-vm "cd $guest_path && git diff ." > "$patch"

#     echo "Patch saved to $patch"
# }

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
        start_gitdaemon
        ;;
    agentic)
        start_vm
        ;;
    kill-agentic)
        "$VBOXMANAGE" list runningvms | awk -F'"' '{print $2}' | while read -r vm; do
            "$VBOXMANAGE" controlvm "$vm" poweroff
        done
        ;;
    # getpatch)
    #     extract_patch_from_vm "$1"
    #     ;;
    # core-dep)
    #     guest core-dep "$@"
    #     ;;
    share)
        gitdaemon_share "$@"
        ;;
    *)
        echo "Unknown command: $cmd"
        ;;
esac

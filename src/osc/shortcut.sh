#!/bin/bash
set -e  # Exit on any error
# url shortcut for odoo utils

open_q() {
    local url="$1"
    open "$url" >/dev/null 2>&1 &
}

open_commit() {
    local repo="$1"
    local id="$2"
    case "$repo" in
        oc)
            repo_name="odoo"
            ;;
        oe)
            repo_name="enterprise"
            ;;
        *)
            echo "Usage: commit [oc|oe] <id>"
            return 1
            ;;
    esac
    open_q "https://github.com/odoo/$repo_name/commit/$id"
}

open_pr() {
    local repo="$1"
    local id="$2"
    case "$repo" in
        oc)
            repo_name="odoo"
            ;;
        oe)
            repo_name="enterprise"
            ;;
        *)
            echo "Usage: commit [oc|oe] <id>"
            return 1
            ;;
    esac
    open_q "https://github.com/odoo/$repo_name/pull/$id"
}

multiple_run() {
    COUNT="$1"
    shift

    if [ "$1" = "--" ]; then
        shift
    fi

    for ((i=1; i<=COUNT; i++)); do
        echo "========== RUN $i/$COUNT =========="
        "$@"
        EXIT_CODE=$?

        echo "========== RUN $i/$COUNT finished (exit code: $EXIT_CODE) =========="

        if [ "$EXIT_CODE" -ne 0 ]; then
            echo "Command failed, stopping."
            exit "$EXIT_CODE"
        fi
    done
}

sync_to_origin() {
    local version="$1"
    local current_dir
    local other_dir

    current_dir="$(basename "$PWD")"
    if [ "$current_dir" = "odoo" ]; then
        other_dir="enterprise"
    elif [ "$current_dir" = "enterprise" ]; then
        other_dir="odoo"
    else
        echo "Error: current directory must be 'odoo' or 'enterprise'"
        return 1
    fi
    cd ..

    git -C "$current_dir" fetch origin "$version"
    git -C "$current_dir" rebase "origin/$version"
    git -C "$other_dir" fetch origin "$version"
    git -C "$other_dir" rebase "origin/$version"

    cd "$current_dir" || return 1
}

# Need to test this further
reset_db() {
    local db="$1"
    # psql $db -c "UPDATE res_users SET login='admin' where id=2;"
    # psql $db -c "UPDATE res_users SET password=login;"
    psql $db -c "UPDATE ir_config_parameter SET value='2999-12-31' where key='database.expiration_date'"
    psql $db -c "DELETE from ir_config_parameter where key='database.expiration_reason'"
    # psql $db -c "UPDATE ir_config_parameter SET value = '$(cat /proc/sys/kernel/random/uuid)' WHERE key = 'database.uuid';"
    # psql $db -c "UPDATE ir_cron SET active=false"
    # psql $db -c "UPDATE ir_mail_server SET active=false;"
}

start_claude() {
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

extract_patch_from_claude() {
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
    ssh -p 3022 defl@127.0.0.1 "cd $guest_path && git diff HEAD" > "$patch"
    # ssh claude-vm "cd $guest_path && git diff ." > "$patch"

    echo "Patch saved to $patch"
}

get_diff_from_agent() {
    local repo_path="$(git rev-parse --show-toplevel)"
    local repo_name="$(basename $repo_path)"
    local guest_path="~/GitHub/$repo_name"
    local host_path="$repo_path/tmp"

    mkdir -p "$host_path"
    local patch="$host_path/agent.patch"
    local i=1
    while [[ -f "$patch" ]]; do
        patch="$host_path/agent-$i.patch"
        ((i++))
    done

    # ssh -p 3022 defl@127.0.0.1 "cd $guest_path && git diff HEAD" > "$patch"
    ssh -p 3022 defl@127.0.0.1 bash -s -- "$guest_path" > "$patch" <<'REMOTE'
set -e
cd "$1"

tmp_index=$(mktemp)
export GIT_INDEX_FILE="$tmp_index"
trap 'rm -f "$tmp_index"' EXIT

git read-tree HEAD
git add -N .
git diff HEAD
REMOTE

    echo "Patch saved to $patch"
}

tmux_setup() {
    SESSION="dev-grid"
    # Killing idle sessions
    tmux list-sessions -F '#{session_name}' | while read -r session; do
        active=$(tmux list-panes -t "$session" -a -F '#{pane_current_command}' |
            grep -Ev '^(bash|zsh|fish|sh)$' || true)

        if [ -z "$active" ]; then
            echo "Killing idle session: $session"
            tmux kill-session -t "$session"
        fi
    done
    # tmux kill-server

    # Ctrl+C copies the current tmux buffer to system clipboard
    # Create session with option
    tmux start-server \; \
        set-option -g mouse on \; \
        set-option -g default-terminal "tmux-256color" \; \
        bind-key -n F1 run-shell -b 'tmux show-buffer | xclip -selection clipboard && tmux display-message "Clipboard updated"' \; \
        new-session -d -s "$SESSION"
    # Split vertically: left and right
    tmux split-window -h -t "$SESSION" -p 55
    # Split left side horizontally
    tmux split-window -v -t "$SESSION" -p 66
    # Split remaining bottom-left pane
    tmux split-window -v -t "$SESSION" -p 50
    # Select first pane
    tmux select-pane -t "$SESSION"
    # Attach
    tmux attach-session -t "$SESSION"
}

if [[ $# -lt 1 ]]; then
    echo "Usage: $0 <tag> [<optional parameters>]"
    exit 1
fi

shortcut="$1"
shift

# Else add
#  Shell odoo
#  Venv setup with activate/deactivate
#  Quick list of modified files
# Small python file easy to run for test of syntax ?
# mailgate ! send from file

case "$shortcut" in
    odoo)
        open_q "/home/odoo/GitHub/odoo/"
        ;;
    to|time-off)
        open_q "https://www.odoo.com/odoo/time-off-overview"
        ;;
    doc)
        open_q "https://www.odoo.com/documentation/"
        ;;
    fs|filestore)
        open_q "/home/odoo/.local/share/Odoo/filestore/"
        ;;
    mail)
        open_q "https://mail.google.com/mail/u/0/#inbox"
        ;;
    t|tasks)
        open_q "https://www.odoo.com/odoo/project/49/tasks"
        ;;
    pr)
        open_pr "$1" "$2"
        ;;
    c|commit)
        open_commit "$1" "$2"
        ;;
    oc)
        open_commit "oc" "$1"
        ;;
    oe)
        open_commit "oe" "$1"
        ;;
    mailhog)
        ~/go/bin/MailHog
        ;;
    my-ip)
        curl -4 -s "https://ifconfig.me"; echo
        ;;
    my-pr)
        open_q "https://github.com/pulls/authored?q=state%3Aopen+archived%3Afalse+sort%3Aupdated-desc+author%3A%40me"
        ;;
    my-tasks)
        open_q "https://www.odoo.com/odoo/my-tasks"
        ;;
    mult)
        multiple_run "$@"
        ;;
    sfu)
        cd ~/GitHub/odoo/sfu;
        # my_ip=$(curl -4 -s "https://ifconfig.me");
        my_local_ip=$(ip route get 1.1.1.1 | awk '{for(i=1;i<=NF;i++) if($i=="src") print $(i+1); exit}');
        echo $my_local_ip;
        auth_key=$(openssl rand -base64 32);
        echo $auth_key;
        PROXY=1 PUBLIC_IP="$my_local_ip" AUTH_KEY="$auth_key" npm run start
        ;;
    sync)
        sync_to_origin "$1"
        ;;
    gitdaemon)
        sudo git daemon --user=gitdaemon --group=gitdaemon --reuseaddr --base-path=/home/odoo/GitHub/odoo --listen=192.168.56.1 --port=9418 --verbose
        ;;
    claude)
        start_claude
        ;;
    kill-claude)
        VBoxManage list runningvms | awk -F'"' '{print $2}' | while read -r vm; do
            VBoxManage controlvm "$vm" poweroff
        done
        ;;
    getpatch)
        extract_patch_from_claude "$1"
        ;;
    getdiff)
        get_diff_from_agent
        ;;
    tmux)
        tmux_setup
        ;;
    *)
        echo "Unknown command: $cmd"
        ;;
esac

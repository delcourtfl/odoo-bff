
#!/usr/bin/env bash
set -Eeuo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"

source "$SCRIPT_DIR/config.sh"

usage() {
    echo "Usage: $0 <task>"
    echo
    echo "Host tasks:"
    echo "  git-user       Create gitdaemon user"
    echo "  git-repos      Prepare shared repositories"
    echo "  git-service    Install/start Git daemon"
    echo "  gitdaemon      Run all Git daemon setup tasks"
    echo
    echo "Guest tasks:"
    echo "  updates"
    echo "  ssh"
    echo "  libraries"
    echo "  chrome"
    echo "  claude"
    exit 1
}

run_host() {
    bash "$SCRIPT_DIR/host/$1.sh"
}

run_guest() {
    local task="$1"

    ssh -i "$SSH_KEY" -p "$SSH_PORT" \
        "$VM_USER@$VM_HOST" \
        "bash -s -- '$task'" \
        < "$SCRIPT_DIR/guest/remote-runner.sh"
}

case "${1:-}" in
    git-user)
        run_host gitdaemon-user
        ;;

    git-repos)
        run_host gitdaemon-repos
        ;;

    git-service)
        run_host gitdaemon-service
        ;;

    gitdaemon)
        run_host gitdaemon-user
        run_host gitdaemon-repos
        run_host gitdaemon-service
        ;;

    updates|ssh|libraries|chrome|claude)
        run_guest "$1"
        ;;

    *)
        usage
        ;;
esac

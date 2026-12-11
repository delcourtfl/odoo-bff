# Git daemon
# Need to setup project1/.git/git-daemon-export-ok as well

#!/usr/bin/env bash
set -Eeuo pipefail

# Directory containing ordinary Git working repositories
GIT_ROOT="${GIT_ROOT:-$HOME/projects}"
GIT_PORT="${GIT_PORT:-9418}"

if [[ ! -d "$GIT_ROOT" ]]; then
    echo "Repository directory does not exist: $GIT_ROOT" >&2
    exit 1
fi

case "${1:-start}" in
    start)
        echo "Starting read-only Git daemon"
        echo "Repository root: $GIT_ROOT"
        echo "Port: $GIT_PORT"

        exec git daemon \
            --reuseaddr \
            --verbose \
            --base-path="$GIT_ROOT" \
            --listen=0.0.0.0 \
            --port="$GIT_PORT" \
            --enable=upload-pack \
            --disable=receive-pack \
            "$GIT_ROOT"
        ;;

    *)
        echo "Usage: $0 start"
        exit 1
        ;;
esac

# Repo sharing


#!/usr/bin/env bash
set -Eeuo pipefail

GIT_ROOT="${GIT_ROOT:-$HOME/projects}"

if [[ $# -ne 1 ]]; then
    echo "Usage: $0 <repository-name>"
    exit 1
fi

REPO="$GIT_ROOT/$1"

if [[ ! -d "$REPO/.git" ]]; then
    echo "Not a normal Git working repository: $REPO" >&2
    exit 1
fi

touch "$REPO/.git/git-daemon-export-ok"

echo "Repository enabled for read-only Git daemon:"
echo "$REPO"

# Create daemon user as well ?
sudo useradd \
    --system \
    --user-group \
    --home-dir /var/lib/gitdaemon \
    --create-home \
    --shell /usr/sbin/nologin \
    gitdaemon

sudo mkdir -p /srv/gitdaemon/repos
sudo mkdir -p /srv/gitdaemon/logs

sudo chown -R gitdaemon:gitdaemon /srv/gitdaemon
sudo chmod 750 /srv/gitdaemon

sudo mkdir -p /srv/gitdaemon/repos
sudo chown -R gitdaemon:gitdaemon /srv/gitdaemon
sudo chmod 750 /srv/gitdaemon

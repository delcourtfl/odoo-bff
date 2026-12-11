#!/usr/bin/env bash
set -Eeuo pipefail

# sudo apt-get update
# sudo apt-get install chromium-browser (lighter and doesn't need )
# python ?
# odoo clone ? (git daemon should be setup)
# what else ?

TASK="${1:-}"

SCRIPT_DIR="$HOME/provision"

case "$TASK" in
    bootstrap)
        sudo apt-get update
        sudo apt-get install -y openssh-server curl
        sudo systemctl enable --now ssh
        ;;
    updates)
        sudo apt-get update
        sudo apt-get upgrade -y
        ;;
    ssh)
        sudo systemctl enable --now ssh
        ;;
    libraries)
        sudo apt-get install -y \
            git curl wget \
            build-essential \
            python3 python3-pip python3-venv \
            python3-dev
        ;;
    chrome)
        echo "Install Chromium here"
        ;;
    claude)
        curl -fsSL https://claude.ai/install.sh | bash
        ;;
    gitdaemon)
        echo "Configure Git daemon here"
        ;;
    *)
        echo "Unknown task: $TASK"
        exit 1
        ;;
esac



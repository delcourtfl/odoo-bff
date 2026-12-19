#!/usr/bin/env bash
set -Eeuo pipefail

TASK="${1:-}"

SCRIPT_DIR="$HOME/provision"

case "$TASK" in
    sandbox)
        # https://github.com/odoo/odoo/blob/20.0/setup/sandboxing/bwrap/bwrap-claude.sh
        curl -fsSL https://raw.githubusercontent.com/odoo/odoo/refs/heads/20.0/setup/sandboxing/bwrap/bwrap-claude.sh -o "bwrap-claude.sh"
        ;;
    bwrap)
        sudo apt install bubblewrap
        ;;
    updates)
        sudo apt-get update
        sudo apt-get upgrade -y
        ;;
    libraries)
        sudo apt-get install -y \
            git curl wget \
            build-essential \
            python3 python3-pip python3-venv \
            python3-dev
        ;;
    chrome)
        sudo apt-get update
        sudo apt-get install chromium-browser
        ;;
    claude)
        curl -fsSL https://claude.ai/install.sh | bash
        ;;
    gitdaemon)
        echo "Configure Git daemon here"
        ;;
    clone)
        echo "Configure Git daemon here"
        ;;
    update)
        echo "Update tools script"
        ;;
    core-dep)
        sudo apt-get update
        ;;
    *)
        echo "Unknown task: $TASK"
        exit 1
        ;;
esac

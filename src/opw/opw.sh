#!/bin/bash
set -e  # Exit on any error
# -----------------------------------------------------------------------------
# Manage git worktrees when debugging tickets:
# Check, create if missing, and setup VSCode configs.
# -----------------------------------------------------------------------------

# -----------------------------------------------------------------------------
# Functions
# -----------------------------------------------------------------------------

go_to_worktree() {
    local path="$1"
    local git_path="$2"
    cd "${git_path}"

    # Check if worktree exists and folder is present
    if git worktree list --porcelain | grep -q "^worktree $path$" && [[ -d "$path" ]]; then
        cd "$path"
        return 0
    else
        echo "Worktree or directory missing for path '$path'."
        return 1
    fi
}

create_worktree() {
    local path="$1"
    local git_path="$2"
    local branch="$3"
    local version="$4"
    cd "${git_path}"

    git fetch origin "$version"
    # Check branch locally
    if git show-ref --verify --quiet "refs/heads/$branch"; then
        echo "Using existing branch $branch"
        git worktree add "$path" "$branch" && cd "$path"
    else
        echo "Creating new branch $branch from origin/$version"
        git worktree add -b "$branch" "$path" "origin/$version" && cd "$path"
    fi
}

rename_worktree_branch() {
    local ticket_oc_path="$1"
    local ticket_oe_path="$2"
    local new_branch="$3"

    # Rename OC branch
    cd "$ticket_oc_path"
    git branch -m "$new_branch"

    # Rename OE branch
    cd "$ticket_oe_path"
    git branch -m "$new_branch"

    echo "Renamed worktree branch of '$TICKET_PATH' to '$RENAME_BRANCH'"
}

to_json_array() {
    if [ $# -eq 0 ]; then
        echo '[]'
    else
        printf '%s\n' "$@" | jq -R . | jq -s .
    fi
}

ensure_branch_from_remote() {
    local repo_path="$1"
    local branch="$2"

    cd "$repo_path" || return 1

    if git show-ref --verify --quiet "refs/heads/$branch"; then
        log "(Local branch exists in '$repo_path')"
    else
        if git ls-remote --exit-code --heads dev "$BRANCH"; then
            git fetch dev "$branch:$branch"
            log "(Fetched branch from dev in '$repo_path')"
        else
            log "(Branch will be created in '$repo_path')"
        fi
    fi
}

# -----------------------------------------------------------------------------
# Main script
# -----------------------------------------------------------------------------

CALL_DIR="$PWD"

SCRIPT_DIR=$( cd -- "$( dirname -- "${BASH_SOURCE[0]}" )" &> /dev/null && pwd )
# Parent folder as default path
ODOO_BFF_PATH="$(realpath "$SCRIPT_DIR/../..")"
# Sourcing configuration file
source "$ODOO_BFF_PATH/bff.conf"

# Get ticket opw id
if [[ $# -lt 1 ]]; then
    log "Usage: $0 <ticket_id> [other options: -b branch_to_use, -r new_branch_name]"
    exit 1
fi
if [[ "$1" == "." ]]; then
    TICKET_ID="${CALL_DIR#"$TICKETS_PATH"/}"
    TICKET_ID="${TICKET_ID%%/*}"
    if [[ -z "$TICKET_ID" ]]; then
        log "Error: not in odoo tickets path"
        exit 1
    fi
else
    TICKET_ID="$1"
fi
shift 1

BRANCH=""
RENAME_BRANCH=""
VERSION=""

MOVE_TO=""
REBASE=""

# Optional:
# -b branch (create with existing branch)
# -r branch (rename to given branch)
while [[ $# -gt 0 ]]; do
    case $1 in
        # remove origin prefix before ':'
        -b|--branch)     BRANCH="${2#*:}"; shift 2 ;;
        -r|--rename)     RENAME_BRANCH="$2"; shift 2 ;;
        -v|--version)    VERSION="$2"; shift 2 ;;
        # TODO move / rebase
        # Maybe split into shorter shortcuts without being related to opw ?
        # Or add shortcuts for some of these commands ?
        # Split into opw specific shortcuts/actions and the others
        # -oe|--enterprise)       MOVE_TO="oe"; shift 1 ;;
        # -oc|--community)        MOVE_TO="oc"; shift 1 ;;
        # Testing additional tools
        # --clean)                MOVE_TO="oc"; shift 1 ;;
        # -rb|--rebase)           REBASE="true"; shift 1 ;;
        # -rbe|--rebase-oe)       REBASE="oe"; shift 1 ;;
        # -rbc|--rebase-oc)       REBASE="oc"; shift 1 ;;
        # -s|--shell)       REBASE="oc"; shift 1 ;;
        *) log "Unknown option $1"; exit 1;;
    esac
done

# Parameters
DB_NAME="bugfix-${TICKET_ID}"
DEV_MODE="xml"

# Ticket paths
TICKET_PATH="$TICKETS_PATH/$TICKET_ID"
TICKET_OC_PATH="$TICKET_PATH/odoo"
TICKET_OE_PATH="$TICKET_PATH/enterprise"
PROGRAM_PATH="$TICKET_OC_PATH/odoo-bin"
ADDONS_PATH="$TICKET_OC_PATH/addons,$TICKET_OE_PATH/"

oc_ok=false
oe_ok=false

go_to_worktree "$TICKET_OC_PATH" "$ODOO_OC_PATH" && oc_ok=true
go_to_worktree "$TICKET_OE_PATH" "$ODOO_OE_PATH" && oe_ok=true

if [[ $oc_ok == true && $oe_ok == true ]]; then
    log "Both OC and OE worktrees OK"
    if [[ -n "$RENAME_BRANCH" ]]; then
        rename_worktree_branch "$TICKET_OC_PATH" "$TICKET_OE_PATH" "$RENAME_BRANCH"
    fi
    if [[ -n "$BRANCH" ]]; then
        log "-b branch parameter was ignored as worktree exists"
    fi
else
    log "At least one worktree missing or not ready..."

    if [[ -z "$BRANCH" ]]; then
        # No branch/version given
        while [[ -z "$VERSION" ]]; do
            read -rp "Enter base version: " VERSION
            [[ -z "$VERSION" ]] && log "Version cannot be empty!"
        done
        BRANCH="${VERSION}-opw-${TICKET_ID}--${NAME}"
        log "Base version: $VERSION"
    else
        if [[ -z "$VERSION" ]]; then
            VERSION="${BRANCH%%-opw-*}"
        fi
        log "Base version: $VERSION"
        # Need to check oc and oe for existing branches in dev
        ensure_branch_from_remote "$ODOO_OC_PATH" "$BRANCH"
        ensure_branch_from_remote "$ODOO_OE_PATH" "$BRANCH"
    fi

    # Version check
    if ! git for-each-ref refs/remotes/origin --format='%(refname:strip=3)' | grep -qx "$VERSION"; then
        log "Error: VERSION '$VERSION' not found in origin branches"
        exit 1
    fi

    # For OC
    if [[ $oc_ok != true ]]; then
        create_worktree "$TICKET_OC_PATH" "$ODOO_OC_PATH" "$BRANCH" "$VERSION"
    fi
    # For OE
    if [[ $oe_ok != true ]]; then
        create_worktree "$TICKET_OE_PATH" "$ODOO_OE_PATH" "$BRANCH" "$VERSION"
    fi

    if [[ -n "$RENAME_BRANCH" ]]; then
        # Is OK because the previous branch was not used yet ?
        rename_worktree_branch "$TICKET_OC_PATH" "$TICKET_OE_PATH" "$RENAME_BRANCH"
    fi
fi

VSCODE_PATH="$TICKET_PATH/.vscode"
# Create .vscode directory if it doesn't exist
mkdir -p "${VSCODE_PATH}"

# Only generate launch.json if it does not exist yet
if [ ! -f "${VSCODE_PATH}/launch.json" ]; then

    TEMPLATE_LAUNCH="$ODOO_BFF_PATH/templates/template_launch.json"
    # Generate launch.json from template and update args and program
    jq --arg program "$PROGRAM_PATH" \
        --arg cwd_ticket "$TICKET_OC_PATH" \
        --arg db_name "$DB_NAME" \
        --arg addons_path "$ADDONS_PATH" \
        --arg dev_mode "$DEV_MODE" \
        '
        def odoo_run_args:
            [
            "-d", $db_name,
            "--addons-path=" + $addons_path,
            "--dev=" + $dev_mode,
            "--http-port", "8069",
            "--smtp=0.0.0.0:1025",
            "--smtp-port=0",
            "--smtp-user=admin",
            "--smtp-password=admin"
            ];

        def odoo_test_args:
            [
            "-d", $db_name,
            "--addons-path=" + $addons_path,
            "--dev=" + $dev_mode,
            "-i", "",
            "--test-tags", "",
            "--stop-after-init"
            ];

        .configurations |= map(
            if .name == "Odoo Run" then
                .program = $program
                | .args = odoo_run_args
                | .cwd = $cwd_ticket
            elif .name == "Odoo Test" then
                .program = $program
                | .args = odoo_test_args
                | .cwd = $cwd_ticket
            else
            .
            end
        )
        ' "${TEMPLATE_LAUNCH}" > "${VSCODE_PATH}/launch.json"

    log "Generated launch.json:"
fi

TEMPLATE_WORKSPACE="$ODOO_BFF_PATH/templates/template_workspace.json"
# Switch ticket_id in workspace
jq --arg ticket "${TICKETS_FOLDER}/${TICKET_ID}/" '
  .folders |=
    (map(select(.path | startswith("${TICKETS_FOLDER}/") | not)) + [{"path": $ticket}])
' ${TEMPLATE_WORKSPACE} > ${WORKSPACE_PATH}

# -----------------------------------------------------------------------------

log "Ticket ${TICKET_ID} is ready!"
log "Go to :"

# Back to enterprise if called from it
if [[ "$CALL_DIR" == "${TICKET_OE_PATH}"* ]]; then
    echo "${TICKET_OE_PATH}"
else
    echo "${TICKET_OC_PATH}"
fi

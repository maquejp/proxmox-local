#!/usr/bin/env bash

# ==============================================================================
# Standalone Frontend Setup
# ==============================================================================

LIB_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/lib" && pwd)"

source "${LIB_DIR}/vm.sh"
source "${LIB_DIR}/shell.sh"
source "${LIB_DIR}/project/runtimes/node.sh"
source "${LIB_DIR}/project/generators/vite-react.sh"
source "${LIB_DIR}/project/generators/angular.sh"
source "${LIB_DIR}/project/git.sh"

DEV_USER="dev"
VMID=""
VM_IP=""
SSH_PRIVATE_KEY="/root/.ssh/id_ed25519_vm_admin"

PROJECT_NAME=""
FRONTEND=""
GIT_USER_NAME="Developer"
GIT_USER_EMAIL="dev@example.com"
INIT_GIT="y"

error() {
    echo "Error: $*" >&2
    exit 1
}

prompt_choice() {
    local prompt="$1"
    local max="$2"
    local choice

    while true; do
        read -r -p "$prompt" choice
        if [[ "$choice" =~ ^[1-9][0-9]*$ ]] && (( choice <= max )); then
            printf '%s\n' "$choice"
            return
        fi
        echo "Invalid choice. Please enter a number between 1 and $max." >&2
    done
}

prompt_vmid() {
    echo "Available VMs:"
    qm list | awk 'NR>1 {print "  " $1 " - " $2 " (" $3 ")"}'
    echo

    while true; do
        read -r -p "VM ID: " VMID
        if [[ -z "$VMID" ]]; then
            echo "VM ID cannot be empty. Please try again." >&2
            continue
        fi
        if [[ ! "$VMID" =~ ^[0-9]+$ ]]; then
            echo "VM ID must be numeric. Please try again." >&2
            continue
        fi
        if ! qm status "$VMID" &>/dev/null; then
            echo "VM ID $VMID does not exist. Please try again." >&2
            continue
        fi
        break
    done
}

prompt_project_name() {
    read -r -p "Project name: " PROJECT_NAME
    if [[ -z "$PROJECT_NAME" ]]; then
        error "Project name cannot be empty"
    fi
}

prompt_frontend() {
    echo
    echo "Frontend Framework:"
    echo "  1) Vite + React"
    echo "  2) Angular"

    local choice
    choice=$(prompt_choice "Choice: " 2)

    case "$choice" in
        1) FRONTEND="vite-react" ;;
        2) FRONTEND="angular" ;;
    esac
}

usage() {
    echo "Usage:"
    echo "  $0 [options]"
    echo
    echo "Options:"
    echo "  --vm VMID             VM ID to generate frontend on"
    echo "  --name NAME           Frontend project name"
    echo "  --framework FRAMEWORK Framework (vite-react, angular)"
    echo "  --no-git              Skip git initialization"
    echo "  -h, --help            Show this help message"
    echo
    exit 0
}

while [[ $# -gt 0 ]]; do
    case "$1" in
        --vm)
            [[ $# -lt 2 ]] && error "--vm requires a VM ID"
            VMID="$2"
            shift 2
            ;;
        --name)
            [[ $# -lt 2 ]] && error "--name requires a project name"
            PROJECT_NAME="$2"
            shift 2
            ;;
        --framework)
            [[ $# -lt 2 ]] && error "--framework requires a framework name"
            FRONTEND="$2"
            shift 2
            ;;
        --no-git)
            INIT_GIT="n"
            shift
            ;;
        -h|--help)
            usage
            ;;
        *)
            error "Unknown option: $1"
            ;;
    esac
done

if [[ -z "$VMID" ]]; then
    prompt_vmid
fi

validate_vmid
validate_vm_running
VM_IP=$(get_vm_ip)
validate_ssh

if [[ -z "$PROJECT_NAME" ]]; then
    prompt_project_name
fi

if [[ -z "$FRONTEND" ]]; then
    prompt_frontend
fi

local_project_dir="/home/${DEV_USER}/${PROJECT_NAME}"
if run_remote test -e "$local_project_dir"; then
    error "Project directory already exists on VM: $local_project_dir"
fi

echo "=== Scaffolding Frontend Project ==="
echo "VM ID:        $VMID ($VM_IP)"
echo "Project Name: $PROJECT_NAME"
echo "Framework:    $FRONTEND"
echo

case "$FRONTEND" in
    vite-react)
        exec "${LIB_DIR}/../bin/frontend/setup-vite-react.sh" \
            --vm "$VMID" \
            --name "$PROJECT_NAME"
        ;;
    angular)
        exec "${LIB_DIR}/../bin/frontend/setup-angular.sh" \
            --vm "$VMID" \
            --name "$PROJECT_NAME"
        ;;
    *)
        error "Unsupported frontend framework: '$FRONTEND'"
        ;;
esac

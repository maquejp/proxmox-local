#!/usr/bin/env bash

# ==============================================================================
# Standalone MariaDB Generator / Installer
# ==============================================================================

LIB_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../../lib" && pwd)"

source "${LIB_DIR}/vm.sh"
source "${LIB_DIR}/shell.sh"
source "${LIB_DIR}/project/runtimes/mariadb.sh"

DEV_USER="dev"
VMID=""
VM_IP=""
SSH_PRIVATE_KEY="/root/.ssh/id_ed25519_vm_admin"

PROJECT_NAME=""
DATABASE_VERSION="11.4"

error() {
    echo "Error: $*" >&2
    exit 1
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
    read -r -p "Project / Database name: " PROJECT_NAME
    if [[ -z "$PROJECT_NAME" ]]; then
        error "Project name cannot be empty"
    fi
}

usage() {
    echo "Usage:"
    echo "  $0 [options]"
    echo
    echo "Options:"
    echo "  --vm VMID             VM ID to provision MariaDB on"
    echo "  --name NAME           Project or database name"
    echo "  --version VERSION     MariaDB version (11.4, 10.11) [default: 11.4]"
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
            [[ $# -lt 2 ]] && error "--name requires a name"
            PROJECT_NAME="$2"
            shift 2
            ;;
        --version)
            [[ $# -lt 2 ]] && error "--version requires a version"
            DATABASE_VERSION="$2"
            shift 2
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

echo "=== Provisioning MariaDB ==="
echo "VM ID:      $VMID ($VM_IP)"
echo "DB Name:    $PROJECT_NAME"
echo "Version:    $DATABASE_VERSION"
echo

install_mariadb "$DATABASE_VERSION"

echo
echo "MariaDB database created successfully."

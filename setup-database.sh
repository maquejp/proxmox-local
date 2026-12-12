#!/usr/bin/env bash

# ==============================================================================
# Standalone Database Provisioner
# ==============================================================================

LIB_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/lib" && pwd)"

source "${LIB_DIR}/vm.sh"
source "${LIB_DIR}/shell.sh"
source "${LIB_DIR}/project/runtimes/postgresql.sh"
source "${LIB_DIR}/project/runtimes/mariadb.sh"
source "${LIB_DIR}/project/runtimes/mongodb.sh"

DEV_USER="dev"
VMID=""
VM_IP=""
SSH_PRIVATE_KEY="/root/.ssh/id_ed25519_vm_admin"

PROJECT_NAME=""
DATABASE_ENGINE=""
DATABASE_VERSION=""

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

prompt_database_engine() {
    echo
    echo "Database engine:"
    echo "  1) PostgreSQL"
    echo "  2) MariaDB"
    echo "  3) MongoDB"

    local choice
    choice=$(prompt_choice "Choice: " 3)

    case "$choice" in
        1) DATABASE_ENGINE="postgresql" ;;
        2) DATABASE_ENGINE="mariadb" ;;
        3) DATABASE_ENGINE="mongodb" ;;
    esac
}

prompt_database_version() {
    echo
    echo "Database version for $DATABASE_ENGINE:"

    case "$DATABASE_ENGINE" in
        postgresql)
            echo "  1) PostgreSQL 17 (Latest)"
            echo "  2) PostgreSQL 16"
            echo "  3) PostgreSQL 15"
            local choice
            choice=$(prompt_choice "Choice: " 3)
            case "$choice" in
                1) DATABASE_VERSION="17" ;;
                2) DATABASE_VERSION="16" ;;
                3) DATABASE_VERSION="15" ;;
            esac
            ;;
        mariadb)
            echo "  1) MariaDB 11.4 (LTS)"
            echo "  2) MariaDB 10.11 (LTS)"
            local choice
            choice=$(prompt_choice "Choice: " 2)
            case "$choice" in
                1) DATABASE_VERSION="11.4" ;;
                2) DATABASE_VERSION="10.11" ;;
            esac
            ;;
        mongodb)
            echo "  1) MongoDB 8.0 (Latest)"
            echo "  2) MongoDB 7.0"
            local choice
            choice=$(prompt_choice "Choice: " 2)
            case "$choice" in
                1) DATABASE_VERSION="8.0" ;;
                2) DATABASE_VERSION="7.0" ;;
            esac
            ;;
    esac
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
    echo "  --vm VMID             VM ID to provision database on"
    echo "  --name NAME           Project or database name"
    echo "  --engine ENGINE       postgresql, mariadb, or mongodb"
    echo "  --version VERSION     Engine version (e.g., 17, 16, 11.4, 8.0)"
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
        --engine)
            [[ $# -lt 2 ]] && error "--engine requires an engine name"
            DATABASE_ENGINE="$2"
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

if [[ -z "$DATABASE_ENGINE" ]]; then
    prompt_database_engine
fi

if [[ -z "$DATABASE_VERSION" ]]; then
    prompt_database_version
fi

echo "=== Provisioning Database ==="
echo "VM ID:            $VMID ($VM_IP)"
echo "Project / DB:     $PROJECT_NAME"
echo "Database Engine:  $DATABASE_ENGINE"
echo "Engine Version:   $DATABASE_VERSION"
echo

case "$DATABASE_ENGINE" in
    postgresql)
        exec "${LIB_DIR}/../bin/database/setup-postgresql.sh" \
            --vm "$VMID" \
            --name "$PROJECT_NAME" \
            --version "$DATABASE_VERSION"
        ;;
    mariadb)
        exec "${LIB_DIR}/../bin/database/setup-mariadb.sh" \
            --vm "$VMID" \
            --name "$PROJECT_NAME" \
            --version "$DATABASE_VERSION"
        ;;
    mongodb)
        exec "${LIB_DIR}/../bin/database/setup-mongodb.sh" \
            --vm "$VMID" \
            --name "$PROJECT_NAME" \
            --version "$DATABASE_VERSION"
        ;;
    *)
        error "Database engine '$DATABASE_ENGINE' is not supported."
        ;;
esac

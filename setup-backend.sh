#!/usr/bin/env bash

# ==============================================================================
# Standalone Backend Setup
# ==============================================================================

LIB_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/lib" && pwd)"

source "${LIB_DIR}/vm.sh"
source "${LIB_DIR}/shell.sh"

source "${LIB_DIR}/project/runtimes/node.sh"
source "${LIB_DIR}/project/runtimes/php.sh"
source "${LIB_DIR}/project/runtimes/java.sh"

source "${LIB_DIR}/project/runtimes/postgresql.sh"
source "${LIB_DIR}/project/runtimes/mariadb.sh"
source "${LIB_DIR}/project/runtimes/mongodb.sh"

source "${LIB_DIR}/project/generators/express.sh"
source "${LIB_DIR}/project/generators/laravel.sh"
source "${LIB_DIR}/project/generators/spring-boot.sh"

source "${LIB_DIR}/project/git.sh"

DEV_USER="dev"
VMID=""
VM_IP=""
SSH_PRIVATE_KEY="/root/.ssh/id_ed25519_vm_admin"

PROJECT_NAME=""
BACKEND=""

DATABASE_ENGINE=""
DATABASE_VERSION=""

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

prompt_backend() {
    echo
    echo "Backend Framework / Runtime:"
    echo "  1) Express (TypeScript)"
    echo "  2) Laravel (PHP)"
    echo "  3) Spring Boot (Java)"

    local choice
    choice=$(prompt_choice "Choice: " 3)

    case "$choice" in
        1) BACKEND="express" ;;
        2) BACKEND="laravel" ;;
        3) BACKEND="spring-boot" ;;
    esac
}

prompt_database_optional() {
    echo
    read -r -p "Provision local database for this backend now? [y/N]: " choice
    if [[ "$choice" =~ ^[Yy]$ ]]; then
        echo
        echo "Database Engine:"
        echo "  1) PostgreSQL"
        echo "  2) MariaDB"
        echo "  3) MongoDB"
        local eng_choice
        eng_choice=$(prompt_choice "Choice: " 3)
        case "$eng_choice" in
            1) DATABASE_ENGINE="postgresql" ;;
            2) DATABASE_ENGINE="mariadb" ;;
            3) DATABASE_ENGINE="mongodb" ;;
        esac

        echo
        echo "Database Version for $DATABASE_ENGINE:"
        case "$DATABASE_ENGINE" in
            postgresql)
                echo "  1) PostgreSQL 17 (Latest)"
                echo "  2) PostgreSQL 16"
                echo "  3) PostgreSQL 15"
                local ver_choice
                ver_choice=$(prompt_choice "Choice: " 3)
                case "$ver_choice" in
                    1) DATABASE_VERSION="17" ;;
                    2) DATABASE_VERSION="16" ;;
                    3) DATABASE_VERSION="15" ;;
                esac
                ;;
            mariadb)
                echo "  1) MariaDB 11.4 (LTS)"
                echo "  2) MariaDB 10.11 (LTS)"
                local ver_choice
                ver_choice=$(prompt_choice "Choice: " 2)
                case "$ver_choice" in
                    1) DATABASE_VERSION="11.4" ;;
                    2) DATABASE_VERSION="10.11" ;;
                esac
                ;;
            mongodb)
                echo "  1) MongoDB 8.0 (Latest)"
                echo "  2) MongoDB 7.0"
                local ver_choice
                ver_choice=$(prompt_choice "Choice: " 2)
                case "$ver_choice" in
                    1) DATABASE_VERSION="8.0" ;;
                    2) DATABASE_VERSION="7.0" ;;
                esac
                ;;
        esac
    fi
}

usage() {
    echo "Usage:"
    echo "  $0 [options]"
    echo
    echo "Options:"
    echo "  --vm VMID                 VM ID to generate backend on"
    echo "  --name NAME               Backend project name"
    echo "  --framework FRAMEWORK     Framework (express, laravel, spring-boot)"
    echo "  --db-engine ENGINE        Optional DB engine (postgresql, mariadb, mongodb)"
    echo "  --db-version VERSION      Optional DB version"
    echo "  --no-git                  Skip git initialization"
    echo "  -h, --help                Show this help message"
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
            BACKEND="$2"
            shift 2
            ;;
        --db-engine)
            [[ $# -lt 2 ]] && error "--db-engine requires an engine name"
            DATABASE_ENGINE="$2"
            shift 2
            ;;
        --db-version)
            [[ $# -lt 2 ]] && error "--db-version requires a version"
            DATABASE_VERSION="$2"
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

if [[ -z "$BACKEND" ]]; then
    prompt_backend
fi

if [[ -z "$DATABASE_ENGINE" ]]; then
    prompt_database_optional
fi

local_project_dir="/home/${DEV_USER}/${PROJECT_NAME}"
if run_remote test -e "$local_project_dir"; then
    error "Project directory already exists on VM: $local_project_dir"
fi

echo "=== Scaffolding Backend Project ==="
echo "VM ID:        $VMID ($VM_IP)"
echo "Project Name: $PROJECT_NAME"
echo "Framework:    $BACKEND"

if [[ -n "$DATABASE_ENGINE" ]]; then
    echo "Database:     $DATABASE_ENGINE ($DATABASE_VERSION)"
fi
echo

case "$BACKEND" in
    express)
        "${LIB_DIR}/../bin/backend/setup-express.sh" \
            --vm "$VMID" \
            --name "$PROJECT_NAME"
        ;;
    laravel)
        "${LIB_DIR}/../bin/backend/setup-laravel.sh" \
            --vm "$VMID" \
            --name "$PROJECT_NAME"
        ;;
    spring-boot)
        "${LIB_DIR}/../bin/backend/setup-spring-boot.sh" \
            --vm "$VMID" \
            --name "$PROJECT_NAME"
        ;;
    *)
        error "Unsupported backend framework: '$BACKEND'"
        ;;
esac

if [[ -n "$DATABASE_ENGINE" ]]; then
    echo
    echo "Provisioning local database..."
    case "$DATABASE_ENGINE" in
        postgresql)
            "${LIB_DIR}/../bin/database/setup-postgresql.sh" \
                --vm "$VMID" \
                --name "$PROJECT_NAME" \
                --version "$DATABASE_VERSION"
            ;;
        mariadb)
            "${LIB_DIR}/../bin/database/setup-mariadb.sh" \
                --vm "$VMID" \
                --name "$PROJECT_NAME" \
                --version "$DATABASE_VERSION"
            ;;
        mongodb)
            "${LIB_DIR}/../bin/database/setup-mongodb.sh" \
                --vm "$VMID" \
                --name "$PROJECT_NAME" \
                --version "$DATABASE_VERSION"
            ;;
        *)
            error "Database engine '$DATABASE_ENGINE' is not supported."
            ;;
    esac
fi

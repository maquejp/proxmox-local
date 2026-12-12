# Proxmox Development Environment

Scripts and configuration for provisioning development virtual machines on a personal Proxmox VE server.

The goal is to provide a simple, reproducible and maintainable way to create isolated development environments for different projects.

## Principles

- **Rocky Linux by default**
- Use another OS only when a project has a specific technical requirement
- Provision VMs directly through scripts
- Use Cloud-Init for initial VM configuration
- Use SSH keys instead of passwords
- Use static IP addresses for predictable VM access
- Keep VM provisioning separate from project setup
- Keep VM deletion separate from VM provisioning
- Avoid Proxmox templates unless they become useful later
- Prefer simple and explicit configuration over automation complexity
- Follow KISS, DRY and SOLID principles where applicable

## Architecture

The environment is divided into separate responsibilities:

    create-dev-vm.sh
            |
            | VM provisioning
            v
       Rocky Linux VM
            |
            +-----------------------+
            |                       |
            v                       v
    setup-dev-shell.sh      setup-dev-project.sh
            |                       |
            | Base developer        | Project-specific
            | shell environment     | environment
            v                       v
       Developer tools        Application stack

                    |
                    v
            delete-dev-vm.sh
                    |
                    | VM cleanup
                    v
              VM removed

The scripts have deliberately separate responsibilities:

- `create-dev-vm.sh` provisions the infrastructure
- `setup-dev-shell.sh` configures the common developer environment
- `setup-dev-project.sh` configures a project environment or delegates to single-concern setup scripts
- `setup-frontend.sh` scaffolds frontend projects (Vite + React, Angular)
- `setup-backend.sh` scaffolds backend applications (Express, Laravel, Spring Boot) with optional local database
- `setup-database.sh` provisions standalone database engines (PostgreSQL, MariaDB, MongoDB)
- `delete-dev-vm.sh` completely removes a development VM

## VM Provisioning

`create-dev-vm.sh` is responsible for creating and configuring a development VM on Proxmox.

It handles infrastructure-level concerns such as:

- VM creation
- CPU and memory allocation
- VM disk
- network configuration
- static IP configuration
- Cloud-Init
- SSH access
- QEMU Guest Agent
- base operating system configuration
- automatic VM startup

It should not contain project-specific configuration.

## Developer Shell Setup

`setup-dev-shell.sh` is responsible for configuring the common developer shell environment inside an existing development VM.

It currently handles:

- Rocky Linux package updates
- CRB repository configuration
- EPEL configuration
- Git installation
- `bat`
- `ripgrep`
- `eza`
- Starship
- user-local `PATH`
- `TERM` environment variable configuration (`export TERM=xterm-256color`)
- Bash aliases
- Git aliases
- Node/npm aliases
- Starship configuration

The shell setup is intentionally independent from project-specific tooling.

## Project Setup

`setup-dev-project.sh` is an interactive configuration wizard responsible for preparing a development environment inside an existing VM.

It handles:

- **Project Name & Source selection**: Support for both brand-new project scaffolding or cloning an existing Git repository.
- **Automated SSH Configuration**: Dedicated GitHub SSH key generation, secure permission management, automated SSH client config generation, adding GitHub host key to `known_hosts`, and interactive testing of authentication.
- **Runtime Installation**: Automatically updates the target VM to install Node.js 24, PHP 8.4 (via Remi repo) and Composer, or Java 25 (OpenJDK).
- **Framework & Application Scaffolding**: Automatically installs requirements and scaffolds Vite + React (TypeScript), Angular, Express (TypeScript configuration with ES Modules, watch-scripts, and server templates), Laravel, or Spring Boot (Java 25 web starter).
- **Database Provisioning**: Prompts for and provisions local engine installations (PostgreSQL 15/16/17, MariaDB 10.11/11.4, MongoDB 7.0/8.0), configures dedicated databases, users, permissions, and sets up appropriate PHP drivers (e.g. `php-pgsql`, `php-mysqlnd`). Or integrates with connection configurations for dedicated external database VMs.
- **Git Initialization**: Automatically configures the Git author name and email inside the repository.

The project setup workflow remains separate from generic VM provisioning and developer shell setup.

## VM Deletion

`delete-dev-vm.sh` is responsible for completely removing a development VM from Proxmox.

Development VMs are intended to be disposable. If a VM becomes unusable, it should be possible to remove it and recreate it rather than relying on undocumented manual configuration.

The script supports both interactive and direct VM selection.

Interactive mode:

    ./delete-dev-vm.sh

This displays the available VMs and allows the user to select the VM to delete.

A specific VM can also be selected directly:

    ./delete-dev-vm.sh 201

The script:

- validates the VM ID
- verifies that the VM exists
- prevents deletion of protected VMs
- asks for confirmation
- gracefully shuts down a running VM
- destroys the VM with `qm destroy --purge`
- verifies that the VM has been removed

Protected VM IDs are configured in the script (and can be overridden via the `PROTECTED_VMIDS_OVERRIDE` environment variable):

    PROTECTED_VMIDS=(100)

Multiple VMs can be protected:

    PROTECTED_VMIDS=(100 201 250)

    # Or override via environment
    PROTECTED_VMIDS_OVERRIDE="100 201" ./delete-dev-vm.sh

Protected VMs remain visible in the interactive VM list but cannot be deleted by the script.

The deletion script only removes the VM and its associated Proxmox resources. It does not remove files outside the VM itself, such as:

- project repositories
- provisioning scripts
- Cloud-Init source images
- SSH keys
- other files on the Proxmox host

## Default Operating System

The default operating system is:

**_Rocky Linux_**

Development VMs use the Rocky Linux GenericCloud image together with Cloud-Init.

The Rocky image is used as the source disk and imported into the Proxmox VM storage when creating a VM.

Other distributions may be supported when required by a specific project or technology.

Examples of legitimate reasons to use another OS could include:

- vendor-specific software requirements
- incompatible packages
- tooling that officially targets another distribution
- testing a specific operating system

The default should remain Rocky Linux whenever there is no technical reason to deviate from it.

## VM Configuration

The current default development VM configuration is:

| Setting            | Default        |
| ------------------ | -------------- |
| Operating system   | Rocky Linux    |
| CPU                | 6 cores        |
| Memory             | 16 GB          |
| Disk               | 20 GB          |
| Storage            | `local-lvm`    |
| Network bridge     | `vmbr0`        |
| Network            | VirtIO         |
| IP configuration   | Static IPv4    |
| Gateway            | `192.168.88.1` |
| Machine type       | `q35`          |
| BIOS               | SeaBIOS        |
| CPU type           | `host`         |
| Cloud-Init         | Enabled        |
| QEMU Guest Agent   | Enabled        |
| SSH authentication | SSH public key |
| VM startup         | Automatic      |

The defaults can be overridden when creating a VM.

## VM Naming and Addressing

VM IDs and IP addresses are explicitly selected when creating a VM.

For example:

    VM ID    IP address

    201      192.168.88.201
    202      192.168.88.202
    203      192.168.88.203
    204      192.168.88.204
    205      192.168.88.205

The provisioning script validates that:

- the VM ID is valid and available
- the IP address is valid
- the IP address is not already configured on another VM

The script does not automatically allocate VM IDs or IP addresses.

This keeps the infrastructure predictable and easy to understand.

## SSH Access

Development VMs use SSH key authentication.

The Proxmox host stores the SSH key pair used to access the development VMs:

    /root/.ssh/id_ed25519_vm_admin
    /root/.ssh/id_ed25519_vm_admin.pub

The public key is injected into the VM through Cloud-Init.

The private key remains on the Proxmox host and is used by administration scripts such as `setup-dev-shell.sh`.

The default Cloud-Init user is:

    dev

Example manual connection:

    ssh \
        -i /root/.ssh/id_ed25519_vm_admin \
        dev@192.168.88.205

## Repository Structure

The structure is intentionally kept modular.

    .
    ├── README.md
    ├── create-dev-vm.sh
    ├── delete-dev-vm.sh
    ├── setup-dev-shell.sh
    ├── setup-dev-project.sh
    ├── setup-frontend.sh
    ├── setup-backend.sh
    ├── setup-database.sh
    ├── bin/
    │   ├── frontend/
    │   │   ├── setup-angular.sh
    │   │   └── setup-vite-react.sh
    │   ├── backend/
    │   │   ├── setup-express.sh
    │   │   ├── setup-laravel.sh
    │   │   └── setup-spring-boot.sh
    │   └── database/
    │       ├── setup-mariadb.sh
    │       ├── setup-mongodb.sh
    │       └── setup-postgresql.sh
    ├── templates/
    │   └── aliases
    └── lib/
        ├── common.sh
        ├── config.sh
        ├── shell.sh
        ├── vm.sh
        └── project/
            ├── existing-repository.sh
            ├── generators/
            ├── github-ssh.sh
            ├── git.sh
            ├── new-project.sh
            ├── prompts.sh
            ├── runtimes/
            ├── summary.sh
            └── ...

The structure may evolve as requirements become clearer.

## Usage

### Create a Development VM

The minimum required parameters are:

- VM name
- VM ID
- static IP address

Example:

    ./create-dev-vm.sh \
        --name taskmanager \
        --id 201 \
        --ip 192.168.88.201

This creates a VM using the default configuration:

    CPU:      6 cores
    Memory:   16 GB
    Disk:     20 GB
    IP:       192.168.88.201

The VM is automatically started after provisioning.

Defaults can be overridden:

    ./create-dev-vm.sh \
        --name big-project \
        --id 202 \
        --ip 192.168.88.202 \
        --cores 8 \
        --memory 24G \
        --disk 100G

        # Override Rocky image path if needed
    ./create-dev-vm.sh \
        --name test \
        --id 203 \
        --ip 192.168.88.203 \
        --ssh-public-key /root/id_ed25519.pub \
        --rocky-image /var/lib/vz/template/qcow2/Rocky-10-GenericCloud-Base.latest.x86_64.qcow2

> **Note on Upstream Image Downloads:**  
> When downloading Rocky Linux cloud images, always download using the `.latest.` URL (e.g. `https://dl.rockylinux.org/pub/rocky/10/images/x86_64/Rocky-10-GenericCloud-Base.latest.x86_64.qcow2`). Specific version/date URL links expire when newer point releases are published upstream, resulting in `HTTP 404 Not Found` errors.

### Delete a Development VM

To interactively select a VM for deletion:

    ./delete-dev-vm.sh

To delete a specific VM:

    ./delete-dev-vm.sh 201

To skip confirmation (non-interactive):

    ./delete-dev-vm.sh 201 --yes

To force stop if shutdown times out:

    ./delete-dev-vm.sh 201 --force

To preview actions without executing:

    ./delete-dev-vm.sh --dry-run 201

To customize shutdown timeout:

    ./delete-dev-vm.sh 201 --shutdown-timeout 120

The script asks for confirmation before permanently deleting the VM (unless `--yes` is used).
Protected VM IDs cannot be deleted by the script.

### Configure the Developer Shell

After the VM has been created and started, the common developer shell environment can be configured interactively or directly:

    # Interactive selection
    ./setup-dev-shell.sh

    # Direct VM selection
    ./setup-dev-shell.sh --vm 201

The script connects to the VM through SSH and configures the `dev` user's shell environment.

It installs and configures:

- Git
- `bat`
- `ripgrep`
- `eza`
- Starship
- Bash aliases
- Git aliases
- Node/npm aliases
- local user `PATH`

The script is designed to be idempotent where practical. Running it again should not create duplicate shell configuration entries or reinstall components unnecessarily.

After the setup completes, reconnect to the VM:

    ssh \
        -i /root/.ssh/id_ed25519_vm_admin \
        dev@192.168.88.201

### Configure a Project

The project setup script will prepare a development environment inside an existing VM.

To run the interactive project wizard:

    ./setup-dev-project.sh --vm 201

Or use single-concern scripts directly for focused provisioning tasks:

```bash
# Direct framework / database scripts under bin/
./bin/frontend/setup-angular.sh --vm 201 --name angular-app
./bin/backend/setup-laravel.sh --vm 201 --name laravel-api
./bin/database/setup-postgresql.sh --vm 201 --name myapp --version 17

# High-level concern entry points
./setup-database.sh --vm 201 --name myapp --engine postgresql --version 17
./setup-frontend.sh --vm 201 --name frontend-app --framework vite-react
./setup-backend.sh --vm 201 --name backend-api --framework express --db-engine postgresql --db-version 17
```

This launches a prompt sequence to gather options, outputting a summary of the configuration before starting configuration:

1. **Project Name**: Folder name inside `/home/dev/`.
2. **Project Source**: Select between a **New project** (to scaffold a fresh app) or **Existing repository** (interactive git clone).
3. **Automated SSH Setup** (for GitHub SSH URLs): Generates key pair `id_ed25519_github`, outputs the public key for you to add to GitHub, tests the authentication, and clones the repository.
4. **Runtime & Framework Selection**: Select frontend (Vite+React or Angular) or backend (Express, Laravel, or Spring Boot). Runtimes (Node 24, PHP 8.4 + Composer, Java 25 OpenJDK) are automatically installed based on selections.
5. **Database Configuration & Versioning**: Choice between None, Local Database (PostgreSQL 15/16/17, MariaDB 10.11/11.4, MongoDB 7.0/8.0 with dedicated database and credentials automatically created), or Existing VM.
6. **Git Config**: Automatically configures name and email for local commits.

## Development Workflow

The intended workflow is:

    1. Create VM
           |
           v
    2. Rocky Linux + Cloud-Init
           |
           v
    3. VM starts automatically
           |
           v
    4. Configure developer shell
           |
           v
    5. Setup project
           |
           v
    6. Clone or create project
           |
           v
    7. Develop
           |
           v
    8. Delete and recreate VM when necessary

Development VMs are intended to be disposable.

If a VM becomes unusable, it should be possible to recreate it rather than relying on undocumented manual configuration.

## Design Goals

The scripts should make it possible to:

1. Create a clean development VM quickly.
2. Recreate a VM without relying on undocumented manual steps.
3. Completely remove a development VM when it is no longer needed.
4. Keep infrastructure configuration independent from application projects.
5. Make the resulting environment understandable and debuggable.
6. Use predictable VM IDs and IP addresses.
7. Keep the provisioning process simple.
8. Avoid unnecessary infrastructure tooling.
9. Provide a consistent base developer shell across development VMs.
10. Support both existing repositories and new projects.

## Non-Goals

This project is not intended to become a general-purpose infrastructure automation framework.

It does not currently aim to provide:

- multi-node Proxmox management
- high-availability configuration
- cluster orchestration
- complex configuration management
- automatic production deployment
- a large collection of pre-built VM templates
- automatic project-specific infrastructure provisioning

## Current Status

🚧 **Work in progress**

The following has been validated:

- Rocky Linux GenericCloud image
- Cloud-Init configuration
- static IP configuration
- SSH key authentication
- QEMU Guest Agent
- VM networking
- DNS and Internet connectivity
- VM ID validation
- IP address validation
- configurable CPU, memory and disk defaults
- automated Rocky Linux disk import
- automated disk configuration
- automated Cloud-Init configuration
- automated SSH key configuration
- automated static network configuration
- automated QEMU Guest Agent configuration
- automated VM startup
- automated VM provisioning
- complete development VM deletion
- protected VM deletion prevention
- interactive VM deletion
- dry-run, force stop, and non-interactive deletion options
- developer shell provisioning
- Git installation
- `bat` installation
- `ripgrep` installation
- `eza` installation
- Starship installation
- Bash alias configuration
- Git alias configuration
- Node/npm alias configuration
- user-local `PATH` configuration
- Resilient binary downloads with retries
- Post-installation version verification for tools

### VM Provisioning Validation

`create-dev-vm.sh` has been validated by creating development VMs end-to-end.

The resulting VM has been verified for:

- correct Proxmox configuration
- correct disk and storage configuration
- Cloud-Init user configuration
- Cloud-Init network configuration
- static IP connectivity
- SSH access using the configured public key
- QEMU Guest Agent availability
- automatic VM startup

The current provisioning workflow is:

1. Validate VM parameters
2. Validate the Rocky Linux GenericCloud image
3. Create the Proxmox VM
4. Import the Rocky Linux GenericCloud image
5. Configure the VM disk
6. Configure Cloud-Init
7. Configure SSH key authentication
8. Configure the static network
9. Enable QEMU Guest Agent
10. Start the VM

### VM Deletion Validation

`delete-dev-vm.sh` has been validated by creating and subsequently deleting a development VM.

The deletion workflow has been verified for:

- interactive VM selection
- protected VM identification
- VM confirmation
- deletion of a development VM
- removal of the VM disk
- removal of the VM configuration
- verification that the deleted VM no longer exists

### Developer Shell Validation

`setup-dev-shell.sh` has been validated against a freshly provisioned Rocky Linux development VM.

The resulting shell environment has been verified for:

- Git availability
- `bat`
- `ripgrep`
- `eza`
- Starship
- user-local executable `PATH`
- Bash aliases
- Git aliases
- Node/npm aliases
- Starship prompt configuration

The shell setup downloads user-level tools such as `eza` and Starship **inside the development VM**, not on the Proxmox host.

For example, the `eza` binary is installed under:

    ~/.local/bin/eza

on the development VM.

The Proxmox host only executes the SSH-based provisioning commands.

### Project Setup Validation

`setup-dev-project.sh` has been implemented and validated.

The project setup has been verified for:

- Automatic interactive prompt flow and validations
- VM state and SSH availability checks
- Generates secure SSH configs and connects to GitHub
- Remote installation of modern language runtimes (Node 24, PHP 8.4 Remi, Java 25)
- Codebase scaffolding using Angular, Express, Laravel, Spring Boot, or Vite + React
- Remote Git repository initialization and automated commit configuration

The project setup workflow remains cleanly separated from VM provisioning and generic developer shell configuration.

# Litescript Infrastructure

Infrastructure as code and operational automation for the Litescript homelab.

This project separates infrastructure provisioning, system configuration, monitoring, and data protection, with an emphasis on reproducibility, idempotency, security, portability, and recoverability.

## Engineering Philosophy

Change must be embraced, defined, and observed.

Infrastructure should be managed through explicitly declared desired states, deliberate transitions, and observable outcomes.

A declared intention is not evidence of a successful outcome.

## Toolchain

| Technology | Responsibility |
|---|---|
| OpenTofu | Infrastructure provisioning |
| cloud-init | Guest initialization |
| libguestfs | Offline cloud image customization and inspection |
| QEMU guest agent | Guest discovery and identity verification |
| OpenSSH | Authenticated remote administration |
| Bash | Image construction and secure guest enrollment |
| Ansible | System and application configuration |
| Docker and Compose | Container runtime and application deployment |
| Kiwix | Offline knowledge library |
| Gitleaks | Repository secret detection |
| Proxmox VE | Virtualization and container platform |
| Uptime Kuma | Infrastructure and service monitoring |
| ntfy | Authenticated push notifications |
| Restic | Encrypted, deduplicated backups and recovery |
| systemd | Service execution, scheduling, and credential delivery |
| Caddy | Reverse proxy and TLS termination |
| Backblaze B2 | Off-site backup storage |
| pass | Local credential management |
| Git | Version control and infrastructure change history |

## Repository Structure

```text
ls-infra/
├── tofu/       # Infrastructure provisioning
├── ansible/    # Configuration management
├── images/     # Versioned cloud image definitions and acceptance records
├── scripts/    # Image construction and secure guest enrollment
├── backup/     # Backup policy definitions
└── docs/       # Architecture and operational documentation
```

Environment-specific configuration, credentials, infrastructure state, and sensitive operational documentation are excluded from public version control.

## Architecture

The infrastructure is organized into six complementary layers:

- **Image engineering:** Construct and validate reusable operating system images.
- **Provisioning:** Define and create infrastructure resources.
- **Trust establishment:** Independently verify guest identities before granting persistent SSH trust.
- **Configuration:** Establish and maintain desired system and application states.
- **Observability:** Monitor service availability and deliver actionable notifications.
- **Recoverability:** Protect critical data and verify restoration capabilities.

Each layer has distinct responsibilities and should remain independently maintainable wherever practical.

## Prerequisites

Requirements vary according to the infrastructure components being deployed.

### Provisioning

- OpenTofu
- Access to a Proxmox VE instance
- Appropriately scoped Proxmox API credentials
- SSH key pair for provisioned hosts
- Compatible LXC template available on the target node
- Compatible QCOW2 image available in Proxmox import storage
- Trusted Proxmox API certificate chain

### Image Construction and Guest Enrollment

- Bash
- libguestfs tools, including virt-customize, virt-cat,
  virt-ls, and virt-inspector
- QEMU image utilities
- curl, jq, xmllint, awk, grep, and flock
- dhcpcd for the current libguestfs networking workflow
- OpenSSH client utilities
- Trusted SSH access to the hypervisor
- Authorized access to QEMU guest agent operations

Image construction currently uses the libguestfs direct backend.
The build host must support the corresponding appliance runtime.

### Configuration

- Ansible
- Required Ansible collections
- SSH or local access to managed hosts
- Appropriate privilege escalation permissions
- Compatible Python environment on managed hosts

### Backup Infrastructure

- Restic
- systemd with encrypted credential support
- Bash and required system utilities, including `flock`
- Accessible backup repositories
- Appropriate storage credentials
- Host and TPM support where TPM-bound credential encryption is used

## Environment Configuration

For a new checkout, create local configuration files from the provided examples as applicable.

### Base Configuration

```bash
cp tofu/terraform.tfvars.example tofu/terraform.tfvars
cp ansible/inventory.example.ini ansible/inventory.ini
```

### Monitoring and VPS Configuration

```bash
cp ansible/group_vars/monitoring.example.yml ansible/group_vars/monitoring.yml
cp ansible/group_vars/vps.example.yml ansible/group_vars/vps.yml
```

### Local Ansible Experiment

```bash
cp ansible/group_vars/local.example.yml ansible/group_vars/local.yml
cp ansible/host_vars/localhost.example.yml ansible/host_vars/localhost.yml
```

### Workstation Backup Configuration

```bash
cp ansible/host_vars/workstation.example.yml ansible/host_vars/workstation.yml

cp backup/policies/workstation/include.example.txt backup/policies/workstation/include.txt
cp backup/policies/workstation/exclude.example.txt backup/policies/workstation/exclude.txt
```

Customize the host configuration, repository destinations, execution user, credential references, and backup policies for the target environment.

The host configuration filename must correspond to the inventory hostname.

Backup repositories and encrypted systemd credentials must be initialized separately before executing backup jobs.

Backup, retention, and pruning timers are disabled by default in the example configuration.

Enable backup timers only after verifying successful backup execution and restoration.

Retention and pruning default to dry-run execution unless destructive operations are explicitly authorized. Review the proposed retention policy and verify maintenance behavior before enabling destructive execution.

Scheduling and deletion authorization are independently configurable.

### Ansible Dependencies

Install required Ansible collections:

```bash
ansible-galaxy collection install -r ansible/requirements.yml
```

### Configuration Privacy

Host variables, group variables, and machine-specific backup policies are excluded from version control by default. Explicitly named example files and shared, non-secret configuration
are intended for public distribution. The common infrastructure SSH
policy is tracked in `ansible/group_vars/all/ssh.yml`.

Customize all applicable configuration files before deployment.

Do not overwrite existing local configuration when updating the repository.

## Provisioning

Export the Proxmox API token using your preferred credential manager.

For example, using `pass`:

```bash
export PROXMOX_VE_API_TOKEN="$(pass show proxmox/opentofu | head -n 1)"
```

From the repository root:

```bash
cd tofu
tofu init
tofu validate
tofu plan
tofu apply
```

Always review proposed infrastructure changes before applying them.

### Debian VM Provisioning

Reusable Debian virtual machines are defined through
`tofu/modules/debian_vm`.

The module supports configurable compute resources, storage,
network interfaces, cloud-init initialization, SSH public keys,
guest agent integration, and optional PCI device mapping.

Production guest definitions explicitly reference their source image.
Accepting a new image revision does not automatically replace
existing virtual machines.

### Infrastructure State

OpenTofu currently uses a local state backend.

State files must be securely backed up and must not be committed to version control.

Use a single designated provisioning host until shared state management is implemented. Do not independently provision the same environment from multiple checkouts.

## Cloud Image Engineering

The Debian image pipeline builds customized derivatives of official
Debian cloud images.

Image definitions are maintained under `images/debian-13/`.
The upstream release, checksum, and derivative revision are explicitly
defined.

From the repository root:

```bash
./scripts/build-debian-image.sh
```

An explicit revision may also be supplied:

```bash
./scripts/build-debian-image.sh 4
```

The second command is an example of creating a future revision,
not a requirement for deploying the currently accepted image.

The builder performs:

- Upstream SHA-512 checksum verification.
- QCOW2 integrity validation.
- QEMU guest agent installation.
- Cloud-init configuration.
- Removal of inherited SSH host keys.
- Machine identity initialization preparation.
- Removal of inherited random seed data.
- Offline image inspection.
- Generation of checksums, build manifests, and package inventories.

Build artifacts are stored outside the repository. Existing revisions
are not overwritten.

Validated images must be published to the appropriate Proxmox
import storage before provisioning.

Offline validation does not constitute first-boot acceptance.
Image releases must also demonstrate successful initialization,
identity uniqueness, and authenticated configuration management.

See [Debian 13 Image Acceptance](images/debian-13/ACCEPTANCE.md)
for the currently accepted release.

## Secure Guest Enrollment

New guests must establish their identities before entering the
configuration management workflow.

The verification process uses an existing trusted connection to
the Proxmox hypervisor and the QEMU guest agent to:

1. Confirm the expected virtual machine identity.
2. Wait for guest initialization.
3. Discover the address associated with the expected MAC address.
4. Retrieve the guest's SSH public host key.
5. Compare it with the key presented over the network.
6. Establish a strict SSH connection using the independently
   obtained host key.
7. Confirm the authenticated guest identity.

From the repository root:

```bash
./scripts/verify-guest-ssh.sh VMID HOSTNAME MAC_ADDRESS
```

To verify and persist the resulting trust relationship:

```bash
./scripts/enroll-guest-ssh.sh VMID HOSTNAME MAC_ADDRESS
```

The enrollment script maintains a dedicated SSH trust store at
`~/.ssh/known_hosts.infra`.

Trust store updates use exclusive locking, record validation,
conflict detection, and atomic replacement. Repeated enrollment
of an unchanged identity does not modify the trust store.

Conflicting identities are rejected rather than automatically
replaced. Retired guests require explicit trust removal before
their names or addresses can be reused.

### SSH Client Configuration

Ansible generates infrastructure-specific SSH client configuration
from inventory data:

```bash
cd ansible
ansible-playbook -i inventory.ini ssh_config.yml
```

The generated configuration is stored at `~/.ssh/config.infra`
and must be included from the operator's SSH configuration.

Interactive SSH and Ansible use the dedicated infrastructure trust
store, strict host key checking, and Ed25519 host keys.

Initial trust in the hypervisor itself must be established
independently.

### Guest Deployment Lifecycle

```text
Verified upstream image
        |
Customized image and offline validation
        |
OpenTofu provisioning
        |
cloud-init initialization
        |
Guest agent identity discovery
        |
Independent SSH verification
        |
Persistent trust enrollment
        |
Ansible configuration
        |
Independent operational verification
```

The Debian 13 revision 3 image has demonstrated identity persistence
across reboots, identity uniqueness across independent deployments,
secure enrollment, and idempotent Ansible configuration.

## Configuration Management

From the repository root:

```bash
cd ansible
ansible-inventory -i inventory.ini --graph
```

Verify connectivity before applying configuration:

```bash
ansible monitoring -i inventory.ini -m ping
```

Apply configuration to the intended infrastructure group:

```bash
ansible-playbook -i inventory.ini site.yml --limit monitoring
```

For locally managed workstations requiring privilege escalation:

```bash
ansible-playbook -i inventory.ini site.yml \
    --limit workstations --ask-become-pass
```

Preview proposed configuration changes where supported:

```bash
ansible-playbook -i inventory.ini site.yml \
    --limit workstations --ask-become-pass \
    --check --diff
```

Configuration tasks should be idempotent wherever possible. Repeated execution against a correctly configured host should produce no unnecessary changes.

Successful configuration management execution should be followed by independent verification of the resulting system state.

## Managed Infrastructure

### Proxmox

The virtualization host is configured through reusable Ansible roles
covering package repositories, package validation, network bridges,
NFS storage, cloud image availability, and VFIO device binding.

The host has undergone a clean installation and selective guest
reconstruction using verified recovery artifacts.

Router and DNS services were restored before dependent application
services were reconstructed.

### Plex

A Debian virtual machine provisioned through OpenTofu and configured
through Ansible.

The deployment includes NVIDIA GPU passthrough, guest driver
configuration, NFS media access, and Plex Media Server installation.

Existing application data was migrated independently of the operating
system. Database integrity, remote playback, and GPU utilization
were verified after migration.

### Tailscale Exit Node

A Debian virtual machine provisioned through OpenTofu and configured
through Ansible.

Configuration includes IP forwarding, firewall policy, package
installation, and service management.

Existing Tailscale identity data was migrated to preserve network
identity. External exit-node connectivity was verified after migration.

### Archive

An offline Kiwix knowledge library running on a Debian virtual machine
provisioned through OpenTofu from the accepted revision 3 cloud image.

The deployment composes five independently maintained Ansible roles:

- `linux_baseline`: Common operating system configuration.
- `qemu_guest`: Guest agent integration.
- `nfs_client`: Persistent network storage configuration.
- `docker`: Container runtime installation and service management.
- `kiwix`: Compose configuration and application lifecycle management.

The Docker role uses the official Docker APT repository with a dedicated
repository signing key. The Kiwix role validates its generated Compose
configuration before installation and uses Ansible handlers to restart the
service when its configuration changes.

Kiwix content resides on separate NFS storage, mounted read-only on the
guest and exposed read-only to the container. Systemd establishes storage
and runtime dependencies before starting the application. Startup checks
verify the mount point, NFS filesystem type, and readability of a required
archive. Compose is configured not to create a missing host bind path.

The container uses a version-specific image tag, an explicitly configurable
host bind address, and the `no-new-privileges` security option. Systemd
manages the application lifecycle rather than a Docker restart policy.

#### Deployment and Acceptance

After provisioning and secure SSH enrollment, configure the inventory and
host variables for the target guest, including its NFS mount definitions
and application bind address.

From the repository root:

```bash
cd ansible
ansible-playbook -i inventory.ini archive.yml --syntax-check
ansible-playbook -i inventory.ini archive.yml
```

The reusable Docker role can also be applied independently to inventory
hosts belonging to the `docker_hosts` group using `docker.yml`.

The initial Archive reconstruction on December 20, 2026 demonstrated:

| Verification | Observed result |
|---|---|
| OpenTofu apply | 8.462 seconds |
| SSH verification and enrollment | 14.149 seconds |
| Combined apply and enrollment | 22.611 seconds |
| Repeated application playbook | 30 successful tasks, zero changes |
| Existing archive content | Approximately 487 GiB across 16 ZIM files |
| Application data manually transferred | 0 bytes |
| Browser content retrieval | Successful |
| Unattended guest reboot and content retrieval | Successful |

The recorded provisioning times exclude planning, inventory configuration,
Ansible execution, and application acceptance testing. They represent one
observed deployment, not a performance guarantee.

The previous guest was inspected through a read-only recovery filesystem.
Its application configuration was used as a reference rather than restoring
its operating system or container runtime state. Existing archive content
was reattached directly from network storage. Temporary recovery resources
were removed after the replacement passed operational verification.

#### Current Application Limitations

- Docker package versions are not fully pinned.
- The Docker repository signing key is retrieved over HTTPS but is not
  independently fingerprint-pinned by the role.
- The Kiwix image is version-tagged but not digest-pinned.
- The systemd oneshot service does not independently detect subsequent
  container crashes; application health requires separate observation.
- Storage availability checks at startup do not guarantee continued NFS
  server availability.
- A fresh installation may start and then restart Kiwix when initial
  configuration changes notify its handler.

### Sentinel

An internal infrastructure monitoring container provisioned by OpenTofu and configured by Ansible.

Sentinel runs Uptime Kuma and monitors internal infrastructure, application availability, DNS resolution, gateway reachability, and external connectivity.

### Watchtower

An external Uptime Kuma instance operating outside the home infrastructure's failure domain.

Watchtower monitors publicly accessible services and receives authenticated heartbeats from Sentinel, allowing home infrastructure availability to be observed externally.

The Uptime Kuma role supports Debian and Red Hat family systems, with platform-specific dependency and runtime management.

### Notification Infrastructure

A self-hosted ntfy service provides authenticated infrastructure notifications.

Notification publishers and subscribers use separate identities and scoped access permissions.

Caddy provides HTTPS access to the notification service and a restricted external heartbeat endpoint.

## Backup and Recovery

### Virtualization Backups

Proxmox guest backups complement the file-level Restic architecture.

The current deployment uses scheduled snapshot-mode guest backups
with Zstandard compression and NFS-backed storage.

Backup jobs have explicit guest membership, bandwidth limits,
and retention policies.

Pre-rebuild guest archives were integrity-verified before the
hypervisor was reconstructed. Selected services were recovered
from these archives, while other guests were provisioned from
clean operating system images and either received migrated application
data or reattached existing external storage.

All 17 pre-rebuild guest archives were protected against Proxmox retention
pruning. This protection does not prevent direct storage-level deletion.

Backup scheduling has been restored following the rebuild. The first
scheduled execution of all three restored jobs completed successfully on
December 20, 2026, producing archives for all five guests then covered.
The presence of these archives was verified; their internal integrity and
restorability have not yet been independently tested.

Archive has subsequently been added to the core services backup job.
Its first scheduled backup remains pending verification. Guest backups
protect the VM filesystem and configuration, not its external NFS archive
content. Publicly downloadable ZIM content is intentionally excluded from
this backup policy.

Guest backup scheduling is currently configured directly through
Proxmox. Declarative management of these schedules remains planned.

### File-Level Backups

The backup architecture uses Restic to maintain encrypted, deduplicated repositories across independent storage destinations.

### Design

- Independent local and off-site backup repositories.
- Declarative, host-specific inclusion and exclusion policies.
- Reusable Ansible role for backup configuration.
- Independent systemd services and timers for each backup job.
- Encrypted systemd credentials for unattended authentication.
- Host-and-TPM-bound credential encryption where supported.
- Storage mount validation to prevent unintended local writes.
- Declarative snapshot retention and repository pruning policies.
- Explicit authorization of destructive maintenance operations.
- Per-job execution locking.
- Explicit service exit status and journal-based execution records.
- Independently maintained recovery credentials.

Backup services execute with the permissions of their configured service user rather than requiring unrestricted root access.

### Execution Model

Ansible deploys backup policies, execution scripts, systemd services, and timers.

Systemd manages scheduling, runtime credential delivery, execution, and logging.

Restic manages repository encryption, deduplication, snapshots, retention, pruning, integrity verification, and restoration.

Local and off-site jobs are independent so that failure of one storage destination does not inherently prevent protection through another.

### Repository Lifecycle Management

The backup role supports independently configurable backup, retention, and pruning schedules using persistent systemd timers.

- **Backup:** Creates encrypted, deduplicated snapshots.
- **Retention:** Applies tag-scoped daily, weekly, monthly, and yearly snapshot retention policies.
- **Pruning:** Reclaims repository storage occupied by unreferenced data.

Retention and pruning have independent scheduling and deletion authorization controls. Destructive operations default to dry-run mode unless explicitly authorized.

Operations targeting the same configured backup job are serialized using `flock`, preventing overlapping backup, retention, and pruning processes managed by the role.

Execution locks are released when their associated processes terminate. Lock acquisition is subject to a bounded timeout.

Lock directory creation is persisted across reboots using systemd-tmpfiles.

Calendar expressions are validated using `systemd-analyze calendar` before deployment, including during Ansible check-mode execution.

### Maintenance Safety

Scheduling is not authorization.

Enabling a maintenance timer does not implicitly authorize snapshot deletion or repository pruning.

The public example configuration disables maintenance timers and destructive operations by default. Operators must explicitly authorize these actions after reviewing the applicable retention and recovery requirements.

Retention policies use explicit snapshot tags to limit their scope. Pruning operates across the repository and reclaims data no longer referenced by retained snapshots.

The initial workstation deployment uses live local retention and pruning, while off-site maintenance remains in dry-run mode pending review of object storage lifecycle and recovery policies.

### Verification

Backup creation alone does not establish recoverability.

Repository integrity checks and actual restoration exercises are required to demonstrate that protected data can be recovered.

The initial workstation deployment has successfully demonstrated:

- Local and off-site encrypted backups.
- Incremental deduplication.
- Full repository integrity verification.
- Restoration of critical documents and infrastructure state.
- Independent credential recovery.
- Unattended local and off-site repository authentication.
- Successful execution of Ansible-managed backup services.
- Unattended scheduled local and off-site backup execution.
- Retention and pruning dry-run execution.
- Explicit deletion authorization enforcement.
- Local snapshot expiration and repository pruning.
- Post-maintenance repository integrity verification.
- Execution lock contention and timeout testing.
- Independent timer state and schedule verification.
- Idempotent deployment.

Scheduled retention and pruning are configured and enabled in the initial workstation deployment. Manual maintenance execution has been verified; unattended maintenance execution remains pending verification.

### Current Limitations

- Persistent timers may trigger missed operations following downtime.
- Execution locks prevent simultaneous role-managed operations within a job but do not guarantee their ordering.
- Independently invoked Restic commands do not acquire the role's external execution locks.
- Separate backup jobs are expected to target distinct repositories.
- Removing a job from configuration does not currently remove its previously deployed services and timers.
- Off-site destructive maintenance remains disabled pending review of object storage lifecycle and recovery policies.
- Automated repository integrity checks and backup execution monitoring remain under development.
- Application-consistent backups and full disaster recovery exercises remain under development.

## Security

- Never commit credentials, private keys, state files, or saved execution plans.
- Use scoped API tokens and least-privilege permissions.
- Enable TLS certificate verification by default.
- Independently verify SSH host identities before persistent enrollment.
- Reject unexpected host key changes.
- Separate infrastructure SSH trust from general-purpose SSH trust.
- Serialize and atomically replace managed trust store contents.
- Sanitize machine identities and SSH host keys in reusable images.
- Separate environment-specific configuration from reusable code.
- Commit provider dependency lock files.
- Use dedicated service identities where practical.
- Avoid persistent plaintext credentials.
- Validate storage prerequisites before executing backups.
- Require explicit authorization for destructive maintenance.
- Maintain secure backups of local configuration and infrastructure state.
- Maintain independent access to recovery credentials.
- Keep sensitive operational documentation outside public version control.
- Scan staged changes for secrets and sensitive filenames before committing.
- Review staged diffs manually; automated secret detection is not exhaustive.
- Scope Docker repository trust to its dedicated APT signing key.
- Avoid granting Docker group membership by default.
- Validate application storage prerequisites and use read-only mounts where appropriate.

## Operational Principles

- Inspect existing state before making changes.
- Validate configuration before deployment.
- Review proposed infrastructure changes before applying them.
- Prefer incremental, reversible changes.
- Preserve functioning systems until their replacements are verified.
- Treat failures as observable outcomes requiring investigation.
- Verify recovery rather than assuming recoverability.
- Document known limitations and unresolved operational issues.

## Documentation

- [Infrastructure Architecture](docs/architecture.md)
- [Notification Infrastructure](docs/notifications.md)

Sensitive environment details and operational incident records are maintained separately from public documentation.

## Project Status

This project is under active development.

### Provisioning and Configuration

- [x] OpenTofu provisioning
- [x] Environment-specific variable separation
- [x] Ansible inventory and connectivity
- [x] Reusable application configuration roles
- [x] Idempotency verification
- [x] Cross-platform application deployment
- [x] Clean hypervisor reconstruction
- [x] Reusable Debian VM provisioning module
- [x] Custom Debian cloud image construction
- [x] Offline image validation and build manifests
- [x] Independent guest SSH identity verification
- [x] Atomic and concurrent-safe SSH trust enrollment
- [x] Inventory-driven SSH client configuration
- [x] Guest identity persistence and uniqueness testing
- [x] End-to-end provisioning and configuration acceptance
- [x] Reusable Docker and Compose runtime configuration
- [x] Declarative Kiwix application deployment
- [x] Configuration-driven application reconstruction using external storage
- [x] Archive application acceptance and unattended guest reboot verification
- [ ] Fully declarative Proxmox API permissions
- [ ] Automated image publication
- [ ] Reusable guest trust retirement workflow
- [ ] Shared infrastructure state management

### Image and Provisioning Limitations

- Build-time package versions are not fully pinned.
- Image publication currently requires an operator-managed step.
- Guest identity verification depends on a trusted hypervisor
  and guest agent; it is not hardware-backed attestation.
- Known cloud-init and provider deprecation warnings remain.
- Full unattended provisioning orchestration remains under development.
- Production guest startup ordering is not yet fully declarative.

### Monitoring and Notifications

- [x] Internal Uptime Kuma deployment
- [x] Internal service monitoring
- [x] External monitoring
- [x] Authenticated infrastructure heartbeats
- [x] Self-hosted notification infrastructure
- [x] Authenticated push notification delivery
- [ ] Declarative monitor configuration
- [ ] Backup execution monitoring
- [ ] Service status integration

### Backup and Recovery

- [x] Encrypted local backup repository
- [x] Encrypted off-site backup repository
- [x] Declarative backup policies
- [x] Local and off-site integrity verification
- [x] Local and off-site restoration tests
- [x] Independent recovery credential storage
- [x] TPM-bound systemd credential delivery
- [x] Reusable Ansible backup role
- [x] Successful local and off-site backup service execution
- [x] Local and off-site backup timer configuration
- [x] Scheduled backup execution verification
- [x] Declarative retention and pruning policies
- [x] Explicit destructive operation authorization
- [x] Per-job execution locking
- [x] Execution lock contention and timeout testing
- [x] Calendar expression validation
- [x] Manual retention and pruning verification
- [x] Post-maintenance integrity verification
- [x] Automated retention and pruning scheduling
- [x] Independent maintenance timer verification
- [ ] Unattended retention and pruning verification
- [ ] Automated repository integrity checks
- [ ] Off-site destructive maintenance authorization
- [ ] Backup deletion resistance
- [ ] Application-consistent data backups
- [x] Pre-rebuild guest archive integrity verification
- [x] Selective guest and application recovery
- [x] Post-rebuild guest backup scheduling
- [x] Initial post-rebuild scheduled guest backup execution verification
- [x] Pre-rebuild guest archive retention protection
- [ ] First scheduled Archive guest backup verification
- [ ] Integrity and restoration verification of new scheduled guest archives
- [ ] Declarative Proxmox backup scheduling
- [ ] Infrastructure-wide backup coverage
- [ ] Full disaster recovery exercises

## Direction

The long-term objective is infrastructure that can be provisioned, configured, observed, maintained, and recovered through deliberate, reproducible processes.

The goal is not merely to automate individual tasks, but to engineer reliable transitions between existing and desired states.


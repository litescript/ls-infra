# Infrastructure Architecture

[Project overview](../README.md) · [Project status](status.md)

## Architecture layers

The infrastructure is organized into six complementary layers:

- **Image engineering:** Construct and validate reusable operating system images.
- **Provisioning:** Define and create infrastructure resources.
- **Trust establishment:** Independently verify guest identities before granting
  persistent SSH trust.
- **Configuration:** Establish and maintain desired system and application states.
- **Observability:** Monitor service availability and deliver actionable notifications.
- **Recoverability:** Protect critical data and verify restoration capabilities.

Each layer has distinct responsibilities and should remain independently
maintainable wherever practical.

## Management Model

OpenTofu provisions infrastructure resources. Ansible manages operating system
and application configuration within those resources.

Environment-specific configuration is maintained separately from reusable
infrastructure definitions.

## Provisioning model

- Proxmox VE virtualization platform
- Debian virtual machines and unprivileged Linux containers
- Scoped API credentials
- Configurable storage and networking
- SSH public key authentication

## Design Principles

- Declarative infrastructure provisioning
- Idempotent configuration management
- Least-privilege access
- Secure defaults
- Separation of code, configuration, credentials, and state
- Reproducible deployments

## Distributed monitoring

The monitoring infrastructure consists of two observers:

- Sentinel: internal infrastructure monitoring.
- Watchtower: external observation and heartbeat monitoring.

Both observers use the same Ansible-managed Uptime Kuma
role, with distribution-specific runtime installation
and configurable network binding.

Sentinel reports its availability to Watchtower through
a restricted HTTPS push endpoint using a systemd timer.

### Security boundaries

- External monitoring administration is accessible
  through SSH port forwarding.
- Public heartbeat ingress permits only the push endpoint.
- Heartbeat credentials are retrieved from an encrypted
  password store during Ansible execution.
- Each observer has independently revocable notification
  credentials.

### Known limitations

- Watchtower and the notification server share a failure
  domain.
- Heartbeats verify HTTP responsiveness, not internal
  monitoring scheduler health.
- Monitor definitions and notification accounts are
  currently configured manually.
- Reverse proxy configuration remains manually managed.
- Persistent application backup and restore coverage
  is incomplete; see [backup and recovery](backup-recovery.md).
- Red Hat prerequisites are validated rather than
  automatically installed.

## Encrypted application ingress

Public application ingress is provided by a VPS running
Caddy and Authelia. A dedicated WireGuard tunnel connects
the VPS to the internal network gateway.

### Security boundaries

- Public HTTPS termination and authentication.
- Encrypted transport between the VPS and network gateway.
- Explicit application-specific gateway firewall rules.
- Independent application host firewall enforcement.
- Restricted peer routes without default gateway changes.
- WireGuard private keys retrieved from an encrypted
  password store during Ansible execution.

The WireGuard deployment is managed through a standalone
Ansible role with explicit service activation, repository
trust verification, and source-restricted UDP ingress.

### VPN-isolated application hosting

Applications requiring independent outbound VPN connectivity
use a dedicated guest with separate storage, firewall,
VPN, and application configuration roles.

The guest enforces a default-deny nftables policy and
restricts outbound internet traffic to its VPN interface.

Inbound reverse proxy connections use an explicitly
authorized source address and dedicated return route.
Connection tracking restricts physical-interface application
responses to proxy-initiated connections.

Application services use systemd dependency relationships
to stop when their required VPN services become unavailable
and recover when connectivity is restored.

Application artifacts are verified against declared
SHA-256 checksums before deployment.

### Known limitations

- Gateway and reverse proxy configuration remain manually
  managed.
- Traffic between the internal gateway and application
  hosts is not independently encrypted.
- External kernel module compatibility must be verified
  following VPS kernel upgrades.
- Full disaster recovery and continuous packet-level
  verification during VPN failure remain pending.

## Restricted LXC Application Hosting

Application containers are provisioned through OpenTofu and configured through
Ansible, with explicit ownership boundaries between provisioning, host-level
integration and application deployment.

### Provisioning and storage

- Unprivileged Debian containers provide application isolation without requiring
  nested virtualization features.
- OpenTofu manages container identity, resource allocation, network
  configuration and root storage.
- Ansible manages host-side bind mounts and startup validation hooks.
- Required network filesystems are validated before container startup.
- External media libraries are exposed through read-only bind mounts.
- Infrastructure lifecycle exclusions prevent conflicting management of
  Ansible-owned container properties.

### Application deployment

- Application source is deployed from revision-pinned, checksum-verified archives.
- Python dependencies are resolved against the target runtime and pinned to
  exact versions and artifact hashes.
- Dependencies are audited before deployment.
- Locally built wheels accommodate dependencies distributed only as source archives.
- Runtime dependency installation uses an offline, checksum-verified wheel bundle.
- Application code and virtual environments remain root-owned.
- Dedicated, non-login service accounts receive write access only to required
  application state directories.

### Service lifecycle

- Application processes and scheduled maintenance tasks are managed through systemd.
- Application startup requires the expected media mount and active firewall service.
- Systemd filesystem restrictions and privilege controls reduce application
  access to the surrounding environment.
- Ansible handlers distinguish between application restarts, timer restarts,
  systemd configuration reloads and firewall reloads.
- Firewall configuration is validated and applied before notified application restarts.
- Unchanged deployments converge without unnecessary service interruptions.

### Security boundaries

- Application ingress is restricted to an explicitly authorized reverse proxy source.
- Public access traverses encrypted infrastructure ingress and centralized
  authentication.
- Direct access to the application listener from unauthorized network sources is
  blocked.
- Firewall rules persist across container reboots.
- Service dependencies prevent continued application operation when the required
  firewall service is stopped.

### Backup and recovery

- Container root filesystems participate in scheduled infrastructure backups.
- External media bind mounts are excluded from container archives.
- Backup acceptance includes compression integrity, archive readability and
  required component verification.
- Deployment artifacts and private environment configuration require independent
  preservation.

### Known limitations

- Application upgrades are not yet atomic.
- Dependency hashes establish artifact integrity but do not independently
  establish publisher trust.
- Vulnerability audits reflect the available advisory information at the time of
  execution.
- Startup mount validation does not provide continuous runtime storage
  availability monitoring.
- Container-level reboot acceptance does not establish complete hypervisor
  cold-start or disaster recovery behavior.
- Archive verification does not replace a complete restoration exercise.

## Hypervisor Firewall Management

The hypervisor management plane is protected by a declaratively managed
Proxmox firewall using the native firewall configuration format and
compiler.

The firewall restricts inbound management traffic independently of the
network perimeter firewall, providing an additional security boundary
between hosted workloads and the hypervisor.

### Security policy

- Default-deny inbound host traffic.
- Permissive outbound host traffic.
- Explicit source and interface restrictions for administrative access.
- Dedicated allowances for infrastructure monitoring and UPS telemetry.
- Explicit management port drops preceding automatically generated
  Proxmox management allowances.
- IPv4 and IPv6 host filtering.
- No intentional modification of guest-level firewall policies.

### Guarded deployment lifecycle

Firewall configuration changes follow a guarded deployment process:

1. Validate configuration variables and platform prerequisites.
2. Verify ownership of existing production configuration.
3. Render candidate configuration outside the production directory.
4. Compile candidates using the native Proxmox firewall compiler.
5. Compare candidate and production configuration.
6. Capture the exact previous configuration state.
7. Schedule independent automatic rollback.
8. Install validated configuration under an exclusive lock.
9. Wait for firewall daemon convergence (bounded status polling).
10. Perform independent runtime acceptance testing.
11. Explicitly cancel automatic rollback.

Unchanged configurations do not trigger installation, rollback
scheduling or unnecessary service restarts.

### Automatic recovery

Recovery is implemented through host-local scripts and a transient
systemd timer. Recovery does not depend on controller availability,
SSH connectivity or external network services.

The rollback mechanism preserves both existing configuration files and
the absence of previously unconfigured files.

Arming, installation, restoration and acceptance operations share an
exclusive lock to prevent conflicting execution.

Automatic rollback remains armed until it executes successfully or an
administrator explicitly accepts the deployed configuration.

### Deployment verification

The deployment mechanism has been exercised through both disabled
configuration rehearsals and active firewall enforcement.

Verification included:

- Native IPv4 and IPv6 rule compilation.
- Rejection of installation without armed recovery.
- Rejection of unexpected production configuration changes.
- Independent timer-triggered restoration.
- Byte-for-byte recovery of previous configuration.
- Authorized administrative and monitoring connectivity.
- Rejection of unauthorized guest management connections.
- Continued operation of hosted applications and network services.
- Idempotent Ansible execution following acceptance.

Automatic recovery from active firewall enforcement was demonstrated
without controller intervention.

### Known limitations

- Configuration installation is serialized but is not atomic across
  multiple Proxmox configuration files.
- Exclusive locking coordinates deployment helpers but does not prevent
  independent administrative changes through other interfaces.
- Transient rollback timers do not survive host reboots.
- Recovery depends on a functioning host, systemd and Proxmox cluster
  filesystem.
- Simultaneous playbook executions are unsupported: candidate preparation
  is outside the transaction lock.
- Native compiler integration depends on Proxmox internal Perl APIs.
- The convergence polling task was added after live activation; its retry
  and timeout behavior remains untested.
- Identical configuration files do not establish runtime enforcement.
- Runtime convergence does not replace independent connectivity testing.
- Active IPv6 traffic rejection and reboot persistence remain to be
  verified.
- Independent console recovery remains an outstanding operational
  requirement.

## Managed Infrastructure

### Proxmox

The virtualization host is configured through reusable Ansible roles
covering package repositories, package validation, network bridges,
NFS storage, cloud image availability, and VFIO device binding.
Host firewall and storage-dependent LXC integration use separate roles.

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

#### Archive limitations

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

Sentinel is a dedicated infrastructure monitoring container.

- Debian Linux
- 1 CPU core
- 1024 MiB RAM
- 512 MiB swap
- 8 GiB storage
- DHCP networking
- Uptime Kuma managed through an Ansible role

Sentinel runs Uptime Kuma and monitors internal infrastructure,
application availability, DNS resolution, gateway reachability and
external connectivity. Watchtower monitors public services and receives
Sentinel heartbeats from outside the home infrastructure failure domain.
See Distributed monitoring above and [notifications](notifications.md).

### Additional managed services

- **Tor relay:** dedicated Debian guest with an explicitly non-exit relay
  policy, verified repository signing key and configurable resource limits.
  Relay identity was migrated independently of the operating system.
- **TorrentPal:** VPN-isolated qBittorrent and terminal web interface with
  dedicated scratch storage and external media storage. See VPN-isolated
  application hosting above.
- **GIF Maker:** restricted unprivileged LXC application using the pinned
  source and offline Python dependency deployment described above.
- **UPS monitoring:** Network UPS Tools provides host-local USB UPS telemetry
  and separately authorized monitoring clients. Shutdown behavior remains
  untested.
- **Hypervisor firewall:** native host policy managed separately from the
  gateway and guest firewalls. See the guarded deployment lifecycle above.

See [configuration](configuration.md) for deployment entry points and
[project status](status.md) for acceptance evidence and outstanding work.

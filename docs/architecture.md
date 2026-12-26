# Infrastructure Architecture

## Management Model

OpenTofu provisions infrastructure resources. Ansible manages operating system and application configuration within those resources.

Environment-specific configuration is maintained separately from reusable infrastructure definitions.

## Provisioning

- Proxmox VE virtualization platform
- Unprivileged Linux containers
- Scoped API credentials
- Configurable storage and networking
- SSH public key authentication

## Sentinel

Sentinel is a dedicated infrastructure monitoring container.

- Debian Linux
- 1 CPU core
- 1024 MiB RAM
- 512 MiB swap
- 8 GiB storage
- DHCP networking
- Uptime Kuma managed through an Ansible role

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
- Persistent application backups and restore procedures
  are pending.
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

Application containers are provisioned through OpenTofu and configured through Ansible, with explicit ownership boundaries between provisioning, host-level integration and application deployment.

### Provisioning and storage

- Unprivileged Debian containers provide application isolation without requiring nested virtualization features.
- OpenTofu manages container identity, resource allocation, network configuration and root storage.
- Ansible manages host-side bind mounts and startup validation hooks.
- Required network filesystems are validated before container startup.
- External media libraries are exposed through read-only bind mounts.
- Infrastructure lifecycle exclusions prevent conflicting management of Ansible-owned container properties.

### Application deployment

- Application source is deployed from revision-pinned, checksum-verified archives.
- Python dependencies are resolved against the target runtime and pinned to exact versions and artifact hashes.
- Dependencies are audited before deployment.
- Locally built wheels accommodate dependencies distributed only as source archives.
- Runtime dependency installation uses an offline, checksum-verified wheel bundle.
- Application code and virtual environments remain root-owned.
- Dedicated, non-login service accounts receive write access only to required application state directories.

### Service lifecycle

- Application processes and scheduled maintenance tasks are managed through systemd.
- Application startup requires the expected media mount and active firewall service.
- Systemd filesystem restrictions and privilege controls reduce application access to the surrounding environment.
- Ansible handlers distinguish between application restarts, timer restarts, systemd configuration reloads and firewall reloads.
- Firewall configuration is validated and applied before notified application restarts.
- Unchanged deployments converge without unnecessary service interruptions.

### Security boundaries

- Application ingress is restricted to an explicitly authorized reverse proxy source.
- Public access traverses encrypted infrastructure ingress and centralized authentication.
- Direct access to the application listener from unauthorized network sources is blocked.
- Firewall rules persist across container reboots.
- Service dependencies prevent continued application operation when the required firewall service is stopped.

### Backup and recovery

- Container root filesystems participate in scheduled infrastructure backups.
- External media bind mounts are excluded from container archives.
- Backup acceptance includes compression integrity, archive readability and required component verification.
- Deployment artifacts and private environment configuration require independent preservation.

### Known limitations

- Application upgrades are not yet atomic.
- Dependency hashes establish artifact integrity but do not independently establish publisher trust.
- Vulnerability audits reflect the available advisory information at the time of execution.
- Startup mount validation does not provide continuous runtime storage availability monitoring.
- Container-level reboot acceptance does not establish complete hypervisor cold-start or disaster recovery behavior.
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
9. Wait for firewall daemon convergence.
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

Automatic rollback remains armed until an administrator explicitly
accepts the deployed configuration.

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
- Native compiler integration depends on Proxmox internal Perl APIs.
- Runtime convergence does not replace independent connectivity testing.
- Active IPv6 traffic rejection and reboot persistence remain to be
  verified.
- Independent console recovery remains an outstanding operational
  requirement.

## Roadmap

- [x] OpenTofu provisioning
- [x] Ansible inventory and connectivity
- [x] Configuration management role scaffolding
- [x] Initial idempotency verification
- [x] Uptime Kuma deployment
- [x] Internal service monitoring (Sentinel)
- [x] Authenticated notification infrastructure (ntfy)
- [x] Cross-distribution configuration management
- [x] External monitoring (Watchtower)
- [x] Authenticated observer heartbeats
- [x] Failure detection and recovery verification
- [ ] Application data backup and restoration
- [ ] Infrastructure state backup and restoration
- [ ] Declarative monitor configuration
- [ ] Status API integration
- [ ] Maintenance state management
- [ ] Family portal status indicators

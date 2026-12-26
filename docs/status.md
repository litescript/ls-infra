# Project Status and Acceptance

[Project overview](../README.md) · [Architecture](architecture.md)

Status snapshot: 2026-12-26. Implemented capabilities, live deployment and
independent verification are distinct. The checklists below record observed
milestones, not guarantees for every deployment. Detailed environment
acceptance records and incident history are maintained privately.

## Milestones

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
- [x] Declarative checksum-verified HTTPS image download role
- [ ] Automated publication of locally built images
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
- [x] Controlled service failure detection and recovery notification
- [ ] Declarative monitor configuration
- [ ] Backup execution monitoring
- [ ] Service status integration
- [ ] Maintenance state management
- [ ] Independent Go service status backend and family portal indicators
- [ ] Complete monitoring application data backup and restoration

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
- [x] Selected newer guest archive integrity verification
- [ ] Complete integrity and restoration verification of new scheduled guest archives
- [ ] Declarative Proxmox backup scheduling
- [ ] Infrastructure-wide backup coverage
- [ ] Full disaster recovery exercises

## Recent infrastructure acceptance

| Component | Observed result | Remaining verification |
|---|---|---|
| Tor relay | Identity migration, external reachability, guest reboot and archive integrity | Full restore |
| VPN-isolated torrent guest | VPN stop and failure recovery, guest reboot, lawful transfer and media access | Full restore and continuous packet-level verification |
| Encrypted application ingress | Public application connectivity through WireGuard | VPS reboot persistence and full recovery |
| GIF Maker | Restricted ingress, offline artifact deployment, indexing, guest reboot and archive integrity | Full restore and atomic upgrades |
| Controller artifacts | Local and off-site backup and selected artifact hash verification | Complete controller recovery |
| NUT | UPS telemetry and monitoring connectivity | Controlled shutdown |
| Hypervisor firewall | Active enforcement, authorized and unauthorized connectivity, independent rollback, final zero-change run | Independent console, reboot, IPv6 traffic probes, convergence retry path |
| WeeChat | Retired; original recovery archive retained | Restore only if required |

The hypervisor firewall recovered its preceding configuration byte-for-byte
from active enforcement in approximately three seconds without controller
intervention. Final activation was explicitly accepted and subsequent
Ansible execution reported 25 successful tasks and zero changes.

## Archive deployment acceptance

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

# Litescript Infrastructure

Infrastructure as code and operational automation for the Litescript homelab.

This project separates infrastructure provisioning, system configuration,
monitoring, and data protection, with an emphasis on reproducibility,
idempotency, security, portability, and recoverability.

## Engineering Philosophy

Change must be embraced, defined, and observed.

Infrastructure should be managed through explicitly declared desired states,
deliberate transitions, and observable outcomes.

A declared intention is not evidence of a successful outcome.

## Toolchain

| Technology | Responsibility |
|---|---|
| OpenTofu | Infrastructure provisioning |
| cloud-init | Guest initialization |
| libguestfs | Offline cloud image customization and inspection |
| QEMU guest agent | Guest discovery and identity verification |
| OpenSSH | Authenticated remote administration |
| Bash | Image construction, enrollment and operational helpers |
| Perl | Native Proxmox firewall candidate compilation |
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
| WireGuard | Encrypted application ingress |
| OpenVPN and nftables | VPN-isolated application networking |
| NUT | UPS telemetry and power management |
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

Environment-specific configuration, credentials, infrastructure state, and
sensitive operational documentation are excluded from public version control.

## Architecture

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

## Documentation

| Document | Responsibility |
|---|---|
| [Architecture](docs/architecture.md) | Management model, services, and security boundaries |
| [Provisioning](docs/provisioning.md) | OpenTofu, image construction, and secure enrollment |
| [Configuration](docs/configuration.md) | Prerequisites, environment setup, and playbooks |
| [Security](docs/security.md) | Operational safeguards and firewall recovery |
| [Backup and recovery](docs/backup-recovery.md) | Guest and file-level protection and recovery |
| [Notifications](docs/notifications.md) | Monitoring integration and notification delivery |
| [Project status](docs/status.md) | Acceptance evidence, limitations, and roadmap |

Sensitive environment details and operational incident records are maintained
separately from public documentation.

## Getting started

Review the architecture and configuration prerequisites before deployment.
Establish trusted access to the hypervisor, prepare private environment
configuration, and review infrastructure plans before applying changes.
Provision and enroll guests before applying their configuration roles.
Verify runtime behavior and recovery independently of successful automation.

## Direction

The long-term objective is infrastructure that can be provisioned, configured,
observed, maintained, and recovered through deliberate, reproducible processes.

The goal is not merely to automate individual tasks, but to engineer reliable
transitions between existing and desired states.

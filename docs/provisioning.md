# Provisioning and Guest Enrollment

[Project overview](../README.md) · [Project status](status.md)

## Prerequisites

Requirements vary by component. See [configuration](configuration.md)
for Ansible prerequisites and [backup and recovery](backup-recovery.md)
for backup prerequisites.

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

## Provisioning

Prepare the local variables described in [configuration](configuration.md).
Export the Proxmox API token using your preferred credential manager.
Keep API TLS verification enabled and establish trust in the API certificate
chain on the controller before provisioning.

For example, using `pass`:

```bash
export PROXMOX_VE_API_TOKEN="$(pass show proxmox/opentofu | head -n 1)"
# If necessary, point the provider at a trusted local CA bundle:
# export SSL_CERT_FILE=/path/to/trusted-ca-bundle.pem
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

Use a single designated provisioning host until shared state management is
implemented. Do not independently provision the same environment from multiple
checkouts.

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

See [Debian 13 Image Acceptance](../images/debian-13/ACCEPTANCE.md)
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

## Container provisioning

OpenTofu also defines unprivileged containers for monitoring and restricted
application hosting. Review container-specific definitions and the plan
before applying. For storage-dependent containers, coordinate host-side
mount and hook configuration with Ansible before starting the application.
The VM enrollment scripts above depend on the QEMU guest agent; do not
assume they apply to LXC guests. Establish container SSH trust independently.

The `proxmox_images.yml` playbook supports downloading declared HTTPS
image artifacts into hypervisor import storage with SHA-512 verification.
It does not publish locally built derivatives to an HTTPS source or
automate the entire image publication pipeline. Publication remains an
operator-managed step, separate from image construction and provisioning.

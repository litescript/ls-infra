# Configuration Management

[Project overview](../README.md) · [Project status](status.md)

## Prerequisites

### Ansible

- Ansible
- Required Ansible collections
- SSH or local access to managed hosts
- Appropriate privilege escalation permissions
- Compatible Python environment on managed hosts

## Environment Configuration

For a new checkout, create local configuration files from the provided
examples as applicable. Run the following commands from the repository root
only for missing files; existing local configuration must be preserved.

### Base Configuration

```bash
cp tofu/terraform.tfvars.example tofu/terraform.tfvars
cp ansible/inventory.example.ini ansible/inventory.ini
```

### Hypervisor and bootstrap configuration

```bash
cp ansible/bootstrap.example.ini ansible/bootstrap.ini
cp ansible/host_vars/proxmox.example.yml ansible/host_vars/proxmox.yml
```

Rename the copied host variables file if the inventory hostname differs.
The bootstrap inventory represents independently trusted initial access;
review its connection user and privilege assumptions before use.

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

Customize the host configuration, repository destinations, execution user,
credential references, and backup policies for the target environment.

The host configuration filename must correspond to the inventory hostname.

Backup repositories and encrypted systemd credentials must be initialized
separately before executing backup jobs.

Backup, retention, and pruning timers are disabled by default in the example
configuration.

Enable backup timers only after verifying successful backup execution and restoration.

Retention and pruning default to dry-run execution unless destructive operations
are explicitly authorized. Review the proposed retention policy and verify
maintenance behavior before enabling destructive execution.

Scheduling and deletion authorization are independently configurable.

### Ansible Dependencies

Install required Ansible collections:

```bash
ansible-galaxy collection install -r ansible/requirements.yml
```

### Configuration Privacy

Host variables, group variables, and machine-specific backup policies are
excluded from version control by default. Explicitly named example files and
shared, non-secret configuration
are intended for public distribution. The common infrastructure SSH
policy is tracked in `ansible/group_vars/all/ssh.yml`.

Customize all applicable configuration files before deployment.

Do not overwrite existing local configuration when updating the repository.

## Execution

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

Configuration tasks should be idempotent wherever possible. Repeated execution
against a correctly configured host should produce no unnecessary changes.

Successful configuration management execution should be followed by independent
verification of the resulting system state.

## Playbook reference

Run playbooks from `ansible/` with the appropriate private inventory and
variables. Inspect inventory membership before execution. Example inventory
groups are not a complete production inventory. Standalone playbooks are
not implicitly executed by `site.yml`. The example inventory does not
contain every group required by the SSH client configuration role; add
the intended groups or explicitly configure `ssh_client_config_groups`.

| Playbook | Inventory target | Responsibility |
|---|---|---|
| `archive.yml` | `archive` | Configure Archive knowledge server |
| `bootstrap.yml` | `bootstrap` | Bootstrap Linux administrative access |
| `debian_vms.yml` | `debian_vms` | Configure Debian virtual machines |
| `docker.yml` | `docker_hosts` | Configure Docker container hosts |
| `gif_maker.yml` | `gif-maker` | Configure GIF Maker infrastructure |
| `local_storage.yml` | `local_storage_hosts` | Configure dedicated local storage |
| `nfs_client.yml` | `nfs_client_hosts` | Configure NFS client storage |
| `nut_server.yml` | `nut_server_hosts` | Configure NUT UPS server |
| `openvpn_client.yml` | `openvpn_client_hosts` | Configure OpenVPN client |
| `plex.yml` | `plex` | Configure Plex media server |
| `proxmox.yml` | `hypervisors` | Configure Proxmox hypervisor |
| `proxmox_firewall.yml` | `hypervisors` | Configure Proxmox host firewall |
| `proxmox_images.yml` | `hypervisors` | Deploy Proxmox cloud images |
| `proxmox_lxc_mount.yml` | `hypervisors` | Configure storage-dependent Proxmox containers |
| `proxmox_recovery.yml` | `bootstrap` | Configure foundational Proxmox infrastructure |
| `proxmox_vfio.yml` | `hypervisors` | Configure Proxmox GPU passthrough |
| `qbittorrent.yml` | `qbittorrent_hosts` | Configure qBittorrent |
| `sentinel.yml` | `monitoring` | Configure Sentinel monitoring infrastructure |
| `site.yml` | `local`, `monitoring`, `vps`, `workstations` | Litescript infrastructure experiment; Configure monitoring infrastructure; Configure VPS notification infrastructure; Configure workstation backup infrastructure |
| `ssh_config.yml` | `localhost` | Generate local infrastructure SSH configuration |
| `tailscale.yml` | `tailscale-exit` | Configure Tailscale exit node |
| `tor_relay.yml` | `tor_relay_hosts` | Configure Tor non-exit relay |
| `torrent_storage.yml` | `torrent_storage_hosts` | Configure torrent storage permissions |
| `torrentpal.yml` | `torrentpal_hosts` | Configure TorrentPal |
| `vpn_firewall.yml` | `vpn_firewall_hosts` | Configure VPN firewall |
| `wireguard_ingress.yml` | `vps` | Configure encrypted VPS ingress |

For foundational recovery, `proxmox_recovery.yml` targets the bootstrap
inventory and provides separately tagged network and storage roles. Inspect
that inventory and the role defaults before applying either tag. Bootstrap
access and initial host trust must already be established. Network changes
require independent recovery planning.

## Application deployment examples

### Archive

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

### Hypervisor firewall

The role defaults to deployment and activation disabled. Set the private
management interface, individual IPv4 client sources and required ports
before enabling deployment. The role is restricted to standalone nodes.
Setting `proxmox_firewall_deploy: false` skips management; it does not
disable an already active firewall.

From `ansible/`:

```bash
ansible-playbook -i inventory.ini proxmox_firewall.yml --syntax-check
ansible-playbook -i inventory.ini proxmox_firewall.yml
```

Changed configuration arms host-local automatic recovery. Do not run
simultaneous deployments or independently edit production firewall files
during a transaction. Verify actual kernel rules, fresh management access,
monitoring and application connectivity before accepting. See
[security](security.md) for acceptance and recovery commands.

### VPN-isolated hosting and restricted containers

These deployments consist of multiple separately managed layers. Inspect
role defaults and private configuration before activating them. Establish
required storage, firewall policy and service dependencies before starting
VPN-dependent applications. For GIF Maker, preserve the verified source and
offline dependency artifacts and configure host-side mount validation
before application activation. See [architecture](architecture.md).

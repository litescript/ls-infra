# Security and Operational Safeguards

[Project overview](../README.md) · [Project status](status.md)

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


## Guarded firewall acceptance and recovery

The host firewall uses a host-local rollback timer. Review the
[architecture](architecture.md) and [configuration instructions](configuration.md)
before changing policy. Verify independent console recovery where possible.
Do not reboot while recovery is pending: the transient timer cannot survive
a reboot. Source IP restrictions complement, rather than replace, SSH and
application authentication.

On the managed hypervisor, inspect runtime state:

```bash
sudo pve-firewall status
sudo iptables -nvxL PVEFW-HOST-IN --line-numbers
sudo ip6tables -nvxL PVEFW-HOST-IN --line-numbers
systemctl list-timers proxmox-firewall-rollback.timer --no-pager
```

Test fresh authorized connections and unauthorized guest connections,
monitoring, storage and hosted applications. Only after successful
acceptance, explicitly cancel recovery on the hypervisor:

```bash
sudo /usr/bin/bash /var/lib/ls-infra/proxmox-firewall/disarm-rollback.sh
```

If acceptance fails, leave recovery armed and inspect the recovery journal
after the timer executes. Manual rollback is available to an administrator
with host access while recovery is armed:

```bash
sudo /usr/bin/bash /var/lib/ls-infra/proxmox-firewall/rollback.sh
sudo journalctl -u proxmox-firewall-rollback.service --no-pager
```

Following manual restoration, verify the restored configuration and runtime
state; stop the remaining timer if still active. Do not blindly reapply the
failed desired state. The retained previous configuration is not a versioned
backup history.

## Commit review

Stage intended files explicitly. Inspect staged filenames and the full
diff, check whitespace and run secret detection before committing.

```bash
git diff --cached --check
gitleaks git --staged --redact
git diff --cached | grep -Ein \
    'password|secret|token|credential|api.?key|private.?key|authorization|BEGIN.*KEY'
git --no-pager diff --cached
```

A grep match requires inspection; absence of matches is not proof that
configuration is safe to publish. Review private addresses, paths and
other environment-specific identifiers as well.

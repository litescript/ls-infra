# Backup and Recovery

[Project overview](../README.md) · [Project status](status.md)

## Prerequisites

- Restic
- systemd with encrypted credential support
- Bash and required system utilities, including `flock`
- Accessible backup repositories
- Appropriate storage credentials
- Host and TPM support where TPM-bound credential encryption is used

## Virtualization Backups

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

The core services job has subsequently expanded to cover additional
reconstructed workloads. Guest backups protect guest filesystems and
configuration, subject to disk and mount exclusions. External NFS archive
content and publicly downloadable ZIM content are outside this policy.
Dedicated scratch disks and external media bind mounts may also be excluded.
Selected newer guest archives have passed compression and archive-format
checks; see [project status](status.md). Full restoration of those new
archives remains unverified. The first scheduled Archive backup has not
been independently confirmed in the available acceptance records.

Guest backup scheduling is currently configured directly through
Proxmox. Declarative management of these schedules remains planned.

## File-Level Backups

The backup architecture uses Restic to maintain encrypted, deduplicated
repositories across independent storage destinations.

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

Backup services execute with the permissions of their configured service user
rather than requiring unrestricted root access.

### Execution Model

Ansible deploys backup policies, execution scripts, systemd services, and timers.

Systemd manages scheduling, runtime credential delivery, execution, and logging.

Restic manages repository encryption, deduplication, snapshots, retention,
pruning, integrity verification, and restoration.

Local and off-site jobs are independent so that failure of one storage
destination does not inherently prevent protection through another.

### Repository Lifecycle Management

The backup role supports independently configurable backup, retention, and
pruning schedules using persistent systemd timers.

- **Backup:** Creates encrypted, deduplicated snapshots.
- **Retention:** Applies tag-scoped daily, weekly, monthly, and yearly snapshot
  retention policies.
- **Pruning:** Reclaims repository storage occupied by unreferenced data.

Retention and pruning have independent scheduling and deletion authorization
controls. Destructive operations default to dry-run mode unless explicitly
authorized.

Operations targeting the same configured backup job are serialized using
`flock`, preventing overlapping backup, retention, and pruning processes managed
by the role.

Execution locks are released when their associated processes terminate. Lock
acquisition is subject to a bounded timeout.

Lock directory creation is persisted across reboots using systemd-tmpfiles.

Calendar expressions are validated using `systemd-analyze calendar` before
deployment, including during Ansible check-mode execution.

### Maintenance Safety

Scheduling is not authorization.

Enabling a maintenance timer does not implicitly authorize snapshot deletion or
repository pruning.

The public example configuration disables maintenance timers and destructive
operations by default. Operators must explicitly authorize these actions after
reviewing the applicable retention and recovery requirements.

Retention policies use explicit snapshot tags to limit their scope. Pruning
operates across the repository and reclaims data no longer referenced by
retained snapshots.

The initial workstation deployment uses live local retention and pruning, while
off-site maintenance remains in dry-run mode pending review of object storage
lifecycle and recovery policies.

### Verification

Backup creation alone does not establish recoverability.

Repository integrity checks and actual restoration exercises are required to
demonstrate that protected data can be recovered.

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

Scheduled retention and pruning are configured and enabled in the initial
workstation deployment. Manual maintenance execution has been verified;
unattended maintenance execution remains pending verification.

### Current Limitations

- Persistent timers may trigger missed operations following downtime.
- Execution locks prevent simultaneous role-managed operations within a job but
  do not guarantee their ordering.
- Independently invoked Restic commands do not acquire the role's external
  execution locks.
- Separate backup jobs are expected to target distinct repositories.
- Removing a job from configuration does not currently remove its previously
  deployed services and timers.
- Off-site destructive maintenance remains disabled pending review of object
  storage lifecycle and recovery policies.
- Automated repository integrity checks and backup execution monitoring remain
  under development.
- Application-consistent backups and full disaster recovery exercises remain
  under development.

## Recovery scope

Protect controller-side deployment artifacts independently of guest backups,
including source archives, offline dependency bundles, accepted cloud
images, private configuration, infrastructure state and recovery trust
material. Keep recovery credentials independently accessible; machine-bound
credentials alone are insufficient for recovery on replacement hardware.
The controller artifact directory was added to both local and off-site
backup policies, and selected source and dependency artifacts were restored
and hash-verified from both repositories. This is not a full disaster
recovery exercise.

The original pre-rebuild archives remain a separate recovery baseline.
Do not retire them solely because a replacement guest has booted.
Refresh the encrypted recovery kit following infrastructure changes and
verify recovery independently of the original controller.

# Debian 13 Cloud Image Acceptance

## Release

- Acceptance date: 2026-12-19
- Upstream release: 20261217-2695
- Litescript image revision: 3
- Status: ACCEPTED
- Image: debian-13-generic-amd64-20261217-2695-ls-r3.qcow2
- SHA-512: `ace54d4fd203c7862e4f41db380780bf77a0380a68b25c7a8ade72aa1a9da75a80481cf20ec576f5c89a771b5306d172a452fb29cdae3ed13c2d16a3f1bfd8b2`

## Acceptance tests

| Test | Result |
|---|---|
| Upstream checksum verification | PASS |
| QCOW2 integrity validation | PASS |
| QEMU guest agent installation | PASS |
| Offline machine identity sanitization | PASS |
| Offline SSH host key removal | PASS |
| OpenTofu provisioning | PASS |
| Cloud-init first boot | PASS with known deprecation warning |
| Automatic DHCP address acquisition | PASS |
| Guest agent identity discovery | PASS |
| Independent SSH host key verification | PASS |
| Strict SSH authentication | PASS |
| Persistent trust enrollment | PASS |
| Repeated enrollment without modification | PASS |
| Conflicting host key rejection | PASS |
| Malformed trust record rejection | PASS |
| Concurrent trust enrollment | PASS |
| Incorrect hostname rejection | PASS |
| Incorrect MAC address rejection | PASS |
| Identity persistence across reboot | PASS |
| Identity uniqueness across independent guests | PASS |
| Ansible baseline configuration | PASS |
| Ansible idempotency | PASS |
| Disposable guest destruction and trust retirement | PASS |

## Known limitations

- Cloud-init reports a known deprecated user configuration format on first boot.
- Package installation during image construction is not version-pinned; builds are traceable but not guaranteed to be bit-for-bit reproducible.
- SSH identity verification relies on the trusted hypervisor and QEMU guest agent. It is not hardware-backed attestation.
- The enrollment mechanism requires explicit retirement of obsolete identities before hostname or IP address reuse.

## Deployment policy

Revision 3 is accepted for new Debian 13 VM deployments. Existing production guests are not automatically replaced when a new image revision is accepted.

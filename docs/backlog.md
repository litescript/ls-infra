# Infrastructure Development Backlog

This document tracks planned infrastructure improvements that have been identified but are not yet scheduled for implementation.

## Hardware Asset Management

**Added:** 2026-12-27  
**Status:** Planned

Establish a version-controlled hardware asset inventory covering physical infrastructure and administrative workstations.

- [ ] Establish a consistent hardware inventory schema.
- [ ] Complete hardware inventories for Caesar and Rigel.
- [ ] Document Proxmox host hardware.
- [ ] Document Triton NAS hardware.
- [ ] Document Raspberry Pi hardware.
- [ ] Develop a reusable Linux hardware collection script.
- [ ] Review inventory data for sensitive identifiers before publication.

Proposed repository structure:

```text
assets/
├── README.md
├── hardware/
│   ├── caesar.yml
│   ├── rigel.yml
│   ├── proxmox.yml
│   ├── triton.yml
│   └── raspberry-pi.yml
└── scripts/
    └── collect-hardware.sh
```

Inventory records should include relevant hardware specifications, storage devices, network interfaces, upgrade history, and known hardware limitations.

## Automated Package Maintenance

**Added:** 2026-12-27  
**Status:** Planned

Develop a reusable `apt_maintenance` Ansible role for ongoing maintenance of APT-based managed infrastructure.

### Functional requirements

- [ ] Refresh package indexes.
- [ ] Identify and report pending package updates.
- [ ] Apply upgrades according to defined maintenance policies.
- [ ] Record package changes.
- [ ] Record and report maintenance failures.
- [ ] Detect and report reboot requirements.
- [ ] Verify critical service health following maintenance.
- [ ] Report maintenance outcomes through established notification infrastructure.

### Maintenance policies

- [ ] Define maintenance policy variables per host or inventory group.
- [ ] Distinguish security updates from general package upgrades.
- [ ] Evaluate unattended-upgrades for security patching.
- [ ] Orchestrate broader maintenance through Ansible.
- [ ] Account for infrastructure dependencies and service criticality.
- [ ] Define explicit reboot authorization policies.

Unconditional automatic reboots shall not be implemented.

### Acceptance criteria

Maintenance execution must produce an observable outcome describing:

- Packages changed.
- Packages remaining pending.
- Errors or failed operations.
- Whether a reboot is required.
- Post-maintenance health of designated critical services.

A successful package manager exit status alone does not constitute successful infrastructure maintenance.

## Commercial Web Infrastructure Maintenance

**Added:** 2026-12-27  
**Status:** Planned

- [ ] Update GitHub Actions checkout dependency to a supported release.
- [ ] Evaluate immutable GitHub Actions dependency pinning.
- [ ] Identify and decommission retired photo uploader backend.
- [ ] Evaluate atomic website deployment workflows.
- [ ] Evaluate post-quantum SSH key-exchange compatibility during planned VPS modernization.

These items were identified during the initial Litescript website launch. None represents an immediate launch blocker.

## Backlog Management

Items shall be prioritized according to operational value, risk reduction, infrastructure requirements, and available development capacity.

Backlog inclusion does not constitute an implementation commitment or immediate priority.

#!/usr/bin/bash
# Managed by Ansible - proxmox_firewall

set -euo pipefail
umask 077

state=/var/lib/ls-infra/proxmox-firewall/rollback
unit=proxmox-firewall-rollback

fail() {
  echo "ERROR: $*" >&2
  exit 1
}

[[ "$EUID" -eq 0 ]] ||
  fail "Rollback disarming must run as root."

exec 9>"$state/rollback.lock"

flock --exclusive --timeout 30 9 ||
  fail "Unable to acquire rollback lock."

[[ -f "$state/armed" ]] ||
  fail "No pending rollback to disarm."

systemctl is-active --quiet "$unit.timer" ||
  fail "Rollback timer is no longer active."

# Refuse acceptance if rollback execution has already begun.
if systemctl is-active --quiet "$unit.service"; then
  fail "Rollback service is already executing."
fi

# Prevent future timer-triggered execution.
systemctl stop "$unit.timer"

if systemctl is-active --quiet "$unit.service"; then
  fail "Rollback execution started during disarming."
fi

# Commit the accepted configuration state.
rm -- "$state/armed"

echo "PASS: Automatic rollback disarmed."
echo "Previous configuration retained for manual recovery."

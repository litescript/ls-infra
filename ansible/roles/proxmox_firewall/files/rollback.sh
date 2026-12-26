#!/usr/bin/bash
# Managed by Ansible - proxmox_firewall

set -euo pipefail
umask 077

state=/var/lib/ls-infra/proxmox-firewall/rollback
node="$(hostname -s)"

cluster_config=/etc/pve/firewall/cluster.fw
host_config="/etc/pve/nodes/$node/host.fw"

fail() {
  echo "ERROR: $*" >&2
  exit 1
}

[[ "$EUID" -eq 0 ]] ||
  fail "Rollback must run as root."

[[ -d "$state" ]] ||
  fail "Rollback state directory missing."

# Serialize rollback execution.
exec 9>"$state/rollback.lock"
flock --exclusive --timeout 30 9 ||
  fail "Unable to acquire rollback lock."

if [[ ! -f "$state/armed" ]]; then
  echo "No pending firewall rollback."
  exit 0
fi

validate_metadata() {
  local name="$1"
  local previous="$state/$name.previous"
  local absent="$state/$name.absent"

  if [[ -f "$previous" && ! -e "$absent" ]]; then
    [[ -r "$previous" ]] ||
      fail "Unreadable previous configuration: $name"

  elif [[ -f "$absent" && ! -e "$previous" ]]; then
    return 0

  else
    fail "Missing or ambiguous rollback metadata: $name"
  fi
}

restore_config() {
  local name="$1"
  local destination="$2"

  if [[ -f "$state/$name.previous" ]]; then
    cat -- "$state/$name.previous" >"$destination"
    cmp -s -- "$state/$name.previous" "$destination" ||
      fail "Restored configuration differs: $name"
  else
    rm -f -- "$destination"
    [[ ! -e "$destination" ]] ||
      fail "Unable to remove configuration: $name"
  fi

  echo "PASS: Restored $name"
}

echo "Validating rollback metadata."

validate_metadata cluster.fw
validate_metadata host.fw

echo "Executing Proxmox firewall rollback."

# Remove active Proxmox-managed filtering.
/usr/sbin/pve-firewall stop

# Restore node configuration before global activation state.
restore_config host.fw "$host_config"
restore_config cluster.fw "$cluster_config"

/usr/bin/systemctl restart pve-firewall.service
/usr/bin/systemctl is-active --quiet pve-firewall.service ||
  fail "Firewall service did not recover."

rm -f -- "$state/armed"

echo "PASS: Previous firewall configuration restored."

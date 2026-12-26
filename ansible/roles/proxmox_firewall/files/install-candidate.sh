#!/usr/bin/bash
# Managed by Ansible - proxmox_firewall

set -euo pipefail
umask 077

base=/var/lib/ls-infra/proxmox-firewall
state="$base/rollback"
node="$(hostname -s)"
unit=proxmox-firewall-rollback

cluster_config=/etc/pve/firewall/cluster.fw
host_config="/etc/pve/nodes/$node/host.fw"

fail() {
  echo "ERROR: $*" >&2
  exit 1
}

[[ "$EUID" -eq 0 ]] ||
  fail "Firewall installation must run as root."

exec 9>"$state/rollback.lock"

flock --exclusive --timeout 30 9 ||
  fail "Unable to acquire rollback lock."

[[ -f "$state/armed" ]] ||
  fail "Refusing installation without armed rollback."

systemctl is-active --quiet "$unit.timer" ||
  fail "Rollback timer is not active."

if systemctl is-active --quiet "$unit.service"; then
  fail "Rollback execution has already begun."
fi

verify_previous_state() {
  local name="$1"
  local destination="$2"

  if [[ -f "$state/$name.previous" &&
    ! -e "$state/$name.absent" ]]; then

    cmp -s -- "$state/$name.previous" "$destination" ||
      fail "Production configuration changed after arming: $name"

  elif [[ -f "$state/$name.absent" &&
    ! -e "$state/$name.previous" ]]; then

    [[ ! -e "$destination" ]] ||
      fail "Unexpected production configuration: $name"

  else
    fail "Missing or ambiguous rollback metadata: $name"
  fi
}

verify_previous_state cluster.fw "$cluster_config"
verify_previous_state host.fw "$host_config"

# Revalidate the exact candidate immediately before installation.
/usr/bin/perl "$base/validate-candidate.pl" "$base"

# Install node restrictions before global activation.
cat -- "$base/host.fw" >"$host_config"

cmp -s -- "$base/host.fw" "$host_config" ||
  fail "Installed host configuration differs from candidate."

cat -- "$base/cluster.fw" >"$cluster_config"

cmp -s -- "$base/cluster.fw" "$cluster_config" ||
  fail "Installed cluster configuration differs from candidate."

echo "PASS: Candidate firewall configuration installed."
echo "Automatic rollback remains armed."

#!/usr/bin/bash
# Managed by Ansible - proxmox_firewall

set -euo pipefail
umask 077

base=/var/lib/ls-infra/proxmox-firewall
state="$base/rollback"
node="$(hostname -s)"

unit=proxmox-firewall-rollback
timeout="${1:?Missing rollback timeout}"

fail() {
  echo "ERROR: $*" >&2
  exit 1
}

[[ "$EUID" -eq 0 ]] ||
  fail "Rollback arming must run as root."

[[ "$timeout" =~ ^[1-9][0-9]{2,3}$ ]] ||
  fail "Invalid rollback timeout."

((timeout >= 120 && timeout <= 3600)) ||
  fail "Rollback timeout outside permitted range."

exec 9>"$state/rollback.lock"

flock --exclusive --timeout 30 9 ||
  fail "Unable to acquire rollback lock."

[[ ! -e "$state/armed" ]] ||
  fail "A rollback is already armed."

for suffix in timer service; do
  if systemctl is-active --quiet "$unit.$suffix"; then
    fail "Existing rollback unit is active: $unit.$suffix"
  fi
done

capture_config() {
  local name="$1"
  local source="$2"

  rm -f -- "$state/$name.previous" "$state/$name.absent"

  if [[ -f "$source" ]]; then
    cat -- "$source" >"$state/$name.previous"

    cmp -s -- "$source" "$state/$name.previous" ||
      fail "Unable to verify recovery copy: $name"
  elif [[ ! -e "$source" ]]; then
    touch "$state/$name.absent"
  else
    fail "Unexpected configuration file type: $source"
  fi

  echo "PASS: Captured previous state of $name"
}

capture_config cluster.fw /etc/pve/firewall/cluster.fw
capture_config host.fw "/etc/pve/nodes/$node/host.fw"

touch "$state/armed"

if ! systemd-run \
  --unit="$unit" \
  --on-active="${timeout}s" \
  --timer-property=AccuracySec=1s \
  /usr/bin/bash "$base/rollback.sh"
then
  rm -f -- "$state/armed"
  fail "Unable to schedule rollback timer."
fi

systemctl is-active --quiet "$unit.timer" ||
  fail "Rollback timer is not active."

echo "PASS: Automatic rollback armed for ${timeout}s"

#!/usr/bin/env bash

set -euo pipefail
umask 077

hypervisor="${PROXMOX_SSH_HOST:-proxmox}"
guest_user="${GUEST_SSH_USER:-litescript}"
identity_file="${GUEST_SSH_KEY:-$HOME/.ssh/id_ed25519_homelab}"
guest_type="${GUEST_TYPE:-qemu}"

log() {
  printf '[verify-guest] %s\n' "$*" >&2
}

die() {
  log "ERROR: $*"
  exit 1
}

if [[ $# -ne 3 ]]; then
  die "Usage: $0 VMID HOSTNAME MAC_ADDRESS"
fi

vmid="$1"
expected_hostname="$2"
expected_mac="${3,,}"

case "$guest_type" in
qemu | lxc)
  ;;
*)
  die "Unsupported guest type: $guest_type"
  ;;
esac

# Validate arguments before using them in remote commands.
[[ "$vmid" =~ ^[1-9][0-9]{2,8}$ ]] ||
  die "Invalid VMID"

[[ "$expected_hostname" =~ ^[a-zA-Z0-9][a-zA-Z0-9-]{0,62}$ ]] ||
  die "Invalid hostname"

[[ "$expected_mac" =~ ^([0-9a-f]{2}:){5}[0-9a-f]{2}$ ]] ||
  die "Invalid MAC address"

[[ -r "$identity_file" ]] ||
  die "Cannot read SSH identity file"

for cmd in ssh ssh-keyscan ssh-keygen jq awk mktemp; do
  command -v "$cmd" >/dev/null 2>&1 ||
    die "Missing dependency: $cmd"
done

# All identity discovery goes through the trusted hypervisor.
pve_ssh() {
  ssh \
    -o BatchMode=yes \
    -o StrictHostKeyChecking=yes \
    -o ConnectTimeout=5 \
    "$hypervisor" "$@"
}

guest_exec() {
  case "$guest_type" in
  qemu)
    pve_ssh "sudo -n qm guest exec $vmid -- $*" |
      jq -er '
            select(
                .exited == 1 and
                .exitcode == 0 and
                ."out-truncated" == 0
            ) |
            ."out-data"
        '
    ;;
  lxc)
    pve_ssh "sudo -n pct exec $vmid -- $*"
    ;;
  esac
}

# Confirm the guest exists and has the expected name.
log "Checking $guest_type guest $vmid on $hypervisor"

case "$guest_type" in
qemu)
  vm_config="$(pve_ssh "sudo -n qm config $vmid")"

  configured_name="$(
    awk '$1 == "name:" {print $2}' <<<"$vm_config"
  )"
  ;;
lxc)
  vm_config="$(pve_ssh "sudo -n pct config $vmid")"

  configured_name="$(
    awk '$1 == "hostname:" {print $2}' <<<"$vm_config"
  )"
  ;;
esac

[[ "$configured_name" == "$expected_hostname" ]] ||
  die "Proxmox guest name does not match expected hostname"

if [[ "$guest_type" == qemu ]]; then
  # Wait for the guest agent to become available.
  log "Waiting for QEMU guest agent"

  agent_ready=false

  for ((attempt = 1; attempt <= 30; attempt++)); do
    if pve_ssh "sudo -n qm agent $vmid ping" \
      >/dev/null 2>&1; then

      agent_ready=true
      break
    fi

    sleep 2
  done

  [[ "$agent_ready" == true ]] ||
    die "Guest agent did not become available"

  # Confirm cloud-init has completed successfully.
  log "Waiting for cloud-init"

  cloud_result="$(
    pve_ssh "sudo -n qm guest exec $vmid --timeout 180 -- /usr/bin/cloud-init status --wait --format json"
  )"

  cloud_exit="$(
    jq -er '
        select(.exited == 1 and ."out-truncated" == 0) |
        .exitcode
    ' <<<"$cloud_result"
  )"

  cloud_status="$(
    jq -er '."out-data" | fromjson' <<<"$cloud_result"
  )"

  case "$cloud_exit" in
  0)
    log "Cloud-init completed"
    ;;
  2)
    # Accept only the known upstream deprecation warning.
    jq -e '
            .status == "done" and
            .extended_status == "degraded done" and
            .errors == [] and
            (.recoverable_errors | keys == ["DEPRECATED"]) and
            (
                .recoverable_errors.DEPRECATED |
                length > 0 and
                all(
                    startswith(
                        "'\''user'\'' of type string is deprecated"
                    )
                )
            )
        ' <<<"$cloud_status" >/dev/null ||
      die "Unexpected cloud-init recoverable errors"

    log "Cloud-init completed with known deprecation warnings"
    ;;
  *)
    die "Cloud-init failed with exit code $cloud_exit"
    ;;
  esac
else
  log "Waiting for LXC command execution"

  container_ready=false

  for ((attempt = 1; attempt <= 30; attempt++)); do
    if guest_exec /usr/bin/true >/dev/null 2>&1; then
      container_ready=true
      break
    fi

    sleep 2
  done

  [[ "$container_ready" == true ]] ||
    die "Container did not become available"
fi

# Confirm the hostname inside the guest.
actual_hostname="$(guest_exec /usr/bin/hostname)"

[[ "$actual_hostname" == "$expected_hostname" ]] ||
  die "Guest hostname does not match"

# Confirm the machine ID has been initialized.
machine_id="$(guest_exec /usr/bin/cat /etc/machine-id)"

[[ "$machine_id" =~ ^[0-9a-f]{32}$ ]] ||
  die "Invalid guest machine ID"

[[ "$machine_id" != "00000000000000000000000000000000" ]] ||
  die "Guest machine ID is all zeros"

# Discover the IPv4 address belonging to the expected MAC.
log "Discovering guest IPv4 address"

case "$guest_type" in
qemu)
  interfaces="$(
    pve_ssh "sudo -n qm guest cmd $vmid network-get-interfaces"
  )"

  guest_ip="$(
    jq -er --arg mac "$expected_mac" '
        [
            .[] |
            select(
                (."hardware-address" // "" | ascii_downcase) == $mac
            ) |
            ."ip-addresses"[]? |
            select(."ip-address-type" == "ipv4") |
            ."ip-address" |
            select(
                test("^(127\\.|169\\.254\\.|0\\.)") | not
            )
        ] |
        if length == 1 then .[0]
        else error("Expected exactly one usable IPv4 address")
        end
    ' <<<"$interfaces"
  )" || die "Cannot identify a unique IPv4 address for MAC $expected_mac"
  ;;
lxc)
  interfaces="$(guest_exec /usr/sbin/ip -j address show)"

  guest_ip="$(
    jq -er --arg mac "$expected_mac" '
        [
            .[] |
            select(
                (.address // "" | ascii_downcase) == $mac
            ) |
            .addr_info[]? |
            select(.family == "inet") |
            .local |
            select(
                test("^(127\\.|169\\.254\\.|0\\.)") | not
            )
        ] |
        if length == 1 then .[0]
        else error("Expected exactly one usable IPv4 address")
        end
    ' <<<"$interfaces"
  )" || die "Cannot identify a unique IPv4 address for MAC $expected_mac"
  ;;
esac

log "Guest IPv4: $guest_ip"

# Retrieve the trusted SSH host key through the hypervisor.
trusted_key="$(
  guest_exec /usr/bin/cat /etc/ssh/ssh_host_ed25519_key.pub |
    awk '$1 == "ssh-ed25519" && NF >= 2 {print $1, $2}'
)"

[[ "$trusted_key" =~ ^ssh-ed25519[[:space:]][A-Za-z0-9+/]+={0,2}$ ]] ||
  die "Invalid trusted SSH host key"

# Retrieve the network-presented key independently.
log "Checking network-presented SSH host key"

network_key="$(
  ssh-keyscan -T 5 -t ed25519 "$guest_ip" 2>/dev/null |
    awk '$2 == "ssh-ed25519" && NF >= 3 {print $2, $3}'
)" || die "SSH key scan failed"

[[ -n "$network_key" ]] ||
  die "No SSH host key returned by network scan"

[[ "$trusted_key" == "$network_key" ]] ||
  die "SSH host key mismatch"

log "SSH host keys match"

# Authenticate using an isolated, temporary trust store.
test_known_hosts="$(mktemp)"
trap 'rm -f -- "$test_known_hosts"' EXIT

printf '%s %s\n' "$guest_ip" "$trusted_key" \
  >"$test_known_hosts"

fingerprint="$(
  ssh-keygen -lf "$test_known_hosts" -E sha256 |
    awk '{print $2}'
)"

log "Verified fingerprint: $fingerprint"
log "Testing strict SSH authentication"

ssh_result="$(
  ssh \
    -F /dev/null \
    -o UserKnownHostsFile="$test_known_hosts" \
    -o GlobalKnownHostsFile=/dev/null \
    -o StrictHostKeyChecking=yes \
    -o HostKeyAlgorithms=ssh-ed25519 \
    -o UpdateHostKeys=no \
    -o IdentitiesOnly=yes \
    -o BatchMode=yes \
    -o ConnectTimeout=5 \
    -i "$identity_file" \
    "$guest_user@$guest_ip" \
    'whoami; hostname; cat /etc/machine-id'
)"

expected_result="$(
  printf '%s\n%s\n%s' \
    "$guest_user" "$expected_hostname" "$machine_id"
)"

[[ "$ssh_result" == "$expected_result" ]] ||
  die "Authenticated guest identity does not match"

log "PASS: Secure SSH bootstrap verified"

# Machine-readable output for future automation.
jq -n \
  --argjson vmid "$vmid" \
  --arg hostname "$expected_hostname" \
  --arg mac "$expected_mac" \
  --arg ipv4 "$guest_ip" \
  --arg machine_id "$machine_id" \
  --arg host_key "$trusted_key" \
  --arg fingerprint "$fingerprint" \
  '{
        verified: true,
        vmid: $vmid,
        hostname: $hostname,
        mac: $mac,
        ipv4: $ipv4,
        machine_id: $machine_id,
        host_key: $host_key,
        fingerprint: $fingerprint
    }'

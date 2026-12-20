#!/usr/bin/env bash

set -euo pipefail
umask 077

script_dir="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"

known_hosts="${INFRA_KNOWN_HOSTS:-$HOME/.ssh/known_hosts.infra}"
ssh_dir="$(dirname -- "$known_hosts")"
lock_file="${known_hosts}.lock"

log() {
  printf '[enroll-guest] %s\n' "$*" >&2
}

die() {
  log "ERROR: $*"
  exit 1
}

[[ $# -eq 3 ]] ||
  die "Usage: $0 VMID HOSTNAME MAC_ADDRESS"

for cmd in jq ssh-keygen flock mktemp awk cmp; do
  command -v "$cmd" >/dev/null 2>&1 ||
    die "Missing dependency: $cmd"
done

# Verify the guest before modifying persistent trust.
log "Verifying guest identity"

verified="$("$script_dir/verify-guest-ssh.sh" "$@")"

jq -e '.verified == true' <<<"$verified" >/dev/null ||
  die "Guest verification did not succeed"

hostname="$(jq -er '.hostname' <<<"$verified")"
ipv4="$(jq -er '.ipv4' <<<"$verified")"
host_key="$(jq -er '.host_key' <<<"$verified")"
fingerprint="$(jq -er '.fingerprint' <<<"$verified")"

[[ "$hostname" =~ ^[a-zA-Z0-9][a-zA-Z0-9-]{0,62}$ ]] ||
  die "Invalid verified hostname"

[[ "$ipv4" =~ ^([0-9]{1,3}\.){3}[0-9]{1,3}$ ]] ||
  die "Invalid verified IPv4 address"

[[ "$host_key" =~ ^ssh-ed25519[[:space:]][A-Za-z0-9+/]+={0,2}$ ]] ||
  die "Invalid verified host key"

# Serialize persistent trust-store modifications.
mkdir -p "$ssh_dir"

exec 9>"$lock_file"
flock -x 9

[[ ! -L "$known_hosts" ]] ||
  die "Trust store must not be a symbolic link"

if [[ -e "$known_hosts" && ! -f "$known_hosts" ]]; then
  die "Trust store is not a regular file"
fi

work_file="$(mktemp "$ssh_dir/.known_hosts.infra.XXXXXXXX")"
trap 'rm -f -- "$work_file"' EXIT

if [[ -f "$known_hosts" ]]; then
  cat -- "$known_hosts" >"$work_file"
fi

# This managed store supports plain, individual hostnames
# and IPv4 addresses with Ed25519 keys only.
if ! awk '
    NF != 3 ||
    $1 !~ /^[a-zA-Z0-9][a-zA-Z0-9.-]*$/ ||
    $2 != "ssh-ed25519" ||
    $3 !~ /^[A-Za-z0-9+\/=]+$/ {
        exit 1
    }
' "$work_file"; then
  die "Malformed or unsupported trust-store record"
fi

# Check existing records before publishing any changes.
for target in "$hostname" "$ipv4"; do
  existing="$(
    awk -v host="$target" '
            tolower($1) == tolower(host) {
                print $2, $3
            }
        ' "$work_file"
  )"

  if [[ -n "$existing" ]]; then
    [[ "$existing" == "$host_key" ]] ||
      die "Conflicting trusted key for $target"

    log "Already trusted: $target"
  else
    printf '%s %s\n' "$target" "$host_key" \
      >>"$work_file"

    log "Prepared enrollment: $target"
  fi
done

# Reject duplicate host identifiers.
awk '
    seen[tolower($1)]++ {
        exit 1
    }
' "$work_file" ||
  die "Duplicate trust-store records"

# Validate every individual public key.
while read -r target key_type key_data; do
  printf '%s %s\n' "$key_type" "$key_data" |
    ssh-keygen -lf /dev/stdin -E sha256 >/dev/null ||
    die "Invalid public key for $target"
done <"$work_file"

chmod 0600 "$work_file"

if [[ -f "$known_hosts" ]] &&
  cmp -s "$work_file" "$known_hosts"; then

  log "Trust store unchanged"
else
  mv -- "$work_file" "$known_hosts"
  log "Trust store updated"
fi

log "Verified fingerprint: $fingerprint"
log "PASS: Guest SSH identity enrolled"

printf '%s\n' "$verified" |
  jq --arg path "$known_hosts" '
        . + {
            enrolled: true,
            known_hosts_file: $path
        }
    '

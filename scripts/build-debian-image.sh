#!/usr/bin/env bash

set -euo pipefail
umask 022

export LIBGUESTFS_BACKEND=direct

# Resolve paths independently of the working directory.
repo_dir="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
config_dir="$repo_dir/images/debian-13"

data_dir="${XDG_DATA_HOME:-$HOME/.local/share}/ls-infra/images"
upstream_dir="$data_dir/upstream"
build_dir="$data_dir/build"

log() {
  printf '[build-image] %s\n' "$*"
}

die() {
  printf '[build-image] ERROR: %s\n' "$*" >&2
  exit 1
}

# Load versioned build configuration.
# shellcheck source=../images/debian-13/upstream.conf
source "$config_dir/upstream.conf"

revision="${1:-$IMAGE_REVISION}"

[[ "$revision" =~ ^[1-9][0-9]*$ ]] ||
  die "Invalid image revision: $revision"

[[ "$UPSTREAM_SHA512" =~ ^[a-fA-F0-9]{128}$ ]] ||
  die "Invalid upstream SHA512 checksum"

image_name="${UPSTREAM_IMAGE%.qcow2}-ls-r${revision}.qcow2"
upstream_path="$upstream_dir/$UPSTREAM_IMAGE"
output_path="$build_dir/$image_name"

# Check build dependencies.
for cmd in curl sha512sum qemu-img virt-customize \
  virt-cat virt-ls virt-inspector xmllint \
  dhcpcd flock awk grep; do

  command -v "$cmd" >/dev/null 2>&1 ||
    die "Missing dependency: $cmd"
done

mkdir -p "$upstream_dir" "$build_dir"

# Prevent concurrent builds.
exec 9>"$data_dir/.build.lock"
flock -n 9 || die "Another image build is running"

# Never silently overwrite a published revision.
for suffix in "" .sha512 .manifest .packages.xml; do
  [[ ! -e "$output_path$suffix" ]] ||
    die "Artifact already exists: $output_path$suffix"
done

# Build on the same filesystem as the final artifacts.
work_dir="$(mktemp -d "$build_dir/.build-XXXXXXXX")"

cleanup() {
  rm -rf -- "$work_dir"
}

trap cleanup EXIT
trap 'exit 130' INT
trap 'exit 143' TERM

work_image="$work_dir/$image_name"

# Download upstream only when needed.
if [[ ! -f "$upstream_path" ]]; then
  log "Downloading upstream image"

  curl --fail --show-error --location \
    --proto '=https' \
    --proto-redir '=https' \
    --retry 3 \
    --output "$work_dir/$UPSTREAM_IMAGE" \
    "$UPSTREAM_URL"

  printf '%s  %s\n' \
    "$UPSTREAM_SHA512" \
    "$work_dir/$UPSTREAM_IMAGE" |
    sha512sum --check -

  mv -- "$work_dir/$UPSTREAM_IMAGE" "$upstream_path"
fi

log "Verifying upstream checksum"

printf '%s  %s\n' "$UPSTREAM_SHA512" "$upstream_path" |
  sha512sum --check -

log "Checking upstream disk integrity"

qemu-img check "$upstream_path"

log "Creating working image"

cp --reflink=auto -- "$upstream_path" "$work_image"

# Apply validated image customizations.
log "Customizing Debian cloud image"

virt-customize \
  --network \
  --format qcow2 \
  -a "$work_image" \
  --install qemu-guest-agent \
  --upload "$config_dir/cloud-init.cfg:/etc/cloud/cloud.cfg.d/99-litescript.cfg" \
  --run-command 'chmod 0644 /etc/cloud/cloud.cfg.d/99-litescript.cfg' \
  --run-command 'rm -f /etc/ssh/ssh_host_*' \
  --run-command 'cloud-init clean --logs --machine-id' \
  --run-command 'printf "uninitialized\n" > /etc/machine-id' \
  --run-command 'chmod 0644 /etc/machine-id' \
  --run-command 'rm -f /var/lib/systemd/random-seed' \
  --run-command 'apt-get clean'

# Offline acceptance checks.
log "Validating customized disk"

qemu-img check "$work_image"

machine_id="$(virt-cat -a "$work_image" /etc/machine-id)"

[[ "$machine_id" == "uninitialized" ]] ||
  die "Machine ID was not properly reset"

ssh_files="$(virt-ls -a "$work_image" /etc/ssh)"

if grep -q '^ssh_host_' <<<"$ssh_files"; then
  die "SSH host keys remain in the image"
fi

guest_config="$(
  virt-cat -a "$work_image" \
    /etc/cloud/cloud.cfg.d/99-litescript.cfg
)"

expected_config="$(cat "$config_dir/cloud-init.cfg")"

[[ "$guest_config" == "$expected_config" ]] ||
  die "Cloud-init configuration does not match"

log "Verifying installed guest agent"

virt-inspector -a "$work_image" |
  xmllint --xpath \
    '//application[name="qemu-guest-agent"]' - \
    >"$work_image.packages.xml"

# Generate portable checksum file.
log "Generating artifact metadata"

(
  cd "$work_dir"
  sha512sum "$image_name" >"$image_name.sha512"
)

image_sha512="$(awk '{print $1}' "$work_image.sha512")"

cat >"$work_image.manifest" <<EOF
image=$image_name
revision=$revision
builder=$(hostname)
built_at=$(date -u +%FT%TZ)

upstream_image=$UPSTREAM_IMAGE
upstream_url=$UPSTREAM_URL
upstream_sha512=$UPSTREAM_SHA512
image_sha512=$image_sha512

validation=offline-passed
first_boot_validation=pending

customizations:
  - Install qemu-guest-agent
  - Deploy Litescript cloud-init configuration
  - Remove SSH host keys
  - Clean cloud-init state
  - Set machine-id to uninitialized
  - Remove persisted systemd random seed
  - Clean APT package cache
EOF

# Publish metadata first, then the completed image.
log "Publishing completed artifacts"

for suffix in .sha512 .manifest .packages.xml ""; do
  mv -- "$work_image$suffix" "$output_path$suffix"
done

log "Build complete"
log "Image: $output_path"
log "SHA512: $image_sha512"
log "First-boot acceptance testing required"

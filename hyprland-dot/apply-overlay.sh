#!/usr/bin/env bash
# Host-side overlay: turn a built TTY rootfs into a Hyprland+GDM image rootfs.
set -Eeuo pipefail

[[ $# == 4 ]] || {
    echo 'Usage: apply-overlay.sh TTY_ROOTFS TTY_PAIR ARCHIVE OUTPUT_PAIR' >&2
    exit 2
}
src_rootfs=$(realpath -- "$1")
tty_pair=$(realpath -- "$2")
archive=$(realpath -- "$3")
output=$(realpath -m -- "$4")
here=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
# Work on a copy so the pristine TTY rootfs can be reused from cache.
rootfs=$(dirname -- "$output")/hyprland-rootfs
root=$rootfs/root

[[ -d $src_rootfs/root && -d $tty_pair && -f $archive ]] || { echo 'Missing inputs' >&2; exit 1; }
[[ ! -e $output && ! -L $output ]] || { echo 'Output exists' >&2; exit 1; }
rm -rf -- "$rootfs"
cp -a -- "$src_rootfs" "$rootfs"

echo '==> extracting offline bundle into rootfs'
mkdir -p "$root/opt/hyprland-bundle"
tar --zstd -xf "$archive" -C "$root/opt/hyprland-bundle" --strip-components=1
cp "$here/provision.sh" "$root/opt/hyprland-bundle/provision.sh"
chmod +x "$root/opt/hyprland-bundle/provision.sh"

echo '==> provisioning UKE / GDM / Hyprland inside chroot'
chroot "$root" /bin/bash /opt/hyprland-bundle/provision.sh

echo '==> marking image profile'
printf 'hyprland\n' > "$rootfs/PROFILE-ID"

echo '==> rebuilding userdata image from modified root'
base_mib=$(cat "$rootfs/ROOT-MIB")
used_mib=$(du -sm "$root" | cut -f1)
# The offline bundle adds ~1600 RPMs, GDM and fonts. Give the image 2x the
# populated root plus 4 GiB of headroom, never smaller than the TTY baseline.
need_mib=$((used_mib * 2 + 4096))
mib=$base_mib
((need_mib > mib)) && mib=$need_mib
printf '%s\n' "$mib" > "$rootfs/ROOT-MIB"
echo "rootfs ${used_mib} MiB, userdata image ${mib} MiB"
truncate -s "$((mib * 1024 * 1024))" "$rootfs/userdata.raw.img"
mkfs.ext4 -q -F -b 4096 -L UKE_LINUX -m 0 \
    -E lazy_itable_init=0,lazy_journal_init=0 -d "$root" "$rootfs/userdata.raw.img"
# Fastboot accepts a raw ext4 image; keeping it raw avoids a sparse round-trip
# that would require the builder's C++ helper on the CI host.
cp --reflink=auto "$rootfs/userdata.raw.img" "$rootfs/userdata.img"
(cd "$rootfs"
 new='userdata.img userdata.raw.img ROOT-MIB PROFILE-ID'
 grep -Ev "^.*(${new// /|})\$" SHA256SUMS > SHA256SUMS.tmp || true
 for f in $new; do sha256sum "$f" >> SHA256SUMS.tmp; done
 LC_ALL=C sort -k2 SHA256SUMS.tmp > SHA256SUMS
 rm -f SHA256SUMS.tmp
 sha256sum -c --status SHA256SUMS)

echo '==> assembling hyprland image pair'
bash "$here/assemble-pair-from-tty.sh" "$tty_pair" "$rootfs" "$output"
echo "Image pair: $output"

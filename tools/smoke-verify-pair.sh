#!/usr/bin/env bash
# Smoke gate for one extracted release pair directory.
#
# Expects the exact file set package-release.sh ships inside each
# fedora-44-uke-<tag>-<profile>.tar.zst archive:
#   fedora_boot.img  userdata.img  manifest.json  SHA256SUMS
# (SHA256SUMS covers the three shipped files.)
#
# Checks, fail-loud (set -Eeuo pipefail + die):
#   1. required host tools present (avbtool, jq, debugfs)
#   2. pair files present, non-empty, not symlinks
#   3. sha256sum -c SHA256SUMS
#   4. manifest.json profile allowlist + .sha256.boot/.sha256.userdata match
#   5. fedora_boot.img has the Android boot magic (ANDROID!)
#   6. avbtool verify_image on fedora_boot.img (AVB hash footer)
#   7. userdata.img is ext4 (superblock magic 0xEF53 at offset 1080)
#   8. userdata.img rootfs readable via debugfs: / contains etc/,
#      /etc/os-release present with an ID= line (no loop-mount needed)
#
# There is deliberately no partition-table check: neither artifact carries
# one (Android boot image + raw ext4 filesystem).
set -Eeuo pipefail

die() { printf 'smoke-verify: FAIL: %s\n' "$*" >&2; exit 1; }
pass() { printf 'smoke-verify: PASS: %s\n' "$*"; }

[[ $# == 1 ]] || { echo "Usage: smoke-verify-pair.sh PAIR_DIR" >&2; exit 2; }
pair=$(realpath -- "$1")
[[ -d $pair && ! -L $pair ]] || die "Missing pair directory: $pair"

for tool in avbtool jq debugfs sha256sum dd od head grep; do
    command -v "$tool" >/dev/null || die "Missing host tool: $tool"
done

for file in fedora_boot.img userdata.img manifest.json SHA256SUMS; do
    [[ -s $pair/$file && ! -L $pair/$file ]] || die "Missing or empty: $file in $pair"
done
pass "pair contents present in $pair"

(cd "$pair" && sha256sum -c SHA256SUMS) || die "SHA256SUMS verification failed"
pass "SHA256SUMS"

profile=$(jq -er .profile "$pair/manifest.json") || die "manifest.json: no .profile"
case $profile in
    tty|kde|gnome|phosh|plasma-mobile|hyprland) ;;
    *) die "manifest.json: unexpected profile '$profile'" ;;
esac
[[ $(jq -er .sha256.boot "$pair/manifest.json") == "$(sha256sum "$pair/fedora_boot.img" | cut -d' ' -f1)" ]] \
    || die "manifest .sha256.boot mismatch"
[[ $(jq -er .sha256.userdata "$pair/manifest.json") == "$(sha256sum "$pair/userdata.img" | cut -d' ' -f1)" ]] \
    || die "manifest .sha256.userdata mismatch"
pass "manifest.json (profile=$profile, boot/userdata hashes)"

magic=$(head -c 8 "$pair/fedora_boot.img")
[[ $magic == "ANDROID!" ]] || die "fedora_boot.img: missing ANDROID! boot magic (got '${magic}')"
pass "fedora_boot.img ANDROID! magic"

# avbtool resolves the hash-footer descriptor (partition_name=boot) against
# a sibling file literally named boot.img, so verify through a tempdir
# symlink with that name -- same trick build-boot-a.sh uses before renaming
# boot.img back to fedora_boot.img (verified against a real release asset).
avb_tmp=$(mktemp -d)
ln -s "$pair/fedora_boot.img" "$avb_tmp/boot.img"
if avbtool verify_image --image "$avb_tmp/boot.img"; then
    pass "avbtool verify_image"
else
    rm -rf -- "$avb_tmp"
    die "avbtool verify_image failed for fedora_boot.img"
fi
rm -rf -- "$avb_tmp"

ext_magic=$(dd if="$pair/userdata.img" bs=1 skip=1080 count=2 status=none | od -An -tx1 | tr -d ' \n')
[[ $ext_magic == "53ef" ]] || die "userdata.img: not ext4 (magic at 1080 = '${ext_magic}', want 53ef)"
pass "userdata.img ext4 magic"

root_ls=$(debugfs -R "ls /" "$pair/userdata.img" 2>/dev/null) \
    || die "debugfs cannot list userdata.img root"
[[ $root_ls == *"etc"* ]] || die "userdata.img rootfs has no etc/ directory"
debugfs -R "cat /etc/os-release" "$pair/userdata.img" 2>/dev/null | grep -q '^ID=' \
    || die "userdata.img: /etc/os-release missing or has no ID= line"
pass "userdata.img rootfs readable via debugfs (/etc/os-release)"

printf 'smoke-verify: PASS: %s (profile=%s)\n' "$pair" "$profile"

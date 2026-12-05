#!/bin/sh
set -eu

# Safely write a compressed RDP-Linux image to a USB block device.
# This script intentionally requires an exact whole-disk device such as
# /dev/sdb or /dev/mmcblk0. It refuses partitions.

usage() {
    cat <<EOF
Usage: sudo $0 IMAGE.img.xz DEVICE

Example:
  sudo $0 dist/rdplinux-dev-x86_64-bios.img.xz /dev/sdX

WARNING: DEVICE will be completely overwritten.
EOF
}

[ "$#" -eq 2 ] || { usage; exit 1; }
IMAGE=$1
DEVICE=$2

[ -f "$IMAGE" ] || { echo "Image not found: $IMAGE" >&2; exit 1; }
[ -b "$DEVICE" ] || { echo "Not a block device: $DEVICE" >&2; exit 1; }

command -v lsblk >/dev/null 2>&1 || { echo 'Missing required command: lsblk' >&2; exit 1; }
DEVICE_TYPE=$(lsblk -dn -o TYPE -- "$DEVICE" 2>/dev/null | awk 'NR==1 {print $1}')
if [ "$DEVICE_TYPE" != "disk" ]; then
    echo "Refusing '$DEVICE' because lsblk reports type '$DEVICE_TYPE', not 'disk'." >&2
    echo 'Use the whole disk, for example /dev/sdX or /dev/mmcblk0, never a partition.' >&2
    exit 1
fi

echo 'Target device information:'
lsblk "$DEVICE" 2>/dev/null || true
echo
printf 'Type WRITE-USB to overwrite %s: ' "$DEVICE"
read -r answer
[ "$answer" = "WRITE-USB" ] || { echo 'Aborted.'; exit 1; }

xzcat "$IMAGE" | dd of="$DEVICE" bs=4M conv=fsync status=progress
sync

echo 'Write complete. Remove the USB device safely.'

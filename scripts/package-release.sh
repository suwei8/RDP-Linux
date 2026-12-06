#!/bin/sh
set -eu

ROOT_DIR=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
VERSION=$(cat "$ROOT_DIR/.buildroot-version")
OUT_DIR=${RDPLINUX_OUTPUT_DIR:-$ROOT_DIR/.build/output}
IMAGES="$OUT_DIR/images"
DIST="$ROOT_DIR/dist"
RELEASE_VERSION=${RELEASE_VERSION:-dev}
IMAGE_FLAVOR=${RDPLINUX_IMAGE_FLAVOR:-rdplinux}
ASSET_BASENAME="$IMAGE_FLAVOR-$RELEASE_VERSION-x86_64-bios"

mkdir -p "$DIST"

if [ ! -f "$IMAGES/disk.img" ]; then
    echo "Missing $IMAGES/disk.img; run scripts/build.sh build first" >&2
    exit 1
fi

rm -f "$DIST/$ASSET_BASENAME.img.xz" "$DIST/$ASSET_BASENAME.img.xz.sha256"
xz -9 -T 0 -c "$IMAGES/disk.img" > "$DIST/$ASSET_BASENAME.img.xz"
(
    cd "$DIST"
    sha256sum "$ASSET_BASENAME.img.xz" > "$ASSET_BASENAME.img.xz.sha256"
)

cat > "$DIST/SHA256SUMS" <<EOF
$(cat "$DIST/$ASSET_BASENAME.img.xz.sha256")
EOF

printf 'Created %s\n' "$DIST/$ASSET_BASENAME.img.xz"

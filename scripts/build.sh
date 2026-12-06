#!/bin/sh
set -eu

ROOT_DIR=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
VERSION=$(cat "$ROOT_DIR/.buildroot-version")
ARCHIVE="buildroot-$VERSION.tar.xz"
URL="https://buildroot.org/downloads/$ARCHIVE"
BUILD_ROOT=${RDPLINUX_BUILD_ROOT:-$ROOT_DIR/.build}
BR_DIR="$BUILD_ROOT/buildroot-$VERSION"
OUT_DIR=${RDPLINUX_OUTPUT_DIR:-$BUILD_ROOT/output}
DL_DIR=${BR2_DL_DIR:-$BUILD_ROOT/dl}
EXTERNAL="$ROOT_DIR/buildroot-external"
DEFCONFIG=${RDPLINUX_DEFCONFIG:-rdplinux_x86_64_defconfig}

usage() {
    cat <<EOF
Usage: $0 COMMAND

Commands:
  setup             download Buildroot and load rdplinux_x86_64_defconfig
  build             build the complete image
  all               setup + build
  menuconfig        open Buildroot menuconfig
  linux-menuconfig  open kernel menuconfig
  clean             clean the Buildroot output directory
  distclean         remove output but keep downloaded Buildroot/sources
  shell             print important paths

Environment:
  RDPLINUX_BUILD_ROOT   build workspace, default .build
  RDPLINUX_OUTPUT_DIR   Buildroot output directory, default .build/output
  RDPLINUX_DEFCONFIG    defconfig name, default rdplinux_x86_64_defconfig
  BR2_DL_DIR            download cache, default .build/dl
EOF
}

need_cmd() {
    command -v "$1" >/dev/null 2>&1 || {
        echo "Missing required command: $1" >&2
        exit 1
    }
}

download_buildroot() {
    need_cmd curl
    need_cmd tar
    need_cmd xz
    need_cmd sha256sum

    mkdir -p "$BUILD_ROOT" "$DL_DIR"
    archive_path="$DL_DIR/$ARCHIVE"

    if [ ! -f "$archive_path" ]; then
        echo "Downloading $URL"
        curl -L --retry 3 -o "$archive_path.tmp" "$URL"
        mv "$archive_path.tmp" "$archive_path"
    fi

    expected=$(awk '{print $1}' "$ROOT_DIR/.buildroot-sha256")
    actual=$(sha256sum "$archive_path" | awk '{print $1}')
    if [ "$actual" != "$expected" ]; then
        echo "Buildroot archive sha256 mismatch" >&2
        echo "expected: $expected" >&2
        echo "actual:   $actual" >&2
        exit 1
    fi

    if [ ! -d "$BR_DIR" ]; then
        echo "Extracting Buildroot $VERSION"
        tar -C "$BUILD_ROOT" -xf "$archive_path"
    fi
}

setup() {
    download_buildroot
    mkdir -p "$OUT_DIR"
    make -C "$BR_DIR" O="$OUT_DIR" BR2_EXTERNAL="$EXTERNAL" BR2_DL_DIR="$DL_DIR" "$DEFCONFIG"
}

build() {
    if [ ! -f "$OUT_DIR/Makefile" ]; then
        setup
    fi
    jobs=${JOBS:-$(getconf _NPROCESSORS_ONLN 2>/dev/null || echo 2)}
    make -C "$OUT_DIR" BR2_EXTERNAL="$EXTERNAL" BR2_DL_DIR="$DL_DIR" -j"$jobs"
}

case "${1:-}" in
    setup) setup ;;
    build) build ;;
    all) setup; build ;;
    menuconfig)
        [ -f "$OUT_DIR/Makefile" ] || setup
        make -C "$OUT_DIR" BR2_EXTERNAL="$EXTERNAL" BR2_DL_DIR="$DL_DIR" menuconfig
        ;;
    linux-menuconfig)
        [ -f "$OUT_DIR/Makefile" ] || setup
        make -C "$OUT_DIR" BR2_EXTERNAL="$EXTERNAL" BR2_DL_DIR="$DL_DIR" linux-menuconfig
        ;;
    clean)
        [ ! -d "$OUT_DIR" ] || make -C "$OUT_DIR" clean
        ;;
    distclean)
        rm -rf "$OUT_DIR"
        ;;
    shell)
        printf 'ROOT_DIR=%s\nBR_DIR=%s\nOUT_DIR=%s\nDL_DIR=%s\nEXTERNAL=%s\n' \
            "$ROOT_DIR" "$BR_DIR" "$OUT_DIR" "$DL_DIR" "$EXTERNAL"
        ;;
    *) usage; exit 1 ;;
esac

#!/bin/sh
set -eu

BOARD_DIR=$(dirname "$0")

# Install the BIOS GRUB configuration and copy the first-stage boot image for
# genimage, following Buildroot's pc board flow.
cp -f "$BOARD_DIR/grub-bios.cfg" "$TARGET_DIR/boot/grub/grub.cfg"
cp -f "$TARGET_DIR/lib/grub/i386-pc/boot.img" "$BINARIES_DIR/boot.img"

# The appliance manages networking and the X server lifecycle itself. Remove
# generic startup hooks that would otherwise race with xinit.
rm -f "$TARGET_DIR/etc/init.d/S40network"
rm -f "$TARGET_DIR/etc/init.d/S40xorg"

# Build the FAT32 configuration partition content. No password is ever
# generated here. The release image remains safe to publish because it only
# contains placeholders unless the builder explicitly supplies non-secret
# connection defaults through environment variables.
CONFIG_SRC="$BINARIES_DIR/config-part"
mkdir -p "$CONFIG_SRC"

cat > "$CONFIG_SRC/rdplinux.conf" <<EOF
# RDP-Linux runtime configuration.
# Edit this file on the CONFIG partition after writing the USB image.
# Do not publish a real RDP password in a public image or repository.

RDPLINUX_MODE=${RDPLINUX_MODE:-rdp}
RDPLINUX_MENU_TIMEOUT=${RDPLINUX_MENU_TIMEOUT:-10}
WEB_KIOSK_URL=${RDPLINUX_WEB_KIOSK_URL:-https://k2-lot.hhwpxh.com}
RDP_SERVER=${RDPLINUX_RDP_SERVER:-replace-me.example.invalid:3389}
RDP_USERNAME=${RDPLINUX_RDP_USERNAME:-}
RDP_CERT_MODE=${RDPLINUX_RDP_CERT_MODE:-tofu}
RDP_NETWORK_TYPE=${RDPLINUX_RDP_NETWORK_TYPE:-auto}

# 1 enables a feature, 0 disables it.
RDP_SOUND=1
RDP_CLIPBOARD=1
RDP_DYNAMIC_RESOLUTION=1

# Optional extra FreeRDP arguments, for example:
# RDP_EXTRA_ARGS=/gfx:avc420
RDP_EXTRA_ARGS=

# Optional fixed wireless network. Prefer a full wpa_supplicant.conf copied
# to this partition for non-trivial networks.
WIFI_SSID=
WIFI_PSK=

# Optional local proxy. Keep disabled until a real Hysteria2 node is configured.
# Either paste a hy2:// or hysteria2:// share link in HY2_LINK, or fill the
# individual HY2_* fields. Keep the quotes when editing values because this is
# a shell-style configuration file. Values here are plaintext on this partition.
PROXY_ENABLED=0
PROXY_LISTEN=127.0.0.1
PROXY_PORT=1080
HY2_LINK=""
HY2_SERVER=""
HY2_PORT=443
HY2_PASSWORD=""
HY2_SNI=""
HY2_INSECURE=0
HY2_OBFS_TYPE=""
HY2_OBFS_PASSWORD=""

# Advanced users may alternatively copy a complete sing-box.json to this
# partition. It takes precedence over the HY2_* settings above.
# Set TERMINAL_SKIP_NETWORK=1 if the maintenance terminal should not retry DHCP.
TERMINAL_SKIP_NETWORK=0

# Optional insecure unattended mode. If RDP_PASSWORD is present here it is
# plaintext and readable by anyone who can read this partition.
RDP_PASSWORD=
EOF

cat > "$CONFIG_SRC/wpa_supplicant.conf.example" <<'EOF'
# Copy this file to wpa_supplicant.conf and edit it for your network.
# Example:
#
# ctrl_interface=/run/wpa_supplicant
# update_config=1
#
# network={
#     ssid="your-ssid"
#     psk="your-password"
#     key_mgmt=WPA-PSK
# }
EOF

# Copy build defaults into the read-only rootfs as documentation/fallback.
mkdir -p "$TARGET_DIR/etc/rdplinux"
cp -f "$CONFIG_SRC/rdplinux.conf" "$TARGET_DIR/etc/rdplinux/defaults.conf"

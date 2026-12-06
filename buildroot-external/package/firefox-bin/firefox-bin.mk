FIREFOX_BIN_VERSION = 153.8.0esr
FIREFOX_BIN_SOURCE = firefox-$(FIREFOX_BIN_VERSION).tar.xz
FIREFOX_BIN_SITE = https://ftp.mozilla.org/pub/firefox/releases/$(FIREFOX_BIN_VERSION)/linux-x86_64/en-US
FIREFOX_BIN_LICENSE = MPL-2.0
FIREFOX_BIN_STRIP_COMPONENTS = 0
FIREFOX_BIN_INSTALL_STAGING = NO
FIREFOX_BIN_DEPENDENCIES = \
	alsa-lib \
	dbus \
	fontconfig \
	freetype \
	libgtk3 \
	libxcb \
	xlib_libX11 \
	xlib_libXcomposite \
	xlib_libXcursor \
	xlib_libXdamage \
	xlib_libXext \
	xlib_libXfixes \
	xlib_libXi \
	xlib_libXrandr \
	xlib_libXrender

define FIREFOX_BIN_INSTALL_TARGET_CMDS
	mkdir -p $(TARGET_DIR)/opt/firefox
	cp -a $(@D)/firefox/. $(TARGET_DIR)/opt/firefox/
	rm -f $(TARGET_DIR)/opt/firefox/updater \
		$(TARGET_DIR)/opt/firefox/updater.ini \
		$(TARGET_DIR)/opt/firefox/crashreporter \
		$(TARGET_DIR)/opt/firefox/crashhelper \
		$(TARGET_DIR)/opt/firefox/pingsender
	mkdir -p $(TARGET_DIR)/opt/firefox/defaults/pref
	$(INSTALL) -m 0644 -D $(BR2_EXTERNAL_RDPLINUX_PATH)/package/firefox-bin/rdplinux-prefs.js \
		$(TARGET_DIR)/opt/firefox/defaults/pref/rdplinux.js
	mkdir -p $(TARGET_DIR)/usr/bin
	ln -sf /opt/firefox/firefox $(TARGET_DIR)/usr/bin/firefox
endef

$(eval $(generic-package))

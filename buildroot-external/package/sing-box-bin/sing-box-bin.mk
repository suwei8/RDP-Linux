SING_BOX_BIN_VERSION = 1.14.4
SING_BOX_BIN_SOURCE = sing-box-$(SING_BOX_BIN_VERSION)-linux-amd64-musl.tar.gz
SING_BOX_BIN_SITE = https://github.com/SagerNet/sing-box/releases/download/v$(SING_BOX_BIN_VERSION)
SING_BOX_BIN_LICENSE = GPL-3.0-or-later
SING_BOX_BIN_LICENSE_FILES = LICENSE
SING_BOX_BIN_INSTALL_STAGING = NO

define SING_BOX_BIN_INSTALL_TARGET_CMDS
	$(INSTALL) -m 0755 -D $(@D)/sing-box $(TARGET_DIR)/usr/bin/sing-box
	$(INSTALL) -m 0644 -D $(@D)/LICENSE $(TARGET_DIR)/usr/share/licenses/sing-box/LICENSE
endef

$(eval $(generic-package))

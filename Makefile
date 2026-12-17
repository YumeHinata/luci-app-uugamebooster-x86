# Copyright (C) 2021 Openwrt.org
# Based on lmq8267/luci-app-uugamebooster (Apache-2.0)
#
# This is free software, licensed under the Apache License, Version 2.0 .
#

include $(TOPDIR)/rules.mk

LUCI_TITLE:=LuCI support for UU Game Booster (x86 mod fork: PC/mobile acceleration, auto-patch & OpenClash compat)
LUCI_DEPENDS:=+kmod-tun +luci-compat +libstdcpp6 +kmod-ipt-nat +curl +perl +ca-bundle
LUCI_PKGARCH:=x86_64

PKG_NAME:=luci-app-uugamebooster-x86
PKG_VERSION:=1.0.0
PKG_LICENSE:=Apache-2.0

define Package/$(PKG_NAME)/postinst
#!/bin/sh
chmod 0755 /etc/init.d/uuplugin \
	/usr/libexec/uu-adapter \
	/usr/libexec/uu-route.sh \
	/usr/sbin/uu-identity-autopatch
chmod 0644 /etc/config/uuplugin \
	/usr/libexec/uu-identity-payload.bin \
	/usr/lib/lua/luci/controller/uuplugin.lua \
	/usr/lib/lua/luci/model/cbi/uuplugin.lua \
	/usr/lib/lua/luci/view/uuplugin/uuplugin_qcode.htm \
	/usr/lib/lua/luci/view/uuplugin/uuplugin_status.htm \
	/www/uuandriod.png \
	/www/uuios.png
endef

include $(TOPDIR)/feeds/luci/luci.mk
# call BuildPackage - OpenWrt buildroot signature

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

define Package/$(PKG_NAME)/conffiles
/etc/config/uuplugin
endef

define Package/$(PKG_NAME)/postinst
#!/bin/sh
if [ -d /opt/uu-official ] && [ ! -d /usr/share/uuplugin-x86 ]; then
	mkdir -p /usr/share
	mv /opt/uu-official /usr/share/uuplugin-x86
fi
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
[ -n "$${IPKG_INSTROOT}" ] || {
	if [ "$$(uci -q get uuplugin.@uuplugin[0].enabled 2>/dev/null)" = "1" ]; then
		/etc/init.d/uuplugin restart >/dev/null 2>&1 || true
	fi
}
endef

define Package/$(PKG_NAME)/prerm
#!/bin/sh
if [ -z "$${IPKG_INSTROOT}" ]; then
	[ -x /etc/init.d/uuplugin ] && /etc/init.d/uuplugin stop >/dev/null 2>&1 || true
	pkill -f '^/usr/share/uuplugin-x86/uuplugin' 2>/dev/null || true
	pkill -f '^/opt/uu-official/uuplugin' 2>/dev/null || true
	pkill -f '^/bin/sh /usr/libexec/uu-route.sh watch' 2>/dev/null || true
fi
endef

define Package/$(PKG_NAME)/postrm
#!/bin/sh
[ -n "$${IPKG_INSTROOT}" ] && exit 0
case "$$1" in
	upgrade) exit 0 ;;
esac
/etc/init.d/uuplugin stop >/dev/null 2>&1 || true
pkill -f '^/usr/share/uuplugin-x86/uuplugin' 2>/dev/null || true
pkill -f '^/opt/uu-official/uuplugin' 2>/dev/null || true
pkill -f '^/bin/sh /usr/libexec/uu-route.sh watch' 2>/dev/null || true
rm -rf /usr/share/uuplugin-x86 /opt/uu-official /usr/sbin/uu /tmp/uu /var/tmp/uu-native /usr/share/uuplugin
rm -f /etc/config/uuplugin /etc/config/uuplugin-opkg /etc/config/uugamebooster /etc/init.d/uuplugin.cleanroom.bak
rm -f /tmp/uu_identity.conf /tmp/uu_identity_verify.log /tmp/uu_identity_verify.enable \
	/tmp/uu_route.log /tmp/uu_route.log.old /tmp/uu_route.mon /tmp/uu_route.mon.pid \
	/tmp/uu_route.pid /tmp/uu_route_game.sha /tmp/uu_update_check.conf /tmp/uu_start.out \
	/tmp/.uu.v6_neigh
rm -rf /tmp/uu_update /tmp/uuplugin-x86
if uci -q get firewall.uu_zone >/dev/null 2>&1 || uci -q get firewall.lan_to_uu >/dev/null 2>&1; then
	uci -q delete firewall.uu_zone
	uci -q delete firewall.lan_to_uu
	uci commit firewall
	/etc/init.d/firewall reload >/dev/null 2>&1 || true
fi
for c in input_UU output_UU forward_UU helper_UU accept_from_UU accept_to_UU; do
	nft delete chain inet fw4 "$$c" 2>/dev/null || true
done
uci -q delete 'ucitrack.@uuplugin[0]' 2>/dev/null || true
uci -q delete 'ucitrack.@uugamebooster[0]' 2>/dev/null || true
uci commit ucitrack 2>/dev/null || true
rm -f /etc/istore/uci-defaults_bak/45_luci-uuplugin /etc/istore/uci-defaults_bak/luci-i18n-uugamebooster-zh-cn
rm -f /tmp/luci-indexcache*; rm -rf /tmp/luci-modulecache
exit 0
endef

include $(TOPDIR)/feeds/luci/luci.mk
# call BuildPackage - OpenWrt buildroot signature

local mp, s ,o
require("luci.util")

mp = Map("uuplugin")
mp.title = translate("网易UU游戏加速器")
mp.description = translate("网易 UU 游戏加速器官方 x86 插件管理：身份渠道/型号适配、自动补丁更新与回滚、OpenClash 分流兼容。")

mp:section(SimpleSection).template  = "uuplugin/uuplugin_status"

s = mp:section(TypedSection, "uuplugin")
s.anonymous = true
s.addremove = false

o = s:option(Flag, "enabled", translate("启用"))
o.default = 0

o = s:option(Value, "profile", translate("身份渠道 / Type"),
        translate("填写渠道 type：h3c、openwrt、huawei、360、jd 或任意自定义 type；openwrt 使用官方原版（仅主机），其他值使用身份补丁运行副本。修改 Type / Plugin Type 后保存应用会重启服务并按新身份重新生成补丁副本（Plugin Type 最长 14 字符）。"))
o.placeholder = "h3c / openwrt / huawei / 360 / 自定义 type"
o.default = "h3c"
o.rmempty = false
o.validate = function(self, value)
    if value == "openwrt" then return value end
    if not value or value == "" or #value > 15 or not value:match("^[A-Za-z0-9_.%-]+$") then
        return nil, translate("Type 不能为空，只能包含字母、数字、下划线、点和连字符，且最长 15 个字符")
    end
    return value
end

o = s:option(Value, "plugin_type", translate("Plugin Type (plugin_type)"),
        translate("身份补丁的 plugin_type 标记（最长 14 字符，仅字母、数字、下划线、点、连字符）。留空自动：h3c→h3c-nx30pro、360→360-v6、jd→jd-hr06，其他同 Type。"))
o.placeholder = "留空自动（h3c→h3c-nx30pro）"
o.rmempty = true
o.validate = function(self, value)
    if not value or value == "" then return value end
    if #value > 14 or not value:match("^[A-Za-z0-9_.%-]+$") then
        return nil, translate("Plugin Type 只能包含字母、数字、下划线、点和连字符，且最长 14 个字符")
    end
    return value
end

o = s:option(Value, "model", translate("设备型号 (Device Model)"),
        translate("实际发送给云端的 model；非 openwrt 身份下 hostname 自动为 <type>_<model>（H3C 即 h3c_NX30Pro），修改后需解绑重绑。"))
o.placeholder = "NX30Pro"
o.rmempty = false

o = s:option(Flag, "addfw", translate("添加防火墙放行规则"),
        translate("如加速无效，可尝试勾选此开关，将自动配置防火墙放行，参考链接：<a href=\"https://router.uu.163.com/happ/qa/detail/675154eced42e98791b640a1?app=router\" target=\"_blank\">OpenWrt高版本固件加速设置</a>"))

o = s:option(Flag, "openclash_rule", translate("OpenClash 防火墙兼容规则 (uu_route)"),
        translate("默认关闭。勾选并保存应用后，由 uuplugin 服务统一管理守护进程与开机自启；仅对当前 UU 加速设备在 OpenClash 的 mangle/dstnat 链头插入规则；取消勾选或停止服务时自动停止守护并还原规则。"))
o.default = 0
        
mp:section(SimpleSection).template  = "uuplugin/uuplugin_qcode"

mp.apply_on_parse = false
mp.on_after_apply = function(self,map)
	luci.sys.exec("/etc/init.d/uuplugin restart")
end

return mp

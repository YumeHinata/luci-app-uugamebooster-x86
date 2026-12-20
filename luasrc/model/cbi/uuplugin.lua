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

o = s:option(Value, "profile", translate("身份渠道 (Type)"),
        translate("注册/校验使用的身份渠道 type。openwrt 使用官方原版（仅主机），其他值使用身份补丁副本；修改 Type 或 Plugin Type 后保存会重启并重新生成副本。"))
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

o = s:option(Value, "model", translate("设备型号 (Device Model · App 显示)"),
        translate("App/设备列表显示的型号，同时作为上报的 model 与默认 hostname 前缀 <type>_<model>；修改后通常需解绑重绑才在 App 生效。"))
o.placeholder = "NX30Pro"
o.rmempty = false

o = s:option(Value, "plugin_type", translate("Plugin Type (plugin_type · 注册/升级)"),
        translate("注册/升级流程使用的插件标识，不等同于 App 显示型号。留空默认：h3c→h3c-nx30pro、360→360-v6、jd→jd-hr06，其他同 Type；最长 14 字符，是否可用以目标渠道校验为准。"))
o.placeholder = "留空自动（h3c→h3c-nx30pro）"
o.rmempty = true
o.validate = function(self, value)
    if not value or value == "" then return value end
    if #value > 14 or not value:match("^[A-Za-z0-9_.%-]+$") then
        return nil, translate("Plugin Type 只能包含字母、数字、下划线、点和连字符，且最长 14 个字符")
    end
    return value
end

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

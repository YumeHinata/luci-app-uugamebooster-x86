module("luci.controller.uuplugin", package.seeall)

function index()
	if not nixio.fs.access("/etc/config/uuplugin") then
		return
	end

	entry({"admin", "services", "uuplugin"}, cbi("uuplugin"), ("网易UU游戏加速器"), 99).dependent = true
	entry({"admin", "services", "uuplugin", "status"}, call("act_status")).leaf = true
	entry({"admin", "services", "uuplugin", "adapter_status"}, call("act_adapter_status")).leaf = true
	entry({"admin", "services", "uuplugin", "check_update"}, call("act_check_update")).leaf = true
	entry({"admin", "services", "uuplugin", "apply_update"}, call("act_apply_update")).leaf = true
	entry({"admin", "services", "uuplugin", "rollback"}, call("act_rollback")).leaf = true
	entry({"admin", "services", "uuplugin", "cleanup_backup"}, call("act_cleanup_backup")).leaf = true
end

function act_status()
	local e = {}
	e.running = luci.sys.call("pgrep -f '^/usr/share/uuplugin-x86/uuplugin' >/dev/null 2>&1") == 0
	luci.http.prepare_content("application/json")
	luci.http.write_json(e)
end

local function write_helper_json(action)
	local out = luci.sys.exec("/usr/libexec/uu-adapter " .. action .. " 2>/dev/null")
	if not out or out == "" then
		out = '{"ok":false,"error":"helper_failed","message":"helper execution failed"}'
	end
	luci.http.prepare_content("application/json")
	luci.http.write(out)
end

function act_adapter_status()
	write_helper_json("status")
end

function act_check_update()
	write_helper_json("check-update")
end

function act_apply_update()
	write_helper_json("apply-update")
end

function act_rollback()
	write_helper_json("rollback")
end

function act_cleanup_backup()
	write_helper_json("cleanup-backup")
end

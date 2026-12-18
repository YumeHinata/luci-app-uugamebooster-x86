<div align="center">

# luci-app-uugamebooster-x86

> OpenWrt LuCI — 让官方 x86 uuplugin 支持 PC 和手机加速

[![License](https://img.shields.io/badge/License-Apache--2.0-blue?style=flat-square)](https://www.apache.org/licenses/LICENSE-2.0)
[![Arch](https://img.shields.io/badge/Arch-x86__64-blueviolet?style=flat-square)](#依赖与环境)
[![OpenWrt](https://img.shields.io/badge/OpenWrt-x86__64-brightgreen?style=flat-square)](#依赖与环境)

基于 [lmq8267/luci-app-uugamebooster](https://github.com/lmq8267/luci-app-uugamebooster) 的修改分支。

</div>

---

> [!WARNING]
> 本项目在开发过程中使用了 **AI Agent** 辅助，代码与文档可能存在错误或未覆盖的场景。请在部署前自行审阅并测试，谨慎用于重要环境。

这是一个 `luci-app-uugamebooster` 的修改分支。

本项目主要解决的是：**官方 x86 版 uuplugin 原本无法正常加速 PC 和手机**。这里通过身份适配和自动补丁，让官方 x86 插件能够在 x86_64 OpenWrt 路由器上继续用于 PC、手机等设备的加速。

项目不重写加速器，只是对官方插件的运行、身份配置和更新做管理与适配。

---

## 依赖与环境

- OpenWrt x86_64（主要在 iStoreOS 24.10.8 上测试）
- 路由器上已有可用的官方 x86 `uuplugin` 文件
- 仅适用于 x86_64，其他架构不适用
- 包依赖会由 LuCI/opkg 处理：`kmod-tun`、`luci-compat`、`libstdcpp6`、`kmod-ipt-nat`、`curl`、`perl`、`ca-bundle`

## 编译顺序

仓库不包含预编译的 `uu-identity-payload.bin`。必须先编译 payload 源码生成二进制，然后再打包 ipk。在 OpenWrt SDK 中执行下面的编译命令时，会按顺序自动完成：

1. 编译 `src/payload_identity/head.S` → `head.o`
2. 编译 `src/payload_identity/payload.c` → `payload.o`
3. 按 `src/payload_identity/linker.ld` 链接生成 `payload.elf`
4. 使用 `objcopy -O binary` 生成 `uu-identity-payload.bin`
5. 安装到打包目录的 `/usr/libexec/uu-identity-payload.bin`
6. 最后打包生成 `bin/packages/x86_64/base/luci-app-uugamebooster-x86_*.ipk`

也就是说，**必须先编译出 payload bin，再打包 ipk**，不能跳过前面的源码编译步骤。

## 安装

从源码编译（会自动先编译 payload，再打包 ipk）：

```bash
git clone https://github.com/YumeHinata/luci-app-uugamebooster-x86.git package/luci-app-uugamebooster-x86
./scripts/feeds update -a && ./scripts/feeds install -a
echo "CONFIG_PACKAGE_luci-app-uugamebooster-x86=m" >> .config
make defconfig
make package/luci-app-uugamebooster-x86/compile V=s
```

编译产物位于 `bin/packages/x86_64/base/`，也可以在固件配置中直接勾选该包一起编译。

安装到路由器：

```bash
opkg install luci-app-uugamebooster-x86_*.ipk
```

## 使用

1. 进入 LuCI → **服务 → 网易UU游戏加速器**
2. 勾选 **启用** 并保存应用
3. 在 UU 主机加速 App 中绑定路由器并选择要加速的设备
4. 如需与 OpenClash 一起使用，按需勾选 **OpenClash 防火墙兼容规则**（默认关闭）

## 说明

- 本项目不包含官方 `uuplugin` 二进制，加速服务由网易 UU 官方提供，需要相应的官方账号和设备绑定。
- 身份适配与自动补丁基于当前官方 x86 插件的二进制特征；官方版本更新后如果特征发生变化，自动适配可能失败并保留旧版本，请先测试再用于重要环境。
- 这是一个个人维护的修改分支，与网易 UU 官方及上游作者无关；不保证在所有固件或 OpenClash 版本上都可用，请以实际测试为准。

## 致谢

基于 [lmq8267/luci-app-uugamebooster](https://github.com/lmq8267/luci-app-uugamebooster)，遵循 [Apache License 2.0](https://www.apache.org/licenses/LICENSE-2.0)。

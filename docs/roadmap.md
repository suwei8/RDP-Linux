# 开发路线图

## M0：工程骨架与可构建镜像

状态：初始骨架已建立，等待首次构建验证。

目标：

- Buildroot 固定版本；
- BR2_EXTERNAL 结构；
- BIOS raw image；
- FreeRDP 3.x 包；
- CI artifact/Release；
- 配置分区设计。

验收：

- GitHub Actions 能完成 build；
- Release 生成 `img.xz` 和 sha256。

## M1：真实硬件启动

目标：

- Acer 从 U 盘 Legacy BIOS 启动；
- kernel 找到 root partition；
- 进入 maintenance console；
- i915、USB、SATA、HDA、有线、无线被识别。

验收：

- tty2 可登录/调试；
- `ip link` 能看到有线和无线接口；
- 无 kernel panic。

## M2：网络与 RDP 手动可用

目标：

- Ethernet DHCP 成功；
- Wi-Fi WPA-PSK 成功；
- Xorg 能启动；
- FreeRDP 能手动连接 Windows 11；
- 键盘、鼠标、触摸板可用。

验收：

- 能看到 Windows 桌面；
- 分辨率为 1366×768；
- 基础键鼠操作正常。

## M3：kiosk 自动化

目标：

- 开机自动配置网络；
- 自动提示密码并进入 RDP；
- 断线后自动重试；
- 失败时提供维护入口；
- 支持声音和剪贴板。

验收：

- 从开机到 Windows 桌面链路可重复；
- 拔掉网络恢复后能重新连接；
- tty2 可用于维护。

## M4：安装器镜像

目标：

- Release 提供真正的 USB installer image；
- installer 内含压缩目标系统 payload；
- 明确交互确认后安装到内部硬盘；
- 排除当前 USB 启动盘。

验收：

- 从 U 盘启动安装器；
- 安装到 Acer 内部硬盘；
- 拔掉 U 盘后系统独立启动。

## M5：只读系统与更新

目标：

- squashfs rootfs；
- tmpfs overlay；
- 独立 config/data；
- A/B 更新或恢复模式；
- 断电恢复能力。

验收：

- rootfs 默认只读；
- 更新失败可回滚；
- 断电后仍可启动。

## M6：安全收紧

目标：

- 非 root RDP 会话；
- 证书 fingerprint pinning；
- 可选 SSH 管理但默认关闭；
- 无默认密码；
- 更新签名校验。

验收：

- FreeRDP 不以 root 运行；
- 无公开镜像内嵌密码；
- 中间人证书变化会拒绝连接。

## M7：SDL3/DRM 无 Xorg 实验

目标：

- 建立 `rdplinux_x86_64_sdl_defconfig`；
- SDL3 直接使用 KMS/DRM；
- 移除 Xorg；
- 对比体积、内存、启动速度和稳定性。

验收：

- SDL 版本功能达到 Xorg 版本同等水平；
- 明确是否切换默认图形栈。

## M8：极致裁剪

目标：

- 删除不需要的驱动和库；
- 测量并压缩 rootfs；
- 优化启动时间；
- 评估 musl 是否值得；
- 评估 H.264/VAAPI 是否值得。

验收：

- 记录镜像大小、内存占用和启动时间；
- 不牺牲基本稳定性。

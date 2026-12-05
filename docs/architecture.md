# RDP-Linux 架构设计

## 1. 项目定义

RDP-Linux 是一个单用途 Linux appliance，而不是通用桌面发行版。它只负责：

1. 启动硬件；
2. 连接网络；
3. 初始化显示和音频；
4. 启动 FreeRDP；
5. 在断线后恢复或重连。

不目标支持：

- 通用桌面办公；
- 浏览器；
- 文件管理器；
- 打印服务；
- 多用户桌面环境；
- 任意 USB 外设重定向。

## 2. 总体结构

```text
Legacy BIOS
  │
  ▼
GRUB BIOS
  │
  ▼
Linux kernel 6.12.x
  │
  ▼
ext4 root filesystem
  │
  ▼
BusyBox init
  ├── eudev                 设备节点与硬件事件
  ├── rdplinux-mount-config 挂载 FAT32 CONFIG 分区
  ├── rdplinux-network      有线/无线 DHCP
  ├── ntpd -q               尽量同步时间
  └── rdplinux-session      tty1 上的 kiosk 会话循环
            │
            ▼
        xinit + Xorg
            │
            ▼
        xfreerdp/xfreerdp3
            │
            ▼
        Windows RDP server
```

## 3. 构建系统

构建系统是 Buildroot 2026.08.1，项目本身不 fork Buildroot，而是使用 `BR2_EXTERNAL`：

```text
buildroot-external/
├── configs/rdplinux_x86_64_defconfig
├── board/rdplinux/
│   ├── kernel.config
│   ├── kernel.fragment
│   ├── busybox.fragment
│   ├── grub-bios.cfg
│   ├── genimage-bios.cfg
│   ├── post-build.sh
│   └── rootfs_overlay/
└── package/freerdp3/
```

这样可以：

- 固定 Buildroot 版本；
- 把项目定制与 Buildroot 上游分离；
- 未来容易升级 Buildroot；
- 在 GitHub Actions 中重复构建。

## 4. 内核裁剪方向

目标硬件明确，因此内核只需要保留：

| 硬件 | 驱动 |
|---|---|
| Intel HD Graphics 4000 | `CONFIG_DRM_I915` |
| Realtek RTL8168 有线 | `CONFIG_R8169` |
| Atheros AR9485 无线 | `CONFIG_ATH9K` / `CONFIG_ATH9K_PCI` |
| Intel HDA Audio | `CONFIG_SND_HDA_INTEL` 与 codec |
| SATA 硬盘 | `CONFIG_SATA_AHCI` |
| USB 键鼠/存储 | `CONFIG_USB_HID`, `CONFIG_USB_STORAGE`, HCD |
| ext4 | `CONFIG_EXT4_FS` |
| FAT32 配置分区 | `CONFIG_VFAT_FS` |
| squashfs/overlayfs | 为后续只读 rootfs 预留 |

第一版仍保留一定通用性，优先保证能启动。后续应根据真实硬件日志继续删除无关驱动。

## 5. init 与服务管理

第一版使用 BusyBox init，而非 systemd：

优点：

- 体积小；
- 启动链简单；
- 无 systemd 日志、login、networkd 等额外依赖。

代价：

- 服务依赖管理弱；
-  rootless Xorg 更困难；
- 日志与权限模型需要手工设计。

当前 `S99rdplinux` 在 tty1 启动 `rdplinux-session`，tty2 保留 maintenance getty。Xorg 目前以 root 身份运行，这是第一版的务实妥协，不是最终安全目标。

## 6. 存储布局

当前 BIOS raw image 使用固定 MBR disk signature `0x52445031`：

```text
隐藏区域       GRUB BIOS boot/core image
分区 1         FAT32 CONFIG，32 MiB
分区 2         ext4 root filesystem
```

GRUB 使用：

```text
root=PARTUUID=52445031-02
```

因此不依赖 U 盘到底是 `/dev/sda` 还是 `/dev/sdb`。

把 FAT32 配置分区放在第一个 MBR 分区，是为了提高在不同操作系统上直接编辑配置的便利性。

## 7. 配置模型

系统有两层配置：

1. `/etc/rdplinux/defaults.conf`：构建时生成的只读默认配置；
2. `/config/rdplinux.conf`：用户可编辑的运行时覆盖配置。

无线网可以使用两种方式：

- 简单 WPA-PSK：在 `rdplinux.conf` 中写 `WIFI_SSID`/`WIFI_PSK`；
- 复杂网络：在配置分区提供完整 `wpa_supplicant.conf`。

## 8. RDP 会话生命周期

`rdplinux-session` 是一个循环：

```text
挂载配置
  → 加载配置
  → 配置网络
  → 尝试同步时间
  → 读取密码
  → 启动 xinit/Xorg/xfreerdp
  → 等待退出
  → 清理密码变量
  → 显示重试/维护菜单
```

密码不落盘；通过管道传给 FreeRDP `/from-stdin:force`，避免出现在 `ps` 的 `/p:` 参数中。

## 9. FreeRDP 3.x 包

Buildroot 2026.08.1 自带的 `freerdp` 包仍偏旧，因此项目加入了独立 `freerdp3` 包，当前版本为 3.33.1。

该包参考 thinRoot 项目的 Apache-2.0 Buildroot 打包逻辑，后续需要持续验证：

- CMake 配置项是否完全正确；
- FFmpeg/H.264 是否真正启用；
- ALSA 输出是否正常；
- 剪贴板与动态分辨率是否正常；
- 是否出现不需要的服务端/开发文件进入 rootfs。

## 10. 后续目标架构

第一版是 Xorg 稳定路线。更激进的目标是：

```text
Linux KMS/DRM
  → SDL3
  → sdl3-freerdp
```

从而完全移除 Xorg。但 SDL FreeRDP 客户端仍比 X11 客户端新，功能与边角行为需要实测。详细分析见 [graphics-stack.md](graphics-stack.md)。

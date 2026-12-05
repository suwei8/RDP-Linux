# U 盘写入与安装设计

## 1. 当前版本与最终目标的区别

当前仓库首先构建的是 **Legacy BIOS raw disk image**：

```text
disk.img
```

它可以写入 U 盘并直接从 U 盘启动，用于硬件验证和日常试用。

用户最终目标是：

> 把镜像写入 U 盘，再从 U 盘启动笔记本，把 RDP-Linux 安装到笔记本内部硬盘。

这需要后续增加专门的 installer image。安装器会包含一个压缩的目标系统 payload，并带有明确的磁盘确认流程。当前第一版没有假装已经完成这一点。

---

## 2. 写入 U 盘

假设 Release 资产为：

```text
rdplinux-v0.1.0-x86_64-bios.img.xz
```

先校验：

```sh
sha256sum -c rdplinux-v0.1.0-x86_64-bios.img.xz.sha256
```

确认 U 盘设备名：

```sh
lsblk
```

例如 U 盘是 `/dev/sdb`。注意必须写整个磁盘，不是 `/dev/sdb1` 这种分区。

使用项目脚本：

```sh
sudo ./scripts/write-usb.sh dist/rdplinux-v0.1.0-x86_64-bios.img.xz /dev/sdb
```

脚本会：

1. 拒绝明显像分区的设备；
2. 显示目标设备信息；
3. 要求输入 `WRITE-USB` 确认；
4. 解压并写入；
5. `sync` 后结束。

也可以手工写入：

```sh
xzcat rdplinux-v0.1.0-x86_64-bios.img.xz | \
  sudo dd of=/dev/sdb bs=4M conv=fsync status=progress
sync
```

**警告：设备名写错会覆盖硬盘数据。**

---

## 3. 编辑 CONFIG 分区

写入后，U 盘第一个 MBR 分区是 FAT32 `CONFIG` 分区。

主要文件：

```text
rdplinux.conf
wpa_supplicant.conf.example
```

最小配置示例：

```ini
RDP_SERVER=your-server.example.com:3389
RDP_USERNAME=sw
RDP_CERT_MODE=tofu
RDP_SOUND=1
RDP_CLIPBOARD=1
```

固定 Wi-Fi：

```ini
WIFI_SSID=your-ssid
WIFI_PSK=your-wifi-password
```

复杂无线网络请复制示例为：

```text
wpa_supplicant.conf
```

然后按 wpa_supplicant 语法填写。

编辑完成后安全移除 U 盘。

---

## 4. 从 U 盘启动 Acer

1. 插入 U 盘；
2. 开机进入 BIOS/boot menu；
3. 选择 Legacy USB 启动；
4. 等 GRUB 出现；
5. 默认启动 `RDP-Linux`；
6. 如无画面或需要排错，选择 `RDP-Linux (debug console)`。

正常情况下启动流程：

```text
GRUB
→ kernel
→ BusyBox init
→ 挂载 CONFIG
→ 配置网络
→ 输入 Windows 密码
→ 进入全屏 RDP
```

tty2 保留维护终端，可尝试按 `Ctrl+Alt+F2` 切换。图形在 tty1。

---

## 5. 安装到内部硬盘的目标设计

最终 installer image 建议采用三分区/四分区布局：

```text
installer root system     当前运行环境
CONFIG                    配置
PAYLOAD                   压缩的目标 disk.img
```

安装器流程：

```text
从 USB 启动
→ 列出检测到的内部磁盘
→ 用户明确选择目标盘
→ 输入固定确认文本
→ 解压 PAYLOAD 并写入 /dev/sdX
→ sync
→ 关机或重启
```

必须包含这些安全机制：

- 不允许默认选择磁盘；
- 显示磁盘型号、容量、分区；
- 排除当前 USB 启动盘；
- 用户必须输入固定确认文本；
- 写盘前再次显示目标设备；
- 日志保存到 CONFIG 或终端。

## 6. 安装后内部硬盘布局

目标安装后沿用当前镜像布局：

```text
分区 1：FAT32 CONFIG，32 MiB
分区 2：ext4 root filesystem
```

后续可以演进为：

```text
分区 1：boot
分区 2：system-A
分区 3：system-B
分区 4：config/data
```

A/B 布局适合安全升级，但不是第一阶段必要条件。

---

## 7. 首次硬件验证清单

第一次用真实 Acer 启动时记录：

- 是否能进入 GRUB；
- kernel 是否找到 root partition；
- i915 是否正常设置 1366×768；
- USB 鼠标是否可用；
- 触摸板是否可用；
- 有线 DHCP 是否成功；
- AR9485 无线是否识别；
- `wpa_supplicant` 是否关联成功；
- Xorg 是否启动；
- `xfreerdp` 是否存在并能连接；
- ALSA 默认声卡是否静音；
- tty2 维护终端是否可用。

每一项失败都应该单独修复，不要同时大改多个子系统。

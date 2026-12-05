# RDP-Linux

RDP-Linux 是一个面向老旧 x86_64 笔记本的**最小化 RDP 瘦客户机操作系统**项目。目标不是改造 antiX/Debian/Ubuntu，而是使用 Buildroot 从零构建一个专用 Linux appliance：

```text
Linux kernel
+ BusyBox init
+ 有线/无线网络
+ Intel i915 图形
+ ALSA 音频
+ FreeRDP 3.x
+ 自动连接/断线重连
```

首台目标设备是 Acer Aspire E1-471G：

- Legacy BIOS，无 UEFI 要求
- Intel Core i5-3210M / HD Graphics 4000
- Realtek RTL8168 有线网卡
- Qualcomm Atheros AR9485 无线网卡
- 1366×768 显示器
- 约 2GB 内存

## 当前状态

这是项目的初始工程化骨架，重点完成：

- Buildroot 2026.08.1 固定版本构建
- `BR2_EXTERNAL` 外部项目树
- Legacy BIOS raw disk image
- FreeRDP 3.33.1 自定义包
- Xorg + `xfreerdp` 第一版图形路径
- BusyBox 网络、配置分区和 kiosk 启动脚本
- GitHub Actions 构建与 Release 发布流程

**尚未在真实 Acer 硬件上完成启动验证。** 第一轮构建的主要目标是得到可测试镜像，然后根据真实硬件日志修正内核、Xorg、音频和网络脚本。

## 设计原则

1. 不基于现有桌面发行版。
2. 只包含 RDP 瘦客户机必需组件。
3. 不把 Windows 密码提交进仓库或公开 Release 镜像。
4. 配置与系统分离：FAT32 `CONFIG` 分区可以单独编辑。
5. 优先可靠性，再逐步极致裁剪。
6. 支持 Legacy BIOS 的 raw 镜像；后续增加真正的 U 盘安装器镜像。

## 仓库结构

```text
.buildroot-version              Buildroot 固定版本
.buildroot-sha256               Buildroot 源码包校验值
buildroot-external/
  configs/                      Buildroot defconfig
  board/rdplinux/               内核、镜像、GRUB、overlay、启动脚本
  package/freerdp3/             FreeRDP 3.x Buildroot 包
scripts/
  build.sh                      本地构建入口
  package-release.sh            打包 Release 资产
  write-usb.sh                  安全写入 U 盘的辅助脚本
docs/                           架构、构建、安装、安全与路线图文档
.github/workflows/build.yml     GitHub Actions 自动构建/发布
```

## 快速开始

安装构建依赖后运行：

```sh
./scripts/build.sh setup
./scripts/build.sh build
```

构建完成后：

```sh
RELEASE_VERSION=dev ./scripts/package-release.sh
```

生成的压缩镜像位于：

```text
dist/rdplinux-dev-x86_64-bios.img.xz
```

写入 U 盘前请仔细阅读 [docs/installation.md](docs/installation.md)，写盘会清除整个 U 盘数据。

## 配置方式

镜像包含一个 FAT32 `CONFIG` 分区。写入 U 盘后，可以在普通电脑上编辑其中的 `rdplinux.conf`：

```ini
RDP_SERVER=your-server.example.com:3389
RDP_USERNAME=your-user
RDP_CERT_MODE=tofu
RDP_SOUND=1
RDP_CLIPBOARD=1
```

默认不保存 Windows 密码。开机时系统会在本地 tty 上隐藏输入密码，然后用 FreeRDP `/from-stdin:force` 传递，避免密码直接出现在进程命令行中。

如需无人值守自动登录，可以在配置分区写入 `RDP_PASSWORD=...`，但这是明文保存，不建议在可能丢失的设备上使用。

## GitHub Actions

仓库配置了自动构建：

- `main` 分支或手动触发：构建并上传 artifact
- 推送 `v*` tag：构建并发布到 GitHub Releases

发布版本示例：

```sh
git tag v0.1.0
git push origin v0.1.0
```

详见 [docs/build.md](docs/build.md)。

## 文档索引

- [架构设计](docs/architecture.md)
- [Xorg 与 SDL3/DRM 图形路线对比](docs/graphics-stack.md)
- [本地与 CI 构建](docs/build.md)
- [U 盘写入与安装设计](docs/installation.md)
- [运行时配置](docs/configuration.md)
- [安全模型](docs/security.md)
- [开发路线图](docs/roadmap.md)

## 许可证与第三方组件

项目代码采用 Apache License 2.0。`buildroot-external/package/freerdp3/` 的初始 Buildroot 打包逻辑参考并改编自同样采用 Apache-2.0 的 [thinRoot](https://github.com/jens-maus/thinRoot) 项目，详见 `NOTICE`。

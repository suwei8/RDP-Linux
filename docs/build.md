# 构建 RDP-Linux

## 1. 构建方式

支持两种构建方式：

1. GitHub Actions：推荐，适合正式发布；
2. 本地 Linux：适合调试 defconfig、内核和脚本。

不建议在 Acer Aspire E1-471G 本机做完整首次构建。它只有约 2GB 内存和机械硬盘，完整编译可能需要数小时。技术上可以，但体验很差。

---

## 2. GitHub Actions 构建

 workflow 文件：`.github/workflows/build.yml`

触发方式：

- push 到 `main`：构建并上传 artifact；
- 手动 `workflow_dispatch`：构建并上传 artifact；
- push `v*` tag：构建并发布 GitHub Release。

发布流程：

```sh
git tag v0.1.0
git push origin v0.1.0
```

Release 资产预计为：

```text
rdplinux-v0.1.0-x86_64-bios.img.xz
rdplinux-v0.1.0-x86_64-bios.img.xz.sha256
SHA256SUMS
```

### CI 缓存

workflow 会缓存：

- Buildroot 下载目录 `.build/dl`；
- ccache 目录 `~/.buildroot-ccache`。

首次构建仍然可能很慢；后续相同依赖的构建会明显加快。

### 构建默认值

可以通过 GitHub Secrets 注入非敏感默认值：

```text
RDPLINUX_RDP_SERVER
RDPLINUX_RDP_USERNAME
```

不建议注入 Windows 密码。公开仓库的 Release 镜像可以被任何人下载，任何写入镜像的固定值最终都不是秘密。

更好的做法是发布占位配置，让用户写入 U 盘后编辑 CONFIG 分区。

---

## 3. 本地依赖

Debian/Ubuntu 风格系统可安装：

```sh
sudo apt update
sudo apt install -y \
  build-essential gcc g++ make patch gzip bzip2 xz-utils \
  perl tar cpio unzip rsync file bc wget curl \
  python3 bison flex gettext pkg-config \
  libncurses-dev libssl-dev libelf-dev \
  cmake ninja-build git
```

不同发行版包名略有差异。Buildroot 首次报错时，通常明确缺少哪个 host 工具。

---

## 4. 本地构建命令

初始化：

```sh
./scripts/build.sh setup
```

完整构建：

```sh
./scripts/build.sh build
```

或者一步完成：

```sh
./scripts/build.sh all
```

限制并行度：

```sh
JOBS=2 ./scripts/build.sh build
```

查看路径：

```sh
./scripts/build.sh shell
```

### 输出位置

```text
.build/output/images/disk.img
.build/output/images/bzImage
.build/output/images/rootfs.ext2
```

打包：

```sh
RELEASE_VERSION=dev ./scripts/package-release.sh
```

输出：

```text
dist/rdplinux-dev-x86_64-bios.img.xz
```

---

## 5. 修改配置

### Buildroot menuconfig

```sh
./scripts/build.sh menuconfig
```

保存后如果要把结果固化，需要把 `.build/output/.config` 的变更整理回：

```text
buildroot-external/configs/rdplinux_x86_64_defconfig
```

不要把整个 `.config` 直接当作 defconfig 提交；应使用最小 defconfig。

Buildroot 可生成最小 defconfig：

```sh
make -C .build/output savedefconfig
```

然后对比、审查后再覆盖项目 defconfig。

### Kernel menuconfig

```sh
./scripts/build.sh linux-menuconfig
```

内核配置来自：

```text
buildroot-external/board/rdplinux/kernel.config
buildroot-external/board/rdplinux/kernel.fragment
```

修改后同样要人工整理回仓库。

---

## 6. 清理

普通清理：

```sh
./scripts/build.sh clean
```

删除 output，但保留下载的 Buildroot 和源码缓存：

```sh
./scripts/build.sh distclean
```

如需完全重新下载，手工删除：

```sh
rm -rf .build
```

---

## 7. 当前已知的构建风险

首轮 CI/本地构建可能会暴露以下问题：

1. FreeRDP 3.33.1 与 Buildroot 2026.08.1 的依赖细节不匹配；
2. 最小 FFmpeg 配置缺少某个 FreeRDP 需要的 codec/parser；
3. Xorg intel 驱动或 xinit 依赖不完整；
4. kernel config 缺少输入、控制台或 USB boot 必需项；
5. genimage 对 vfat/config partition 的语法细节需要修正；
6. 384MiB rootfs 可能偏大或偏小，需要按实际占用调整。

这些都是第一阶段预期内的问题，应根据 CI 日志逐项修复，而不是一开始就扩大成通用发行版。

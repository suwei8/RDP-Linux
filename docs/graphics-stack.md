# Xorg 与 SDL3/DRM 路线对比

这是 RDP-Linux 最重要的架构取舍。

## 简短结论

- **第一版选择 Xorg + xfreerdp**：更成熟、更稳定、更容易把 Windows 连接跑通。
- **最终极简方向研究 SDL3/KMS/DRM + sdl3-freerdp**：可以去掉 Xorg，但兼容性风险更高。

这并不意味着永远使用 Xorg，而是先用成熟路径建立可工作基线。

---

## 1. Xorg + xfreerdp

架构：

```text
Linux kernel / i915 KMS
  → Xorg
  → xf86-video-intel 或 modesetting driver
  → xf86-input-libinput
  → xfreerdp
```

### 优点

1. **FreeRDP X11 客户端最成熟**  
   `xfreerdp` 是 FreeRDP 长期以来的主要客户端，对 Windows RDP、NLA、剪贴板、键盘、全屏和动态分辨率的兼容性最好。

2. **输入处理可靠**  
   Xorg/libinput 对键盘、鼠标、触摸板、键位映射的处理非常成熟。

3. **调试资料多**  
   出错时有大量日志、文档和发行版实践可以参考。

4. **更适合作为第一里程碑**  
   项目早期最重要的是确认内核、网络、RDP 协议和服务器兼容性，而不是同时挑战新图形栈。

### 缺点

1. **体积更大**  
   需要 X server、X 库、输入驱动、显示驱动、字体基础设施等。

2. **内存占用更高**  
   即使只做 kiosk，也需要运行 Xorg 进程。

3. **权限模型复杂**  
   在没有 systemd-logind/elogind 的最小系统里，rootless Xorg 不方便。第一版 Xorg 以 root 运行，这不是最终理想状态。

4. **启动链更长**  
   kernel → Xorg → client，比直接 DRM 多一层。

---

## 2. SDL3/KMS/DRM + sdl3-freerdp

架构：

```text
Linux kernel / i915 KMS
  → SDL3 DRM backend
  → sdl3-freerdp
```

SDL3 可以在没有 Xorg、没有 Wayland compositor 的情况下直接使用内核 KMS/DRM 显示设备。

### 优点

1. **可以彻底移除 Xorg**  
   不需要 X server、X 输入驱动、X 视频驱动和大量 X 库。

2. **更接近真正最小系统**  
   镜像体积、内存占用、进程数量都可能显著降低。

3. **启动链更短**  
   kernel 初始化 i915 后，SDL 直接打开 DRM 设备。

4. **安全模型更干净**  
   理论上可以配合 DRM/input 设备权限，以普通用户运行客户端，而不是运行 root Xorg。

### 缺点与风险

1. **FreeRDP SDL 客户端较新**  
   SDL3 客户端还没有 X11 客户端那么长的稳定历史。

2. **边角功能可能不完整**  
   例如剪贴板细节、输入法行为、特殊按键、多显示器、RemoteApp、全屏切换。

3. **VT 切换与终端恢复更复杂**  
   直接占用 DRM/KMS 时，必须正确处理虚拟终端切换、图形模式恢复和退出后的控制台状态。

4. **Buildroot 集成工作更多**  
   需要 SDL3、SDL_ttf/image、FreeRDP SDL client 的正确组合。Buildroot 当前成熟路径仍以 X11 包为主。

5. **问题定位更困难**  
   如果没有画面，可能难以判断问题在内核 DRM、SDL backend、FreeRDP SDL client，还是 RDP 会话本身。

---

## 3. 对实际使用的影响

| 项目 | Xorg 路线 | SDL3/DRM 路线 |
|---|---|---|
| 成功连接 Windows 的把握 | 高 | 中等到较高，但需实测 |
| 镜像体积 | 较大 | 更小 |
| 内存占用 | 较高 | 更低 |
| 启动复杂度 | 较高 | 更低 |
| 键盘/触摸板兼容性 | 很成熟 | 取决于 SDL/FreeRDP |
| 剪贴板 | 很成熟 | 需要逐项测试 |
| 全屏/分辨率 | 很成熟 | 需要测试 |
| 调试资料 | 多 | 少 |
| rootless 运行 | 无 logind 时困难 | 理论上更容易 |
| 适合第一版 | 是 | 不建议作为唯一方案 |
| 适合最终极简版 | 可作为备选 | 是 |

---

## 4. 项目策略

### 阶段一：Xorg 基线

先把以下链路跑通：

```text
内核启动 → 网络 → Xorg → xfreerdp → Windows 11 → 声音/剪贴板/重连
```

这一阶段产生的日志和经验可以区分：

- 硬件问题；
- 网络问题；
- RDP 协议问题；
- FreeRDP 配置问题。

### 阶段二：SDL/DRM 实验分支

在 Xorg 基线稳定后，再创建实验性 defconfig，例如：

```text
rdplinux_x86_64_sdl_defconfig
```

测试矩阵至少包括：

- 开机是否能进入图形；
- USB 鼠标与笔记本触摸板；
- 笔记本键盘、功能键、Ctrl/Alt/Win 键；
- 中文输入状态下的按键转发；
- 剪贴板文本/文件；
- 声音；
- 断线重连；
- 退出后控制台恢复；
- 连续运行 24 小时。

### 阶段三：默认切换

只有 SDL 路径达到同等可靠性后，才把 SDL/DRM 设为默认镜像。Xorg 版本可以保留为 fallback flavor。

---

## 5. 为什么不能一开始就只赌 SDL

因为这个项目的问题不是单一的“能否显示一个窗口”，而是完整链路：

```text
BIOS 启动
+ 内核硬件初始化
+ 无线/有线网络
+ TLS/NLA 认证
+ Windows 11 RDP 兼容性
+ 键盘鼠标
+ 声音
+ 断线恢复
```

如果同时使用全新的 SDL 客户端，一旦失败，很难定位到底是哪一层失败。先用 Xorg 建立可重复基线，是更稳妥的工程路径。

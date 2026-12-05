# 安全模型

## 1. 当前第一版定位

当前第一阶段目标是“能在真实硬件上可靠验证”，安全模型尚未最终完成。尤其要注意：

- Xorg/会话当前以 root 运行；
- rootfs 目前是可写 ext4；
- 配置分区是 FAT32，无文件权限；
- 可选 `RDP_PASSWORD` 是明文；
- 尚未实现 secure update 或镜像签名。

这些必须在后续里程碑逐项收紧。

## 2. 密码处理

默认不保存 Windows 密码：

```text
启动时在 tty 隐藏输入
→ 存入 shell 变量
→ printf 管道传给 FreeRDP /from-stdin:force
→ 会话结束后 unset
```

这样可以避免密码作为 `/p:` 参数直接出现在进程列表中，但不能提供完整的密钥托管能力。

不建议在公开镜像中写入：

- Windows 密码；
- Wi-Fi 密码；
- 私密服务器地址；
- GitHub token；
- SSH 私钥。

如果设备丢失，而 CONFIG 分区存有密码，应立即修改对应账号密码。

## 3. RDP 服务端暴露风险

Windows RDP 直接暴露公网是高风险服务。建议优先考虑：

1. WireGuard/Tailscale/ZeroTier 后再访问内网 RDP；
2. Windows 防火墙仅允许固定来源 IP；
3. 强制 NLA；
4. 使用强密码；
5. 保持 Windows 更新；
6. 尽可能不要直接开放 3389 到整个互联网。

RDP-Linux 客户端再小，也不能弥补服务端暴露面的风险。

## 4. 证书策略

推荐 `/cert:tofu` 或未来固定指纹：

```text
tofu        首次信任，之后变化即拒绝
fingerprint 只接受指定证书指纹
ignore      不校验，危险
```

长期建议固定 fingerprint，并把 fingerprint 放在 CONFIG 分区或构建时注入。

## 5. root 运行问题

第一版为了在无 systemd-logind 的最小系统里快速验证，Xorg 以 root 运行。风险：

- FreeRDP 漏洞可能影响 root；
- Xorg 攻击面较大；
- 本地维护 shell 权限过高。

后续候选方案：

1. elogind/seat 管理 + rootless Xorg；
2. SDL3/DRM + 普通用户和设备 ACL；
3. setuid helper 最小化授权；
4. 独立 `rdp` 用户。

## 6. 只读 rootfs 目标

最终目标应把系统改为：

```text
只读 squashfs
+ tmpfs overlay
+ 小型可写 config/data 分区
```

好处：

- 断电不易损坏系统；
- 运行时不应被持久篡改；
- 更新可以整体替换。

## 7. 更新安全

后续 Release 更新机制建议：

- A/B 系统分区；
- 镜像或分区签名；
- 更新失败自动回滚；
- 配置分区不动；
- 不在线增量修改 rootfs。

第一版可以手工重新写盘升级。

## 8. GitHub token 与仓库安全

不要在仓库、文档、issue、workflow log 中写入个人访问令牌。

本项目 workflow 只应使用 GitHub 自动提供的 `GITHUB_TOKEN` 发布 Release。个人 PAT 不应进入 CI 配置。

如果不慎泄露 token，应立即在 GitHub 设置中撤销并重新生成。

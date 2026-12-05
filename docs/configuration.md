# 运行时配置

运行时配置优先读取：

```text
/config/rdplinux.conf
```

如果配置分区不可用，则读取构建时生成的：

```text
/etc/rdplinux/defaults.conf
```

配置文件是 shell 风格的 `KEY=VALUE`，不要添加复杂 shell 逻辑。

## RDP 连接

```ini
RDP_SERVER=your-server.example.com:3389
RDP_USERNAME=sw
RDP_CERT_MODE=tofu
RDP_NETWORK_TYPE=auto
```

含义：

| 字段 | 说明 |
|---|---|
| `RDP_SERVER` | 主机或 IP，可带端口 |
| `RDP_USERNAME` | Windows 用户名 |
| `RDP_CERT_MODE` | 推荐 `tofu`；不要用 `ignore` 作为长期方案 |
| `RDP_NETWORK_TYPE` | FreeRDP `/network:` 值，通常 `auto` |

## 功能开关

```ini
RDP_SOUND=1
RDP_CLIPBOARD=1
RDP_DYNAMIC_RESOLUTION=1
RDP_EXTRA_ARGS=
```

当前默认映射：

- `RDP_SOUND=1` → `/sound:sys:alsa`
- `RDP_CLIPBOARD=1` → `/clipboard`
- `RDP_DYNAMIC_RESOLUTION=1` → `/dynamic-resolution`

`RDP_EXTRA_ARGS` 可以追加 FreeRDP 参数，例如：

```ini
RDP_EXTRA_ARGS=/gfx:avc420
```

不要在普通配置中引用未经确认的 shell 语法；它只是空格分隔的参数串。

## Wi-Fi

简单 WPA-PSK：

```ini
WIFI_SSID=your-ssid
WIFI_PSK=your-password
```

复杂网络使用配置分区根目录下的完整：

```text
wpa_supplicant.conf
```

如果同时存在，完整 `wpa_supplicant.conf` 优先。

## 密码

默认配置：

```ini
RDP_PASSWORD=
```

为空时，开机在本地 tty 隐藏输入密码。

可以写入密码实现无人值守：

```ini
RDP_PASSWORD=your-password
```

但这是**明文密码**。任何能读取 U 盘或硬盘 CONFIG 分区的人都能看到。只建议在私人、可控、低风险设备上这样做。

## 证书

推荐：

```ini
RDP_CERT_MODE=tofu
```

首次连接信任证书，之后如果证书变化则拒绝。这样能避免每次都接受伪造证书。

更严格的方式是固定证书指纹。后续版本应增加：

```ini
RDP_CERT_FINGERPRINT=
```

并映射到 FreeRDP `/cert:fingerprint:...`。

不建议：

```ini
RDP_CERT_MODE=ignore
```

`ignore` 会让中间人攻击更容易成功，只适合临时排错。

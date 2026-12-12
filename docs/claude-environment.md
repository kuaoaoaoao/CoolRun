# Claude 环境体检与清理教程

CoolRun 的「诊断 → Claude」提供一次性的环境体检：出口 IP、IP 纯净度、DNS 泄漏、WebRTC/STUN、时区、语言/地区、字体指纹、默认浏览器、代理覆盖和 Claude 连通性。

所有检测都是**按需运行**，不会后台扫描。结论是启发式判断，不是 Anthropic 的官方检测，也不承诺账号一定通过或被封。

## 怎么用

1. 打开 CoolRun → **诊断** → **Claude**。
2. 点 **开始检测**。首次约需 10–20 秒。
3. 看两张分数卡和逐项结果，点开有问题的项查看详情和修复步骤。
4. 需要更具体的方案时，点 **AI 解读**，Agent 会基于当前报告给出分步清单。

Agent 里也有内置场景「Claude 环境体检」，可以直接对话调用。

## 检测项与数据来源

| 检查 | 数据来源 | 说明 |
| --- | --- | --- |
| 出口 IP / 地区 | Cloudflare `cdn-cgi/trace`、ipwho.is | IP、国家、城市、ASN、ISP、IP 时区 |
| IP 纯净度 | proxycheck.io、ASN 关键词 | 住宅/商业/机房/VPN/代理/Tor、风险分、是否支持地区 |
| DNS 泄漏 | bash.ws | 实际 DNS 解析器及其国家/ASN，与出口国是否一致 |
| WebRTC / STUN | 原生 STUN（Google / Cloudflare） | STUN 映射 IP 与 HTTP 出口是否同子网/同国 |
| 时区 | 系统时区 vs IP 时区 | Claude Code 被报告会读取系统时区 |
| 语言/地区 | `Locale`、首选语言 | 中文环境指纹 |
| 字体指纹 | 字体册中的厂商字体（MiSans、HarmonyOS Sans、OPPO Sans、vivo Sans、Honor Sans、Alibaba PuHuiTi、WPS、方正） | 国产应用安装的弱指纹 |
| 默认浏览器 | LaunchServices 的默认 http 处理器 | 是否为 QQ、360、夸克、搜狗等国产浏览器 |
| 代理覆盖 | 环境变量、系统代理、VPN 网卡 | 终端/应用是否有代理路径 |
| 连通性 | `claude.ai`、`api.anthropic.com` | TLS 是否成功、延迟 |
| IPv6 | 本机网卡地址 | 是否存在可能绕过代理的公网 IPv6 |

Anthropic 支持地区名单快照日期：**2026-11-12**。中国、香港、澳门、俄罗斯、伊朗、朝鲜、叙利亚、古巴不在名单内，台湾在名单内。

## 评分

### IP 纯净度（0–100，越高越干净）

- 起始 100
- 机房 −35，商业网络 −15，VPN/代理 −25，Tor −40
- proxycheck 风险 ≥75 再 −20，≥50 再 −10
- 不在 Anthropic 支持地区 −40
- ASN 或组织名命中机房关键词时按机房处理（−35）

### 环境一致性（0–100，越高越一致）

| 项目 | 权重 |
| --- | --- |
| 系统时区与 IP 时区一致 | 25 |
| 系统地区与 IP 国家一致 | 20 |
| DNS 解析器国家与出口国一致 | 20 |
| STUN 出口与 HTTP 出口一致 | 15 |
| 厂商字体与出口地区一致 | 12 |
| 默认浏览器与出口地区一致 | 8 |

单项不可用时按实际参与项归一化，不会编造干净结果。字体和浏览器是弱信号：出口在中国时不算冲突；出口在外且发现厂商字体或国产浏览器时才会扣分。

## 清理教程

### 1. 出口 IP 不在支持地区 / 纯净度低

- 换到 Anthropic 支持地区的住宅或移动网络出口。
- 登录账号时避免机房、免费 VPN、共享代理池和 Tor。
- 不要多个账号共用同一个出口。
- 切换节点后重新检测。

### 2. DNS 泄漏

症状：出口在美国，但 DNS 解析器里出现中国电信/联通等本地运营商。

macOS 上可以这样处理：

1. 系统设置 → 网络 → 当前连接 → 详细信息 → DNS，改为 `1.1.1.1`、`8.8.8.8`。
2. 或者在代理客户端开启 TUN/全局模式，让 DNS 也走代理。
3. 关闭会把查询发往本地解析器的分流 DNS。
4. 刷新缓存：

```sh
sudo dscacheutil -flushcache
sudo killall -HUP mDNSResponder
```

5. 重新检测，确认解析器国家与出口一致。

### 3. WebRTC / STUN 泄漏

- 开启 TUN/全局模式，让 STUN 的 UDP 流量也走代理。
- Chrome：设置 → 隐私和安全 → 网站设置 → 摄像头/麦克风附近的 WebRTC 策略，选择「禁用非代理 UDP」。
- 如果 VPN 不接管 IPv6，关闭当前网卡的 IPv6。
- 注意：CoolRun 的 STUN 检测测的是本机网络路径，不是浏览器指纹；浏览器 WebRTC 建议在浏览器里单独测。

### 4. 时区不一致

Claude Code 被报告会读取系统时区。系统时区是 `Asia/Shanghai`、出口 IP 在美国，是一组明显的不一致。

1. 系统设置 → 通用 → 日期与时间，关闭「自动设置时区」，改成与出口 IP 一致。
2. 或者换到与你当前时区相同的节点。
3. 改完后重启 Claude Code。

### 5. 语言与地区不一致

- 系统设置 → 通用 → 语言与地区，把地区、首选语言改成与出口地区一致。
- 如果希望指纹更干净，可以移除不用的中文输入法和厂商字体（MiSans、HarmonyOS Sans、OPPO Sans 等）。
- 改地区会影响 App Store 和 iCloud，请自行权衡。

### 6. 代理没有覆盖终端

如果 GUI 走了代理，但终端里的 Claude Code 还是直连：

```sh
export HTTPS_PROXY=http://127.0.0.1:7890
export HTTP_PROXY=http://127.0.0.1:7890
export ALL_PROXY=socks5://127.0.0.1:7890
```

把上面的端口换成你客户端的实际端口，写进 `~/.zshrc` 或 `~/.zprofile`。验证：

```sh
curl https://1.1.1.1/cdn-cgi/trace
```

返回的 `ip=` 应该是代理出口。路由器级代理在 CoolRun 里看不到，这一项会显示「未发现」，可以忽略。

### 7. IPv6 泄漏

如果 VPN 只接管 IPv4，公网 IPv6 可能绕过代理。

- 系统设置 → 网络 → 当前连接 → 详细信息 → TCP/IP，把「配置 IPv6」设为「仅本地链路」或关闭。
- 或者让 VPN 同时接管 IPv6。
- 单独验证：

```sh
curl -6 https://ifconfig.co
```

### 8. Claude 无法连通

- 确认出口地区在 Anthropic 支持名单内。
- TLS 失败或延迟很高时换一个节点。
- 确认代理覆盖了 App 和终端。
- 用 `curl -I https://claude.ai` 和 `curl -I https://api.anthropic.com` 看是否有响应。

### 9. 字体指纹（厂商字体）

症状：出口在美国，但能读到 MiSans、HarmonyOS Sans、OPPO Sans、WPS、方正等字体。

- 这些字体通常由 WPS、手机助手、国产输入法等应用安装，不是 macOS 自带。
- 打开「字体册」，确认字体家族后移除不用的字体。
- 字体只是弱信号，不要为了分数删除系统字体或弄坏应用。

### 10. 默认浏览器

症状：出口在美国，但默认浏览器是 QQ、360、夸克、搜狗、百度、UC 等客户端。

- 系统设置 → 桌面与程序坞 → 默认网页浏览器，改为 Safari、Chrome、Edge 或 Firefox。
- 只用默认浏览器登录 claude.ai 时会带着浏览器特征；不需要卸载其他浏览器。
- 如果使用密码管理器或扩展，换浏览器后重新登录即可。

## 隐私

- 检测只在点击「开始检测」后运行。
- 会访问 Cloudflare（`1.1.1.1` trace 与 STUN）、ipwho.is、proxycheck.io、bash.ws、Google STUN（`stun.l.google.com`），并向 `claude.ai` / `api.anthropic.com` 发连通性探测。除 Anthropic 端点外，这些服务能看到你的出口 IP；bash.ws 还能看到 DNS 解析器。
- 结果只保存在本机 `~/Library/Application Support/CoolRun/claude-environment.json`。
- 点「AI 解读」或 Agent 调用 `claude_env_snapshot` 时，IP 只保留前 3 段（IPv6 只保留 /64 前缀），代理变量的账号密码会被替换成 `***`，内网地址不会发送。
- CoolRun 没有自己的服务器，不会上传检测结果。

## 常见问题

**分数低就一定会被封吗？**
不是。这些是启发式信号，只用于排查环境不一致，不代表 Anthropic 的判定。

**为什么 DNS 解析器有几十个？**
不同域名可能由不同递归解析器处理，bash.ws 会把它们都列出来。重点看国家和 ASN，而不是数量。

**STUN 映射 IP 和 HTTP 出口不完全一样，正常吗？**
同一 `/24` 或同一 ASN 内不同地址通常是多出口 NAT，不算泄漏。CoolRun 只在国家不同或子网差异明显时标风险。

**我用了路由器级代理，为什么显示未发现代理？**
CoolRun 只能看到本机的环境变量、系统代理和 VPN 网卡。路由器级代理对应用透明，这里看不到。

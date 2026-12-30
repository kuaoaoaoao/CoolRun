# CoolRun 全平台方案（Windows / iOS / Linux / watchOS）

> 文档状态：方案稿 v1 · 2026-12-16
> 范围：在现有 macOS 版基础上，增加 Windows、Linux、iOS / iPadOS、watchOS 四端。
> 技术路线：Apple 三端继续使用 SwiftUI；Windows / Linux 继续基于仓库现有的 Avalonia（C#）方案补齐。
> 当前进度（2026-12-17）：已建立 `CoolRunCore` Swift Package，迁入金价技术指标、农历转换、生日/倒数日模型、剪切板模型/分类/保留规则、备忘录存储、金价/交易记录模型、AI Provider 类型、四语言本地化字典、英语学习模型/进度存储、一周预测/预测学习/备份归档模型与数据路径、AI 请求层（统一消息 / 工具描述 / 四种协议 wire）、金价分析模型/技术快照/信号引擎与周预测引擎/回测、网络重试与金价行情客户端；macOS App 已接入并通过测试；已落地 `docs/schema/` 与 `tests/fixtures/` 首版契约和夹具；已新增 `CoolRun-iOS` target（Today / 金价 / 日历 / 英语 / 备忘录 / 剪切板手动保存 / AI 助手 / 设置与备份 / App Intents / WidgetKit / 分享扩展）与 `CoolRun-watchOS` target（Today / 金价 / 日历 / 英语 / 备忘录速记 + WatchConnectivity 同步 + WidgetKit 表盘复杂功能），iOS / watchOS 模拟器构建通过；Avalonia 补齐 Calendar / English / Agent / Diagnostics、四语言设置项、剪贴板图片/文件记录与媒体保留策略、Linux 自启与构建脚本、共享夹具测试 `--contract-test`；新增跨平台 CI（macOS / iOS / watchOS / Windows / Linux）。

## 1. 目标与原则

### 1.1 目标

- **同一产品、多端形态**：桌面端保持“常驻托盘 / 菜单栏的小面板”，移动端做适合触屏的独立 App，手表端做高频信息的精简视图。
- **本地优先**：数据默认只存在本机，不强制注册账号；跨端同步作为可选项，而不是前置条件。
- **能力按平台裁剪**：不追求每一端功能完全一致，而是把该平台上有意义、能合规实现的能力做完整。
- **共享业务逻辑**：金价指标、日历/农历、英语学习、备忘录、剪切板规则、备份格式、文案本地化尽量只有一份定义。
- **渐进迁移**：先抽共享核心，再新增端；每一步都保持 macOS 版可编译、测试通过、行为不变。

### 1.2 非目标（首期不做）

- 不做云端账号体系和强制的跨端实时同步。
- 不把 macOS 的菜单栏、桌宠、Shelf、进程管理强行搬到 iOS / watchOS。
- 不在 iOS 上做“系统清理 / 应用残留 / 进程查杀”类功能（违反 App Store 沙盒与审核规则）。
- 不在 watchOS 上做完整 AI 对话、剪切板历史或复杂诊断。

### 1.3 技术选型

| 平台 | 技术栈 | 产品形态 | 说明 |
| --- | --- | --- | --- |
| macOS | SwiftUI + AppKit（现状） | 菜单栏弹出面板 | 主要维护版本，作为功能基线 |
| iOS / iPadOS | SwiftUI（多平台 App） | 独立 App + Widget + 快捷指令 | 与 macOS 共享 Swift 核心 |
| watchOS | SwiftUI + WatchConnectivity + WidgetKit | 表盘 App + 复杂功能 | 与 iPhone 配对同步 |
| Windows | Avalonia 11 + .NET 10 | 系统托盘面板 | 延续 `coolrun-avalonia` |
| Linux | Avalonia 11 + .NET 10 | 托盘面板 + AppImage/deb | 复用同一套 C# 代码 |
| Android | Kotlin + Jetpack Compose | 独立 App + 分享入口 | 独立 Gradle 工程 `coolrun-android/`，见 `docs/android-plan.md` |
| visionOS | SwiftUI（预留） | 可选 | 工程配置已有 xros 平台字段，暂不纳入首期 |

## 2. 现状盘点

### 2.1 macOS 版（`CoolRun/`）

- 规模：约 188 个 Swift 文件、6 万行代码。
- 主要模块与体量：

| 目录 | 文件数 | 行数 | 平台依赖情况 |
| --- | ---: | ---: | --- |
| `Modules/Gold` | 41 | ~13,900 | 14 个文件引入平台框架（图表、通知、存储等） |
| `Modules/Agent` | 29 | ~8,200 | 4 个文件引入平台框架 |
| `Modules/Diagnostics` | 18 | ~6,400 | 9 个文件引入平台框架（电源、网络、磁盘、进程） |
| `Modules/Monitor` | 13 | ~3,600 | 7 个文件引入平台框架（Darwin / IOKit） |
| `Modules/Shelf` | 9 | ~3,500 | 8 个文件引入平台框架 |
| `Modules/English` | 9 | ~3,700 | 3 个文件引入平台框架 |
| `Modules/Pet` | 8 | ~2,600 | 6 个文件引入平台框架 |
| `Modules/Clipboard` | 5 | ~2,300 | 3 个文件引入平台框架（NSPasteboard） |
| `Modules/Calendar` | 5 | ~2,800 | 2 个文件引入平台框架 |
| `Modules/Today` | 4 | ~1,100 | 1 个文件引入平台框架 |
| `Modules/Assistant` | 4 | ~600 | 纯 Swift / 网络 |
| `Modules/Notes` | 2 | ~1,000 | 1 个文件引入平台框架 |
| `App` / `Core` / `Settings` | 38 | ~9,900 | 菜单栏、窗口、设置、通知、钥匙串等 |

- 现有耦合点：
  - 菜单栏与窗口：`App/MacAppDelegate.swift`、`App/ContentView.swift`、`Core/QuickSearchPanel.swift`。
  - 系统采样：`Modules/Monitor/SystemSampler.swift` 使用 Darwin / IOKit；`Modules/Diagnostics` 使用电源断言、网络接口、磁盘 API。
  - 剪切板：`Modules/Clipboard/ClipboardHistoryStore.swift` 直接依赖 `NSPasteboard` 和 AppKit 图片处理。
  - 通知 / 开机自启 / 钥匙串：`UserNotifications`、`ServiceManagement`、`Security`（`Core/SecretStore.swift`）。
  - 桌宠与菜单栏金币：`Modules/Pet`、`App/MacAppDelegate.swift`。
- 工程配置：Xcode 工程目标的 `SUPPORTED_PLATFORMS` 已列出 `iphoneos iphonesimulator macosx xros xrsimulator`，`TARGETED_DEVICE_FAMILY = 1,2,7`，但源码大量使用 AppKit，目前实际只能构建 macOS。

### 2.2 已有跨平台代码

- `coolrun-avalonia/`：**保留并继续演进**。
  - 技术：Avalonia 11.3 + .NET 10。
  - 已覆盖模块：Today、Monitor、Gold、Notes、Clipboard（5 个），以及设置、托盘、单文件发布、NSIS 安装包、绿色版、冒烟自检、自动更新。
  - 缺口：Calendar、English、AI 助手 / Agent、Diagnostics、Today 完整卡片、剪切板图片/文件与保留策略、四语言本地化；目前界面文案以中文为主。
- `coolrun-windows/`：旧 Tauri 2 原型（Rust + TypeScript），功能停留在早期版本。**建议冻结，不再投入功能开发**，只保留作历史参考。
- 其余平台：暂无 iOS / watchOS / Linux 发行产物。

### 2.3 现有数据与资源

- 本地 JSON（macOS 位于 `Application Support/CoolRun/`）：
  - `notes.json`、`clipboard_history.json`（图片位于 `clipboard_images/`）
  - `gold_price_history.json`、`gold_prediction_learning.json`、`gold_trades.json`、`gold_weekly_forecasts.json`
  - `diagnostics_history.json`、`system_history.json`、`local_reminder_state.json`、`cleanup-audit.jsonl`
- 设置：`UserDefaults`（`~/Library/Preferences/kuao.CoolRun.plist`）。
- 密钥：`Core/SecretStore.swift`（Keychain / 本机加密文件）。
- 英语学习资源：根目录 13 个 `EnglishVocabulary*.json`，目前通过 `Bundle.main.url(forResource:withExtension:)` 读取。
- 备份：`DataArchive`（当前 `version = 4`），由 `App/DataMigrationManager.swift` 导出 / 导入。
- 匿名统计：PostHog，默认关闭，多层脱敏。

## 3. 目标架构

### 3.1 分层

```text
┌──────────────────────────── 平台外壳 / UI ────────────────────────────┐
│ macOS SwiftUI+AppKit │ iOS / watchOS SwiftUI │ Windows / Linux Avalonia │
├──────────────────────────────────────────────────────────────────────┤
│ 平台适配层（每端实现同一组接口）                                      │
│  Pasteboard / Clipboard · SystemSampler · Notifications · SecretStore │
│  Autostart · Tray/Panel · TTS · FilePicker · NetworkMonitor          │
├──────────────────────────────────────────────────────────────────────┤
│ 共享业务核心                                                          │
│  数据模型与 JSON 读写 · 金价服务/指标/分析 · 日历/农历/节假日         │
│  英语学习 · 备忘录 · 剪切板规则 · AI Provider 客户端 · 备份/迁移      │
│  本地化文案 · 数据校验与测试夹具                                      │
├──────────────────────────────────────────────────────────────────────┤
│ 本地存储                                                              │
│  JSON 文件 + 图片目录 + 设置 + 平台安全密钥存储                       │
└──────────────────────────────────────────────────────────────────────┘
```

### 3.2 Apple 三端：共享 Swift 核心

建议新增本地 Swift Package：`CoolRunCore/`。

```text
CoolRunCore/
├── Package.swift
├── Sources/CoolRunCore/
│   ├── Models/          # 备忘录、剪切板、金价记录、设置枚举、备份归档
│   ├── Storage/         # JSON 原子读写、路径、迁移
│   ├── Gold/            # 价格服务、技术指标、分析、预测（纯计算）
│   ├── Calendar/        # 农历、节假日、生日、倒数日
│   ├── English/         # 词汇模型、进度、教材解析
│   ├── Clipboard/       # 分类、去重、保留策略、过期清理（不直接碰 NSPasteboard）
│   ├── AI/              # OpenAI / Anthropic / Ollama 客户端、提示词
│   ├── Backup/          # 跨端便携备份格式
│   ├── Localization/    # LocalizedString 与四语言资源
│   └── Protocols/       # PasteboardAdapter、SystemSampling、SecretStore 等
├── Resources/           # 英语词汇 JSON、节假日数据
└── Tests/CoolRunCoreTests/
```

迁移原则：

1. **先搬纯逻辑**：模型、算法、编码/解码、去重/保留规则、文案字典。它们只依赖 Foundation，可以直接被 macOS / iOS / watchOS 使用。
2. **再抽接口**：把 `NSPasteboard`、`NSImage`、`UserDefaults`、Keychain、通知等改为协议，macOS 在 App 层注入现有实现；iOS / watchOS 注入各自实现。
3. **资源迁移**：`EnglishVocabulary*.json` 等资源移入 Swift Package 的 `Resources`，使用 `Bundle.module`；迁移期在 App 根目录保留副本，避免一次性改坏 bundle 查找。
4. **保持零警告**：继续遵守 `-default-isolation MainActor` 约定，纯类型 / 纯函数显式 `nonisolated`。
5. **测试跟着核心走**：现有与平台无关的测试（金价、剪切板保留、日历、英语、备份）迁移到 `CoolRunCoreTests`，macOS 测试继续覆盖 AppKit 适配层。

新增 target：

- `CoolRun`（macOS，现有）：菜单栏、AppKit、桌宠、Shelf、Monitor、Diagnostics、快捷粘贴热键。
- `CoolRun-iOS`：iPhone / iPad 独立 App，复用 `CoolRunCore` + 可复用的 SwiftUI 视图。
- `CoolRun-watchOS`：watchOS App，复用 `CoolRunCore` 的精简子集。
- `CoolRunWidgets`（可选，先并入 iOS target）：WidgetKit，用于 Today / 金价 / 倒数日 / 单词。

> 说明：当前工程使用 `PBXFileSystemSynchronizedRootGroup`，往现有 target 加文件无需改 `project.pbxproj`；但新增 target 仍需要修改工程文件。建议在 Xcode 中新增 target，或引入 XcodeGen 管理多 target，避免手改 pbxproj 出错。

### 3.3 Windows / Linux：继续 Avalonia

```text
coolrun-avalonia/
├── Core/                 # AppPaths、JsonStore、AppTheme、Schema、SmokeRunner
├── Services/             # AppSettings、GoldService、Indicators、SystemSampler...
│   └── Platform/         # Windows / Linux 各自实现（条件编译或接口注入）
├── Modules/              # Today / Monitor / Gold / Calendar / English / Notes
│                         # Clipboard / Agent / Diagnostics
├── Settings/             # 设置窗口
├── Resources/i18n/       # 四语言资源
└── installer/            # Windows NSIS、Linux AppImage/deb/rpm 脚本
```

- 把现有 `Services` 拆成“纯业务”和“平台实现”两层，纯业务部分与 Swift 核心保持同一套规则和测试夹具。
- 新模块按 macOS 版顺序补齐：Calendar、English、AI 助手 / Agent、Diagnostics，再完善 Today 和剪切板媒体记录。
- 界面语言：从硬编码中文迁移到资源字典，支持中 / 英 / 日 / 韩。

### 3.4 跨语言共享契约

Swift 与 C# 不共享运行时，但可以共享**数据契约与测试用例**：

- `docs/schema/` 下放置 JSON Schema（`notes.schema.json`、`clipboard.schema.json`、`gold.schema.json`、`portable-backup.schema.json` 等）。
- `tests/fixtures/` 下放置同一批样例 JSON（含旧版本、边界值、损坏数据），Swift 与 C# 测试都读取并验证。
- 统一规则文档化：
  - 剪切板：去重键、保留条数（默认 200，可调 50–1000）、文本 64 KB 截断、图片最长边 1600 px、单张图片上限 8 MB、未固定媒体默认 7 天过期、固定条目豁免。
  - 金价：指标周期、缓存 TTL、数据源回退顺序。
  - 备份：`DataArchive` v4 继续可导入；新增跨平台便携备份（只包含跨端通用数据，未知字段保留）。

## 4. 模块能力矩阵

图例：`●` 完整支持；`◐` 部分支持 / 平台适配；`—` 不提供。

| 模块 / 能力 | macOS | Windows | Linux | iOS / iPadOS | watchOS |
| --- | :---: | :---: | :---: | :---: | :---: |
| 今天 Today | ● | ● | ● | ● | ●（摘要卡片） |
| 系统监控 Monitor | ● | ● | ● | ◐（电量/存储/网络/热状态） | — |
| 金价 Gold | ● | ● | ● | ● | ●（价格 + 涨跌 + 简单走势） |
| 日历 / 农历 / 倒数日 | ● | ● | ● | ● | ●（列表 + 复杂功能） |
| 英语学习 English | ● | ● | ● | ● | ●（闪卡复习 + 朗读） |
| 备忘录 Notes | ● | ● | ● | ● | ◐（列表 / 查看 / 语音速记） |
| 剪切板 Clipboard | ● | ● | ● | ◐（手动粘贴 / 分享扩展） | — |
| AI 助手 / Agent | ● | ● | ● | ● | ◐（后续评估） |
| Mac 诊断 Diagnostics | ● | ◐（网络/磁盘/Claude 环境体检） | ◐（网络/磁盘/Claude 环境体检） | — | — |
| Claude 环境体检 | ● | ◐ | ◐ | — | — |
| 桌宠 / 菜单栏金币 | ● | ◐（可选托盘图标） | ◐ | — | — |
| Shelf 临时收纳 | ● | ◐ | ◐ | — | — |
| 统一搜索 / 快捷粘贴热键 | ● | ● | ◐（Wayland 受限） | ◐（Spotlight / 快捷指令） | — |
| 本地提醒 | ● | ● | ● | ● | ●（由 iPhone 转发 / 本地通知） |
| 设置 / 备份迁移 | ● | ● | ● | ● | ◐（基础设置） |
| 四语言界面 | ● | ● | ● | ● | ● |

说明：

- **iOS 的系统限制**：iOS 不允许 App 在后台持续轮询 `UIPasteboard`，访问剪切板还会触发系统“允许粘贴”提示；因此 iOS 剪切板采用“用户主动粘贴 / 分享扩展保存”的方式，不做自动历史。iOS 也不允许读取其他 App 的进程、CPU 或文件系统，Monitor 仅展示本机公开 API 可得信息（电量、存储、网络状态、热状态等）。
- **watchOS 的限制**：屏幕小、后台刷新有预算；首期只做高频查看与轻量输入，不做完整设置和诊断。
- **Linux 的限制**：Wayland 下全局热键和后台读取剪切板受桌面环境 / portal 限制；X11 / XWayland 可用时提供完整功能，否则在设置中提示并退化为应用内快捷键。
- **Windows / Linux 的诊断**：不做 macOS 专属的电源断言、System Data、应用残留清理；提供网络分层、磁盘占用、Claude 环境体检等可移植项。

## 5. 各端设计要点

### 5.1 macOS（基线，保持稳定）

- 保持现有菜单栏、桌宠、Shelf、快捷粘贴、通知、Keychain、`UserDefaults` 行为不变。
- 分阶段把纯逻辑迁到 `CoolRunCore`，App 层只保留 AppKit / SwiftUI 适配。
- 继续作为其他端的“功能参考实现”：新功能先在 macOS 定义数据格式与规则，再同步到其他端。

### 5.2 iOS / iPadOS

- **形态**：iPhone 使用 `TabView`（今天 / 金价 / 日历 / 英语 / 更多）；iPad 使用 `NavigationSplitView` 侧边栏布局。
- **首期功能**：Today、Gold、Calendar、English、Notes、AI 助手、设置与备份、剪切板手动保存。
- **系统集成**：
  - WidgetKit：Today 摘要、金价、倒数日、每日单词。
  - App Intents / 快捷指令：记笔记、查金价、开始复习、查看倒数日。
  - 分享扩展：从其他 App 分享文字/图片到剪切板历史或备忘录（已实现，写入 App Group 收件箱，主 App 启动/回前台时消费）。
  - 本地通知：提醒事项与学习打卡。
- **数据与权限**：
  - App Group 容器与 Widget 共享数据。
  - API Key 存 Keychain（不进入 `UserDefaults` / 备份明文）。
  - 剪贴板只在用户主动点击“读取剪贴板”或使用分享扩展时读取。
- **不做**：后台剪切板监听、进程监控、应用残留清理、系统级诊断。

### 5.3 watchOS

- **首期功能**：
  - Today：金价、下一个倒数日、今日学习进度摘要。
  - 金价：现价、涨跌幅、最近走势小图。
  - 日历：倒数日 / 生日列表，支持表盘复杂功能。
  - 英语：单词闪卡复习、系统语音朗读。
  - 备忘录：列表、查看，支持听写快速记录。
- **同步方式**：以 iPhone 为主数据源，使用 `WatchConnectivity` 增量同步倒数日、单词进度、笔记摘要、金价缓存；手表端可独立请求金价接口（URLSession），失败时回退到最近同步值。
- **约束处理**：控制后台刷新频率；复杂功能使用 WidgetKit / ClockKit 的预算；手表端不保存 API Key 以外的敏感数据。

### 5.4 Windows（Avalonia）

- **已有能力保留**：托盘常驻、Today、Monitor（WMI / 性能计数器）、Gold、Notes、Clipboard、设置、自动更新、NSIS 安装包。
- **补齐能力**：
  - Calendar：农历、节假日、生日、倒数日。
  - English：分级词汇、复习进度、TTS（System.Speech 或跨平台 TTS 抽象）。
  - AI 助手：Provider 配置、对话、工具调用（先支持只读本机工具）。
  - Diagnostics：网络分层、磁盘占用、Claude 环境体检（Windows 对应实现：环境变量、系统代理、DNS、字体、默认浏览器等）。
  - Clipboard：图片/文件记录、可调条数、保留策略、提醒条；与 macOS 规则保持一致。
  - 四语言本地化。
- **平台适配**：
  - 开机自启：注册表 `Run` 或计划任务（用户级，不弹 UAC）。
  - 密钥：DPAPI（`ProtectedData`）。
  - 全局热键：`RegisterHotKey`。
  - 温度：WMI `MSAcpi_ThermalZoneTemperature`，无数据时显示不可用。
- **打包**：NSIS 安装包 + 绿色 zip；后续可加 MSI / winget 分发与代码签名。

### 5.5 Linux（Avalonia）

- **构建目标**：`linux-x64` 自包含发布；可选 `linux-arm64`。
- **系统集成**：
  - 托盘：Avalonia `TrayIcon`（StatusNotifier / AppIndicator）；GNOME 无扩展时提供“无托盘环境”提示，或支持打开主窗口。
  - 开机自启：`~/.config/autostart/coolrun.desktop`。
  - 密钥：优先 Secret Service（libsecret / gnome-keyring）；不可用时退回权限 `0600` 的本地加密文件，并在设置中提示。
  - 系统监控：`/proc/stat`、`/proc/meminfo`、`/sys/class/thermal`、`/sys/class/power_supply`、`/proc/net/dev`。
  - 全局热键 / 剪切板：X11 下可用；Wayland 下检测环境并降级，避免静默失效。
- **打包**：AppImage、`.deb`、`.rpm`、`.tar.gz`；提供桌面文件、图标与卸载说明；CI 在 `ubuntu-24.04` 上构建。
- **诊断范围**：网络分层、磁盘占用、Claude 环境体检；不移植 macOS 专属的电源断言 / System Data / 应用残留。

## 6. 数据、安全与同步

### 6.1 数据目录

| 平台 | 目录 |
| --- | --- |
| macOS | `~/Library/Application Support/CoolRun/` |
| iOS / watchOS | App Group 共享容器（Widget / Watch 同步使用） |
| Windows | `%APPDATA%\CoolRun\` |
| Linux | `$XDG_CONFIG_HOME/CoolRun/`（默认 `~/.config/CoolRun/`） |

统一约定：JSON 采用“先写 `.tmp` 再原子替换”；损坏文件改名备份后重建；图片目录为 `clipboard_images/`；所有记录保留 `copiedAt` / 更新时间等 ISO 8601 时间字段。

### 6.2 密钥存储

| 平台 | 方案 |
| --- | --- |
| macOS / iOS / watchOS | Keychain |
| Windows | DPAPI（`ProtectedData`，当前用户范围） |
| Linux | Secret Service（libsecret）；不可用时 0600 文件 + 明确提示 |

### 6.3 备份与同步

- **首期**：各端都支持导出 / 导入同一套“跨平台便携备份”（JSON + 可选图片目录压缩包），至少包含：备忘录、剪切板文字（可选媒体）、金价自选与持仓、日历/倒数日/生日、英语进度、设置。
- **macOS 旧备份**：`DataArchive` v4 继续可导入；导出时可选择旧格式或便携格式。
- **后续可选同步**（不在首期）：
  - Apple 端：iCloud KVS / CloudKit 同步自有数据。
  - 跨端：用户自有 WebDAV / S3 等远端，端到端加密；或局域网直连。
  - 任何同步都必须显式开启，默认关闭。

### 6.4 隐私边界

- 匿名统计保持默认关闭，且各端使用同一套脱敏规则。
- 剪切板内容、笔记正文、搜索词、持仓、AI 对话不进入统计。
- Claude 环境体检仅保存最近一次摘要，不保存历史原始 IP / 代理凭据。
- iOS / watchOS 申请权限时说明用途；未授权时降级而不是崩溃。

## 7. 仓库结构与工程改造

### 7.1 目标目录

```text
CoolRun/                  # macOS 现有 target（AppKit / SwiftUI）
CoolRunCore/              # Swift Package：Apple 三端共享核心
CoolRun-iOS/              # iOS / iPadOS target（SwiftUI）
CoolRun-watchOS/          # watchOS target（SwiftUI）
Shared/                   # 跨语言 JSON Schema 与测试夹具（可选，或放 docs/schema + tests/fixtures）
coolrun-avalonia/         # Windows / Linux 桌面端（C#）
coolrun-windows/          # 旧 Tauri 原型，冻结归档
docs/
  cross-platform-plan.md  # 本文档
  schema/                 # JSON Schema
```

### 7.2 分步改造清单

1. **Swift 核心抽取**
   - 新建 `CoolRunCore` Swift Package，先迁入不依赖 AppKit 的类型：设置枚举、笔记/剪切板/金价模型、指标计算、日历计算、英语词汇解析、备份归档、`LocalizedString`。
   - 将 `ClipboardHistoryStore` 中的 `NSPasteboard` / `NSImage` 操作抽成 `ClipboardPasteboardAdapter` 协议；保留/去重/过期逻辑留在核心。
   - 将 `SystemSampler`、通知、密钥、开机自启等抽成协议，macOS 在 App target 注入实现。
   - macOS target 改为依赖 `CoolRunCore`，现有测试全部通过、行为不变。
2. **新增 iOS target**
   - 在 Xcode 工程新增 `CoolRun-iOS` target（或独立工程 + 本地 Swift Package 依赖）。
   - 建立触屏 UI：TabView / NavigationSplitView、App Group、Keychain、WidgetKit、分享扩展。
   - 先接入 Today、Gold、Calendar、English、Notes、AI 助手、设置与备份。
3. **新增 watchOS target**
   - 依赖 `CoolRunCore` 的精简模块 + WatchConnectivity。
   - 实现 Today、Gold、倒数日、英语闪卡、备忘录查看与表盘复杂功能。
4. **Avalonia 补全**
   - 拆分 `Services` 为纯业务与平台实现；补齐 Calendar、English、Agent、Diagnostics；升级 Clipboard（媒体/条数/保留）；对齐 Today 与设置。
   - 建立四语言资源与切换；补充 Linux 构建、托盘、密钥、自启、打包与 CI。
5. **统一契约与验收**
   - 落地 `docs/schema/` 与 `tests/fixtures/`；Swift 与 C# 都跑同一批夹具。
   - CI 矩阵：macOS 构建 + 测试；iOS 模拟器构建；watchOS 模拟器构建；Avalonia Windows 发布；Avalonia Linux 发布。
6. **发布**
   - macOS：现有 DMG；后续 Developer ID 签名 + 公证。
   - iOS：TestFlight / App Store（需评估沙盒与审核策略）。
   - watchOS：随 iOS 一起发布。
   - Windows：NSIS + 绿色包 + 代码签名。
   - Linux：AppImage / deb / rpm / tar.gz。

## 8. 里程碑与验收

> 以下工期为单人估算，不含 App Store 审核、证书采购和设计稿等待时间。

### Phase 0：方案与契约（1–2 天）

- 产出本方案文档、JSON Schema 初稿、跨平台测试夹具。
- 明确各端部署目标版本与首发功能范围。

### Phase 1：Apple 共享核心（1–2 周）

- `CoolRunCore` 可独立编译并在 macOS / iOS / watchOS 模拟器上通过测试。
- macOS App 迁移完成，`./scripts/verify.sh --test` 通过，0 error / 0 warning，行为无回归。

### Phase 2：iOS MVP（2–4 周）

- 新增 iOS target，可安装到模拟器 / 真机。
- 首期模块可用：Today、Gold、Calendar、English、Notes、AI 助手、设置与备份、剪切板手动保存。
- WidgetKit、本地通知、Keychain、App Group 就绪。
- 验收：四语言切换正常；无后台剪贴板监听；离线可查看本地数据。

### Phase 3：watchOS（1–2 周）

- 手表 App 与 iPhone 数据同步正常。
- Today / 金价 / 倒数日 / 英语闪卡 / 备忘录可用；表盘复杂功能正常刷新。
- 验收：断网时展示最近缓存；后台刷新不超预算。

### Phase 4：Windows / Linux 补全（2–4 周）

- Avalonia 端覆盖 Calendar、English、AI 助手、Diagnostics，以及完整 Clipboard / Today / Settings。
- Linux 出 AppImage + deb，托盘、自启、密钥、四语言可用。
- CI 自动构建 Windows / Linux 产物。
- 验收：与 macOS 共用同一批数据夹具通过；两端核心流程冒烟通过。

### Phase 5：跨端备份与打磨（1–2 周）

- 统一便携备份导入导出；可选同步方案评估。
- 发布文档、下载页、各端打包与签名流程整理。

### 总工期粗估

- 单人完成首期四端（不含 App Store 上架等待）：约 **8–14 周**。
- 若先只做 Apple 三端：约 **4–7 周**；只做 Windows/Linux 补全：约 **3–5 周**。

## 9. 风险与应对

| 风险 | 影响 | 应对 |
| --- | --- | --- |
| iOS 不允许后台剪切板监听 | 无法复刻 macOS 剪切板历史 | 改为手动读取 / 分享扩展；产品文案明确说明 |
| iOS 沙盒限制系统诊断与清理 | 诊断模块无法完整移植 | iOS 只做设备信息与网络状态；清理/进程留在桌面端 |
| App Store 审核 | 诊断/清理类功能可能被拒 | 首期避开清理与查杀；必要时先 TestFlight / 自签分发 |
| watchOS 后台刷新预算 | 数据不实时 | 以 iPhone 同步 + 缓存为主；复杂功能定时刷新 |
| Linux Wayland 限制 | 全局热键 / 后台剪切板不可用 | 检测环境并降级；文档说明；优先支持 X11 / XWayland |
| Avalonia 与 macOS 功能漂移 | 体验不一致 | 共享 JSON 契约 + 夹具测试；每端功能矩阵明确标注 |
| 代码签名与公证 | 用户首次打开被拦截 | macOS Developer ID + 公证；Windows 代码签名证书；Linux 提供校验和 |
| 本地化遗漏 | 部分端只有中文 | 把 i18n 检查纳入 CI；文案集中管理 |
| 许可证 | 多端分发需遵守 PolyForm Noncommercial 1.0.0 | 发布前确认各渠道与许可证兼容性 |

## 10. 待确认决策

1. **iOS 最低系统版本**：当前工程配置中 `IPHONEOS_DEPLOYMENT_TARGET` / `XROS_DEPLOYMENT_TARGET` 为 26.5，是否按实际用户覆盖调整到更低版本（例如 iOS 18+ / watchOS 11+）？
2. **iOS 分发方式**：优先 TestFlight / App Store，还是先自签 / 开发者分发？
3. **watchOS 形态**：首期做 iPhone 配对应用（推荐），还是一开始就做可独立联网的 watch App？
4. **首发功能范围**：是否接受 iOS 不提供剪切板自动历史和系统诊断（按本文档矩阵）？
5. **跨端同步**：是否首期只做导入导出，还是需要同时设计自建同步？
6. **Linux 桌面支持范围**：是否同时支持 X11 与 Wayland，还是首期以 X11 / XWayland 为主？

## 11. 下一步建议

按本文档的 Phase 0 / Phase 1 顺序开始：

1. 先建立 `CoolRunCore` Swift Package，把纯逻辑从 macOS App 中迁出并跑通现有测试。
2. 同时落地 `docs/schema/` 与 `tests/fixtures/`，让 Avalonia 端的 `JsonStore` 也按同一契约读写。
3. 共享核心稳定后，再新增 `CoolRun-iOS` target；watchOS 紧随其后。
4. Windows / Linux 端在 Avalonia 上按模块矩阵逐项补齐，每完成一个模块就与 macOS 对齐夹具测试。

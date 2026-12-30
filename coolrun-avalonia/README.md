# CoolRun for Windows / Linux (C# / Avalonia)

CoolRun 的跨平台桌面版：托盘常驻的小面板，把今日概览、系统监控、金价分析、日历倒数日、英语学习、备忘录、剪贴板、Mac/本机诊断与 AI 助手 9 个模块收在一处。
技术栈 **Avalonia 11 + .NET 10**，可在 macOS 上开发调试并直接交叉编译出 Windows / Linux 可执行文件。

对应 macOS 版（`../CoolRun/`，SwiftUI）的全部九个核心模块，数据结构与规则通过 `ContractTests` 保持对齐。

## 功能

- **托盘常驻**：左键点图标弹面板，失焦自动收起，点关闭按钮只是收起不是退出；托盘悬停显示实时金价
- **今天**：金价 / 系统健康 / 最近笔记 / 剪贴板条数四张卡片，点卡片跳到对应模块
- **系统监控**：CPU、内存、磁盘、上下行网速、开机时长、CPU 温度（Windows 原生 API；磁盘与网速跨平台）
- **金价分析**：现价 + 1D~1Y 自绘走势图、技术指标（MA/RSI/MACD/布林/支撑压力）、多平台金价对比
- **备忘录**：分组 + 搜索 + 置顶，窄面板下「列表 ↔ 编辑」两视图切换
- **剪贴板历史**：900ms 轮询采集、去重、置顶、点击写回系统剪贴板
- **设置**：开机自启、失焦收起、刷新间隔、托盘金价开关、剪贴板上限、模块显隐、检查更新

## 开发

```bash
dotnet run
```

macOS 上也能跑（CPU/内存走跨平台兜底，Windows 专有的部分会显示为不可用），方便调 UI。

## 打包分发

### 1. 绿色版（macOS / Linux 上就能出）

```bash
./installer/build-unix.sh 0.1.0
# dist/win-x64/                      解压即用的目录
# dist/CoolRun-0.1.0-win-x64.zip     发人最省事的压缩包（约 40 MB）
```

### 2. 安装包

**macOS / Linux 上（借 Docker 里的 NSIS，已实测可用）：**

```bash
./installer/build-nsis-docker.sh 0.1.0
# dist/CoolRun-Setup-0.1.0.exe（约 30 MB）
```

**Windows 上（原生 NSIS）：**

```powershell
winget install NSIS.NSIS
pwsh installer\build-windows.ps1 -Version 0.1.0
# dist\CoolRun-Setup-0.1.0.exe
```

> Docker 那条路踩过两个坑，都写在脚本头部了：makensis 在 POSIX 上遇到反斜杠路径会段错误
> （所以编译期路径全用正斜杠）；打包目录里出现非 ASCII 文件名（比如绿色版带的「使用说明.txt」）
> 也会段错误（所以逐个列举要拷的文件，并固定 `LANG=C.UTF-8`）。

安装到 `%LOCALAPPDATA%\Programs\CoolRun`，**不弹 UAC**（`RequestExecutionLevel user`）；
装开始菜单快捷方式、控制面板卸载项；卸载时清掉开机自启的注册表值，用户数据默认保留并单独询问。

### 3. CI（推荐给正式发布）

`.github/workflows/windows-release.yml`：推 `v*` 标签即在 `windows-latest` 上出安装包并挂到 Release。
本机装不上 NSIS 时走这条。

## 打包前自检

页面是懒加载的，正常启动只构造「今天」一页，其余页面的 XAML 写错要等用户点到才炸。所以有冒烟模式：

```bash
COOLRUN_SMOKE=1 dotnet run
# SMOKE ok   Today / Monitor / Gold / Notes / Clipboard / Settings
# SMOKE RESULT: PASS
```

它把每个页面和设置窗口都构造一遍再退出，退出码非 0 表示有页面挂了。
`build-windows.ps1` 会先跑这一步，失败就不出安装包。

## 数据

全部落在 `%APPDATA%\CoolRun`（macOS/Linux 上是 `~/.config/CoolRun`），只在本机，不上传：

| 文件 | 内容 |
|---|---|
| `settings.json` | 设置 |
| `notes.json` | 备忘录与分组 |
| `clipboard.json` | 剪贴板历史 |

写文件走「先写 `.tmp` 再替换」，损坏的 JSON 会改名成 `.corrupt-<时间戳>` 留证并重建，不会静默丢数据。

## 目录结构

```
Core/          AppPaths（数据目录）、JsonStore（原子读写）、AppTheme.axaml（配色与样式）、SmokeRunner
Services/      AppSettings、GoldService、TechnicalIndicators、SystemSampler、NotesStore、ClipboardStore、StartupRegistrar
Modules/       Today / Monitor / Gold / Notes / Clipboard，每个模块一对 .axaml(.cs)
Controls/      PriceChart（自绘走势图）、GroupNameDialog
Settings/      SettingsWindow
installer/     CoolRun.nsi、build-windows.ps1、build-unix.sh
```

模块在左侧 48px 导航栏里按 `ModuleKind` 顺序排列，可见性由设置里的 `visible_tabs` 决定；
页面懒加载进 `Dictionary<ModuleKind, Control>`，定时器只在面板可见且停在对应模块时才跑。

## 自动更新

设置页「关于」里填一个更新源地址，程序就能自己查版本、下载安装包、静默覆盖安装。

更新源就是一段 JSON：

```json
{ "version": "0.2.0", "url": "https://example.com/CoolRun-Setup-0.2.0.exe", "notes": "修了什么" }
```

- 留空 = 完全不联网。不填的人不会被偷偷检查版本。
- 版本号跟安装包比对，只有更高才提示。
- 点「安装」后下载到 `%TEMP%\CoolRun-Update`，用 NSIS 的 `/S` 静默装，然后应用自己退出。
  安装脚本的 `.onInit` 会读旧安装路径，覆盖安装不会留两份。
- 更新源放哪都行：GitHub Releases 的 asset、对象存储、自己的静态站点。

没引入 Velopack：它在 macOS 上打不了 Windows 包（vpk 按当前平台判定目标，
报 `not a mach-o executable`），而自更新这块逻辑本身只有一百多行。

## 已知缺口

- **代码签名**：安装包未签名，Windows 首次运行会提示「已保护你的电脑」→ 更多信息 → 仍要运行。
  消除提示需要代码签名证书（OV/EV），在 `installer/build-windows.ps1` 里接 `signtool` 即可，
  证书是外部采购项，代码这边没别的障碍。
- **温度覆盖率**：走的是 WMI 的 `MSAcpi_ThermalZoneTemperature`，笔记本大多能读，
  一部分台式机主板不实现这个 WMI 类，那就显示空。要全覆盖得用 LibreHardwareMonitor，
  那需要装内核驱动 = 要管理员权限，而 CoolRun 是 user 级安装，所以没走。
- **风扇转速**：同样需要内核驱动，未做。
- **本地化**：界面文案目前只有中文。`AppSettings.Language` 字段已留好，en 文案尚未接入。

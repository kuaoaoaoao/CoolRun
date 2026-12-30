# CoolRun Android 方案

> 文档状态：方案稿 v1 · 2026-12-30
> 范围：在现有 macOS / iOS / watchOS / Windows / Linux 基础上增加 Android 版。
> 技术路线：**Kotlin + Jetpack Compose**，在仓库内新增独立 Gradle 工程 `coolrun-android/`。
> 首期定位：触屏优先的本地优先 App，复用同一套 JSON 数据契约与测试夹具，不强行复刻桌面端专属能力。

## 1. 目标与原则

- **同一产品、多端形态**：Android 做适合手机的独立 App，不把 macOS 菜单栏、桌宠、Shelf、进程监控直接搬过来。
- **本地优先**：数据默认只存在本机；跨端同步通过便携备份（JSON）完成，不强制账号。
- **能力按平台裁剪**：只做 Android 上合规、稳定、有意义的能力。
- **契约共享**：笔记、剪切板、日历、便携备份的 JSON 结构以 `docs/schema/` 为准，测试数据来自 `tests/fixtures/`。
- **渐进实现**：先搭好可编译、可测试的 Gradle 多模块骨架，再逐模块补齐功能。

## 2. 技术选型

| 维度 | 选择 | 说明 |
| --- | --- | --- |
| 语言 | Kotlin | Android 官方首选语言，与 Swift / C# 端通过 schema 对齐 |
| UI | Jetpack Compose + Material 3 | 声明式 UI，适合快速搭建多页面触屏界面 |
| 工程 | Gradle Kotlin DSL + Version Catalog | Android Studio 直接打开 `coolrun-android/` |
| 序列化 | kotlinx.serialization | 直接对齐 `docs/schema/*.json` |
| 本地存储 | 应用内部 JSON 文件 + SharedPreferences | 与 macOS / Avalonia 的文件格式互通 |
| 网络 | `HttpURLConnection`（核心层）+ 协程 | 首期不引入额外网络框架 |
| 语音 | Android `TextToSpeech` | 英语单词发音 |
| 密钥 | Android Keystore AES-GCM | API Key 不明文落盘、不进备份 |
| 测试 | JUnit 4 + 共享 fixtures | `:core` 为纯 JVM 模块，可在无 Android SDK 环境下测试 |

### 2.1 为什么不选其他方案

- **Avalonia Android**：现有 `coolrun-avalonia` 大量依赖托盘、窗口、剪贴板轮询、进程采样等桌面能力，移动端 UI 仍要重写；Avalonia 在 Android 上的系统集成和生态不如原生。
- **Flutter / React Native**：需要重写全部 UI，且现有 Swift / C# 代码无法复用，插件质量参差。
- **Kotlin Multiplatform**：可作为未来方向，但当前 iOS 已基于 SwiftUI + `CoolRunCore`，立即迁移成本高；Android 首期先按 KMP 友好的模块边界组织 `:core`。

## 3. 工程结构

```text
coolrun-android/
├── settings.gradle.kts
├── build.gradle.kts
├── gradle/libs.versions.toml
├── core/                              # 纯 Kotlin/JVM，可独立测试
│   └── src/main/kotlin/com/coolrun/core/
│       ├── model/                     # 对齐 docs/schema 的数据模型
│       ├── data/                      # 原子 JSON 文件存储与仓库
│       ├── domain/                    # 剪切板规则、金价指标、英语进度
│       ├── network/                   # 金价行情客户端
│       └── backup/                    # 便携备份编解码
└── app/                               # Android App（Compose）
    └── src/main/
        ├── AndroidManifest.xml
        ├── res/values*/strings.xml    # 四语言资源
        └── java/com/coolrun/android/  # Activity、状态、页面、平台适配
```

## 4. 首期功能范围

| 模块 | Android 首期 | 说明 |
| --- | --- | --- |
| Today | 支持 | 金价、下一个倒数日、英语进度、笔记/剪切板数量摘要 |
| Gold | 支持 | 实时金价（京东金融主源 + 旧接口回退）、涨跌信息、手动刷新 |
| Calendar | 支持 | 倒数日、生日列表；新增倒数日；公历日期计算 |
| English | 支持 | 内置示例词库、TTS 发音、已掌握/收藏进度 |
| Notes | 支持 | 新建、置顶、删除、分组数据模型 |
| Clipboard | 支持 | 手动读取剪贴板、接收系统分享文字/图片、置顶、删除、条数与媒体保留策略 |
| AI Assistant | 基础支持 | OpenAI 兼容 Chat Completions；API Key 使用 Android Keystore 加密 |
| Settings | 支持 | 剪切板条数/保留天数、AI 配置、便携备份导出/导入、版本信息 |
| Widget | 后续 | Glance 小组件作为下一阶段 |
| Monitor / Diagnostics | 不做 | 受 Android 权限与 Play 审核限制，留在桌面端 |

### 4.1 Android 平台限制

- **剪贴板**：Android 10+ 禁止后台读取剪贴板；CoolRun 只在用户前台点击“读取剪贴板”或通过系统分享 Intent 时接收内容。
- **文件**：分享的图片会复制到应用私有目录 `clipboard_images/`；不保存其他 App 的任意路径。
- **后台**：首期不做常驻通知、后台轮询或开机自启。
- **密钥**：API Key 使用 Android Keystore 加密后存储，不进入 `SharedPreferences` 明文，也不写入便携备份。

## 5. 数据契约

继续使用仓库现有 schema，Android 作为新的 `sourcePlatform = "android"` 来源：

- `docs/schema/notes.schema.json`
- `docs/schema/clipboard-history.schema.json`
- `docs/schema/calendar.schema.json`
- `docs/schema/portable-backup.schema.json`

`coolrun-android/core` 的测试直接读取 `tests/fixtures/`，保证与 macOS / Avalonia 端对同一份夹具的解码结果一致。

## 6. 里程碑

### Phase A：工程骨架与共享核心（当前）
- 建立 Gradle 多模块工程（`:core` + `:app`）。
- 落地模型、JSON 原子存储、剪切板规则、金价指标/行情客户端、英语进度、便携备份。
- `:core` 单元测试与 fixtures 契约测试通过。

### Phase B：首期页面
- Today / Gold / Calendar / English / Notes / Clipboard / AI / Settings 页面。
- 手动剪贴板读取与系统分享文字/图片接入。
- 便携备份导出/导入。

### Phase C：系统集成
- Glance Today 小组件。
- 通知提醒（倒数日 / 学习打卡）。
- 更完整的农历生日与节气展示。

### Phase D：发布准备
- 签名、混淆规则、Play 商店资料、隐私说明。
- GitHub Actions 增加 Android 构建与 `:core` 测试任务。

## 7. 验证方式

```bash
cd coolrun-android
./gradlew :core:test
./gradlew :app:assembleDebug
```

当前仓库环境若未安装 Android SDK，可先运行 `:core:test` 验证业务逻辑与契约；安装 Android SDK 后执行 `:app:assembleDebug`。

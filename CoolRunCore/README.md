# CoolRunCore

CoolRun Apple 三端（macOS / iOS / watchOS）共享的纯逻辑 Swift Package。

## 当前包含

- `Gold/TechnicalIndicators.swift`：SMA / EMA / RSI / MACD / 布林带 / 波动率 / 支撑压力等纯计算。
- `Calendar/LunarCalendar.swift`：公历转农历、农历转公历、节气与节日。
- `Calendar/Birthday.swift`、`Calendar/CountdownEvent.swift`：生日与倒数日模型及日期计算。
- `Clipboard/ClipboardModels.swift`：剪切板条目、图片/文件类型、去重键、历史档案。
- `Clipboard/ClipClassifier.swift`：本地文本分类（链接 / 命令 / 代码 / 数字 / 长文 / 图片 / 文件）。
- `Clipboard/ClipboardRetention.swift`：条数上限、截断、去重保留、媒体过期规则。
- `Notes/NotesStore.swift`：备忘录分组、笔记 CRUD、搜索、固定与备份合并。
- `Gold/GoldPriceRecord.swift`、`Gold/GoldTradeRecord.swift`：金价历史与交易流水模型。
- `Networking/NetworkRetry.swift`、`Gold/GoldPriceService.swift`：带指数退避的网络重试与京东/浙商金价行情客户端。
- `Gold/GoldAnalysisModels.swift`、`Gold/GoldTechnicalSnapshot.swift`、`Gold/GoldAnalysisEngine.swift`：K 线/技术快照/交易信号模型与统计、信号生成。
- `Gold/GoldMarketModels.swift`、`Gold/GoldPriceModels.swift`、`Gold/GoldGlobalSnapshot.swift`：远程价格点、区间、多源报价、行情与全球快照模型。
- `Gold/GoldDailyCloseNormalizer.swift`、`Gold/GoldWeeklyForecastEngine.swift`、`Gold/GoldWeeklyForecastBacktester.swift`：日线标准化、周预测确定性引擎与走步回测。
- `Gold/GoldWeeklyForecastModels.swift`、`Gold/GoldWeeklyForecastRecord.swift`：一周预测、回测摘要、持久化记录与复盘汇总。
- `Gold/GoldPredictionLearningRecord.swift`、`Gold/GoldStrategyCalibration.swift`：预测学习记录、校准与策略版本。
- `Backup/DataArchive.swift`：macOS 旧备份归档（v4）与设置/英语进度数据结构。
- `Assistant/LLMProviderKind.swift`：AI Provider 类型与默认端点/模型。
- `Agent/AgentMessage.swift`：`JSONValue`、角色、工具调用与统一消息模型。
- `Agent/ToolTypes.swift`：工具权限、审批结果、工具描述与 JSON Schema 辅助。
- `Agent/AgentConfiguration.swift`：接入协议枚举、运行配置与本地化错误模型。
- `Agent/AgentWire.swift`：四种协议（OpenAI Chat / Responses、Anthropic、Ollama）的请求组装与 SSE 解析。
- `Localization/AppLanguage.swift`、`Localization/LocalizedString.swift`：四语言枚举与全量本地化字典（App 启动时同步默认语言）。
- `English/EnglishLearningModels.swift`、`English/EnglishProgressStore.swift`：英语学习模型、掌握度/收藏/复习进度与持久化。
- `Storage/GoldDataStorage.swift`：Application Support 数据目录与文件路径。
- `Sync/WatchSnapshot.swift`：iPhone ↔ Apple Watch 精简同步快照（金价、倒数日、生日、笔记、英语进度）。
- `Sync/WidgetSnapshot.swift`：iOS Widget / watchOS 表盘复杂功能共享的 App Group 摘要存储。
- `Sync/SharedInboxStore.swift`：iOS 分享扩展写入、主 App 消费的 App Group 收件箱。
- `English/EnglishSampleCatalog.swift`：iOS / watchOS 离线内置示例词库。

## 约束

- 只依赖 Foundation，不引入 AppKit / SwiftUI / IOKit，保证 iOS / watchOS 可编译。
- 平台能力（剪切板读写、通知、密钥、系统采样、菜单栏）留在各端 App 层，通过协议或注入实现。
- 修改规则时同步更新 `docs/schema/` 与 `tests/fixtures/`，并让 macOS 与 Avalonia 端都跑夹具测试。

## 测试

```bash
swift test --package-path CoolRunCore
```

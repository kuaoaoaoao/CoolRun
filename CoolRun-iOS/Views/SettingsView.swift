import CoolRunCore
import SwiftUI
import UniformTypeIdentifiers

struct BackupDocument: FileDocument {
    static var readableContentTypes: [UTType] { [.json] }
    var data: Data

    init(data: Data) {
        self.data = data
    }

    init(configuration: ReadConfiguration) throws {
        data = configuration.file.regularFileContents ?? Data()
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: data)
    }
}

struct SettingsView: View {
    @EnvironmentObject private var settings: IOSSettings
    @State private var calendar = IOSCalendarStore.shared
    @State private var gold = IOSGoldStore.shared
    @State private var notes = NotesStore.shared
    @ObservedObject private var english = EnglishProgressStore.shared

    @ObservedObject private var watchBridge = WatchSyncBridge.shared
    @State private var exportDocument: BackupDocument?
    @State private var isExporting = false
    @State private var isImporting = false
    @State private var statusMessage: String?

    private var lang: AppLanguage { settings.language }

    var body: some View {
        NavigationStack {
            Form {
                languageSection
                agentSection
                dataSection
                watchSection
                backupSection
                aboutSection
            }
            .navigationTitle(lang.t("Settings", "设置", "設定", "설정"))
            .fileExporter(
                isPresented: $isExporting,
                document: exportDocument,
                contentType: .json,
                defaultFilename: "CoolRun-Backup"
            ) { result in
                switch result {
                case .success:
                    statusMessage = lang.t("Backup exported", "备份已导出", "バックアップを書き出しました", "백업을 내보냈습니다")
                case .failure(let error):
                    statusMessage = error.localizedDescription
                }
            }
            .fileImporter(isPresented: $isImporting, allowedContentTypes: [.json]) { result in
                importBackup(result)
            }
        }
    }

    private var languageSection: some View {
        Section(lang.t("Language", "语言", "言語", "언어")) {
            Picker(lang.t("Interface language", "界面语言", "表示言語", "인터페이스 언어"), selection: $settings.language) {
                ForEach(AppLanguage.allCases) { language in
                    Text(language.displayName).tag(language)
                }
            }
        }
    }

    private var agentSection: some View {
        Section {
            Picker(lang.t("Protocol", "接入协议", "プロトコル", "프로토콜"), selection: $settings.agentProtocol) {
                ForEach(AgentWireProtocol.allCases) { kind in
                    Text(kind.displayName).tag(kind)
                }
            }
            TextField(lang.t("Base URL", "接口地址", "ベース URL", "기본 URL"), text: $settings.agentBaseURL)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .keyboardType(.URL)
            TextField(lang.t("Model", "模型", "モデル", "모델"), text: $settings.agentModel)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
            if settings.agentProtocol.requiresAPIKey {
                SecureField(lang.t("API Key", "API Key", "API キー", "API 키"), text: $settings.agentAPIKey)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
            }
            Button(lang.t("Reset to defaults", "恢复默认", "デフォルトに戻す", "기본값으로 재설정")) {
                settings.agentBaseURL = settings.agentProtocol.defaultBaseURL
                settings.agentModel = settings.agentProtocol.defaultModel
            }
        } header: {
            Text(lang.t("AI Assistant", "AI 助手", "AI アシスタント", "AI 도우미"))
        } footer: {
            Text(settings.agentProtocol.subtitle(lang) + " · " + lang.t("API key is stored in the system Keychain.", "API Key 保存在系统钥匙串中。", "API キーはシステムのキーチェーンに保存されます。", "API 키는 시스템 키체인에 저장됩니다."))
        }
    }

    private var dataSection: some View {
        Section(lang.t("Data", "数据", "データ", "데이터")) {
            Picker(lang.t("Gold history limit", "金价历史上限", "金価格履歴の上限", "금 시세 기록 상한"), selection: $settings.goldHistoryLimit) {
                ForEach([200, 500, 1000, 2000, 5000], id: \.self) { limit in
                    Text("\(limit)").tag(limit)
                }
            }
            Picker(lang.t("Clipboard history limit", "剪切板保存条数", "クリップボード保存件数", "클립보드 저장 개수"), selection: $settings.clipboardHistoryLimit) {
                ForEach(ClipboardLimits.historyLimitOptions, id: \.self) { limit in
                    Text("\(limit)").tag(limit)
                }
            }
            Picker(lang.t("Clipboard media retention", "剪切板媒体保留", "メディア保持期間", "미디어 보관 기간"), selection: $settings.clipboardMediaRetentionDays) {
                ForEach(ClipboardLimits.mediaRetentionOptions, id: \.self) { days in
                    Text(days == 0 ? lang.t("Never", "永不清理", "自動削除しない", "자동 삭제 안 함") : lang.t("\(days) days", "\(days) 天", "\(days)日", "\(days)일")).tag(days)
                }
            }
        }
    }

    private var watchSection: some View {
        Section {
            LabeledContent(lang.t("Paired", "已配对", "ペアリング済み", "페어링됨"), value: watchBridge.isPaired ? lang.t("Yes", "是", "はい", "예") : lang.t("No", "否", "いいえ", "아니요"))
            LabeledContent(lang.t("Watch app", "手表 App", "ウォッチ App", "워치 앱"), value: watchBridge.isWatchAppInstalled ? lang.t("Installed", "已安装", "インストール済み", "설치됨") : lang.t("Not installed", "未安装", "未インストール", "미설치"))
            Button {
                watchBridge.sendSnapshot()
            } label: {
                Label(lang.t("Sync with Apple Watch", "同步到 Apple Watch", "Apple Watch と同期", "Apple Watch와 동기화"), systemImage: "applewatch.radiowaves.left.and.right")
            }
            if let lastSyncAt = watchBridge.lastSyncAt {
                Text(lastSyncAt.formatted(date: .omitted, time: .shortened))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            if let error = watchBridge.lastError {
                Text(error).font(.caption).foregroundStyle(.red)
            }
        } header: {
            Text("Apple Watch")
        }
    }

    private var backupSection: some View {
        Section {
            Button {
                exportBackup()
            } label: {
                Label(lang.t("Export backup", "导出备份", "バックアップを書き出す", "백업 내보내기"), systemImage: "square.and.arrow.up")
            }
            Button {
                isImporting = true
            } label: {
                Label(lang.t("Import backup", "导入备份", "バックアップを読み込む", "백업 가져오기"), systemImage: "square.and.arrow.down")
            }
            if let statusMessage {
                Text(statusMessage)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        } header: {
            Text(lang.t("Backup", "备份", "バックアップ", "백업"))
        } footer: {
            Text(lang.t("Backup includes notes, calendar events, English progress and gold price history.", "备份包含备忘录、日历事件、英语进度和金价历史。", "バックアップにはメモ、カレンダー、英語学習の進捗、金価格履歴が含まれます。", "백업에는 메모, 캘린더, 영어 학습 진행률, 금 시세 기록이 포함됩니다."))
        }
    }

    private var aboutSection: some View {
        Section(lang.t("About", "关于", "このアプリについて", "정보")) {
            LabeledContent(lang.t("Version", "版本", "バージョン", "버전"), value: "4.3.0")
            Text(lang.t("All data stays on this device by default.", "所有数据默认只保存在本机。", "データは既定でこの端末にのみ保存されます。", "모든 데이터는 기본적으로 이 기기에만 저장됩니다."))
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }

    private func exportBackup() {
        let archive = DataArchive(
            version: 4,
            exportedAt: Date(),
            appVersion: "4.3.0",
            birthdays: calendar.birthdays,
            countdownEvents: calendar.countdowns,
            englishProgress: english.backupData,
            goldPriceRecords: gold.records,
            goldPredictionLearningRecords: [],
            goldTrades: nil,
            appSettings: nil,
            goldWeeklyForecastRecords: nil,
            notesArchive: notes.backupArchive
        )
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        guard let data = try? encoder.encode(archive) else {
            statusMessage = lang.t("Failed to build backup", "生成备份失败", "バックアップの作成に失敗しました", "백업 생성 실패")
            return
        }
        exportDocument = BackupDocument(data: data)
        isExporting = true
    }

    private func importBackup(_ result: Result<URL, Error>) {
        do {
            let url = try result.get()
            let secured = url.startAccessingSecurityScopedResource()
            defer { if secured { url.stopAccessingSecurityScopedResource() } }
            let data = try Data(contentsOf: url)
            let decoder = JSONDecoder()
            decoder.dateDecodingStrategy = .iso8601
            let archive = try decoder.decode(DataArchive.self, from: data)
            if let notesArchive = archive.notesArchive {
                try notes.mergeBackup(notesArchive)
            }
            calendar.mergeBackup(birthdays: archive.birthdays, countdowns: archive.countdownEvents ?? [])
            if let progress = archive.englishProgress {
                english.mergeBackup(progress)
            }
            gold.mergeBackup(archive.goldPriceRecords)
            if let settingsData = archive.appSettings,
               let importedLanguage = AppLanguage(rawValue: settingsData.language) {
                settings.language = importedLanguage
            }
            statusMessage = lang.t("Backup imported", "备份已导入", "バックアップを読み込みました", "백업을 가져왔습니다")
        } catch {
            statusMessage = lang.t("Import failed: ", "导入失败：", "読み込み失敗：", "가져오기 실패: ") + error.localizedDescription
        }
    }
}

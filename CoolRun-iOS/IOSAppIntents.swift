import AppIntents
import CoolRunCore
import Foundation

struct QueryGoldPriceIntent: AppIntent {
    static var title: LocalizedStringResource = "Query Gold Price"
    static var description = IntentDescription("Fetch the latest Chinese gold price.")

    func perform() async throws -> some IntentResult & ProvidesDialog {
        let quote = try await GoldPriceService().fetchCNYPerGram()
        let lang = LocalizationDefaults.currentLanguage
        let price = String(format: "%.2f", quote.cnyPerGram)
        let change: String
        if let amount = quote.changeAmount, let rate = quote.changeRatePercent {
            change = String(format: " (%+.2f, %+.2f%%)", amount, rate)
        } else {
            change = ""
        }
        return .result(dialog: IntentDialog(stringLiteral: "\(price) \(lang.t("CNY/g", "元/克", "元/g", "위안/g"))\(change) · \(quote.source)"))
    }
}

struct AddNoteIntent: AppIntent {
    static var title: LocalizedStringResource = "Quick Note"
    static var description = IntentDescription("Save a quick note to CoolRun.")

    @Parameter(title: "Content")
    var text: String

    static var parameterSummary: some ParameterSummary {
        Summary("Save \(\.$text) as a note")
    }

    func perform() async throws -> some IntentResult & ProvidesDialog {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        let message: String = await MainActor.run {
            let lang = LocalizationDefaults.currentLanguage
            guard !trimmed.isEmpty else {
                return lang.t(
                    "Note content is empty",
                    "笔记内容为空",
                    "メモの内容が空です",
                    "메모 내용이 비어 있습니다"
                )
            }
            _ = NotesStore.shared.saveNote(title: "", body: trimmed, groupID: nil)
            WatchSyncBridge.shared.sendSnapshot()
            return lang.t(
                "Note saved",
                "笔记已保存",
                "メモを保存しました",
                "메모를 저장했습니다"
            )
        }
        return .result(dialog: IntentDialog(stringLiteral: message))
    }
}

struct NextCountdownIntent: AppIntent {
    static var title: LocalizedStringResource = "Next Countdown"
    static var description = IntentDescription("Show the next countdown event.")

    func perform() async throws -> some IntentResult & ProvidesDialog {
        let message: String = await MainActor.run {
            let lang = LocalizationDefaults.currentLanguage
            guard let next = IOSCalendarStore.shared.upcomingCountdowns().first else {
                return lang.t(
                    "No countdown events yet",
                    "还没有倒数日",
                    "カウントダウンはまだありません",
                    "아직 디데이가 없습니다"
                )
            }
            let days = next.2 == 0
                ? lang.t("Today", "今天", "今日", "오늘")
                : lang.t("\(next.2) days left", "还有 \(next.2) 天", "あと \(next.2) 日", "\(next.2)일 남음")
            return "\(next.0.name) · \(days)"
        }
        return .result(dialog: IntentDialog(stringLiteral: message))
    }
}

struct EnglishWordIntent: AppIntent {
    static var title: LocalizedStringResource = "English Word"
    static var description = IntentDescription("Show a word from the built-in vocabulary.")

    func perform() async throws -> some IntentResult & ProvidesDialog {
        let word = EnglishSampleCatalog.items.randomElement() ?? EnglishSampleCatalog.items[0]
        return .result(dialog: IntentDialog(stringLiteral: "\(word.title) — \(word.translation)"))
    }
}

struct CoolRunShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: QueryGoldPriceIntent(),
            phrases: [
                "Query gold price in \(.applicationName)",
                "在 \(.applicationName) 查金价",
            ],
            shortTitle: "Gold Price",
            systemImageName: "chart.line.uptrend.xyaxis"
        )
        AppShortcut(
            intent: AddNoteIntent(),
            phrases: [
                "Add a note in \(.applicationName)",
                "在 \(.applicationName) 记笔记",
            ],
            shortTitle: "Quick Note",
            systemImageName: "note.text"
        )
        AppShortcut(
            intent: NextCountdownIntent(),
            phrases: [
                "Next countdown in \(.applicationName)",
                "在 \(.applicationName) 看倒数日",
            ],
            shortTitle: "Next Countdown",
            systemImageName: "timer"
        )
        AppShortcut(
            intent: EnglishWordIntent(),
            phrases: [
                "Learn a word in \(.applicationName)",
                "在 \(.applicationName) 背单词",
            ],
            shortTitle: "English Word",
            systemImageName: "character.book.closed"
        )
    }
}

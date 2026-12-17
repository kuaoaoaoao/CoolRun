import CoolRunCore
import SwiftUI

struct RootView: View {
    @EnvironmentObject private var settings: IOSSettings
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        TabView {
            TodayView()
                .tabItem { Label(settings.language.t("Today", "今日", "今日", "오늘"), systemImage: "sun.max") }
            GoldView()
                .tabItem { Label(settings.language.t("Gold", "金价", "金価格", "금 시세"), systemImage: "chart.line.uptrend.xyaxis") }
            CalendarView()
                .tabItem { Label(settings.language.t("Calendar", "日历", "カレンダー", "캘린더"), systemImage: "calendar") }
            EnglishView()
                .tabItem { Label(settings.language.t("English", "英语", "英語", "영어"), systemImage: "character.book.closed") }
            NotesView()
                .tabItem { Label(settings.language.t("Notes", "备忘录", "メモ", "메모"), systemImage: "note.text") }
            AssistantView()
                .tabItem { Label(settings.language.t("AI", "AI 助手", "AI", "AI"), systemImage: "sparkles") }
            SettingsView()
                .tabItem { Label(settings.language.t("Settings", "设置", "設定", "설정"), systemImage: "gearshape") }
        }
        .tint(IOSTheme.accent)
        .onChange(of: scenePhase) { _, phase in
            if phase == .active {
                IOSClipboardStore.shared.drainSharedInbox()
                WatchSyncBridge.shared.sendSnapshot()
            }
        }
        .task {
            IOSClipboardStore.shared.drainSharedInbox()
            WatchSyncBridge.shared.sendSnapshot()
        }
    }
}

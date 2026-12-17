import CoolRunCore
import SwiftUI

struct WatchCalendarView: View {
    @EnvironmentObject private var settings: WatchSettings
    @StateObject private var session = WatchSessionManager.shared
    private var lang: AppLanguage { settings.language }

    var body: some View {
        NavigationStack {
            List {
                let upcoming = session.snapshot.countdowns.compactMap { event -> (CountdownEvent, Int)? in
                    guard let days = event.daysRemaining() else { return nil }
                    return (event, days)
                }.sorted { $0.1 < $1.1 }
                Section(lang.t("Countdowns", "倒数日", "カウントダウン", "디데이")) {
                    if upcoming.isEmpty {
                        Text(lang.t("No events", "暂无事件", "予定なし", "일정 없음"))
                            .foregroundStyle(.secondary)
                    } else {
                        ForEach(upcoming, id: \.0.id) { event, days in
                            HStack {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(event.name).font(.headline)
                                    if let date = event.nextOccurrence() {
                                        Text(date.formatted(.dateTime.month().day().locale(lang.locale)))
                                            .font(.caption2)
                                            .foregroundStyle(.secondary)
                                    }
                                }
                                Spacer()
                                Text(days == 0 ? lang.t("Today", "今天", "今日", "오늘") : "\(days)")
                                    .font(.headline)
                                    .foregroundStyle(.orange)
                            }
                        }
                    }
                }
                Section(lang.t("Birthdays", "生日", "誕生日", "생일")) {
                    if session.snapshot.birthdays.isEmpty {
                        Text(lang.t("No birthdays", "暂无生日", "誕生日なし", "생일 없음"))
                            .foregroundStyle(.secondary)
                    } else {
                        ForEach(session.snapshot.birthdays) { birthday in
                            VStack(alignment: .leading, spacing: 2) {
                                Text(birthday.name).font(.headline)
                                Text(birthday.lunarDateString)
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                }
            }
            .navigationTitle(lang.t("Calendar", "日历", "カレンダー", "캘린더"))
        }
    }
}

import CoolRunCore
import SwiftUI

struct WatchCalendarView: View {
    @EnvironmentObject private var settings: WatchSettings
    @EnvironmentObject private var session: WatchSessionManager
    private var lang: AppLanguage { settings.language }

    var body: some View {
        List {
            let upcoming = CountdownEvent.upcoming(from: session.snapshot.countdowns)
            Section(lang.t("Countdowns", "倒数日", "カウントダウン", "디데이")) {
                if upcoming.isEmpty {
                    Text(lang.t("No events", "暂无事件", "予定なし", "일정 없음"))
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(upcoming, id: \.event.id) { item in
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(item.event.name).font(.headline)
                                Text(item.date.formatted(.dateTime.month().day().locale(lang.locale)))
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                            Text(item.days == 0 ? lang.t("Today", "今天", "今日", "오늘") : "\(item.days)")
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

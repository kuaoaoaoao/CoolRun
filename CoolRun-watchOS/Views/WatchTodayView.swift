import CoolRunCore
import SwiftUI

struct WatchTodayView: View {
    @EnvironmentObject private var settings: WatchSettings
    @StateObject private var session = WatchSessionManager.shared
    @ObservedObject private var english = EnglishProgressStore.shared
    private var lang: AppLanguage { settings.language }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 8) {
                    goldCard
                    countdownCard
                    englishCard
                    languagePicker
                }
            }
            .navigationTitle(lang.t("Today", "今日", "今日", "오늘"))
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        Task { await session.refreshGold() }
                    } label: {
                        Image(systemName: "arrow.clockwise")
                    }
                }
            }
        }
    }

    private var goldCard: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(lang.t("Gold", "金价", "金価格", "금 시세"))
                .font(.caption)
                .foregroundStyle(.secondary)
            if let quote = session.snapshot.goldQuote {
                Text(quote.cnyPerGram, format: .number.precision(.fractionLength(2)))
                    .font(.system(size: 28, weight: .bold, design: .rounded))
                    .monospacedDigit()
                if let change = quote.changeAmount {
                    Text("\(change >= 0 ? "+" : "")\(change.formatted(.number.precision(.fractionLength(2)))) (\(quote.changeRatePercent ?? 0, specifier: "%.2f")%)")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(change >= 0 ? Color.red : Color.green)
                }
            } else if let record = session.snapshot.goldRecords.last {
                Text(record.price, format: .number.precision(.fractionLength(2)))
                    .font(.system(size: 28, weight: .bold, design: .rounded))
            } else {
                Text(lang.t("Tap refresh", "点击刷新", "更新をタップ", "새로고침"))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            if let error = session.lastError {
                Text(error).font(.caption2).foregroundStyle(.red).lineLimit(2)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(10)
        .background(Color.secondary.opacity(0.12), in: RoundedRectangle(cornerRadius: 12))
    }

    private var countdownCard: some View {
        let upcoming = session.snapshot.countdowns.compactMap { event -> (CountdownEvent, Int)? in
            guard let days = event.daysRemaining() else { return nil }
            return (event, days)
        }.sorted { $0.1 < $1.1 }.first
        return VStack(alignment: .leading, spacing: 4) {
            Text(lang.t("Next countdown", "下一个倒数日", "次のカウントダウン", "다음 디데이"))
                .font(.caption)
                .foregroundStyle(.secondary)
            if let upcoming {
                Text(upcoming.0.name).font(.headline).lineLimit(1)
                Text(upcoming.1 == 0 ? lang.t("Today", "今天", "今日", "오늘") : lang.t("\(upcoming.1)d", "\(upcoming.1) 天", "\(upcoming.1)日", "\(upcoming.1)일"))
                    .font(.title3.bold())
                    .foregroundStyle(.orange)
            } else {
                Text(lang.t("No events", "暂无事件", "予定なし", "일정 없음"))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(10)
        .background(Color.secondary.opacity(0.12), in: RoundedRectangle(cornerRadius: 12))
    }

    private var englishCard: some View {
        let summary = english.summary(dailyTarget: 10)
        return VStack(alignment: .leading, spacing: 4) {
            Text(lang.t("English", "英语学习", "英語学習", "영어 학습"))
                .font(.caption)
                .foregroundStyle(.secondary)
            HStack {
                Text("\(summary.learnedCount)/\(summary.dailyTarget)")
                    .font(.headline)
                Spacer()
                Text(lang.t("Streak \(summary.streak)d", "连续 \(summary.streak) 天", "連続 \(summary.streak)日", "연속 \(summary.streak)일"))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(10)
        .background(Color.secondary.opacity(0.12), in: RoundedRectangle(cornerRadius: 12))
    }

    private var languagePicker: some View {
        Button {
            let all = AppLanguage.allCases
            if let index = all.firstIndex(of: settings.language) {
                settings.language = all[(index + 1) % all.count]
            }
        } label: {
            Label(lang.displayName, systemImage: "globe")
                .font(.caption)
        }
        .buttonStyle(.plain)
    }
}

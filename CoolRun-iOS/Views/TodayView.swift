import CoolRunCore
import SwiftUI

struct TodayView: View {
    @EnvironmentObject private var settings: IOSSettings
    @State private var gold = IOSGoldStore.shared
    @State private var calendar = IOSCalendarStore.shared
    @State private var notes = NotesStore.shared
    @State private var clipboard = IOSClipboardStore.shared
    @ObservedObject private var english = EnglishProgressStore.shared
    @Environment(\.colorScheme) private var colorScheme

    private var lang: AppLanguage { settings.language }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 12) {
                    header
                    goldCard
                    NavigationLink {
                        CalendarView()
                    } label: {
                        countdownCard
                    }
                    .buttonStyle(.plain)
                    NavigationLink {
                        EnglishView()
                    } label: {
                        englishCard
                    }
                    .buttonStyle(.plain)
                    notesCard
                    NavigationLink {
                        IOSClipboardView()
                    } label: {
                        HStack {
                            Label(lang.t("Clipboard", "剪切板", "クリップボード", "클립보드"), systemImage: "doc.on.clipboard")
                                .font(.headline)
                            Spacer()
                            if !clipboard.entries.isEmpty {
                                Text("\(clipboard.entries.count)")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                            Image(systemName: "chevron.right")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        .iosCard(colorScheme)
                    }
                    .buttonStyle(.plain)
                }
                .padding()
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle(lang.t("Today", "今日", "今日", "오늘"))
            .refreshable { await gold.refresh() }
            .task {
                if gold.quote == nil { await gold.refresh() }
            }
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(Date().formatted(.dateTime.month().day().weekday(.wide).locale(lang.locale)))
                .font(.title2.bold())
            let lunar = LunarCalendar.convertSolarToLunar(date: Date())
            Text("\(lunar.monthChinese)\(lunar.dayChinese) · \(lunar.yearChinese)\(lunar.zodiac)")
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var goldCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Label(lang.t("Gold price", "金价", "金価格", "금 시세"), systemImage: "chart.line.uptrend.xyaxis")
                    .font(.headline)
                Spacer()
                if gold.isLoading { ProgressView() }
            }
            if let quote = gold.quote {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text(quote.cnyPerGram, format: .number.precision(.fractionLength(2)))
                        .font(.system(size: 30, weight: .bold, design: .rounded))
                        .monospacedDigit()
                    Text(lang.t("CNY/g", "元/克", "元/g", "위안/g"))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                if let change = quote.changeAmount {
                    let amountText = "\(change >= 0 ? "+" : "")\(change.formatted(.number.precision(.fractionLength(2))))"
                    let rateText = quote.changeRatePercent.map { pct in
                        " (\(pct >= 0 ? "+" : "")\(pct.formatted(.number.precision(.fractionLength(2))))%)"
                    } ?? ""
                    Text(amountText + rateText)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(IOSTheme.marketColor(for: change))
                }
                Text("\(quote.source) · \(quote.updatedAt.formatted(date: .omitted, time: .shortened))")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            } else if let record = gold.records.last {
                Text(record.price, format: .number.precision(.fractionLength(2)))
                    .font(.system(size: 30, weight: .bold, design: .rounded))
                Text(record.timestamp.formatted(date: .abbreviated, time: .shortened))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            } else if let error = gold.errorMessage {
                Text(error).font(.caption).foregroundStyle(.red)
            } else {
                Text(lang.t("Tap refresh to load the latest price", "下拉刷新获取最新金价", "下に引いて最新価格を取得", "아래로 당겨 최신 시세 받기"))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .iosCard(colorScheme)
    }

    private var countdownCard: some View {
        let upcoming = calendar.upcomingCountdowns()
        let birthdays = calendar.todayBirthdays()
        return VStack(alignment: .leading, spacing: 8) {
            HStack {
                Label(lang.t("Calendar", "日历", "カレンダー", "캘린더"), systemImage: "calendar")
                    .font(.headline)
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            if let next = upcoming.first {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(next.0.name).font(.subheadline.weight(.semibold))
                        Text(next.1.formatted(.dateTime.month().day().locale(lang.locale)))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    Text(lang.t("\(next.2)d", "\(next.2) 天", "\(next.2)日", "\(next.2)일"))
                        .font(.title3.bold())
                        .foregroundStyle(IOSTheme.accent)
                }
            } else {
                Text(lang.t("No countdown events yet", "还没有倒数日", "カウントダウンはまだありません", "아직 디데이가 없습니다"))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            if !birthdays.isEmpty {
                Divider()
                ForEach(birthdays) { birthday in
                    Text("🎂 \(birthday.name) · \(birthday.lunarDateString)")
                        .font(.caption)
                }
            }
        }
        .iosCard(colorScheme)
    }

    private var englishCard: some View {
        let summary = english.summary(dailyTarget: 10)
        return VStack(alignment: .leading, spacing: 8) {
            HStack {
                Label(lang.t("English", "英语学习", "英語学習", "영어 학습"), systemImage: "character.book.closed")
                    .font(.headline)
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            HStack(spacing: 20) {
                metric(title: lang.t("Today", "今日", "今日", "오늘"), value: "\(summary.learnedCount)/\(summary.dailyTarget)")
                metric(title: lang.t("Mastered", "已掌握", "習得済み", "숙달"), value: "\(summary.masteredCount)")
                metric(title: lang.t("Streak", "连续", "連続", "연속"), value: "\(summary.streak)d")
            }
        }
        .iosCard(colorScheme)
    }

    private func metric(title: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(value).font(.title3.bold()).monospacedDigit()
            Text(title).font(.caption).foregroundStyle(.secondary)
        }
    }

    private var notesCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Label(lang.t("Notes", "备忘录", "メモ", "메모"), systemImage: "note.text")
                    .font(.headline)
                Spacer()
                Text("\(notes.notes.count)").font(.caption).foregroundStyle(.secondary)
            }
            let recent = Array(notes.notes.prefix(3))
            if recent.isEmpty {
                Text(lang.t("No notes yet", "还没有备忘录", "メモはまだありません", "아직 메모가 없습니다"))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            } else {
                ForEach(recent) { note in
                    VStack(alignment: .leading, spacing: 2) {
                        Text(note.title.isEmpty ? lang.t("Untitled", "未命名", "無題", "제목 없음") : note.title)
                            .font(.subheadline.weight(.medium))
                        if !note.body.isEmpty {
                            Text(note.body)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .lineLimit(2)
                        }
                    }
                }
            }
        }
        .iosCard(colorScheme)
    }
}

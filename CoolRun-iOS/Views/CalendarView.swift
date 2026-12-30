import CoolRunCore
import SwiftUI

struct CalendarView: View {
    @EnvironmentObject private var settings: IOSSettings
    @State private var store = IOSCalendarStore.shared
    @State private var monthAnchor = Date()
    @State private var selectedDate = Date()
    @State private var showsAddCountdown = false
    @State private var showsAddBirthday = false
    @State private var holidayRevision = 0
    @Environment(\.colorScheme) private var colorScheme

    private var lang: AppLanguage { settings.language }
    private var calendar: Calendar { Calendar(identifier: .gregorian) }

    var body: some View {
        ScrollView {
            VStack(spacing: 12) {
                calendarCard
                selectedDayCard
                countdownSection
                birthdaySection
            }
            .padding()
        }
        .background(Color(.systemGroupedBackground))
        .navigationTitle(lang.t("Calendar", "日历", "カレンダー", "캘린더"))
        .toolbar {
            ToolbarItemGroup(placement: .topBarTrailing) {
                Button { showsAddCountdown = true } label: {
                    Image(systemName: "timer")
                }
                Button { showsAddBirthday = true } label: {
                    Image(systemName: "gift")
                }
            }
        }
        .sheet(isPresented: $showsAddCountdown) {
            AddCountdownSheet(lang: lang) { event in
                store.addCountdown(event)
            }
        }
        .sheet(isPresented: $showsAddBirthday) {
            AddBirthdaySheet(lang: lang) { birthday in
                store.addBirthday(birthday)
            }
        }
        .onAppear {
            HolidayService.shared.refreshIfNeeded()
        }
        .onReceive(NotificationCenter.default.publisher(for: HolidayService.dataDidUpdateNotification)) { _ in
            holidayRevision &+= 1
        }
    }

    private var calendarCard: some View {
        VStack(spacing: 10) {
            HStack {
                Button {
                    monthAnchor = calendar.date(byAdding: .month, value: -1, to: monthAnchor) ?? monthAnchor
                } label: {
                    Image(systemName: "chevron.left")
                }
                Spacer()
                Text(monthAnchor.formatted(.dateTime.year().month(.wide).locale(lang.locale)))
                    .font(.headline)
                Spacer()
                Button {
                    monthAnchor = calendar.date(byAdding: .month, value: 1, to: monthAnchor) ?? monthAnchor
                } label: {
                    Image(systemName: "chevron.right")
                }
            }
            HStack(spacing: 0) {
                ForEach(weekdaySymbols, id: \.self) { symbol in
                    Text(symbol)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity)
                }
            }
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 4), count: 7), spacing: 6) {
                ForEach(Array(monthCells.enumerated()), id: \.offset) { _, date in
                    if let date {
                        dayCell(date)
                    } else {
                        Color.clear.frame(height: 44)
                    }
                }
            }
        }
        .iosCard(colorScheme)
    }

    private var weekdaySymbols: [String] {
        let formatter = DateFormatter()
        formatter.locale = lang.locale
        let symbols = formatter.shortStandaloneWeekdaySymbols ?? []
        let offset = calendar.firstWeekday - 1
        return Array(symbols[offset...] + symbols[..<offset])
    }

    private var monthCells: [Date?] {
        let components = calendar.dateComponents([.year, .month], from: monthAnchor)
        guard let start = calendar.date(from: components),
              let range = calendar.range(of: .day, in: .month, for: start) else { return [] }
        let firstWeekdayIndex = (calendar.component(.weekday, from: start) - calendar.firstWeekday + 7) % 7
        var cells: [Date?] = Array(repeating: nil, count: firstWeekdayIndex)
        for day in range {
            if let date = calendar.date(byAdding: .day, value: day - 1, to: start) {
                cells.append(date)
            }
        }
        return cells
    }

    private func dayCell(_ date: Date) -> some View {
        _ = holidayRevision
        let isToday = calendar.isDateInToday(date)
        let isSelected = calendar.isDate(date, inSameDayAs: selectedDate)
        let lunar = LunarCalendar.convertSolarToLunar(date: date)
        let holidayInfo = HolidayService.shared.getHolidayInfo(for: date)
        let hasEvent = store.countdowns.contains { $0.occurs(on: date) }
            || store.birthdays.contains { $0.isBirthday(on: date) }
        let subtitle: String = lunar.festival
            ?? lunar.solarTerm
            ?? (lunar.day == 1 ? lunar.monthChinese : lunar.dayChinese)
        let isSpecialDay = lunar.festival != nil || lunar.solarTerm != nil
        return Button {
            selectedDate = date
        } label: {
            VStack(spacing: 1) {
                Text("\(calendar.component(.day, from: date))")
                    .font(.subheadline.weight(isToday ? .bold : .regular))
                    .foregroundStyle(isSelected ? Color.white : (isToday ? IOSTheme.accent : .primary))
                Text(subtitle)
                    .font(.system(size: 9, weight: isSpecialDay ? .medium : .regular))
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
                    .foregroundStyle(
                        isSelected
                            ? Color.white.opacity(0.9)
                            : (lunar.festival != nil ? Color.red : (lunar.solarTerm != nil ? IOSTheme.accent : .secondary))
                    )
                Circle()
                    .fill(hasEvent ? (isSelected ? Color.white : IOSTheme.accent) : .clear)
                    .frame(width: 4, height: 4)
            }
            .frame(maxWidth: .infinity)
            .frame(height: 44)
            .background(isSelected ? IOSTheme.accent : (isToday ? IOSTheme.accent.opacity(0.12) : .clear), in: RoundedRectangle(cornerRadius: 8))
            .overlay(alignment: .topTrailing) {
                if let holidayInfo {
                    Text(holidayInfo.type == .holiday
                         ? lang.t("Off", "休", "休", "휴")
                         : lang.t("Work", "班", "勤", "근"))
                        .font(.system(size: 7.5, weight: .bold))
                        .foregroundStyle(
                            isSelected
                                ? Color.white
                                : (holidayInfo.type == .holiday ? Color.green : Color.orange)
                        )
                        .padding(.top, 2)
                        .padding(.trailing, 3)
                }
            }
        }
        .buttonStyle(.plain)
    }

    private var selectedDayCard: some View {
        _ = holidayRevision
        let lunar = LunarCalendar.convertSolarToLunar(date: selectedDate)
        let holidayInfo = HolidayService.shared.getHolidayInfo(for: selectedDate)
        let countdowns = store.countdowns.filter { $0.occurs(on: selectedDate) }
        let birthdays = store.birthdays.filter { $0.isBirthday(on: selectedDate) }
        return VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                Text(selectedDate.formatted(.dateTime.month().day().weekday(.wide).locale(lang.locale)))
                    .font(.headline)
                if let holidayInfo {
                    Text(holidayInfo.name)
                        .font(.caption2.weight(.semibold))
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .foregroundStyle(holidayInfo.type == .holiday ? Color.green : Color.orange)
                        .background(
                            (holidayInfo.type == .holiday ? Color.green : Color.orange).opacity(0.14),
                            in: Capsule()
                        )
                }
            }
            Text("\(lunar.yearChinese)\(lunar.zodiac)年 · \(lunar.monthChinese)\(lunar.dayChinese)\(lunar.solarTerm.map { " · \($0)" } ?? "")\(lunar.festival.map { " · \($0)" } ?? "")")
                .font(.caption)
                .foregroundStyle(.secondary)
            ForEach(birthdays) { birthday in
                Text("🎂 \(birthday.name)").font(.subheadline)
            }
            ForEach(countdowns) { event in
                Text("⏳ \(event.name)").font(.subheadline)
            }
        }
        .iosCard(colorScheme)
    }

    private var countdownSection: some View {
        let upcoming = store.upcomingCountdowns()
        return VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(lang.t("Countdowns", "倒数日", "カウントダウン", "디데이"))
                    .font(.headline)
                Spacer()
                Button { showsAddCountdown = true } label: { Image(systemName: "plus.circle") }
            }
            if upcoming.isEmpty {
                Text(lang.t("No countdown events yet", "还没有倒数日", "カウントダウンはまだありません", "아직 디데이가 없습니다"))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            } else {
                ForEach(upcoming, id: \.0.id) { event, date, days in
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(event.name).font(.subheadline.weight(.medium))
                            Text(date.formatted(.dateTime.year().month().day().locale(lang.locale)))
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        Text(days == 0 ? lang.t("Today", "今天", "今日", "오늘") : lang.t("\(days)d", "\(days) 天", "\(days)日", "\(days)일"))
                            .font(.subheadline.bold())
                            .foregroundStyle(IOSTheme.accent)
                        Button {
                            store.deleteCountdown(id: event.id)
                        } label: {
                            Image(systemName: "trash")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        .buttonStyle(.plain)
                    }
                    if event.id != upcoming.last?.0.id { Divider() }
                }
            }
        }
        .iosCard(colorScheme)
    }

    private var birthdaySection: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(lang.t("Birthdays", "生日", "誕生日", "생일"))
                    .font(.headline)
                Spacer()
                Button { showsAddBirthday = true } label: { Image(systemName: "plus.circle") }
            }
            if store.birthdays.isEmpty {
                Text(lang.t("No birthdays yet", "还没有生日", "誕生日はまだありません", "아직 생일이 없습니다"))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            } else {
                ForEach(store.birthdays) { birthday in
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(birthday.name).font(.subheadline.weight(.medium))
                            Text(birthday.lunarDateString).font(.caption).foregroundStyle(.secondary)
                        }
                        Spacer()
                        Button {
                            store.deleteBirthday(id: birthday.id)
                        } label: {
                            Image(systemName: "trash")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        .buttonStyle(.plain)
                    }
                    if birthday.id != store.birthdays.last?.id { Divider() }
                }
            }
        }
        .iosCard(colorScheme)
    }
}

private struct AddCountdownSheet: View {
    let lang: AppLanguage
    let onSave: (CountdownEvent) -> Void
    @Environment(\.dismiss) private var dismiss

    @State private var name = ""
    @State private var isLunar = false
    @State private var month = 1
    @State private var day = 1
    @State private var isLeapMonth = false
    @State private var repeatsAnnually = true

    var body: some View {
        NavigationStack {
            Form {
                TextField(lang.t("Name", "名称", "名前", "이름"), text: $name)
                Toggle(lang.t("Lunar date", "农历日期", "旧暦", "음력"), isOn: $isLunar)
                Stepper(lang.t("Month", "月", "月", "월") + ": \(month)", value: $month, in: 1...12)
                Stepper(lang.t("Day", "日", "日", "일") + ": \(day)", value: $day, in: 1...(isLunar ? 30 : 31))
                if isLunar {
                    Toggle(lang.t("Leap month", "闰月", "閏月", "윤달"), isOn: $isLeapMonth)
                }
                Toggle(lang.t("Repeat annually", "每年重复", "毎年繰り返す", "매년 반복"), isOn: $repeatsAnnually)
            }
            .navigationTitle(lang.t("New countdown", "新建倒数日", "新しいカウントダウン", "새 디데이"))
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(lang.t("Cancel", "取消", "キャンセル", "취소")) { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(lang.t("Save", "保存", "保存", "저장")) {
                        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
                        onSave(CountdownEvent(
                            name: trimmed.isEmpty ? lang.t("Countdown", "倒数日", "カウントダウン", "디데이") : trimmed,
                            isLunar: isLunar,
                            month: month,
                            day: day,
                            isLeapMonth: isLunar && isLeapMonth,
                            repeatsAnnually: repeatsAnnually
                        ))
                        dismiss()
                    }
                }
            }
            .onChange(of: isLunar) { _, newValue in
                if newValue && day > 30 { day = 30 }
            }
        }
    }
}

private struct AddBirthdaySheet: View {
    let lang: AppLanguage
    let onSave: (Birthday) -> Void
    @Environment(\.dismiss) private var dismiss

    @State private var name = ""
    @State private var month = 1
    @State private var day = 1
    @State private var isLeapMonth = false
    @State private var note = ""

    var body: some View {
        NavigationStack {
            Form {
                TextField(lang.t("Name", "名称", "名前", "이름"), text: $name)
                Stepper(lang.t("Lunar month", "农历月", "旧暦月", "음력 월") + ": \(month)", value: $month, in: 1...12)
                Stepper(lang.t("Lunar day", "农历日", "旧暦日", "음력 일") + ": \(day)", value: $day, in: 1...30)
                Toggle(lang.t("Leap month", "闰月", "閏月", "윤달"), isOn: $isLeapMonth)
                TextField(lang.t("Note", "备注", "メモ", "메모"), text: $note)
            }
            .navigationTitle(lang.t("New birthday", "新增生日", "新しい誕生日", "새 생일"))
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(lang.t("Cancel", "取消", "キャンセル", "취소")) { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(lang.t("Save", "保存", "保存", "저장")) {
                        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
                        guard !trimmed.isEmpty else { return }
                        onSave(Birthday(
                            name: trimmed,
                            lunarMonth: month,
                            lunarDay: day,
                            isLeapMonth: isLeapMonth,
                            note: note
                        ))
                        dismiss()
                    }
                }
            }
        }
    }
}

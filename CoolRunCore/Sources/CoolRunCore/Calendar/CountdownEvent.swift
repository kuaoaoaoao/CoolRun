import Foundation

public struct CountdownEvent: Identifiable, Codable, Equatable, Sendable {
    public let id: UUID
    public var name: String
    public var isLunar: Bool
    public var month: Int          // 公历或农历月 (1-12)
    public var day: Int            // 公历 1-31 / 农历 1-30
    public var isLeapMonth: Bool   // 仅农历有效
    public var repeatsAnnually: Bool
    public var targetYear: Int?    // 不重复时的目标年份（农历事件为农历年）
    public var note: String

    public init(
        id: UUID = UUID(),
        name: String,
        isLunar: Bool = false,
        month: Int,
        day: Int,
        isLeapMonth: Bool = false,
        repeatsAnnually: Bool = true,
        targetYear: Int? = nil,
        note: String = ""
    ) {
        self.id = id
        self.name = name
        self.isLunar = isLunar
        self.month = month
        self.day = day
        self.isLeapMonth = isLeapMonth
        self.repeatsAnnually = repeatsAnnually
        self.targetYear = targetYear
        self.note = note
    }

    // 下一次发生的公历日期（每年重复取未来最近一次；一次性事件可能已过期）
    public func nextOccurrence(after now: Date = Date()) -> Date? {
        let calendar = Calendar.current
        let todayStart = calendar.startOfDay(for: now)

        if isLunar {
            if repeatsAnnually {
                let currentLunarYear = LunarCalendar.convertSolarToLunar(date: now).year
                // 闰月不是每年都有，向后多找几年
                for offset in 0...3 {
                    if let date = LunarCalendar.lunarToSolar(year: currentLunarYear + offset, month: month, day: day, isLeapMonth: isLeapMonth),
                       calendar.startOfDay(for: date) >= todayStart {
                        return date
                    }
                }
                return nil
            }
            guard let targetYear else { return nil }
            return LunarCalendar.lunarToSolar(year: targetYear, month: month, day: day, isLeapMonth: isLeapMonth)
        }

        if repeatsAnnually {
            var components = DateComponents()
            components.month = month
            components.day = day
            // 从昨天开始搜索，使"今天"也算作命中（2/29 等无效年份自动顺延）
            let searchStart = calendar.date(byAdding: .day, value: -1, to: todayStart) ?? todayStart
            return calendar.nextDate(after: searchStart, matching: components, matchingPolicy: .nextTime)
        }
        guard let targetYear else { return nil }
        var components = DateComponents()
        components.year = targetYear
        components.month = month
        components.day = day
        return calendar.date(from: components)
    }

    // 剩余天数：0=今天，负数=一次性事件已过期
    public func daysRemaining(from now: Date = Date()) -> Int? {
        guard let next = nextOccurrence(after: now) else { return nil }
        let calendar = Calendar.current
        return calendar.dateComponents(
            [.day],
            from: calendar.startOfDay(for: now),
            to: calendar.startOfDay(for: next)
        ).day
    }

    /// 判断事件是否落在指定的公历日期，用于日历格与日期详情联动。
    public func occurs(on date: Date) -> Bool {
        let solarCalendar = Calendar.current

        if isLunar {
            let lunarDate = LunarCalendar.convertSolarToLunar(date: date)
            guard lunarDate.month == month,
                  lunarDate.day == day,
                  lunarDate.isLeapMonth == isLeapMonth else {
                return false
            }
            return repeatsAnnually || lunarDate.year == targetYear
        }

        let components = solarCalendar.dateComponents([.year, .month, .day], from: date)
        guard components.month == month, components.day == day else {
            return false
        }
        return repeatsAnnually || components.year == targetYear
    }

    /// 过滤出可计算的倒数日并按剩余天数升序排列。
    public static func upcoming(
        from events: [CountdownEvent],
        now: Date = Date()
    ) -> [(event: CountdownEvent, date: Date, days: Int)] {
        let calendar = Calendar.current
        let todayStart = calendar.startOfDay(for: now)
        return events.compactMap { event in
            guard let next = event.nextOccurrence(after: now) else { return nil }
            let days = calendar.dateComponents([.day], from: todayStart, to: calendar.startOfDay(for: next)).day
            guard let days else { return nil }
            return (event, next, days)
        }.sorted { $0.days < $1.days }
    }
}

import CoolRunCore
import Foundation


extension CountdownEvent {
    // 日期显示文本，如 "3月8日" / "闰二月初八" / "2027年6月7日"
    func dateString(lang: AppLanguage) -> String {
        if isLunar {
            let monthNames = ["正", "二", "三", "四", "五", "六", "七", "八", "九", "十", "冬", "腊"]  // i18n-allow: 农历月名与日名（文化数据）
            let dayNames = [
                "初一", "初二", "初三", "初四", "初五", "初六", "初七", "初八", "初九", "初十",  // i18n-allow: 农历月名与日名（文化数据）
                "十一", "十二", "十三", "十四", "十五", "十六", "十七", "十八", "十九", "二十",  // i18n-allow: 农历月名与日名（文化数据）
                "廿一", "廿二", "廿三", "廿四", "廿五", "廿六", "廿七", "廿八", "廿九", "三十"  // i18n-allow: 农历月名与日名（文化数据）
            ]
            guard (1...12).contains(month), (1...30).contains(day) else { return "--" }
            let prefix = repeatsAnnually ? "" : targetYear.map { "\($0)年" } ?? ""  // i18n-allow: 农历月名与日名（文化数据）
            return prefix + (isLeapMonth ? "闰" : "") + monthNames[month - 1] + "月" + dayNames[day - 1]  // i18n-allow: 农历月名与日名（文化数据）
        }
        let yearPrefix = repeatsAnnually
            ? ""
            : (targetYear.map {
                LocalizedString.l(lang, en: "\($0)/", zh: "\($0)年", ja: "\($0)年", ko: "\($0)년 ")
            } ?? "")
        let monthDay = LocalizedString.l(
            lang,
            en: "\(month)/\(day)",
            zh: "\(month)月\(day)日",
            ja: "\(month)月\(day)日",
            ko: "\(month)월 \(day)일"
        )
        return yearPrefix + monthDay
    }
}

// MARK: - 倒数日管理器

final class CountdownManager {
    static let shared = CountdownManager()

    private let userDefaults = UserDefaults.standard
    private let storageKey = "saved_countdowns"
    // 菜单栏每秒刷新会频繁读取，用内存缓存避免反复解码
    private var cache: [CountdownEvent]?

    private init() {}

    func getAllEvents() -> [CountdownEvent] {
        if let cache { return cache }
        guard let data = userDefaults.data(forKey: storageKey),
              let events = try? JSONDecoder().decode([CountdownEvent].self, from: data) else {
            cache = []
            return []
        }
        cache = events
        return events
    }

    func saveEvent(_ event: CountdownEvent) {
        var events = getAllEvents()
        events.append(event)
        saveEvents(events)
    }

    func updateEvent(_ event: CountdownEvent) {
        var events = getAllEvents()
        if let index = events.firstIndex(where: { $0.id == event.id }) {
            events[index] = event
            saveEvents(events)
        }
    }

    func deleteEvent(_ event: CountdownEvent) {
        var events = getAllEvents()
        events.removeAll { $0.id == event.id }
        saveEvents(events)
    }

    // 按剩余天数升序排列（过期的一次性事件排最后）
    func sortedEvents(from now: Date = Date()) -> [CountdownEvent] {
        getAllEvents().sorted { lhs, rhs in
            let lhsDays = lhs.daysRemaining(from: now)
            let rhsDays = rhs.daysRemaining(from: now)
            switch (lhsDays, rhsDays) {
            case let (.some(l), .some(r)):
                if (l >= 0) != (r >= 0) { return l >= 0 }
                return l < r
            case (.some, .none): return true
            case (.none, .some): return false
            case (.none, .none): return lhs.name < rhs.name
            }
        }
    }

    // 最近一个未到期事件，用于菜单栏常驻显示
    func nearestUpcoming(from now: Date = Date()) -> (event: CountdownEvent, days: Int)? {
        var best: (event: CountdownEvent, days: Int)?
        for event in getAllEvents() {
            guard let days = event.daysRemaining(from: now), days >= 0 else { continue }
            if best == nil || days < best!.days {
                best = (event, days)
            }
        }
        return best
    }

    func events(on date: Date) -> [CountdownEvent] {
        getAllEvents()
            .filter { $0.occurs(on: date) }
            .sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }

    @discardableResult
    func mergeEvents(_ incoming: [CountdownEvent]) -> Int {
        let existing = getAllEvents()
        let merged = Self.mergedEvents(existing: existing, incoming: incoming)
        guard merged.count != existing.count else { return 0 }
        saveEvents(merged)
        return merged.count - existing.count
    }

    static func mergedEvents(
        existing: [CountdownEvent],
        incoming: [CountdownEvent]
    ) -> [CountdownEvent] {
        var knownIDs = Set(existing.map(\.id))
        var result = existing
        for event in incoming where knownIDs.insert(event.id).inserted {
            result.append(event)
        }
        return result
    }

    private func saveEvents(_ events: [CountdownEvent]) {
        cache = events
        if let data = try? JSONEncoder().encode(events) {
            userDefaults.set(data, forKey: storageKey)
        }
        Task { @MainActor in
            await LocalReminderCenter.shared.rescheduleAll()
        }
    }
}

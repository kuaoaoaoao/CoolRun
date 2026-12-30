import Foundation

// MARK: - 节假日类型

public enum HolidayType: String, Codable, Sendable {
    case holiday     // 法定节假日（休）
    case workday     // 调休工作日（班）
}

// MARK: - 节假日信息

public struct HolidayInfo: Equatable, Sendable {
    public let name: String
    public let type: HolidayType

    public init(name: String, type: HolidayType) {
        self.name = name
        self.type = type
    }
}

// MARK: - 节假日数据模型（用于 JSON 持久化）

public struct HolidayItem: Codable, Equatable, Sendable {
    public let name: String
    public let type: String  // "holiday" or "workday"

    public init(name: String, type: String) {
        self.name = name
        self.type = type
    }
}

// MARK: - 节假日服务（Apple 全端共享：内置兜底 + 按年远程静态 JSON 自动同步）

public final class HolidayService: @unchecked Sendable {
    public static let shared = HolidayService()
    public static let dataDidUpdateNotification = Notification.Name("CoolRunHolidayDataDidUpdate")

    private let userDefaults: UserDefaults
    private let session: URLSession
    private let cacheKey = "cached_holiday_data"
    private let lastUpdateKey = "holiday_last_update"
    private let versionKey = "holiday_data_version"

    // 当前内置数据版本（修正 2026 官方调休、补全 2027 官方安排、支持按年远程 JSON）
    private let currentVersion = 3
    private let autoRefreshInterval: TimeInterval = 14 * 86_400

    public init(userDefaults: UserDefaults = .standard, session: URLSession = .shared) {
        self.userDefaults = userDefaults
        self.session = session

        if userDefaults.object(forKey: lastUpdateKey) == nil {
            userDefaults.set(Date(), forKey: lastUpdateKey)
        }
        // 内置版本升级时清除旧版本缓存，防止已修正/删除的错误调休日期残留
        if userDefaults.integer(forKey: versionKey) < currentVersion {
            userDefaults.removeObject(forKey: cacheKey)
        }
    }

    // MARK: - 公开方法

    /// 获取节假日信息（优先读当前版本缓存，否则使用内置数据兜底）
    public func getHolidayInfo(for date: Date) -> HolidayInfo? {
        let dateString = formatDate(date)

        if userDefaults.integer(forKey: versionKey) >= currentVersion,
           let cachedData = loadCachedData(),
           let item = cachedData[dateString] {
            let type: HolidayType = item.type == "holiday" ? .holiday : .workday
            return HolidayInfo(name: item.name, type: type)
        }

        return Self.builtInHolidays[dateString]
    }

    /// 检查是否需要更新
    public func needsUpdate() -> Bool {
        let savedVersion = userDefaults.integer(forKey: versionKey)
        return savedVersion < currentVersion
    }

    /// 静默按需刷新：版本落后或距上次更新超过 14 天时在后台拉取当前年与下一年数据。
    public func refreshIfNeeded(now: Date = Date()) {
        let staleByVersion = needsUpdate()
        let staleByAge: Bool
        if let last = getLastUpdateTime() {
            staleByAge = now.timeIntervalSince(last) >= autoRefreshInterval
        } else {
            staleByAge = true
        }
        guard staleByVersion || staleByAge else { return }
        Task.detached(priority: .utility) { [weak self] in
            try? await self?.updateHolidayData(now: now)
        }
    }

    /// 刷新节假日数据：以最新内置数据为基底，尝试按年拉取「当前年」与「下一年」的开源官方 JSON
    /// 并整年覆盖缓存；离线或远程不可用时静默回退到内置数据，保证不残留旧错日期。
    public func updateHolidayData(now: Date = Date(), fetchRemote: Bool = true) async throws {
        // 先保留旧缓存里「超出内置范围的未来年份」远程数据（如 2028+），再用内置数据覆盖已知年份
        var merged: [String: HolidayItem] = [:]
        if userDefaults.integer(forKey: versionKey) >= currentVersion,
           let existing = loadCachedData() {
            let builtInYears = Set(Self.builtInHolidays.keys.compactMap { Int($0.prefix(4)) })
            for (dateKey, item) in existing {
                if let year = Int(dateKey.prefix(4)), !builtInYears.contains(year) {
                    merged[dateKey] = item
                }
            }
        }

        for (date, info) in Self.builtInHolidays {
            merged[date] = HolidayItem(name: info.name, type: info.type == .holiday ? "holiday" : "workday")
        }

        if fetchRemote {
            let currentYear = Calendar(identifier: .gregorian).component(.year, from: now)
            for year in [currentYear, currentYear + 1] {
                if let remoteItems = await fetchRemoteYear(year: year), !remoteItems.isEmpty {
                    Self.applyRemoteYear(year: year, items: remoteItems, into: &merged)
                }
            }
        }

        saveToCache(merged)
        userDefaults.set(currentVersion, forKey: versionKey)
        userDefaults.set(now, forKey: lastUpdateKey)
        DispatchQueue.main.async {
            NotificationCenter.default.post(name: Self.dataDidUpdateNotification, object: nil)
        }
    }

    /// 获取最后更新时间
    public func getLastUpdateTime() -> Date? {
        userDefaults.object(forKey: lastUpdateKey) as? Date
    }

    /// 获取当前数据版本
    public func getCurrentVersion() -> Int {
        currentVersion
    }

    /// 获取缓存的数据条数
    public func getCachedDataCount() -> Int {
        loadCachedData()?.count ?? 0
    }

    // MARK: - 远程按年 JSON 拉取与解析

    private struct RemoteYearPayload: Decodable {
        struct DayEntry: Decodable {
            let name: String
            let date: String
            let isOffDay: Bool
        }
        let year: Int?
        let days: [DayEntry]
    }

    /// 解析 `holiday-cn` 格式的年度 JSON 为本地 `[yyyy-MM-dd: HolidayItem]` 字典。
    public static func parseRemoteYearJSON(_ data: Data) throws -> [String: HolidayItem] {
        let payload = try JSONDecoder().decode(RemoteYearPayload.self, from: data)
        var result: [String: HolidayItem] = [:]
        result.reserveCapacity(payload.days.count)
        for day in payload.days {
            guard day.date.count == 10, day.date[day.date.index(day.date.startIndex, offsetBy: 4)] == "-" else {
                continue
            }
            let type = day.isOffDay ? "holiday" : "workday"
            let label = day.isOffDay
                ? day.name
                : (day.name.contains("调休") ? day.name : "\(day.name)调休")
            result[day.date] = HolidayItem(name: label, type: type)
        }
        return result
    }

    /// 按年份整年覆盖缓存：先清掉该年份所有旧日期，再写入新数据，避免已删除的调休日残留。
    public static func applyRemoteYear(year: Int, items: [String: HolidayItem], into target: inout [String: HolidayItem]) {
        let prefix = "\(year)-"
        target = target.filter { !$0.key.hasPrefix(prefix) }
        for (date, item) in items where date.hasPrefix(prefix) {
            target[date] = item
        }
    }

    private func fetchRemoteYear(year: Int) async -> [String: HolidayItem]? {
        let endpoints = [
            "https://fastly.jsdelivr.net/gh/NateScarlet/holiday-cn@master/\(year).json",
            "https://raw.githubusercontent.com/NateScarlet/holiday-cn/master/\(year).json",
        ]
        for raw in endpoints {
            guard let url = URL(string: raw) else { continue }
            var request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 6)
            request.setValue("CoolRun", forHTTPHeaderField: "User-Agent")
            do {
                let (data, response) = try await session.data(for: request)
                guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
                    continue
                }
                let parsed = try Self.parseRemoteYearJSON(data)
                if !parsed.isEmpty {
                    return parsed
                }
            } catch {
                continue
            }
        }
        return nil
    }

    // MARK: - 缓存管理

    private func saveToCache(_ data: [String: HolidayItem]) {
        if let encoded = try? JSONEncoder().encode(data) {
            userDefaults.set(encoded, forKey: cacheKey)
        }
    }

    public func loadCachedData() -> [String: HolidayItem]? {
        guard let data = userDefaults.data(forKey: cacheKey) else {
            return nil
        }
        return try? JSONDecoder().decode([String: HolidayItem].self, from: data)
    }

    // MARK: - 辅助方法

    private func formatDate(_ date: Date) -> String {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .current
        let components = calendar.dateComponents([.year, .month, .day], from: date)
        guard let year = components.year, let month = components.month, let day = components.day else {
            return ""
        }
        return String(format: "%04d-%02d-%02d", year, month, day)
    }

    // MARK: - 内置节假日兜底数据（2024-2027年）

    private static let builtInHolidays: [String: HolidayInfo] = [
        // ==================== 2024年 ====================
        "2024-01-01": HolidayInfo(name: "元旦", type: .holiday),
        "2024-02-10": HolidayInfo(name: "春节", type: .holiday),
        "2024-02-11": HolidayInfo(name: "春节", type: .holiday),
        "2024-02-12": HolidayInfo(name: "春节", type: .holiday),
        "2024-02-13": HolidayInfo(name: "春节", type: .holiday),
        "2024-02-14": HolidayInfo(name: "春节", type: .holiday),
        "2024-02-15": HolidayInfo(name: "春节", type: .holiday),
        "2024-02-16": HolidayInfo(name: "春节", type: .holiday),
        "2024-02-04": HolidayInfo(name: "春节调休", type: .workday),
        "2024-02-18": HolidayInfo(name: "春节调休", type: .workday),
        "2024-04-04": HolidayInfo(name: "清明节", type: .holiday),
        "2024-04-05": HolidayInfo(name: "清明节", type: .holiday),
        "2024-04-06": HolidayInfo(name: "清明节", type: .holiday),
        "2024-05-01": HolidayInfo(name: "劳动节", type: .holiday),
        "2024-05-02": HolidayInfo(name: "劳动节", type: .holiday),
        "2024-05-03": HolidayInfo(name: "劳动节", type: .holiday),
        "2024-05-04": HolidayInfo(name: "劳动节", type: .holiday),
        "2024-05-05": HolidayInfo(name: "劳动节", type: .holiday),
        "2024-04-28": HolidayInfo(name: "劳动节调休", type: .workday),
        "2024-05-11": HolidayInfo(name: "劳动节调休", type: .workday),
        "2024-06-08": HolidayInfo(name: "端午节", type: .holiday),
        "2024-06-09": HolidayInfo(name: "端午节", type: .holiday),
        "2024-06-10": HolidayInfo(name: "端午节", type: .holiday),
        "2024-09-15": HolidayInfo(name: "中秋节", type: .holiday),
        "2024-09-16": HolidayInfo(name: "中秋节", type: .holiday),
        "2024-09-17": HolidayInfo(name: "中秋节", type: .holiday),
        "2024-09-14": HolidayInfo(name: "中秋节调休", type: .workday),
        "2024-10-01": HolidayInfo(name: "国庆节", type: .holiday),
        "2024-10-02": HolidayInfo(name: "国庆节", type: .holiday),
        "2024-10-03": HolidayInfo(name: "国庆节", type: .holiday),
        "2024-10-04": HolidayInfo(name: "国庆节", type: .holiday),
        "2024-10-05": HolidayInfo(name: "国庆节", type: .holiday),
        "2024-10-06": HolidayInfo(name: "国庆节", type: .holiday),
        "2024-10-07": HolidayInfo(name: "国庆节", type: .holiday),
        "2024-09-29": HolidayInfo(name: "国庆节调休", type: .workday),
        "2024-10-12": HolidayInfo(name: "国庆节调休", type: .workday),

        // ==================== 2025年 ====================
        "2025-01-01": HolidayInfo(name: "元旦", type: .holiday),
        "2025-01-28": HolidayInfo(name: "春节", type: .holiday),
        "2025-01-29": HolidayInfo(name: "春节", type: .holiday),
        "2025-01-30": HolidayInfo(name: "春节", type: .holiday),
        "2025-01-31": HolidayInfo(name: "春节", type: .holiday),
        "2025-02-01": HolidayInfo(name: "春节", type: .holiday),
        "2025-02-02": HolidayInfo(name: "春节", type: .holiday),
        "2025-02-03": HolidayInfo(name: "春节", type: .holiday),
        "2025-02-04": HolidayInfo(name: "春节", type: .holiday),
        "2025-01-26": HolidayInfo(name: "春节调休", type: .workday),
        "2025-02-08": HolidayInfo(name: "春节调休", type: .workday),
        "2025-04-04": HolidayInfo(name: "清明节", type: .holiday),
        "2025-04-05": HolidayInfo(name: "清明节", type: .holiday),
        "2025-04-06": HolidayInfo(name: "清明节", type: .holiday),
        "2025-05-01": HolidayInfo(name: "劳动节", type: .holiday),
        "2025-05-02": HolidayInfo(name: "劳动节", type: .holiday),
        "2025-05-03": HolidayInfo(name: "劳动节", type: .holiday),
        "2025-05-04": HolidayInfo(name: "劳动节", type: .holiday),
        "2025-05-05": HolidayInfo(name: "劳动节", type: .holiday),
        "2025-04-27": HolidayInfo(name: "劳动节调休", type: .workday),
        "2025-05-31": HolidayInfo(name: "端午节", type: .holiday),
        "2025-06-01": HolidayInfo(name: "端午节", type: .holiday),
        "2025-06-02": HolidayInfo(name: "端午节", type: .holiday),
        "2025-10-01": HolidayInfo(name: "国庆节", type: .holiday),
        "2025-10-02": HolidayInfo(name: "国庆节", type: .holiday),
        "2025-10-03": HolidayInfo(name: "国庆节", type: .holiday),
        "2025-10-04": HolidayInfo(name: "国庆节", type: .holiday),
        "2025-10-05": HolidayInfo(name: "国庆节", type: .holiday),
        "2025-10-06": HolidayInfo(name: "中秋节", type: .holiday),
        "2025-10-07": HolidayInfo(name: "国庆节", type: .holiday),
        "2025-10-08": HolidayInfo(name: "国庆节", type: .holiday),
        "2025-09-28": HolidayInfo(name: "国庆节调休", type: .workday),
        "2025-10-11": HolidayInfo(name: "国庆节调休", type: .workday),

        // ==================== 2026年（国办发明电〔2025〕7号） ====================
        "2026-01-01": HolidayInfo(name: "元旦", type: .holiday),
        "2026-01-02": HolidayInfo(name: "元旦", type: .holiday),
        "2026-01-03": HolidayInfo(name: "元旦", type: .holiday),
        "2026-01-04": HolidayInfo(name: "元旦调休", type: .workday),
        "2026-02-15": HolidayInfo(name: "春节", type: .holiday),
        "2026-02-16": HolidayInfo(name: "春节", type: .holiday),
        "2026-02-17": HolidayInfo(name: "春节", type: .holiday),
        "2026-02-18": HolidayInfo(name: "春节", type: .holiday),
        "2026-02-19": HolidayInfo(name: "春节", type: .holiday),
        "2026-02-20": HolidayInfo(name: "春节", type: .holiday),
        "2026-02-21": HolidayInfo(name: "春节", type: .holiday),
        "2026-02-22": HolidayInfo(name: "春节", type: .holiday),
        "2026-02-23": HolidayInfo(name: "春节", type: .holiday),
        "2026-02-14": HolidayInfo(name: "春节调休", type: .workday),
        "2026-02-28": HolidayInfo(name: "春节调休", type: .workday),
        "2026-04-04": HolidayInfo(name: "清明节", type: .holiday),
        "2026-04-05": HolidayInfo(name: "清明节", type: .holiday),
        "2026-04-06": HolidayInfo(name: "清明节", type: .holiday),
        "2026-05-01": HolidayInfo(name: "劳动节", type: .holiday),
        "2026-05-02": HolidayInfo(name: "劳动节", type: .holiday),
        "2026-05-03": HolidayInfo(name: "劳动节", type: .holiday),
        "2026-05-04": HolidayInfo(name: "劳动节", type: .holiday),
        "2026-05-05": HolidayInfo(name: "劳动节", type: .holiday),
        "2026-05-09": HolidayInfo(name: "劳动节调休", type: .workday),
        "2026-06-19": HolidayInfo(name: "端午节", type: .holiday),
        "2026-06-20": HolidayInfo(name: "端午节", type: .holiday),
        "2026-06-21": HolidayInfo(name: "端午节", type: .holiday),
        "2026-09-25": HolidayInfo(name: "中秋节", type: .holiday),
        "2026-09-26": HolidayInfo(name: "中秋节", type: .holiday),
        "2026-09-27": HolidayInfo(name: "中秋节", type: .holiday),
        "2026-10-01": HolidayInfo(name: "国庆节", type: .holiday),
        "2026-10-02": HolidayInfo(name: "国庆节", type: .holiday),
        "2026-10-03": HolidayInfo(name: "国庆节", type: .holiday),
        "2026-10-04": HolidayInfo(name: "国庆节", type: .holiday),
        "2026-10-05": HolidayInfo(name: "国庆节", type: .holiday),
        "2026-10-06": HolidayInfo(name: "国庆节", type: .holiday),
        "2026-10-07": HolidayInfo(name: "国庆节", type: .holiday),
        "2026-09-20": HolidayInfo(name: "国庆节调休", type: .workday),
        "2026-10-10": HolidayInfo(name: "国庆节调休", type: .workday),

        // ==================== 2027年（国办发明电〔2026〕10号） ====================
        "2027-01-01": HolidayInfo(name: "元旦", type: .holiday),
        "2027-01-02": HolidayInfo(name: "元旦", type: .holiday),
        "2027-01-03": HolidayInfo(name: "元旦", type: .holiday),
        "2027-02-05": HolidayInfo(name: "春节", type: .holiday),
        "2027-02-06": HolidayInfo(name: "春节", type: .holiday),
        "2027-02-07": HolidayInfo(name: "春节", type: .holiday),
        "2027-02-08": HolidayInfo(name: "春节", type: .holiday),
        "2027-02-09": HolidayInfo(name: "春节", type: .holiday),
        "2027-02-10": HolidayInfo(name: "春节", type: .holiday),
        "2027-02-11": HolidayInfo(name: "春节", type: .holiday),
        "2027-02-12": HolidayInfo(name: "春节", type: .holiday),
        "2027-02-13": HolidayInfo(name: "春节", type: .holiday),
        "2027-01-31": HolidayInfo(name: "春节调休", type: .workday),
        "2027-02-14": HolidayInfo(name: "春节调休", type: .workday),
        "2027-04-03": HolidayInfo(name: "清明节", type: .holiday),
        "2027-04-04": HolidayInfo(name: "清明节", type: .holiday),
        "2027-04-05": HolidayInfo(name: "清明节", type: .holiday),
        "2027-05-01": HolidayInfo(name: "劳动节", type: .holiday),
        "2027-05-02": HolidayInfo(name: "劳动节", type: .holiday),
        "2027-05-03": HolidayInfo(name: "劳动节", type: .holiday),
        "2027-05-04": HolidayInfo(name: "劳动节", type: .holiday),
        "2027-05-05": HolidayInfo(name: "劳动节", type: .holiday),
        "2027-05-08": HolidayInfo(name: "劳动节调休", type: .workday),
        "2027-06-09": HolidayInfo(name: "端午节", type: .holiday),
        "2027-09-15": HolidayInfo(name: "中秋节", type: .holiday),
        "2027-10-01": HolidayInfo(name: "国庆节", type: .holiday),
        "2027-10-02": HolidayInfo(name: "国庆节", type: .holiday),
        "2027-10-03": HolidayInfo(name: "国庆节", type: .holiday),
        "2027-10-04": HolidayInfo(name: "国庆节", type: .holiday),
        "2027-10-05": HolidayInfo(name: "国庆节", type: .holiday),
        "2027-10-06": HolidayInfo(name: "国庆节", type: .holiday),
        "2027-10-07": HolidayInfo(name: "国庆节", type: .holiday),
        "2027-09-26": HolidayInfo(name: "国庆节调休", type: .workday),
        "2027-10-09": HolidayInfo(name: "国庆节调休", type: .workday),
    ]
}

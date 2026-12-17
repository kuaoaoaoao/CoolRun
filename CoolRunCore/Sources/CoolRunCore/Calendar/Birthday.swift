import Foundation

public struct Birthday: Identifiable, Codable, Equatable, Sendable {
    public let id: UUID
    public var name: String
    public var lunarMonth: Int  // 农历月 (1-12)
    public var lunarDay: Int    // 农历日 (1-30)
    public var isLeapMonth: Bool
    public var note: String

    public init(id: UUID = UUID(), name: String, lunarMonth: Int, lunarDay: Int, isLeapMonth: Bool = false, note: String = "") {
        self.id = id
        self.name = name
        self.lunarMonth = lunarMonth
        self.lunarDay = lunarDay
        self.isLeapMonth = isLeapMonth
        self.note = note
    }

    // 农历日期显示文本
    public var lunarDateString: String {
        let monthNames = ["正", "二", "三", "四", "五", "六", "七", "八", "九", "十", "冬", "腊"]  // i18n-allow: 农历月名与日名（文化数据）
        let dayNames = [
            "初一", "初二", "初三", "初四", "初五", "初六", "初七", "初八", "初九", "初十",  // i18n-allow: 农历月名与日名（文化数据）
            "十一", "十二", "十三", "十四", "十五", "十六", "十七", "十八", "十九", "二十",  // i18n-allow: 农历月名与日名（文化数据）
            "廿一", "廿二", "廿三", "廿四", "廿五", "廿六", "廿七", "廿八", "廿九", "三十"  // i18n-allow: 农历月名与日名（文化数据）
        ]

        let monthStr = (isLeapMonth ? "闰" : "") + monthNames[lunarMonth - 1] + "月"  // i18n-allow: 农历月名与日名（文化数据）
        let dayStr = dayNames[lunarDay - 1]
        return monthStr + dayStr
    }

    // 获取某年的公历日期
    public func solarDate(for year: Int) -> Date? {
        return LunarCalendar.lunarToSolar(year: year, month: lunarMonth, day: lunarDay, isLeapMonth: isLeapMonth)
    }

    // 检查某日期是否是这个生日
    public func isBirthday(on date: Date) -> Bool {
        let lunarDate = LunarCalendar.convertSolarToLunar(date: date)
        return lunarDate.month == lunarMonth &&
               lunarDate.day == lunarDay &&
               lunarDate.isLeapMonth == isLeapMonth
    }
}

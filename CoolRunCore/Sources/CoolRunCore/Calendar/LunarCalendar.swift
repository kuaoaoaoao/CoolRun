import Foundation

// MARK: - 农历日期模型

public struct LunarDate: Sendable {
    public let year: Int
    public let month: Int
    public let day: Int
    public let isLeapMonth: Bool
    public let yearChinese: String  // 天干地支年名
    public let monthChinese: String // 农历月名
    public let dayChinese: String   // 农历日名
    public let zodiac: String       // 生肖
    public let solarTerm: String?   // 节气（如果有）
    public let festival: String?    // 节日（如果有）

    public init(
        year: Int,
        month: Int,
        day: Int,
        isLeapMonth: Bool,
        yearChinese: String,
        monthChinese: String,
        dayChinese: String,
        zodiac: String,
        solarTerm: String?,
        festival: String?
    ) {
        self.year = year
        self.month = month
        self.day = day
        self.isLeapMonth = isLeapMonth
        self.yearChinese = yearChinese
        self.monthChinese = monthChinese
        self.dayChinese = dayChinese
        self.zodiac = zodiac
        self.solarTerm = solarTerm
        self.festival = festival
    }
}

// MARK: - 农历转换工具

public enum LunarCalendar {
    // 天干
    private static let heavenlyStems = ["甲", "乙", "丙", "丁", "戊", "己", "庚", "辛", "壬", "癸"]
    // 地支
    private static let earthlyBranches = ["子", "丑", "寅", "卯", "辰", "巳", "午", "未", "申", "酉", "戌", "亥"]
    // 生肖
    private static let zodiacs = ["鼠", "牛", "虎", "兔", "龙", "蛇", "马", "羊", "猴", "鸡", "狗", "猪"]
    // 农历月名
    private static let monthNames = ["正", "二", "三", "四", "五", "六", "七", "八", "九", "十", "冬", "腊"]
    // 农历日名
    private static let dayNames = [
        "初一", "初二", "初三", "初四", "初五", "初六", "初七", "初八", "初九", "初十",
        "十一", "十二", "十三", "十四", "十五", "十六", "十七", "十八", "十九", "二十",
        "廿一", "廿二", "廿三", "廿四", "廿五", "廿六", "廿七", "廿八", "廿九", "三十"
    ]

    // 二十四节气
    private static let solarTerms = [
        "小寒", "大寒", "立春", "雨水", "惊蛰", "春分",
        "清明", "谷雨", "立夏", "小满", "芒种", "夏至",
        "小暑", "大暑", "立秋", "处暑", "白露", "秋分",
        "寒露", "霜降", "立冬", "小雪", "大雪", "冬至"
    ]

    // MARK: - 公历转农历

    public static func convertSolarToLunar(date: Date) -> LunarDate {
        let calendar = Calendar.current
        let year = calendar.component(.year, from: date)
        let month = calendar.component(.month, from: date)
        let day = calendar.component(.day, from: date)

        // 使用 Foundation 的农历日历
        let lunarCalendar = Calendar(identifier: .chinese)
        let lunarComponents = lunarCalendar.dateComponents([.year, .month, .day, .isLeapMonth], from: date)

        let lunarYear = lunarComponents.year ?? 0
        let lunarMonth = lunarComponents.month ?? 0
        let lunarDay = lunarComponents.day ?? 0
        let isLeapMonth = lunarComponents.isLeapMonth ?? false

        // 计算天干地支
        let stemIndex = (lunarYear - 1) % 10
        let branchIndex = (lunarYear - 1) % 12
        let yearChinese = heavenlyStems[stemIndex] + earthlyBranches[branchIndex] + "年"

        // 月名
        let monthChinese = (isLeapMonth ? "闰" : "") + monthNames[lunarMonth - 1] + "月"

        // 日名
        let dayChinese = dayNames[lunarDay - 1]

        // 生肖
        let zodiac = zodiacs[branchIndex]

        // 节气
        let solarTerm = getSolarTerm(year: year, month: month, day: day)

        // 判断明天是否为农历正月初一（动态判断除夕，兼容腊月二十九小月与腊月三十大月）
        let isLunarNewYearsEve: Bool
        if !isLeapMonth, lunarMonth == 12,
           let tomorrow = calendar.date(byAdding: .day, value: 1, to: date) {
            let nextComponents = lunarCalendar.dateComponents([.month, .day, .isLeapMonth], from: tomorrow)
            isLunarNewYearsEve = nextComponents.month == 1
                && nextComponents.day == 1
                && !(nextComponents.isLeapMonth ?? false)
        } else {
            isLunarNewYearsEve = false
        }

        // 节日
        let festival = getFestival(
            month: month,
            day: day,
            lunarMonth: lunarMonth,
            lunarDay: lunarDay,
            isLeapMonth: isLeapMonth,
            isLunarNewYearsEve: isLunarNewYearsEve
        )

        return LunarDate(
            year: lunarYear,
            month: lunarMonth,
            day: lunarDay,
            isLeapMonth: isLeapMonth,
            yearChinese: yearChinese,
            monthChinese: monthChinese,
            dayChinese: dayChinese,
            zodiac: zodiac,
            solarTerm: solarTerm,
            festival: festival
        )
    }

    // MARK: - 获取节气（纯天文算法，覆盖任意公历年份，北京时间东八区）

    /// 按 Jean Meeus 太阳视黄经算法动态计算某年某月的两个节气日期，无需手写年表。
    private static func getSolarTerm(year: Int, month: Int, day: Int) -> String? {
        guard (1900...2100).contains(year), (1...12).contains(month) else { return nil }
        let firstIndex = (month - 1) * 2
        let secondIndex = firstIndex + 1

        if day == solarTermDay(year: year, termIndex: firstIndex) {
            return solarTerms[firstIndex]
        } else if day == solarTermDay(year: year, termIndex: secondIndex) {
            return solarTerms[secondIndex]
        }
        return nil
    }

    /// 求解指定年份第 `termIndex`（0=小寒 … 23=冬至）节气在东八区（UTC+8）的公历日。
    public static func solarTermDay(year: Int, termIndex: Int) -> Int {
        let month = termIndex / 2 + 1
        let approxDay = termIndex.isMultiple(of: 2) ? 6.0 : 21.0
        let targetLongitude = Double((285 + termIndex * 15) % 360)

        var jde = gregorianToJulianDay(year: year, month: month, day: approxDay)
        for _ in 0..<5 {
            let lambda = apparentSolarLongitude(jde: jde)
            var diff = targetLongitude - lambda
            while diff > 180 { diff -= 360 }
            while diff < -180 { diff += 360 }
            jde += diff / 0.98564736
        }

        // 力学时（TT）转世界时（UT，当代 ΔT ≈ 69s）再加 +8h 得北京时间
        let jdBeijing = jde - (69.0 / 86_400.0) + (8.0 / 24.0)
        return julianDayToGregorianDay(jdBeijing)
    }

    private static func apparentSolarLongitude(jde: Double) -> Double {
        let t = (jde - 2_451_545.0) / 36_525.0
        let t2 = t * t
        // 太阳几何平黄经 L0（度）
        let l0 = 280.46646 + 36_000.76983 * t + 0.0003032 * t2
        // 太阳平近点角 M（度）
        let mDeg = 357.52911 + 35_999.05029 * t - 0.0001537 * t2
        let mRad = mDeg * .pi / 180.0
        // 太阳中心差 C（度）
        let c = (1.914602 - 0.004817 * t - 0.000014 * t2) * sin(mRad)
            + (0.019993 - 0.000101 * t) * sin(2 * mRad)
            + 0.000289 * sin(3 * mRad)
        // 章动与光行差修正
        let omegaRad = (125.04 - 1934.136 * t) * .pi / 180.0
        let apparent = l0 + c - 0.00569 - 0.00478 * sin(omegaRad)
        let normalized = apparent.truncatingRemainder(dividingBy: 360.0)
        return normalized >= 0 ? normalized : normalized + 360.0
    }

    private static func gregorianToJulianDay(year: Int, month: Int, day: Double) -> Double {
        var y = year
        var m = month
        if m <= 2 {
            y -= 1
            m += 12
        }
        let a = y / 100
        let b = 2 - a + a / 4
        return floor(365.25 * Double(y + 4716))
            + floor(30.6001 * Double(m + 1))
            + day + Double(b) - 1524.5
    }

    private static func julianDayToGregorianDay(_ jd: Double) -> Int {
        let z = floor(jd + 0.5)
        let f = (jd + 0.5) - z
        let a: Double
        if z < 2_299_161 {
            a = z
        } else {
            let alpha = floor((z - 1_867_216.25) / 36_524.25)
            a = z + 1 + alpha - floor(alpha / 4)
        }
        let b = a + 1524
        let c = floor((b - 122.1) / 365.25)
        let d = floor(365.25 * c)
        let e = floor((b - d) / 30.6001)
        let day = b - d - floor(30.6001 * e) + f
        return Int(floor(day))
    }

    // MARK: - 获取节日

    private static func getFestival(
        month: Int,
        day: Int,
        lunarMonth: Int,
        lunarDay: Int,
        isLeapMonth: Bool,
        isLunarNewYearsEve: Bool
    ) -> String? {
        // 公历节日
        let solarFestivals: [String: String] = [
            "1-1": "元旦",
            "2-14": "情人节",
            "3-8": "妇女节",
            "3-12": "植树节",
            "4-1": "愚人节",
            "5-1": "劳动节",
            "5-4": "青年节",
            "6-1": "儿童节",
            "7-1": "建党节",
            "8-1": "建军节",
            "9-10": "教师节",
            "10-1": "国庆节",
            "12-25": "圣诞节"
        ]

        let solarFestival = solarFestivals["\(month)-\(day)"]

        // 农历节日（非闰月）
        var lunarFestival: String?
        if !isLeapMonth {
            if isLunarNewYearsEve {
                lunarFestival = "除夕"
            } else {
                let lunarFestivals: [String: String] = [
                    "1-1": "春节",
                    "1-15": "元宵节",
                    "2-2": "龙抬头",
                    "5-5": "端午节",
                    "7-7": "七夕",
                    "7-15": "中元节",
                    "8-15": "中秋节",
                    "9-9": "重阳节",
                    "12-8": "腊八节"
                ]
                lunarFestival = lunarFestivals["\(lunarMonth)-\(lunarDay)"]
            }
        }

        switch (lunarFestival, solarFestival) {
        case let (lunar?, solar?):
            return "\(lunar)/\(solar)"
        case let (lunar?, nil):
            return lunar
        case let (nil, solar?):
            return solar
        case (nil, nil):
            return nil
        }
    }

    // MARK: - 农历转公历

    public static func lunarToSolar(year: Int, month: Int, day: Int, isLeapMonth: Bool) -> Date? {
        let lunarCalendar = Calendar(identifier: .chinese)

        // 创建农历日期组件
        var components = DateComponents()
        components.year = year
        components.month = month
        components.day = day
        components.isLeapMonth = isLeapMonth
        components.calendar = lunarCalendar

        // 尝试直接获取日期
        if let date = lunarCalendar.date(from: components) {
            // 验证转换结果
            let verifyComponents = lunarCalendar.dateComponents([.year, .month, .day, .isLeapMonth], from: date)
            if verifyComponents.year == year &&
               verifyComponents.month == month &&
               verifyComponents.day == day &&
               (verifyComponents.isLeapMonth ?? false) == isLeapMonth {
                return date
            }
        }

        // 如果直接转换失败，尝试在目标年份内搜索
        let solarCalendar = Calendar.current
        var searchComponents = DateComponents()
        searchComponents.year = year
        searchComponents.month = 1
        searchComponents.day = 1

        guard let startDate = solarCalendar.date(from: searchComponents) else { return nil }

        // 搜索范围：农历年通常比公历年晚约一个月
        let searchRange: Range<Int> = -30..<390  // 搜索约13个月的范围

        for dayOffset in searchRange {
            guard let checkDate = solarCalendar.date(byAdding: .day, value: dayOffset, to: startDate) else { continue }
            let lunarComponents = lunarCalendar.dateComponents([.year, .month, .day, .isLeapMonth], from: checkDate)

            if lunarComponents.year == year &&
               lunarComponents.month == month &&
               lunarComponents.day == day &&
               (lunarComponents.isLeapMonth ?? false) == isLeapMonth {
                return checkDate
            }
        }

        return nil
    }

    // MARK: - 获取某月第一天的农历信息

    public static func getFirstDayOfMonth(year: Int, month: Int) -> LunarDate? {
        var components = DateComponents()
        components.year = year
        components.month = month
        components.day = 1

        guard let date = Calendar.current.date(from: components) else { return nil }
        return convertSolarToLunar(date: date)
    }

    // MARK: - 获取某月的天数

    public static func getDaysInMonth(year: Int, month: Int) -> Int {
        var components = DateComponents()
        components.year = year
        components.month = month

        guard let date = Calendar.current.date(from: components) else { return 30 }
        return Calendar.current.range(of: .day, in: .month, for: date)?.count ?? 30
    }

    // MARK: - 获取某月第一天是星期几 (1=周日, 7=周六)

    public static func getFirstWeekdayOfMonth(year: Int, month: Int) -> Int {
        var components = DateComponents()
        components.year = year
        components.month = month
        components.day = 1

        guard let date = Calendar.current.date(from: components) else { return 1 }
        return Calendar.current.component(.weekday, from: date)
    }
}

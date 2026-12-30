import CoolRunCore
import XCTest
@testable import CoolRun

final class HolidayServiceTests: XCTestCase {
    private func makeDate(_ year: Int, _ month: Int, _ day: Int) throws -> Date {
        let calendar = Calendar(identifier: .gregorian)
        return try XCTUnwrap(calendar.date(from: DateComponents(year: year, month: month, day: day, hour: 12)))
    }

    func test2026OfficialHolidaysAndWorkdays() throws {
        let service = HolidayService.shared

        // 元旦：1/1-1/3 休，1/4 班
        XCTAssertEqual(service.getHolidayInfo(for: try makeDate(2026, 1, 1))?.type, .holiday)
        XCTAssertEqual(service.getHolidayInfo(for: try makeDate(2026, 1, 4))?.type, .workday)

        // 春节：2/15-2/23 休（含除夕 2/16），2/14、2/28 班
        XCTAssertEqual(service.getHolidayInfo(for: try makeDate(2026, 2, 14))?.type, .workday)
        XCTAssertEqual(service.getHolidayInfo(for: try makeDate(2026, 2, 15))?.type, .holiday)
        XCTAssertEqual(service.getHolidayInfo(for: try makeDate(2026, 2, 16))?.type, .holiday)
        XCTAssertEqual(service.getHolidayInfo(for: try makeDate(2026, 2, 23))?.type, .holiday)
        XCTAssertEqual(service.getHolidayInfo(for: try makeDate(2026, 2, 28))?.type, .workday)

        // 劳动节：5/1-5/5 休，5/9 班；4/26 不应再是调休工作日
        XCTAssertNil(service.getHolidayInfo(for: try makeDate(2026, 4, 26)))
        XCTAssertEqual(service.getHolidayInfo(for: try makeDate(2026, 5, 9))?.type, .workday)

        // 国庆节：9/20、10/10 班
        XCTAssertEqual(service.getHolidayInfo(for: try makeDate(2026, 9, 20))?.type, .workday)
        XCTAssertEqual(service.getHolidayInfo(for: try makeDate(2026, 10, 10))?.type, .workday)
    }

    func test2027OfficialHolidaysAndWorkdays() throws {
        let service = HolidayService.shared

        // 2027 元旦 1/1-1/3 休
        XCTAssertEqual(service.getHolidayInfo(for: try makeDate(2027, 1, 1))?.type, .holiday)
        // 2027 春节 2/5-2/13 休，1/31、2/14 班
        XCTAssertEqual(service.getHolidayInfo(for: try makeDate(2027, 1, 31))?.type, .workday)
        XCTAssertEqual(service.getHolidayInfo(for: try makeDate(2027, 2, 5))?.type, .holiday)
        XCTAssertEqual(service.getHolidayInfo(for: try makeDate(2027, 2, 13))?.type, .holiday)
        XCTAssertEqual(service.getHolidayInfo(for: try makeDate(2027, 2, 14))?.type, .workday)
        // 2027 劳动节 5/8 班；端午 6/9 休；中秋 9/15 休；国庆 9/26、10/9 班
        XCTAssertEqual(service.getHolidayInfo(for: try makeDate(2027, 5, 8))?.type, .workday)
        XCTAssertEqual(service.getHolidayInfo(for: try makeDate(2027, 6, 9))?.type, .holiday)
        XCTAssertEqual(service.getHolidayInfo(for: try makeDate(2027, 9, 15))?.type, .holiday)
        XCTAssertEqual(service.getHolidayInfo(for: try makeDate(2027, 9, 26))?.type, .workday)
        XCTAssertEqual(service.getHolidayInfo(for: try makeDate(2027, 10, 9))?.type, .workday)
    }

    func testUpdateHolidayDataReplacesStaleCacheEntries() async throws {
        let suiteName = "CoolRun.HolidayServiceTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let service = HolidayService(userDefaults: defaults)
        let stale: [String: HolidayItem] = [
            "2026-04-26": HolidayItem(name: "劳动节调休", type: "workday"),
        ]
        defaults.set(try JSONEncoder().encode(stale), forKey: "cached_holiday_data")
        defaults.set(2, forKey: "holiday_data_version")

        // 旧版本缓存不应覆盖内置数据
        XCTAssertNil(service.getHolidayInfo(for: try makeDate(2026, 4, 26)))

        // 刷新后应覆盖写入，彻底清掉旧错误日期（测试中不依赖外网，fetchRemote: false）
        try await service.updateHolidayData(fetchRemote: false)
        XCTAssertNil(service.loadCachedData()?["2026-04-26"])
        XCTAssertEqual(service.loadCachedData()?["2026-05-09"]?.type, "workday")
        XCTAssertEqual(service.loadCachedData()?["2027-02-05"]?.type, "holiday")
    }

    func testRemoteYearJSONParsingAndYearlyReplacement() throws {
        let json = """
        {
          "year": 2028,
          "days": [
            { "name": "元旦", "date": "2028-01-01", "isOffDay": true },
            { "name": "春节", "date": "2028-01-22", "isOffDay": false }
          ]
        }
        """.data(using: .utf8)!

        let parsed = try HolidayService.parseRemoteYearJSON(json)
        XCTAssertEqual(parsed["2028-01-01"], HolidayItem(name: "元旦", type: "holiday"))
        XCTAssertEqual(parsed["2028-01-22"], HolidayItem(name: "春节调休", type: "workday"))

        var store: [String: HolidayItem] = [
            "2027-01-01": HolidayItem(name: "元旦", type: "holiday"),
            "2028-04-26": HolidayItem(name: "旧错误调休", type: "workday"),
        ]
        HolidayService.applyRemoteYear(year: 2028, items: parsed, into: &store)
        XCTAssertNotNil(store["2027-01-01"], "其他年份不应受影响")
        XCTAssertNil(store["2028-04-26"], "同年份旧错误日期应被整年替换清掉")
        XCTAssertEqual(store["2028-01-01"]?.type, "holiday")
    }
}

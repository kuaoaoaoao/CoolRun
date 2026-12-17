import CoolRunCore
import Foundation

// MARK: - 生日管理器

class BirthdayManager {
    static let shared = BirthdayManager()

    private let userDefaults = UserDefaults.standard
    private let storageKey = "saved_birthdays"

    private init() {}

    // 获取所有生日
    func getAllBirthdays() -> [Birthday] {
        guard let data = userDefaults.data(forKey: storageKey),
              let birthdays = try? JSONDecoder().decode([Birthday].self, from: data) else {
            return []
        }
        return birthdays
    }

    // 保存生日
    func saveBirthday(_ birthday: Birthday) {
        var birthdays = getAllBirthdays()
        birthdays.append(birthday)
        saveBirthdays(birthdays)
    }

    // 更新生日
    func updateBirthday(_ birthday: Birthday) {
        var birthdays = getAllBirthdays()
        if let index = birthdays.firstIndex(where: { $0.id == birthday.id }) {
            birthdays[index] = birthday
            saveBirthdays(birthdays)
        }
    }

    // 删除生日
    func deleteBirthday(_ birthday: Birthday) {
        var birthdays = getAllBirthdays()
        birthdays.removeAll { $0.id == birthday.id }
        saveBirthdays(birthdays)
    }

    // 获取某日期的所有生日
    func getBirthdays(for date: Date) -> [Birthday] {
        return getAllBirthdays().filter { $0.isBirthday(on: date) }
    }

    // 获取某日期的生日（农历）
    func getBirthdays(lunarMonth: Int, lunarDay: Int, isLeapMonth: Bool) -> [Birthday] {
        return getAllBirthdays().filter {
            $0.lunarMonth == lunarMonth &&
            $0.lunarDay == lunarDay &&
            $0.isLeapMonth == isLeapMonth
        }
    }

    // 检查某日期是否有生日
    func hasBirthday(on date: Date) -> Bool {
        return !getBirthdays(for: date).isEmpty
    }

    // MARK: - 私有方法

    private func saveBirthdays(_ birthdays: [Birthday]) {
        if let data = try? JSONEncoder().encode(birthdays) {
            userDefaults.set(data, forKey: storageKey)
            // 镜像到 iCloud，供手表/其他端读取（未开 iCloud 能力时会优雅降级）。
            if let json = String(data: data, encoding: .utf8) {
                CloudSyncStore.shared.pushBirthdaysJSON(json)
            }
        }
        Task { @MainActor in
            await LocalReminderCenter.shared.rescheduleAll()
        }
    }
}

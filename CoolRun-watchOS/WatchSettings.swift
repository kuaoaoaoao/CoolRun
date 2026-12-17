import CoolRunCore
import Foundation
import Combine

@MainActor
final class WatchSettings: ObservableObject {
    static let shared = WatchSettings()
    private let key = "watch_language"

    @Published var language: AppLanguage {
        didSet {
            UserDefaults.standard.set(language.rawValue, forKey: key)
            LocalizationDefaults.currentLanguage = language
        }
    }

    private init() {
        let stored = UserDefaults.standard.string(forKey: key) ?? ""
        let initial = AppLanguage(rawValue: stored) ?? .chinese
        language = initial
        LocalizationDefaults.currentLanguage = initial
    }
}

extension AppLanguage {
    func t(_ en: String, _ zh: String, _ ja: String, _ ko: String) -> String {
        LocalizedString.l(self, en: en, zh: zh, ja: ja, ko: ko)
    }
}

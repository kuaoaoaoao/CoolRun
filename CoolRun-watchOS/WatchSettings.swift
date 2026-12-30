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

func watchGoldChangeText(for quote: GoldPriceQuote) -> String? {
    guard let change = quote.changeAmount else { return nil }
    let sign = change >= 0 ? "+" : ""
    let amount = "\(sign)\(change.formatted(.number.precision(.fractionLength(2))))"
    guard let rate = quote.changeRatePercent else { return amount }
    let rateSign = rate >= 0 ? "+" : ""
    return "\(amount) (\(rateSign)\(rate.formatted(.number.precision(.fractionLength(2))))%)"
}

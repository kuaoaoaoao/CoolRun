import CoolRunCore
import SwiftUI

enum IOSTheme {
    static let accent = Color.accentColor
    static let gold = Color(red: 0.86, green: 0.58, blue: 0.18)
    static let marketUp = Color(red: 0.95, green: 0.32, blue: 0.32)
    static let marketDown = Color(red: 0.18, green: 0.76, blue: 0.42)
    static let marketFlat = Color(red: 0.55, green: 0.56, blue: 0.60)

    static func marketColor(for change: Double) -> Color {
        if change > 0 { return marketUp }
        if change < 0 { return marketDown }
        return marketFlat
    }

    static func cardBackground(_ scheme: ColorScheme) -> Color {
        scheme == .dark ? Color(red: 0.13, green: 0.15, blue: 0.19) : Color.white
    }
}

extension AppLanguage {
    func t(_ en: String, _ zh: String, _ ja: String, _ ko: String) -> String {
        LocalizedString.l(self, en: en, zh: zh, ja: ja, ko: ko)
    }
}

extension View {
    func iosCard(_ scheme: ColorScheme) -> some View {
        self
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(IOSTheme.cardBackground(scheme), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }
}

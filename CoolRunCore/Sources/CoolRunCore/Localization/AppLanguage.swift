import Foundation

public enum AppLanguage: String, CaseIterable, Identifiable, Sendable {
    case chinese = "zh"
    case english = "en"
    case japanese = "ja"
    case korean = "ko"

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .chinese: return "简体中文"  // i18n-allow: 语言自称：每种语言用本语言名显示
        case .english: return "English"
        case .japanese: return "日本語"  // i18n-allow: 语言自称：每种语言用本语言名显示
        case .korean: return "한국어"
        }
    }

    public var locale: Locale {
        Locale(identifier: rawValue)
    }

    public func t(_ en: String, _ zh: String, _ ja: String, _ ko: String) -> String {
        LocalizedString.l(self, en: en, zh: zh, ja: ja, ko: ko)
    }
}

/// 未显式传入语言时使用的默认语言。App 启动时由 AppSettings 同步当前设置。
public enum LocalizationDefaults {
    public static var currentLanguage: AppLanguage = .chinese
}

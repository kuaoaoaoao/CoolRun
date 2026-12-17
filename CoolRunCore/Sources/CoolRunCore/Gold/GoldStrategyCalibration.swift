import Foundation

public enum GoldStrategyVersion {
    public static let current = "gold-rules-2026.07.17.2"
}

public struct GoldStrategyCalibration: Equatable, Sendable {
    public static let neutral = GoldStrategyCalibration(
        confidenceMultiplier: 1,
        exposureMultiplier: 1,
        note: ""
    )

    public let confidenceMultiplier: Double
    public let exposureMultiplier: Double
    public let note: String

    public init(confidenceMultiplier: Double, exposureMultiplier: Double, note: String) {
        self.confidenceMultiplier = confidenceMultiplier
        self.exposureMultiplier = exposureMultiplier
        self.note = note
    }

    public var isNeutral: Bool {
        abs(confidenceMultiplier - 1) < 0.001 && abs(exposureMultiplier - 1) < 0.001
    }

    /// 中性校准没有具体说明时给一句默认解释，展示层按当前语言取。
    public func note(lang: AppLanguage) -> String {
        guard note.isEmpty else { return note }
        return LocalizedString.l(
            lang,
            en: "Collecting samples; auto-tuning stays off for now",
            zh: "样本积累中，暂不自动调参",
            ja: "サンプル蓄積中。当面は自動調整しません",
            ko: "샘플을 쌓는 중이라 당분간 자동 조정하지 않습니다"
        )
    }
}

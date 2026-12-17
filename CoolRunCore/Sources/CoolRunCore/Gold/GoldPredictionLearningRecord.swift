import Foundation

public struct GoldPredictionLearningRecord: Codable, Identifiable, Equatable, Sendable {
    public enum Status: String, Codable, Sendable {
        case pending
        case validated
    }

    public let id: UUID
    public let createdAt: Date
    public let horizonSeconds: TimeInterval
    public let startPrice: Double
    public let predictedDirection: String
    public let predictedReturn: Double
    public let confidence: Double
    public let suggestedExposure: Double
    public let technicalOpportunity: Double
    public let marketContextScore: Double?
    public let macroScore: Double?
    public let newsScore: Double?
    public let strategyVersion: String
    public let regime: String
    public let sourceSummary: String
    public var status: Status
    public var resolvedAt: Date?
    public var endPrice: Double?
    public var actualReturn: Double?
    public var wasDirectionalHit: Bool?
    public var absoluteError: Double?

    public enum CodingKeys: String, CodingKey {
        case id
        case createdAt
        case horizonSeconds
        case startPrice
        case predictedDirection
        case predictedReturn
        case confidence
        case suggestedExposure
        case technicalOpportunity
        case marketContextScore
        case macroScore
        case newsScore
        case strategyVersion
        case regime
        case sourceSummary
        case status
        case resolvedAt
        case endPrice
        case actualReturn
        case wasDirectionalHit
        case absoluteError
    }

    public init(
        id: UUID = UUID(),
        createdAt: Date,
        horizonSeconds: TimeInterval,
        startPrice: Double,
        predictedDirection: String,
        predictedReturn: Double,
        confidence: Double,
        suggestedExposure: Double,
        technicalOpportunity: Double,
        marketContextScore: Double?,
        macroScore: Double?,
        newsScore: Double?,
        strategyVersion: String = GoldStrategyVersion.current,
        regime: String,
        sourceSummary: String,
        status: Status = .pending,
        resolvedAt: Date? = nil,
        endPrice: Double? = nil,
        actualReturn: Double? = nil,
        wasDirectionalHit: Bool? = nil,
        absoluteError: Double? = nil
    ) {
        self.id = id
        self.createdAt = createdAt
        self.horizonSeconds = horizonSeconds
        self.startPrice = startPrice
        self.predictedDirection = predictedDirection
        self.predictedReturn = predictedReturn
        self.confidence = confidence
        self.suggestedExposure = suggestedExposure
        self.technicalOpportunity = technicalOpportunity
        self.marketContextScore = marketContextScore
        self.macroScore = macroScore
        self.newsScore = newsScore
        self.strategyVersion = strategyVersion
        self.regime = regime
        self.sourceSummary = sourceSummary
        self.status = status
        self.resolvedAt = resolvedAt
        self.endPrice = endPrice
        self.actualReturn = actualReturn
        self.wasDirectionalHit = wasDirectionalHit
        self.absoluteError = absoluteError
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(UUID.self, forKey: .id)
        createdAt = try container.decode(Date.self, forKey: .createdAt)
        horizonSeconds = try container.decode(TimeInterval.self, forKey: .horizonSeconds)
        startPrice = try container.decode(Double.self, forKey: .startPrice)
        predictedDirection = try container.decode(String.self, forKey: .predictedDirection)
        predictedReturn = try container.decode(Double.self, forKey: .predictedReturn)
        confidence = try container.decode(Double.self, forKey: .confidence)
        suggestedExposure = try container.decode(Double.self, forKey: .suggestedExposure)
        technicalOpportunity = try container.decode(Double.self, forKey: .technicalOpportunity)
        marketContextScore = try container.decodeIfPresent(Double.self, forKey: .marketContextScore)
        macroScore = try container.decodeIfPresent(Double.self, forKey: .macroScore)
        newsScore = try container.decodeIfPresent(Double.self, forKey: .newsScore)
        strategyVersion = try container.decodeIfPresent(String.self, forKey: .strategyVersion) ?? "legacy"
        regime = try container.decode(String.self, forKey: .regime)
        sourceSummary = try container.decode(String.self, forKey: .sourceSummary)
        status = try container.decode(Status.self, forKey: .status)
        resolvedAt = try container.decodeIfPresent(Date.self, forKey: .resolvedAt)
        endPrice = try container.decodeIfPresent(Double.self, forKey: .endPrice)
        actualReturn = try container.decodeIfPresent(Double.self, forKey: .actualReturn)
        wasDirectionalHit = try container.decodeIfPresent(Bool.self, forKey: .wasDirectionalHit)
        absoluteError = try container.decodeIfPresent(Double.self, forKey: .absoluteError)
    }
}

public struct GoldPredictionLearningSummary: Equatable, Sendable {
    public let totalCount: Int
    public let pendingCount: Int
    public let validatedCount: Int
    public let hitRate: Double?
    public let averageAbsoluteError: Double?
    public let averagePredictionBias: Double?
    public let latestValidatedAt: Date?

    public init(
        totalCount: Int,
        pendingCount: Int,
        validatedCount: Int,
        hitRate: Double?,
        averageAbsoluteError: Double?,
        averagePredictionBias: Double?,
        latestValidatedAt: Date?
    ) {
        self.totalCount = totalCount
        self.pendingCount = pendingCount
        self.validatedCount = validatedCount
        self.hitRate = hitRate
        self.averageAbsoluteError = averageAbsoluteError
        self.averagePredictionBias = averagePredictionBias
        self.latestValidatedAt = latestValidatedAt
    }

    public func calibrationText(lang: AppLanguage) -> String {
        guard validatedCount >= 8, let hitRate else {
            return LocalizedString.l(
                lang,
                en: "Collecting samples; record only, no auto-tuning yet",
                zh: "样本积累中，先记录不自动调参",
                ja: "サンプル蓄積中。記録のみで自動調整はまだ行いません",
                ko: "샘플을 쌓는 중이라 기록만 하고 자동 조정은 하지 않습니다"
            )
        }

        if hitRate >= 0.62 {
            return LocalizedString.l(
                lang,
                en: "Recent hit rate is decent; keep observing",
                zh: "近期方向命中率较好，可继续观察",
                ja: "直近の的中率は良好です。引き続き観察しましょう",
                ko: "최근 적중률이 양호합니다. 계속 지켜보세요"
            )
        }

        if hitRate <= 0.42 {
            return LocalizedString.l(
                lang,
                en: "Recent direction bias is large; lower the confidence weight later",
                zh: "近期方向偏差较大，后续应降低信心权重",
                ja: "直近は方向のずれが大きく、今後は信頼度の重みを下げるべきです",
                ko: "최근 방향 편차가 커서 이후 신뢰도 가중치를 낮추는 편이 좋습니다"
            )
        }

        if let averagePredictionBias {
            if averagePredictionBias > 0.002 {
                return LocalizedString.l(
                    lang,
                    en: "Forecasts lean optimistic; buy calls should be more conservative",
                    zh: "预测略偏乐观，买入建议需更保守",
                    ja: "予測はやや楽観寄りです。買いの提案はより慎重にすべきです",
                    ko: "예측이 다소 낙관적이라 매수 제안은 더 보수적이어야 합니다"
                )
            }
            if averagePredictionBias < -0.002 {
                return LocalizedString.l(
                    lang,
                    en: "Forecasts lean conservative; watch whether upside is being missed",
                    zh: "预测略偏保守，可观察是否漏掉上行",
                    ja: "予測はやや保守寄りです。上昇機会を逃していないか観察しましょう",
                    ko: "예측이 다소 보수적이라 상승 기회를 놓치는지 지켜볼 만합니다"
                )
            }
        }

        return LocalizedString.l(
            lang,
            en: "Prediction quality is near neutral; keep collecting samples",
            zh: "预测表现接近中性，继续积累样本",
            ja: "予測性能はほぼ中立です。サンプルを蓄積し続けましょう",
            ko: "예측 성과가 거의 중립적이라 샘플을 계속 쌓으세요"
        )
    }

    public func strategyCalibration(lang: AppLanguage) -> GoldStrategyCalibration {
        guard validatedCount >= 8, let hitRate else {
            return .neutral
        }

        if hitRate <= 0.42 {
            return GoldStrategyCalibration(
                confidenceMultiplier: 0.82,
                exposureMultiplier: 0.72,
                note: LocalizedString.l(
                    lang,
                    en: "Recent hit rate is low; confidence and exposure were reduced automatically",
                    zh: "近期方向命中率偏低，已自动降低信心和仓位",
                    ja: "直近の的中率が低いため、信頼度と建玉を自動で下げました",
                    ko: "최근 적중률이 낮아 신뢰도와 비중을 자동으로 낮췄습니다"
                )
            )
        }

        if let averagePredictionBias, averagePredictionBias > 0.002 {
            return GoldStrategyCalibration(
                confidenceMultiplier: 0.90,
                exposureMultiplier: 0.82,
                note: LocalizedString.l(
                    lang,
                    en: "Recent forecasts lean optimistic; buy calls were made more conservative",
                    zh: "近期预测偏乐观，买入建议已自动保守",
                    ja: "直近の予測が楽観寄りのため、買いの提案を自動で慎重にしました",
                    ko: "최근 예측이 낙관적이라 매수 제안을 자동으로 보수적으로 바꿨습니다"
                )
            )
        }

        if hitRate >= 0.62, abs(averagePredictionBias ?? 0) <= 0.002 {
            return GoldStrategyCalibration(
                confidenceMultiplier: 1.05,
                exposureMultiplier: 1.03,
                note: LocalizedString.l(
                    lang,
                    en: "Recent hit rate is decent; keep a slightly positive calibration",
                    zh: "近期方向命中率较好，维持略积极校准",
                    ja: "直近の的中率が良好なため、やや前向きな補正を維持します",
                    ko: "최근 적중률이 양호해 다소 적극적인 보정을 유지합니다"
                )
            )
        }

        return GoldStrategyCalibration(
            confidenceMultiplier: 1,
            exposureMultiplier: 0.94,
            note: LocalizedString.l(
                lang,
                en: "Recent performance is neutral; exposure stays slightly conservative",
                zh: "近期表现中性，仓位略保守",
                ja: "直近の成績は中立です。建玉はやや保守的にします",
                ko: "최근 성과가 중립적이라 비중은 다소 보수적으로 둡니다"
            )
        )
    }
}

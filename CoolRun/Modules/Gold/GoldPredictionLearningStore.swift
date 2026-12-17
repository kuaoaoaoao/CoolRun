import CoolRunCore
import Foundation
import Observation

enum GoldPredictionLearningEngine {
    nonisolated static let defaultHorizonSeconds: TimeInterval = 30 * 60
    nonisolated static let directionTolerance: Double = 0.0005

    nonisolated static func makeRecord(
        report: GoldAdvancedStrategyReport,
        currentPrice: Double,
        createdAt: Date
    ) -> GoldPredictionLearningRecord? {
        guard currentPrice > 0 else { return nil }

        if case .hold = report.compositeDirection {
            return nil
        }

        let predictedReturn = report.forecast?.expectedReturn ?? fallbackPredictedReturn(
            direction: report.compositeDirection,
            confidence: report.confidence
        )

        return GoldPredictionLearningRecord(
            createdAt: createdAt,
            horizonSeconds: defaultHorizonSeconds,
            startPrice: currentPrice,
            predictedDirection: directionKey(report.compositeDirection),
            predictedReturn: predictedReturn,
            confidence: report.confidence,
            suggestedExposure: report.risk.suggestedExposure,
            technicalOpportunity: report.technicalOpportunity,
            marketContextScore: report.marketContext?.overallScore,
            macroScore: report.marketContext?.macroScore,
            newsScore: report.marketContext?.newsScore,
            strategyVersion: report.strategyVersion,
            regime: report.regime.regime.rawValue,
            sourceSummary: report.summary
        )
    }

    nonisolated static func validate(
        records: [GoldPriceRecord],
        prediction: GoldPredictionLearningRecord
    ) -> GoldPredictionLearningRecord {
        guard prediction.status == .pending else { return prediction }
        let targetDate = prediction.createdAt.addingTimeInterval(prediction.horizonSeconds)
        guard let outcome = records.first(where: { $0.timestamp >= targetDate }) else {
            return prediction
        }

        let actualReturn = (outcome.price - prediction.startPrice) / prediction.startPrice
        var validated = prediction
        validated.status = .validated
        validated.resolvedAt = outcome.timestamp
        validated.endPrice = outcome.price
        validated.actualReturn = actualReturn
        validated.wasDirectionalHit = isDirectionalHit(
            predictedDirection: prediction.predictedDirection,
            actualReturn: actualReturn
        )
        validated.absoluteError = abs(prediction.predictedReturn - actualReturn)
        return validated
    }

    nonisolated static func makeSummary(records: [GoldPredictionLearningRecord]) -> GoldPredictionLearningSummary {
        let validated = records.filter { $0.status == .validated }
        let pendingCount = records.count - validated.count
        let hitValues = validated.compactMap(\.wasDirectionalHit)
        let errorValues = validated.compactMap(\.absoluteError)
        let biasValues = validated.compactMap { record -> Double? in
            guard let actualReturn = record.actualReturn else { return nil }
            return record.predictedReturn - actualReturn
        }

        return GoldPredictionLearningSummary(
            totalCount: records.count,
            pendingCount: pendingCount,
            validatedCount: validated.count,
            hitRate: hitValues.isEmpty ? nil : Double(hitValues.filter { $0 }.count) / Double(hitValues.count),
            averageAbsoluteError: errorValues.isEmpty ? nil : errorValues.reduce(0, +) / Double(errorValues.count),
            averagePredictionBias: biasValues.isEmpty ? nil : biasValues.reduce(0, +) / Double(biasValues.count),
            latestValidatedAt: validated.compactMap(\.resolvedAt).max()
        )
    }

    private nonisolated static func fallbackPredictedReturn(direction: SignalDirection, confidence: Double) -> Double {
        let magnitude = min(max(confidence, 0.12), 0.75) * 0.004
        switch direction {
        case .buy: return magnitude
        case .sell: return -magnitude
        case .hold: return 0
        }
    }

    private nonisolated static func directionKey(_ direction: SignalDirection) -> String {
        switch direction {
        case .buy: "buy"
        case .sell: "sell"
        case .hold: "hold"
        }
    }

    private nonisolated static func isDirectionalHit(predictedDirection: String, actualReturn: Double) -> Bool {
        switch predictedDirection {
        case "buy":
            return actualReturn > directionTolerance
        case "sell":
            return actualReturn < -directionTolerance
        default:
            return abs(actualReturn) <= directionTolerance
        }
    }
}

@MainActor
@Observable
final class GoldPredictionLearningStore {
    static let shared = GoldPredictionLearningStore()

    // 所有预测记录（公开只读，用于复盘页展示）
    private(set) var allRecords: [GoldPredictionLearningRecord] = []
    // 当前筛选后的记录
    private(set) var filteredRecords: [GoldPredictionLearningRecord] = []
    // 筛选条件
    var filterStrategyVersion: String? = nil {
        didSet { applyFilter() }
    }
    var filterRegime: String? = nil {
        didSet { applyFilter() }
    }
    var filterDirection: String? = nil {
        didSet { applyFilter() }
    }
    var filterStatus: GoldPredictionLearningRecord.Status? = nil {
        didSet { applyFilter() }
    }
    // 统计摘要（基于筛选后的记录）
    private(set) var summary = GoldPredictionLearningEngine.makeSummary(records: [])
    // 按策略版本分组统计
    private(set) var summaryByStrategyVersion: [String: GoldPredictionLearningSummary] = [:]
    // 按市场状态分组统计
    private(set) var summaryByRegime: [String: GoldPredictionLearningSummary] = [:]
    // 按预测方向分组统计
    private(set) var summaryByDirection: [String: GoldPredictionLearningSummary] = [:]

    @ObservationIgnored private let fileURL: URL
    @ObservationIgnored private let encoder = JSONEncoder()
    @ObservationIgnored private let decoder = JSONDecoder()
    @ObservationIgnored private let maxRecords = 5_000
    @ObservationIgnored private let minimumRecordInterval: TimeInterval = 10 * 60

    private init() {
        fileURL = GoldDataStorage.fileURL(named: "gold_prediction_learning.json")

        encoder.dateEncodingStrategy = .iso8601
        decoder.dateDecodingStrategy = .iso8601
        loadFromDisk()
        applyFilter()
    }

    func observe(report: GoldAdvancedStrategyReport?, currentPrice: Double?, timestamp: Date?, priceRecords: [GoldPriceRecord]) {
        validate(with: priceRecords)

        guard let report,
              let currentPrice,
              let timestamp,
              shouldRecord(report: report, currentPrice: currentPrice, timestamp: timestamp),
              let record = GoldPredictionLearningEngine.makeRecord(
                  report: report,
                  currentPrice: currentPrice,
                  createdAt: timestamp
              ) else {
            return
        }

        allRecords.append(record)
        if allRecords.count > maxRecords {
            allRecords.removeFirst(allRecords.count - maxRecords)
        }

        applyFilter()
        saveToDisk()
    }

    private func shouldRecord(
        report: GoldAdvancedStrategyReport,
        currentPrice: Double,
        timestamp: Date
    ) -> Bool {
        guard let latest = allRecords.last else { return true }
        guard timestamp.timeIntervalSince(latest.createdAt) >= minimumRecordInterval else { return false }

        return latest.strategyVersion != report.strategyVersion
            || latest.regime != report.regime.regime.rawValue
            || abs(latest.startPrice - currentPrice) >= 0.01
    }

    func validate(with priceRecords: [GoldPriceRecord]) {
        guard !priceRecords.isEmpty, records.contains(where: { $0.status == .pending }) else { return }

        let sortedRecords = priceRecords.sorted { $0.timestamp < $1.timestamp }
        var changed = false
        allRecords = allRecords.map { record in
            let validated = GoldPredictionLearningEngine.validate(records: sortedRecords, prediction: record)
            if validated != record { changed = true }
            return validated
        }

        guard changed else { return }
        applyFilter()
        saveToDisk()
    }

    // MARK: - Filtering

    private func applyFilter() {
        filteredRecords = allRecords.filter { record in
            if let version = filterStrategyVersion, record.strategyVersion != version {
                return false
            }
            if let regime = filterRegime, record.regime != regime {
                return false
            }
            if let direction = filterDirection, record.predictedDirection != direction {
                return false
            }
            if let status = filterStatus, record.status != status {
                return false
            }
            return true
        }
        refreshSummaries()
    }

    private func refreshSummaries() {
        summary = GoldPredictionLearningEngine.makeSummary(records: filteredRecords)
        summaryByStrategyVersion = groupSummaries(by: \.strategyVersion, from: allRecords)
        summaryByRegime = groupSummaries(by: \.regime, from: allRecords)
        summaryByDirection = groupSummaries(by: \.predictedDirection, from: allRecords)
    }

    private func groupSummaries<Key: Hashable>(
        by keyPath: KeyPath<GoldPredictionLearningRecord, Key>,
        from records: [GoldPredictionLearningRecord]
    ) -> [Key: GoldPredictionLearningSummary] {
        let grouped = Dictionary(grouping: records) { $0[keyPath: keyPath] }
        return Dictionary(uniqueKeysWithValues: grouped.map { key, records in
            (key, GoldPredictionLearningEngine.makeSummary(records: records))
        })
    }

    // MARK: - Public Access

    var records: [GoldPredictionLearningRecord] {
        get { filteredRecords }
        set {
            allRecords = newValue
            applyFilter()
        }
    }

    func clearFilter() {
        filterStrategyVersion = nil
        filterRegime = nil
        filterDirection = nil
        filterStatus = nil
    }

    // Available filter options（每次访问实时计算，避免新记录进入后选项不刷新）
    static var availableStrategyVersions: [String] {
        Set(GoldPredictionLearningStore.shared.allRecords.map(\.strategyVersion)).sorted()
    }

    static var availableRegimes: [String] {
        Set(GoldPredictionLearningStore.shared.allRecords.map(\.regime)).sorted()
    }

    static let availableDirections: [String] = ["buy", "sell"]

    // MARK: - Disk Persistence

    func refreshSummary() {
        summary = GoldPredictionLearningEngine.makeSummary(records: records)
    }

    private func loadFromDisk() {
        let sources = GoldDataStorage.readableFileURLs(named: fileURL.lastPathComponent)
        var recordsByID: [UUID: GoldPredictionLearningRecord] = [:]
        for source in sources {
            guard let data = try? Data(contentsOf: source),
                  let sourceRecords = try? decoder.decode([GoldPredictionLearningRecord].self, from: data) else { continue }
            for record in sourceRecords {
                recordsByID[record.id] = record
            }
        }

        allRecords = recordsByID.values.sorted { $0.createdAt < $1.createdAt }
        if allRecords.count > maxRecords {
            allRecords.removeFirst(allRecords.count - maxRecords)
        }
        if !allRecords.isEmpty, sources.contains(where: { $0.standardizedFileURL != fileURL.standardizedFileURL }) {
            saveToDisk()
        }
    }

    func saveToDisk() {
        guard let data = try? encoder.encode(allRecords) else { return }
        try? data.write(to: fileURL, options: .atomic)
    }
}

import CoolRunCore
import Foundation
import Observation

@MainActor
@Observable
final class IOSGoldStore {
    static let shared = IOSGoldStore()

    var quote: GoldPriceQuote?
    var records: [GoldPriceRecord] = []
    var isLoading = false
    var errorMessage: String?
    var lastUpdated: Date?

    @ObservationIgnored private let service = GoldPriceService()
    @ObservationIgnored private let fileURL = GoldDataStorage.fileURL(named: "gold_price_history.json")
    @ObservationIgnored private let encoder: JSONEncoder = {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        return encoder
    }()
    @ObservationIgnored private let decoder: JSONDecoder = {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return decoder
    }()

    private init() {
        load()
    }

    func load() {
        guard let data = try? Data(contentsOf: fileURL),
              let decoded = try? decoder.decode([GoldPriceRecord].self, from: data) else { return }
        records = decoded.sorted { $0.timestamp < $1.timestamp }
        lastUpdated = records.last?.timestamp
    }

    func refresh() async {
        guard !isLoading else { return }
        isLoading = true
        errorMessage = nil
        defer { isLoading = false }
        do {
            let fetched = try await service.fetchCNYPerGram()
            quote = fetched
            lastUpdated = fetched.updatedAt
            if let last = records.last,
               abs(last.price - fetched.cnyPerGram) < 0.0001,
               fetched.updatedAt.timeIntervalSince(last.timestamp) < 30 {
                return
            }
            records.append(GoldPriceRecord(price: fetched.cnyPerGram, timestamp: fetched.updatedAt, source: fetched.source))
            let limit = IOSSettings.shared.goldHistoryLimit
            if records.count > limit {
                records.removeFirst(records.count - limit)
            }
            save()
            WatchSyncBridge.shared.sendSnapshot()
        } catch {
            errorMessage = (error as? LocalizedError)?.errorDescription ?? error.localizedDescription
        }
    }

    var statistics: PriceStatistics? {
        GoldAnalysisEngine.makeStatistics(records: records)
    }

    var snapshot: TechnicalSnapshot? {
        GoldAnalysisEngine.makeSnapshot(records: records)
    }

    func signal(lang: AppLanguage) -> TradingSignal? {
        guard let snapshot, let price = quote?.cnyPerGram ?? records.last?.price else { return nil }
        return TradingSignalEngine.generateSignal(
            prices: records.map(\.price),
            currentPrice: price,
            snapshot: snapshot,
            lang: lang
        )
    }

    func mergeBackup(_ imported: [GoldPriceRecord]) {
        let existingIDs = Set(records.map(\.id))
        records.append(contentsOf: imported.filter { !existingIDs.contains($0.id) })
        records.sort { $0.timestamp < $1.timestamp }
        save()
        WatchSyncBridge.shared.sendSnapshot()
    }

    private func save() {
        guard let data = try? encoder.encode(records) else { return }
        try? data.write(to: fileURL, options: .atomic)
    }
}

@MainActor
@Observable
final class IOSCalendarStore {
    static let shared = IOSCalendarStore()

    var birthdays: [Birthday] = []
    var countdowns: [CountdownEvent] = []

    @ObservationIgnored private let birthdaysURL = GoldDataStorage.fileURL(named: "birthdays.json")
    @ObservationIgnored private let countdownsURL = GoldDataStorage.fileURL(named: "countdowns.json")

    private init() {
        load()
    }

    func addBirthday(_ birthday: Birthday) {
        birthdays.append(birthday)
        saveBirthdays()
        WatchSyncBridge.shared.sendSnapshot()
    }

    func deleteBirthday(id: UUID) {
        birthdays.removeAll { $0.id == id }
        saveBirthdays()
        WatchSyncBridge.shared.sendSnapshot()
    }

    func addCountdown(_ event: CountdownEvent) {
        countdowns.append(event)
        saveCountdowns()
        WatchSyncBridge.shared.sendSnapshot()
    }

    func deleteCountdown(id: UUID) {
        countdowns.removeAll { $0.id == id }
        saveCountdowns()
        WatchSyncBridge.shared.sendSnapshot()
    }

    func mergeBackup(birthdays importedBirthdays: [Birthday], countdowns importedCountdowns: [CountdownEvent]) {
        let birthdayIDs = Set(birthdays.map(\.id))
        birthdays.append(contentsOf: importedBirthdays.filter { !birthdayIDs.contains($0.id) })
        let countdownIDs = Set(countdowns.map(\.id))
        countdowns.append(contentsOf: importedCountdowns.filter { !countdownIDs.contains($0.id) })
        saveBirthdays()
        saveCountdowns()
        WatchSyncBridge.shared.sendSnapshot()
    }

    func upcomingCountdowns(from now: Date = Date()) -> [(CountdownEvent, Date, Int)] {
        countdowns.compactMap { event in
            guard let next = event.nextOccurrence(after: now),
                  let days = event.daysRemaining(from: now) else { return nil }
            return (event, next, days)
        }.sorted { $0.2 < $1.2 }
    }

    func todayBirthdays(on date: Date = Date()) -> [Birthday] {
        birthdays.filter { $0.isBirthday(on: date) }
    }

    private func load() {
        if let data = try? Data(contentsOf: birthdaysURL),
           let decoded = try? JSONDecoder().decode([Birthday].self, from: data) {
            birthdays = decoded
        }
        if let data = try? Data(contentsOf: countdownsURL),
           let decoded = try? JSONDecoder().decode([CountdownEvent].self, from: data) {
            countdowns = decoded
        }
    }

    private func saveBirthdays() {
        guard let data = try? JSONEncoder().encode(birthdays) else { return }
        try? data.write(to: birthdaysURL, options: .atomic)
    }

    private func saveCountdowns() {
        guard let data = try? JSONEncoder().encode(countdowns) else { return }
        try? data.write(to: countdownsURL, options: .atomic)
    }
}

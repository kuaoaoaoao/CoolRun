import Combine
import CoolRunCore
import Foundation
import WatchConnectivity
import WidgetKit

@MainActor
final class WatchSessionManager: NSObject, ObservableObject, WCSessionDelegate {
    static let shared = WatchSessionManager()

    @Published var snapshot = WatchSnapshot()
    @Published var isReachable = false
    @Published var lastError: String?

    private let fileURL = GoldDataStorage.fileURL(named: "watch_snapshot.json")
    private let encoder: JSONEncoder = {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        return encoder
    }()
    private let decoder: JSONDecoder = {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return decoder
    }()

    override init() {
        super.init()
        load()
        activate()
    }

    func activate() {
        guard WCSession.isSupported() else { return }
        let session = WCSession.default
        session.delegate = self
        session.activate()
    }

    func requestSync() {
        guard WCSession.isSupported() else { return }
        let session = WCSession.default
        guard session.activationState == .activated else { return }
        if session.isReachable {
            session.sendMessage(["request": true], replyHandler: nil) { [weak self] error in
                Task { @MainActor in self?.lastError = error.localizedDescription }
            }
        } else {
            session.transferUserInfo(["request": true])
        }
    }

    func refreshGold() async {
        do {
            let quote = try await GoldPriceService().fetchCNYPerGram()
            snapshot.goldQuote = quote
            let shouldSkipRecord: Bool
            if let last = snapshot.goldRecords.last,
               abs(last.price - quote.cnyPerGram) < 0.0001,
               quote.updatedAt.timeIntervalSince(last.timestamp) < 30 {
                shouldSkipRecord = true
            } else {
                shouldSkipRecord = false
            }
            if !shouldSkipRecord {
                snapshot.goldRecords.append(GoldPriceRecord(price: quote.cnyPerGram, timestamp: quote.updatedAt, source: quote.source))
                if snapshot.goldRecords.count > 200 {
                    snapshot.goldRecords.removeFirst(snapshot.goldRecords.count - 200)
                }
            }
            lastError = nil
            save()
        } catch {
            lastError = (error as? LocalizedError)?.errorDescription ?? error.localizedDescription
        }
    }

    func saveQuickNote(_ text: String) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        let now = Date()
        let note = NoteRecord(
            title: NotesStore.resolvedTitle(title: "", body: trimmed),
            body: trimmed,
            groupID: nil,
            isPinned: false,
            createdAt: now,
            updatedAt: now
        )
        snapshot.notes.insert(note, at: 0)
        save()
        try? NotesStore.shared.mergeBackup(NotesArchive(notes: [note]))
        guard WCSession.isSupported(),
              WCSession.default.activationState == .activated,
              let data = try? encoder.encode(NotesArchive(notes: [note])) else { return }
        WCSession.default.transferUserInfo(["note": data])
    }

    // MARK: - WCSessionDelegate

    nonisolated func session(
        _ session: WCSession,
        activationDidCompleteWith activationState: WCSessionActivationState,
        error: Error?
    ) {
        Task { @MainActor in
            self.isReachable = session.isReachable
            if let error { self.lastError = error.localizedDescription }
            if activationState == .activated { self.requestSync() }
        }
    }

    nonisolated func sessionReachabilityDidChange(_ session: WCSession) {
        Task { @MainActor in
            self.isReachable = session.isReachable
        }
    }

    nonisolated func session(_ session: WCSession, didReceiveApplicationContext applicationContext: [String: Any]) {
        Task { @MainActor in self.handle(applicationContext) }
    }

    nonisolated func session(_ session: WCSession, didReceiveUserInfo userInfo: [String: Any] = [:]) {
        Task { @MainActor in self.handle(userInfo) }
    }

    nonisolated func session(_ session: WCSession, didReceiveMessage message: [String: Any]) {
        Task { @MainActor in self.handle(message) }
    }

    private func handle(_ payload: [String: Any]) {
        guard let data = payload["snapshot"] as? Data else { return }
        applySnapshotData(data)
    }

    private func applySnapshotData(_ data: Data) {
        guard let decoded = try? decoder.decode(WatchSnapshot.self, from: data) else { return }
        snapshot.mergeIncoming(decoded)
        lastError = nil
        save()
        if let progress = decoded.englishProgress {
            EnglishProgressStore.shared.mergeBackup(progress)
        }
    }

    private func load() {
        guard let data = try? Data(contentsOf: fileURL),
              let decoded = try? decoder.decode(WatchSnapshot.self, from: data) else { return }
        snapshot = decoded
    }

    private func save() {
        guard let data = try? encoder.encode(snapshot) else { return }
        try? data.write(to: fileURL, options: .atomic)
        updateWidgetSnapshot()
    }

    private func updateWidgetSnapshot() {
        let widget = WidgetSnapshot.make(
            goldQuote: snapshot.goldQuote,
            lastRecord: snapshot.goldRecords.last,
            nextCountdown: CountdownEvent.upcoming(from: snapshot.countdowns).first,
            english: EnglishProgressStore.shared.summary(dailyTarget: 10),
            notesCount: snapshot.notes.count
        )
        WidgetSharedStore.save(widget)
        WidgetCenter.shared.reloadAllTimelines()
    }
}

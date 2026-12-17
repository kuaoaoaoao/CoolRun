import CoolRunCore
import Combine
import Foundation
import WatchConnectivity
import WidgetKit

/// iPhone 侧同步桥：把精简快照发给 Apple Watch，并接收手表端新建的速记。
@MainActor
final class WatchSyncBridge: NSObject, ObservableObject, WCSessionDelegate {
    static let shared = WatchSyncBridge()

    @Published var isReachable = false
    @Published var isPaired = false
    @Published var isWatchAppInstalled = false
    @Published var lastSyncAt: Date?
    @Published var lastError: String?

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
        activate()
    }

    func activate() {
        guard WCSession.isSupported() else { return }
        let session = WCSession.default
        session.delegate = self
        session.activate()
    }

    func sendSnapshot() {
        updateWidgetSnapshot()
        guard WCSession.isSupported() else { return }
        let session = WCSession.default
        guard session.activationState == .activated else { return }
        let snapshot = WatchSnapshot(
            generatedAt: Date(),
            goldQuote: IOSGoldStore.shared.quote,
            goldRecords: Array(IOSGoldStore.shared.records.suffix(60)),
            countdowns: IOSCalendarStore.shared.countdowns,
            birthdays: IOSCalendarStore.shared.birthdays,
            notes: Array(NotesStore.shared.notes.prefix(50)),
            englishProgress: EnglishProgressStore.shared.backupData
        )
        guard let data = try? encoder.encode(snapshot) else { return }
        let payload: [String: Any] = ["snapshot": data]
        if session.isReachable {
            session.sendMessage(payload, replyHandler: nil) { [weak self] error in
                Task { @MainActor in self?.lastError = error.localizedDescription }
            }
        } else {
            session.transferUserInfo(payload)
        }
        do {
            try session.updateApplicationContext(payload)
            lastSyncAt = Date()
            lastError = nil
        } catch {
            lastError = error.localizedDescription
        }
    }

    private func updateWidgetSnapshot() {
        let gold = IOSGoldStore.shared
        let calendar = IOSCalendarStore.shared
        let next = calendar.upcomingCountdowns().first
        let english = EnglishProgressStore.shared.summary(dailyTarget: 10)
        let snapshot = WidgetSnapshot(
            goldPrice: gold.quote?.cnyPerGram ?? gold.records.last?.price,
            goldChange: gold.quote?.changeAmount,
            goldRate: gold.quote?.changeRatePercent,
            goldUpdatedAt: gold.quote?.updatedAt ?? gold.records.last?.timestamp,
            countdownName: next?.0.name,
            countdownDays: next?.2,
            englishLearned: english.learnedCount,
            englishTarget: english.dailyTarget,
            notesCount: NotesStore.shared.notes.count
        )
        WidgetSharedStore.save(snapshot)
        WidgetCenter.shared.reloadAllTimelines()
    }

    // MARK: - WCSessionDelegate

    nonisolated func session(
        _ session: WCSession,
        activationDidCompleteWith activationState: WCSessionActivationState,
        error: Error?
    ) {
        Task { @MainActor in
            self.refreshState(session)
            if let error { self.lastError = error.localizedDescription }
            if activationState == .activated { self.sendSnapshot() }
        }
    }

    nonisolated func sessionDidBecomeInactive(_ session: WCSession) {}

    nonisolated func sessionDidDeactivate(_ session: WCSession) {
        Task { @MainActor in session.activate() }
    }

    nonisolated func sessionReachabilityDidChange(_ session: WCSession) {
        Task { @MainActor in self.refreshState(session) }
    }

    nonisolated func session(_ session: WCSession, didReceiveMessage message: [String: Any]) {
        Task { @MainActor in self.handle(message) }
    }

    nonisolated func session(_ session: WCSession, didReceiveUserInfo userInfo: [String: Any] = [:]) {
        Task { @MainActor in self.handle(userInfo) }
    }

    private func refreshState(_ session: WCSession) {
        isReachable = session.isReachable
        isPaired = session.isPaired
        isWatchAppInstalled = session.isWatchAppInstalled
    }

    private func handle(_ payload: [String: Any]) {
        if payload["request"] != nil {
            sendSnapshot()
        }
        if let data = payload["note"] as? Data,
           let archive = try? decoder.decode(NotesArchive.self, from: data) {
            try? NotesStore.shared.mergeBackup(archive)
            sendSnapshot()
        }
    }
}

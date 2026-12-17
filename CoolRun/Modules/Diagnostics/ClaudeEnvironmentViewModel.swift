import CoolRunCore
import Foundation
import Observation

@MainActor
@Observable
final class ClaudeEnvironmentViewModel {
    static let shared = ClaudeEnvironmentViewModel()

    private(set) var report: ClaudeEnvironmentReport?
    private(set) var isScanning = false
    private(set) var progressText: String?
    private(set) var rechecking: ClaudeRecheck?
    var isBusy: Bool { isScanning || rechecking != nil }
    var lastError: String?

    @ObservationIgnored private let store = ClaudeEnvironmentStore.shared

    private init() {
        report = store.load()
    }

    func recheck(_ target: ClaudeRecheck) {
        guard !isBusy, let old = report else { return }
        rechecking = target
        Task {
            let updated = await ClaudeEnvironmentService.recheck(target, in: old)
            report = updated
            store.save(updated)
            rechecking = nil
        }
    }

    func scan() {
        guard !isBusy else { return }
        isScanning = true
        progressText = LocalizedString.l(
            AppSettings.shared.language,
            en: "Preparing…", zh: "正在准备…", ja: "準備中…", ko: "준비 중…"
        )
        lastError = nil

        Task { [weak self] in
            async let gateway = ClaudeLocalGateway.inspect()
            var report = await ClaudeEnvironmentService.run { [weak self] text in
                self?.progressText = text
            }
            guard let self else { return }
            report.gateway = await gateway
            if let old = self.report { report.compare(with: old, target: nil, at: report.generatedAt) }
            self.report = report
            self.store.save(report)
            self.isScanning = false
            self.progressText = nil
        }
    }
}

@MainActor
final class ClaudeEnvironmentStore {
    static let shared = ClaudeEnvironmentStore()

    private let fileURL: URL

    private init() {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSHomeDirectory()).appendingPathComponent("Library/Application Support")
        let directory = base.appendingPathComponent("CoolRun", isDirectory: true)
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        fileURL = directory.appendingPathComponent("claude-environment.json")
    }

    func load() -> ClaudeEnvironmentReport? {
        guard let data = try? Data(contentsOf: fileURL) else { return nil }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        guard var report = try? decoder.decode(ClaudeEnvironmentReport.self, from: data) else { return nil }
        // A partial refresh can save an older report again. Drop legacy proxy values and LAN addresses first.
        report.system.proxyEnvironment = report.system.proxyEnvironment.mapValues { _ in "" }
        report.webrtc?.localAddresses = []
        report.system.vpnInterfaces = report.system.vpnInterfaces.map { name in
            name.contains(".") || name.contains(":") ? "tunnel" : name
        }
        return report
    }

    func save(_ report: ClaudeEnvironmentReport) {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.sortedKeys]
        guard let data = try? encoder.encode(report) else { return }
        try? data.write(to: fileURL, options: .atomic)
    }
}

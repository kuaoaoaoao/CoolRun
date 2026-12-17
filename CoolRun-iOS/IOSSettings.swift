import CoolRunCore
import Foundation
import Combine

@MainActor
final class IOSSettings: ObservableObject {
    static let shared = IOSSettings()

    private let defaults = UserDefaults.standard
    private let languageKey = "ios_app_language"
    private let protocolKey = "ios_agent_protocol"
    private let baseURLPrefix = "ios_agent_base_url"
    private let modelPrefix = "ios_agent_model"
    private let maxHistoryKey = "ios_gold_history_limit"
    private let clipboardLimitKey = "ios_clipboard_limit"
    private let clipboardRetentionKey = "ios_clipboard_retention_days"

    @Published var language: AppLanguage {
        didSet {
            defaults.set(language.rawValue, forKey: languageKey)
            LocalizationDefaults.currentLanguage = language
        }
    }

    @Published var agentProtocol: AgentWireProtocol {
        didSet {
            defaults.set(agentProtocol.rawValue, forKey: protocolKey)
            let savedBase = defaults.string(forKey: baseURLKey(agentProtocol)) ?? ""
            let savedModel = defaults.string(forKey: modelKey(agentProtocol)) ?? ""
            agentBaseURL = savedBase.isEmpty ? agentProtocol.defaultBaseURL : savedBase
            agentModel = savedModel.isEmpty ? agentProtocol.defaultModel : savedModel
            agentAPIKey = IOSKeychain.read(account: agentProtocol.rawValue)
        }
    }

    @Published var agentBaseURL: String {
        didSet { defaults.set(agentBaseURL, forKey: baseURLKey(agentProtocol)) }
    }

    @Published var agentModel: String {
        didSet { defaults.set(agentModel, forKey: modelKey(agentProtocol)) }
    }

    @Published var agentAPIKey: String {
        didSet { IOSKeychain.write(agentAPIKey, account: agentProtocol.rawValue) }
    }

    @Published var goldHistoryLimit: Int {
        didSet { defaults.set(goldHistoryLimit, forKey: maxHistoryKey) }
    }

    @Published var clipboardHistoryLimit: Int {
        didSet { defaults.set(clipboardHistoryLimit, forKey: clipboardLimitKey) }
    }

    @Published var clipboardMediaRetentionDays: Int {
        didSet { defaults.set(clipboardMediaRetentionDays, forKey: clipboardRetentionKey) }
    }

    private init() {
        let initialLanguage = AppLanguage(rawValue: defaults.string(forKey: languageKey) ?? "") ?? .chinese
        let initialProtocol = AgentWireProtocol(rawValue: defaults.string(forKey: protocolKey) ?? "") ?? .openAIChat
        let base = defaults.string(forKey: "\(baseURLPrefix)_\(initialProtocol.rawValue)") ?? ""
        let model = defaults.string(forKey: "\(modelPrefix)_\(initialProtocol.rawValue)") ?? ""

        language = initialLanguage
        agentProtocol = initialProtocol
        agentBaseURL = base.isEmpty ? initialProtocol.defaultBaseURL : base
        agentModel = model.isEmpty ? initialProtocol.defaultModel : model
        agentAPIKey = IOSKeychain.read(account: initialProtocol.rawValue)
        goldHistoryLimit = defaults.object(forKey: maxHistoryKey) as? Int ?? 2000
        clipboardHistoryLimit = defaults.object(forKey: clipboardLimitKey) as? Int ?? ClipboardLimits.entryLimit
        clipboardMediaRetentionDays = defaults.object(forKey: clipboardRetentionKey) as? Int ?? ClipboardLimits.defaultMediaRetentionDays
        LocalizationDefaults.currentLanguage = initialLanguage
    }

    private func baseURLKey(_ kind: AgentWireProtocol) -> String { "\(baseURLPrefix)_\(kind.rawValue)" }
    private func modelKey(_ kind: AgentWireProtocol) -> String { "\(modelPrefix)_\(kind.rawValue)" }

    var agentConfig: AgentRunConfig {
        AgentRunConfig(
            protocolKind: agentProtocol,
            apiKey: agentAPIKey.trimmingCharacters(in: .whitespacesAndNewlines),
            baseURL: agentBaseURL.trimmingCharacters(in: .whitespacesAndNewlines),
            model: agentModel.trimmingCharacters(in: .whitespacesAndNewlines),
            lang: language
        )
    }
}

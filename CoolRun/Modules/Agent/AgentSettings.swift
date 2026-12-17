import CoolRunCore
import Foundation

/// Agent 的接入配置。默认跟随「AI 助手」模块已经配好的 provider，
/// 用户也可以为 Agent 单独指定协议 / 端点 / 模型。
@MainActor
@Observable
final class AgentSettings {
    static let shared = AgentSettings()

    private enum Keys {
        static let engineKind = "agent.engine"
        static let protocolKind = "agent.protocol"
        static let baseURL = "agent.baseURL"
        static let model = "agent.model"
        static let maxRounds = "agent.maxRounds"
        static let toolLevel = "agent.toolLevel"
        static let apiKeyAccount = "agent.apiKey"
        static let scopedAPIKeyAccount = "agent.scopedAPIKey"
        static let credentialMigrated = "agent.credentialMigrated"
        static let configured = "agent.configured"
    }

    private struct Credential: Codable {
        let protocolKind: AgentWireProtocol
        let endpoint: String
        let key: String
    }

    /// 用哪个引擎跑：原生 Swift 实现，还是 DSH 运行时。
    var engineKind: AgentEngineKind {
        didSet { persist() }
    }

    var protocolKind: AgentWireProtocol {
        didSet {
            if oldValue != protocolKind { migrateCredentialIfNeeded() }
            persist()
        }
    }

    var baseURL: String {
        didSet {
            if Self.credentialEndpoint(oldValue) != Self.credentialEndpoint(baseURL) { migrateCredentialIfNeeded() }
            persist()
        }
    }

    var model: String {
        didSet { persist() }
    }

    var maxRounds: Int {
        didSet { persist() }
    }

    /// 允许 Agent 调用的最高权限等级。默认只读。
    var toolLevel: ToolPermission {
        didSet { persist() }
    }

    private var credential: Credential?
    private var needsCredentialMigration = false

    var apiKey: String {
        get {
            guard requiresAPIKey, let credential,
                  credential.protocolKind == protocolKind,
                  credential.endpoint == Self.credentialEndpoint(baseURL) else { return "" }
            return credential.key
        }
        set {
            let updated = Credential(
                protocolKind: protocolKind,
                endpoint: Self.credentialEndpoint(baseURL),
                key: newValue
            )
            credential = updated
            needsCredentialMigration = false
            _ = persistCredential(updated)
            persist()
        }
    }

    var hasAPIKey: Bool {
        !apiKey.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    /// 是否需要 API Key 才能运行。
    var requiresAPIKey: Bool {
        protocolKind.requiresAPIKey
    }

    var isConfigured: Bool {
        !requiresAPIKey || hasAPIKey
    }

    private let defaults: UserDefaults
    private let loadSecret: (String) -> String?
    private let saveSecret: (String, String) -> Bool

    init(
        defaults: UserDefaults = .standard,
        loadSecret: @escaping (String) -> String? = { LLMKeychain.load(account: $0) },
        saveSecret: @escaping (String, String) -> Bool = { LLMKeychain.save($0, account: $1) }
    ) {
        self.defaults = defaults
        self.loadSecret = loadSecret
        self.saveSecret = saveSecret
        let storedProtocol = defaults.string(forKey: Keys.protocolKind)
            .flatMap(AgentWireProtocol.init(rawValue:))

        engineKind = defaults.string(forKey: Keys.engineKind)
            .flatMap(AgentEngineKind.init(rawValue:)) ?? .native

        if let storedProtocol {
            protocolKind = storedProtocol
            baseURL = defaults.string(forKey: Keys.baseURL) ?? storedProtocol.defaultBaseURL
            model = defaults.string(forKey: Keys.model) ?? storedProtocol.defaultModel
            let storedRounds = defaults.integer(forKey: Keys.maxRounds)
            maxRounds = storedRounds > 0 ? storedRounds : 6
            toolLevel = ToolPermission(rawValue: defaults.integer(forKey: Keys.toolLevel)) ?? .read
        } else {
            // 首次使用：从 AI 助手模块的配置派生，避免让用户配两遍。
            let derived = Self.deriveFromAssistant(defaults: defaults, loadSecret: loadSecret)
            protocolKind = derived.protocolKind
            baseURL = derived.baseURL
            model = derived.model
            maxRounds = 6
            toolLevel = .read
            let initial = Credential(
                protocolKind: derived.protocolKind,
                endpoint: Self.credentialEndpoint(derived.baseURL),
                key: derived.apiKey
            )
            credential = initial
            needsCredentialMigration = !initial.key.isEmpty
        }

        if let storedProtocol {
            if let serialized = loadSecret(Keys.scopedAPIKeyAccount) {
                credential = try? JSONDecoder().decode(Credential.self, from: Data(serialized.utf8))
            } else if !defaults.bool(forKey: Keys.credentialMigrated),
                      let legacyKey = loadSecret(Keys.apiKeyAccount) {
                let migrated = Credential(protocolKind: storedProtocol, endpoint: Self.credentialEndpoint(baseURL), key: legacyKey)
                credential = migrated
                needsCredentialMigration = true
            }
        }
    }

    private static func credentialEndpoint(_ value: String) -> String {
        value.trimmingCharacters(in: .whitespacesAndNewlines)
            .trimmingCharacters(in: CharacterSet(charactersIn: "/"))
    }

    private func persistCredential(_ credential: Credential) -> Bool {
        // Legacy keys may only be paired with the configuration that existed at migration time.
        defaults.set(true, forKey: Keys.credentialMigrated)
        guard let data = try? JSONEncoder().encode(credential) else { return false }
        return saveSecret(String(decoding: data, as: UTF8.self), Keys.scopedAPIKeyAccount)
    }

    private func migrateCredentialIfNeeded() {
        guard needsCredentialMigration, let credential else { return }
        needsCredentialMigration = false
        if persistCredential(credential) {
            _ = saveSecret("", Keys.apiKeyAccount)
        }
    }

    /// 把 AI 助手当前的 provider 配置映射成 Agent 的 wire 协议。
    private static func deriveFromAssistant(
        defaults: UserDefaults,
        loadSecret: (String) -> String?
    ) -> (protocolKind: AgentWireProtocol, baseURL: String, model: String, apiKey: String) {
        let kind = defaults.string(forKey: "llm.activeKind")
            .flatMap(LLMProviderKind.init(rawValue:)) ?? .openai

        let wireProtocol: AgentWireProtocol
        switch kind {
        case .openai: wireProtocol = .openAIChat
        case .anthropic: wireProtocol = .anthropicMessages
        case .ollama: wireProtocol = .ollama
        }

        let base = defaults.string(forKey: "llm.\(kind.rawValue).baseURL") ?? kind.defaultBaseURL
        let model = defaults.string(forKey: "llm.\(kind.rawValue).model") ?? kind.defaultModel
        let key = kind.requiresAPIKey ? (loadSecret(kind.keychainAccount) ?? "") : ""
        return (wireProtocol, base, model, key)
    }

    /// 切换协议时，如果当前端点还是上一个协议的默认值，就顺手换成新协议的默认值。
    func selectProtocol(_ kind: AgentWireProtocol) {
        guard kind != protocolKind else { return }
        protocolKind = kind
        if baseURL.isEmpty || AgentWireProtocol.allCases.contains(where: { $0.defaultBaseURL == baseURL && $0 != protocolKind }) {
            baseURL = protocolKind.defaultBaseURL
        }
        if model.isEmpty || AgentWireProtocol.allCases.contains(where: { $0.defaultModel == model && $0 != protocolKind }) {
            model = protocolKind.defaultModel
        }
    }

    /// 重新从 AI 助手模块同步一次配置。
    func adoptFromAssistant() {
        let derived = Self.deriveFromAssistant(defaults: defaults, loadSecret: loadSecret)
        protocolKind = derived.protocolKind
        baseURL = derived.baseURL
        model = derived.model
        apiKey = derived.apiKey
    }

    func makeConfig() throws -> AgentRunConfig {
        let lang = AppSettings.shared.language
        let trimmedKey = apiKey.trimmingCharacters(in: .whitespacesAndNewlines)
        if protocolKind.requiresAPIKey && trimmedKey.isEmpty {
            throw AgentError.missingCredentials(
                LocalizedString.l(
                    lang,
                    en: "No API key configured for \(protocolKind.displayName) yet.",
                    zh: "还没有配置 \(protocolKind.displayName) 的 API Key。",
                    ja: "\(protocolKind.displayName) の API キーがまだ設定されていません。",
                    ko: "\(protocolKind.displayName)의 API 키가 아직 설정되지 않았습니다."
                )
            )
        }

        let trimmedBase = baseURL.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedBase.isEmpty, URL(string: trimmedBase) != nil else {
            throw AgentError.invalidEndpoint(baseURL)
        }

        let trimmedModel = model.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedModel.isEmpty else {
            throw AgentError.missingCredentials(
                LocalizedString.l(
                    lang,
                    en: "Model name is still empty.",
                    zh: "还没有填写模型名称。",
                    ja: "モデル名がまだ入力されていません。",
                    ko: "모델 이름이 아직 입력되지 않았습니다."
                )
            )
        }

        return AgentRunConfig(
            protocolKind: protocolKind,
            apiKey: trimmedKey,
            baseURL: trimmedBase,
            model: trimmedModel,
            maxRounds: max(maxRounds, 1),
            lang: lang
        )
    }

    private func persist() {
        if defaults.string(forKey: Keys.protocolKind) == nil { migrateCredentialIfNeeded() }
        defaults.set(engineKind.rawValue, forKey: Keys.engineKind)
        defaults.set(protocolKind.rawValue, forKey: Keys.protocolKind)
        defaults.set(baseURL, forKey: Keys.baseURL)
        defaults.set(model, forKey: Keys.model)
        defaults.set(maxRounds, forKey: Keys.maxRounds)
        defaults.set(toolLevel.rawValue, forKey: Keys.toolLevel)
        defaults.set(true, forKey: Keys.configured)
    }
}

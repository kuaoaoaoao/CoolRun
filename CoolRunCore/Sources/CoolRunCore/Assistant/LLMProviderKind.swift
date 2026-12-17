import Foundation

public enum LLMProviderKind: String, CaseIterable, Identifiable, Sendable {
    case openai
    case anthropic
    case ollama

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .openai: return "OpenAI"
        case .anthropic: return "Anthropic"
        case .ollama: return "Ollama"
        }
    }

    public var subtitle: String {
        switch self {
        case .openai: return "GPT-4o / GPT-4o mini"
        case .anthropic: return "Claude 3.5 Sonnet"
        case .ollama: return "Local model (no API key)"
        }
    }

    public var icon: String {
        switch self {
        case .openai: return "cloud"
        case .anthropic: return "cloud.fill"
        case .ollama: return "desktopcomputer"
        }
    }

    /// 是否需要 API Key
    public var requiresAPIKey: Bool {
        self != .ollama
    }

    public var defaultBaseURL: String {
        switch self {
        case .openai: return "https://api.openai.com"
        case .anthropic: return "https://api.anthropic.com"
        case .ollama: return "http://localhost:11434"
        }
    }

    public var defaultModel: String {
        switch self {
        case .openai: return "gpt-4o-mini"
        case .anthropic: return "claude-3-5-sonnet-20241022"
        case .ollama: return "llama3.2"
        }
    }

    /// Keychain 中存放 API Key 的账号标识
    public var keychainAccount: String {
        "llm.\(rawValue).apiKey"
    }
}

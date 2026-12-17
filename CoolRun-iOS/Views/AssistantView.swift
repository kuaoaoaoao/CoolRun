import CoolRunCore
import SwiftUI

struct AssistantView: View {
    @EnvironmentObject private var settings: IOSSettings
    @State private var messages: [AgentMessage] = []
    @State private var input = ""
    @State private var isStreaming = false
    @State private var errorText: String?

    private var lang: AppLanguage { settings.language }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                if messages.isEmpty {
                    ContentUnavailableView(
                        lang.t("AI Assistant", "AI 助手", "AI アシスタント", "AI 도우미"),
                        systemImage: "sparkles",
                        description: Text(lang.t("Ask anything. Configure the provider in Settings first.", "有什么想问的？请先在设置中配置模型接入。", "何でも聞いてください。先に設定でプロバイダーを設定してください。", "무엇이든 물어보세요. 먼저 설정에서 제공자를 구성하세요."))
                    )
                } else {
                    ScrollView {
                        LazyVStack(spacing: 10) {
                            ForEach(messages) { message in
                                if message.role != .system {
                                    bubble(message)
                                }
                            }
                        }
                        .padding()
                    }
                    .defaultScrollAnchor(.bottom)
                }
                if let errorText {
                    Text(errorText)
                        .font(.caption)
                        .foregroundStyle(.red)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal)
                        .padding(.bottom, 4)
                }
                inputBar
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle(lang.t("AI Assistant", "AI 助手", "AI アシスタント", "AI 도우미"))
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        messages = []
                        errorText = nil
                    } label: {
                        Image(systemName: "trash")
                    }
                    .disabled(isStreaming || messages.isEmpty)
                }
            }
        }
    }

    private func bubble(_ message: AgentMessage) -> some View {
        HStack {
            if message.role == .user { Spacer(minLength: 40) }
            VStack(alignment: .leading, spacing: 4) {
                Text(message.content.isEmpty ? "…" : message.content)
                    .font(.body)
                    .textSelection(.enabled)
                    .foregroundStyle(message.role == .user ? Color.white : Color.primary)
            }
            .padding(12)
            .background(
                message.role == .user ? IOSTheme.accent : Color(.secondarySystemGroupedBackground),
                in: RoundedRectangle(cornerRadius: 14, style: .continuous)
            )
            if message.role != .user { Spacer(minLength: 40) }
        }
        .frame(maxWidth: .infinity, alignment: message.role == .user ? .trailing : .leading)
    }

    private var inputBar: some View {
        HStack(alignment: .bottom, spacing: 8) {
            TextField(lang.t("Message…", "输入消息…", "メッセージ…", "메시지…"), text: $input, axis: .vertical)
                .lineLimit(1...5)
                .padding(10)
                .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            Button {
                send()
            } label: {
                if isStreaming {
                    ProgressView()
                        .frame(width: 34, height: 34)
                } else {
                    Image(systemName: "arrow.up.circle.fill")
                        .font(.system(size: 30))
                        .foregroundStyle(input.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? .gray : IOSTheme.accent)
                }
            }
            .disabled(isStreaming || input.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
        }
        .padding()
        .background(.bar)
    }

    private func send() {
        let text = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty, !isStreaming else { return }
        input = ""
        errorText = nil
        let config = settings.agentConfig
        if config.protocolKind.requiresAPIKey && config.apiKey.isEmpty {
            errorText = AgentError.missingCredentials(
                lang.t(
                    "Please set an API key in Settings first.",
                    "请先在设置中填写 API Key。",
                    "先に設定で API キーを入力してください。",
                    "먼저 설정에서 API 키를 입력하세요."
                )
            ).localizedMessage(lang)
            return
        }
        messages.append(AgentMessage(role: .user, content: text))
        let placeholder = AgentMessage(role: .assistant, content: "")
        messages.append(placeholder)
        isStreaming = true

        let system = AgentMessage(
            role: .system,
            content: lang.t(
                "You are CoolRun's concise assistant. Reply in the user's language.",
                "你是 CoolRun 的简洁助手，请用用户的语言回答。",
                "あなたは CoolRun の簡潔なアシスタントです。ユーザーの言語で答えてください。",
                "당신은 CoolRun의 간결한 도우미입니다. 사용자의 언어로 답하세요."
            )
        )
        let requestMessages = [system] + messages.dropLast().map { message in
            AgentMessage(
                id: message.id,
                role: message.role,
                content: message.content,
                toolCalls: message.toolCalls,
                toolCallID: message.toolCallID,
                toolName: message.toolName,
                isError: message.isError
            )
        }

        Task {
            do {
                let wire = AgentWireFactory.make(config.protocolKind)
                let stream = try await wire.stream(messages: requestMessages, tools: [], config: config)
                for try await event in stream {
                    if case .text(let delta) = event,
                       let index = messages.firstIndex(where: { $0.id == placeholder.id }) {
                        messages[index].content += delta
                    }
                }
            } catch is CancellationError {
                // User left the screen; keep whatever streamed so far.
            } catch let error as AgentLocalizedError {
                errorText = error.localizedMessage(lang)
            } catch {
                errorText = error.localizedDescription
            }
            if let index = messages.firstIndex(where: { $0.id == placeholder.id }),
               messages[index].content.isEmpty {
                messages.remove(at: index)
            }
            isStreaming = false
        }
    }
}

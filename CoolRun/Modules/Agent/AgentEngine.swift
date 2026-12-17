import CoolRunCore
import Foundation

import CoolRunCore
import Foundation

// MARK: - 引擎类型

enum AgentEngineKind: String, CaseIterable, Identifiable, Sendable {
    case native
    case dsh

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .native: return "CoolRun Native"
        case .dsh: return "DeepSeek Harness"
        }
    }
}

// MARK: - 事件

/// 引擎向 UI 暴露的流式事件。所有引擎（原生 / DSH）都必须产出同一套事件。
enum AgentEvent: Sendable {
    case textDelta(String)
    case reasoningDelta(String)
    case toolCallStarted(id: String, name: String, arguments: JSONValue)
    case toolCallFinished(id: String, name: String, output: String, isError: Bool)
    /// 整轮结束（可能包含多轮工具调用）
    case turnFinished
    /// 需要用户确认后才能继续的持久写入
    case confirmationRequired(id: String, name: String, arguments: JSONValue)
}

// MARK: - 引擎协议

/// 可插拔的 Agent 引擎。原生实现与 DSH 子进程实现都遵循它，
/// 上层 UI / 会话 / 权限完全不感知差异。
@MainActor
protocol AgentEngine: AnyObject {
    var kind: AgentEngineKind { get }
    var displayName: String { get }
    var isAvailable: Bool { get }

    /// 执行一轮对话。事件流结束时本轮完成。
    func run(
        prompt: String,
        history: [AgentMessage],
        config: AgentRunConfig
    ) -> AsyncThrowingStream<AgentEvent, Error>

    /// 中断当前轮次。
    func cancel()

    func shutdown()
}

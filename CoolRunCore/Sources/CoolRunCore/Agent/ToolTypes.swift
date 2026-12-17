import Foundation

// MARK: - 权限

/// 工具权限分级。数字越大越危险，UI 与执行器都按它做闸门。
public enum ToolPermission: Int, Comparable, CaseIterable, Codable, Sendable {
    /// 只读：直接执行
    case read = 0
    /// 可逆写：切面板、发通知、写剪贴板，直接执行
    case reversible = 1
    /// 持久写：笔记、提醒、设置、截图，执行前需确认
    case persistent = 2
    /// 危险：shell、任意文件写，默认不注册
    case dangerous = 3

    public static func < (lhs: ToolPermission, rhs: ToolPermission) -> Bool {
        lhs.rawValue < rhs.rawValue
    }

    public var displayName: String {
        switch self {
        case .read: return "只读"
        case .reversible: return "可撤销"
        case .persistent: return "需确认"
        case .dangerous: return "危险"
        }
    }
}

/// 确认结果。带上拒绝原因，模型才知道下一步该怎么走——
/// 只说「被拒绝」它往往会原样再试一遍。
public enum ApprovalDecision: Sendable, Equatable {
    case approved
    case denied(String)

    public static let userDeclined = ApprovalDecision.denied(
        "用户拒绝了这次操作。请改用不需要写入的方式，或先向用户说明意图再试。"
    )
}

// MARK: - 工具描述

public struct ToolDescriptor: Sendable, Identifiable {
    public var name: String
    public var summary: String
    /// JSON Schema object，描述参数
    public var parameters: JSONValue
    public var permission: ToolPermission

    public var id: String { name }

    public init(
        name: String,
        summary: String,
        parameters: JSONValue = .object(["type": .string("object"), "properties": .object([:])]),
        permission: ToolPermission = .read
    ) {
        self.name = name
        self.summary = summary
        self.parameters = parameters
        self.permission = permission
    }
}

extension ToolDescriptor {
    /// OpenAI Chat / Responses 通用 schema
    public var openAISchema: JSONValue {
        .object([
            "type": .string("function"),
            "function": .object([
                "name": .string(name),
                "description": .string(summary),
                "parameters": parameters,
            ]),
        ])
    }

    /// Anthropic Messages schema
    public var anthropicSchema: JSONValue {
        .object([
            "name": .string(name),
            "description": .string(summary),
            "input_schema": parameters,
        ])
    }
}

// MARK: - 工具结果

public struct ToolResult: Sendable {
    public var content: String
    public var isError: Bool

    public init(content: String, isError: Bool = false) {
        self.content = content
        self.isError = isError
    }

    public static func text(_ text: String) -> ToolResult {
        ToolResult(content: text)
    }

    public static func failure(_ message: String) -> ToolResult {
        ToolResult(content: message, isError: true)
    }
}

// MARK: - Schema 构造辅助

/// 手写 JSON Schema 太容易出错，这里提供几个小而明确的构造器。
public enum ToolSchema {
    public static func object(
        properties: [(name: String, schema: JSONValue)],
        required: [String] = []
    ) -> JSONValue {
        var map: [String: JSONValue] = [:]
        for property in properties {
            map[property.name] = property.schema
        }
        var root: [String: JSONValue] = [
            "type": .string("object"),
            "properties": .object(map),
        ]
        if !required.isEmpty {
            root["required"] = .array(required.map { .string($0) })
        }
        return .object(root)
    }

    public static func string(_ description: String, enumValues: [String]? = nil) -> JSONValue {
        var map: [String: JSONValue] = [
            "type": .string("string"),
            "description": .string(description),
        ]
        if let enumValues {
            map["enum"] = .array(enumValues.map { .string($0) })
        }
        return .object(map)
    }

    public static func integer(_ description: String, minimum: Int? = nil, maximum: Int? = nil) -> JSONValue {
        var map: [String: JSONValue] = [
            "type": .string("integer"),
            "description": .string(description),
        ]
        if let minimum { map["minimum"] = .number(Double(minimum)) }
        if let maximum { map["maximum"] = .number(Double(maximum)) }
        return .object(map)
    }

    public static func boolean(_ description: String) -> JSONValue {
        .object([
            "type": .string("boolean"),
            "description": .string(description),
        ])
    }
}

import CoolRunCore
import Foundation

// MARK: - Claude 环境工具

@MainActor
enum AgentEnvironmentTools {
    static func registerAll() {
        let registry = ToolRegistry.shared

        registry.register(ToolDescriptor(
            name: "claude_env_snapshot",
            summary: "检查当前 Mac 的 Claude 使用环境：出口 IP、IP 纯净度、DNS 地区、STUN、时区/语言、代理线索和官方域名响应。只读，按需访问第三方检测服务。",
            permission: .read
        )) { _ in
            let report = await ClaudeEnvironmentService.run()
            return .text(report.agentSummary())
        }

        registry.register(ToolDescriptor(
            name: "claude_env_guidance",
            summary: "返回某个 Claude 环境检查项的排查步骤。先用 claude_env_snapshot 拿到检查项 id。",
            parameters: ToolSchema.object(
                properties: [
                    ("check", ToolSchema.string(
                        "检查项 id",
                        enumValues: ClaudeEnvCheckID.allCases.map(\.rawValue)
                    )),
                ],
                required: ["check"]
            ),
            permission: .read
        )) { arguments in
            let raw = arguments["check"]?.stringValue ?? ""
            guard let id = ClaudeEnvCheckID(rawValue: raw) else {
                return .failure(
                    "未知检查项：\(raw)。可用值："
                        + ClaudeEnvCheckID.allCases.map(\.rawValue).joined(separator: ", ")
                )
            }
            let steps = ClaudeEnvironmentCopy.guidance(id, lang: .chinese)
            let body = ([ClaudeEnvironmentCopy.title(id, lang: .chinese)]
                + steps.enumerated().map { "\($0.offset + 1). \($0.element)" })
                .joined(separator: "\n")
            return .text(body)
        }
    }
}

extension ClaudeEnvironmentReport {
    func agentSummary() -> String {
        // Both AI entry points share this allowlist. Free-form check details include raw network addresses.
        let report = self
        var payload: [String: JSONValue] = [
            "generated_at": .string(report.generatedAt.formatted(.iso8601)),
            "has_partial_rechecks": .bool(report.reviews?.values.contains { $0.checkedAt > report.generatedAt } ?? false),
            "scores": .object([
                "ip_purity": report.scores.purity.map { .number(Double($0)) } ?? .null,
                "environment_consistency": report.scores.consistency.map { .number(Double($0)) } ?? .null,
                "consistency_coverage": .number(Double(report.scores.consistencyCoverage)),
            ]),
            "disclaimer": .string("启发式判断，不代表 Anthropic 官方结论；不保证账号通过或被封。"),
        ]

        if let ip = report.ip {
            payload["exit_ip"] = .object([
                "country_code": .string(ip.countryCode),
                "timezone": .string(ip.timezone ?? ""),
                "anthropic_supported": .bool(AnthropicRegions.isSupported(ip.countryCode)),
            ])
        }

        if let purity = report.purity {
            payload["purity"] = .object([
                "score": .number(Double(purity.score)),
                "network_type": .string(purity.networkType.rawValue),
                "proxy": purity.proxy.map { .bool($0) } ?? .null,
                "vpn": purity.vpn.map { .bool($0) } ?? .null,
                "tor": purity.tor.map { .bool($0) } ?? .null,
                "risk": purity.risk.map { .number(Double($0)) } ?? .null,
                "supported_region": .bool(purity.supportedRegion),
                "deductions": .array(purity.deductions.map { .string($0) }),
            ])
        }

        if let dns = report.dns {
            payload["dns"] = .object([
                "score": .number(Double(dns.score)),
                "country_counts": .object(dns.countryCounts.mapValues { .number(Double($0)) }),
            ])
        }

        if let webrtc = report.webrtc {
            payload["webrtc"] = .object([
                "score": .number(Double(webrtc.score)),
                "mapped": .bool(webrtc.mappedIP != nil),
                "mapped_country": webrtc.mappedCountryCode.map { .string($0) } ?? .null,
                "same_country": webrtc.sameCountry.map { .bool($0) } ?? .null,
            ])
        }

        payload["system"] = .object([
            "timezone": .string(report.system.timezone),
            "utc_offset_seconds": .number(Double(report.system.utcOffsetSeconds)),
            "locale": .string(report.system.localeIdentifier),
            "region": .string(report.system.regionCode ?? ""),
            "languages": .array(report.system.languages.map { .string($0) }),
            "vendor_font_count": .number(Double(system.vendorFonts.count)),
            "proxy_configured": .bool(system.hasProxySettings),
            "tunnel_present": .bool(!system.vpnInterfaces.isEmpty),
            "public_ipv6_count": .number(Double(system.ipv6Addresses.count)),
        ])

        if let connectivity = report.connectivity {
            payload["connectivity"] = .object([
                "web_status": connectivity.webStatus.map { .number(Double($0)) } ?? .null,
                "web_failure": connectivity.webFailure.map { .string($0.rawValue) } ?? .null,
                "claude_ai_latency_ms": connectivity.claudeAILatencyMilliseconds.map { .number($0) } ?? .null,
                "api_status": connectivity.apiStatus.map { .number(Double($0)) } ?? .null,
                "api_failure": connectivity.apiFailure.map { .string($0.rawValue) } ?? .null,
                "api_latency_ms": connectivity.apiLatencyMilliseconds.map { .number($0) } ?? .null,
            ])
        }

        payload["checks"] = .array(report.checks(lang: .chinese).map { check in
            .object([
                "id": .string(check.id.rawValue),
                "title": .string(ClaudeEnvironmentCopy.title(check.id, lang: .chinese)),
                "state": .string(check.state.rawValue),
            ])
        })
        return JSONValue.object(payload).prettyJSONString()
    }
}

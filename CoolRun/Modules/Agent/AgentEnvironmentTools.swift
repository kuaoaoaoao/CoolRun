import Foundation

// MARK: - Claude 环境工具

@MainActor
enum AgentEnvironmentTools {
    static func registerAll() {
        let registry = ToolRegistry.shared

        registry.register(ToolDescriptor(
            name: "claude_env_snapshot",
            summary: "检查当前 Mac 的 Claude 使用环境：出口 IP、IP 纯净度、DNS 泄漏、WebRTC/STUN、时区/语言、代理覆盖和 Claude 连通性。只读，按需访问第三方检测服务。",
            permission: .read
        )) { _ in
            let report = await ClaudeEnvironmentService.run()
            return .text(report.agentSummary())
        }

        registry.register(ToolDescriptor(
            name: "claude_env_guidance",
            summary: "返回某个 Claude 环境检查项的清理步骤。先用 claude_env_snapshot 拿到检查项 id。",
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
        var payload: [String: JSONValue] = [
            "generated_at": .string(generatedAt.formatted(.iso8601)),
            "scores": .object([
                "ip_purity": scores.purity.map { .number(Double($0)) } ?? .null,
                "environment_consistency": scores.consistency.map { .number(Double($0)) } ?? .null,
                "consistency_coverage": .number(Double(scores.consistencyCoverage)),
            ]),
            "disclaimer": .string("启发式判断，不代表 Anthropic 官方结论；不保证账号通过或被封。"),
        ]

        if let ip {
            payload["exit_ip"] = .object([
                "ip": .string(ip.address),
                "country_code": .string(ip.countryCode),
                "country": .string(ip.countryName),
                "city": .string(ip.city ?? ""),
                "region": .string(ip.region ?? ""),
                "asn": .string(ip.asn ?? ""),
                "org": .string(ip.org ?? ""),
                "isp": .string(ip.isp ?? ""),
                "timezone": .string(ip.timezone ?? ""),
                "anthropic_supported": .bool(AnthropicRegions.isSupported(ip.countryCode)),
            ])
        }

        if let purity {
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

        if let dns {
            payload["dns"] = .object([
                "score": .number(Double(dns.score)),
                "leaked": .bool(dns.leaked),
                "resolvers": .array(dns.resolvers.map { resolver in
                    .object([
                        "ip": .string(resolver.ip),
                        "country_code": .string(resolver.countryCode ?? ""),
                        "country": .string(resolver.countryName ?? ""),
                        "asn": .string(resolver.asn ?? ""),
                        "org": .string(resolver.org ?? ""),
                    ])
                }),
            ])
        }

        if let webrtc {
            payload["webrtc"] = .object([
                "score": .number(Double(webrtc.score)),
                "mapped_ip": webrtc.mappedIP.map { .string($0) } ?? .null,
                "mapped_country": webrtc.mappedCountryCode.map { .string($0) } ?? .null,
                "same_country": webrtc.sameCountry.map { .bool($0) } ?? .null,
                "local_addresses": .array(webrtc.localAddresses.map { .string($0) }),
                "public_local_ipv6": .array(webrtc.publicLocalAddresses.map { .string($0) }),
            ])
        }

        payload["system"] = .object([
            "timezone": .string(system.timezone),
            "utc_offset_seconds": .number(Double(system.utcOffsetSeconds)),
            "locale": .string(system.localeIdentifier),
            "region": .string(system.regionCode ?? ""),
            "languages": .array(system.languages.map { .string($0) }),
            "vendor_fonts": .array(system.vendorFonts.map { .string($0) }),
            "proxy_environment": .object(system.proxyEnvironment.mapValues { .string($0) }),
            "system_proxy": .bool(system.systemProxyEnabled),
            "vpn_interfaces": .array(system.vpnInterfaces.map { .string($0) }),
            "ipv6_addresses": .array(system.ipv6Addresses.map { .string($0) }),
        ])

        if let connectivity {
            payload["connectivity"] = .object([
                "claude_ai_reachable": connectivity.claudeAIReachable.map { .bool($0) } ?? .null,
                "claude_ai_latency_ms": connectivity.claudeAILatencyMilliseconds.map { .number($0) } ?? .null,
                "api_reachable": connectivity.apiReachable.map { .bool($0) } ?? .null,
                "api_latency_ms": connectivity.apiLatencyMilliseconds.map { .number($0) } ?? .null,
            ])
        }

        payload["checks"] = .array(checks(lang: .chinese).map { check in
            .object([
                "id": .string(check.id.rawValue),
                "title": .string(ClaudeEnvironmentCopy.title(check.id, lang: .chinese)),
                "state": .string(check.state.rawValue),
                "value": .string(check.value),
                "detail": .string(check.detail),
            ])
        })

        if !errors.isEmpty {
            payload["errors"] = .array(errors.map { .string($0) })
        }

        return JSONValue.object(payload).prettyJSONString()
    }
}

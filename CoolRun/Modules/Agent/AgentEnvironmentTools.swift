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
        // 发给模型前脱敏：IPv4 只留前 3 段，IPv6 只留 /64 前缀，代理变量去掉账号密码，
        // 内网地址不发送。本机保存的报告仍是完整数据。
        var report = self
        if var ip = report.ip {
            ip.address = agentRedactedAddress(ip.address)
            report.ip = ip
        }
        if var webrtc = report.webrtc {
            webrtc.mappedIP = webrtc.mappedIP.map(agentRedactedAddress)
            webrtc.localAddresses = []
            webrtc.publicLocalAddresses = webrtc.publicLocalAddresses.map(agentRedactedAddress)
            report.webrtc = webrtc
        }
        report.system.ipv6Addresses = report.system.ipv6Addresses.map(agentRedactedAddress)
        report.system.proxyEnvironment = report.system.proxyEnvironment.mapValues(agentRedactedProxyValue)

        var payload: [String: JSONValue] = [
            "generated_at": .string(report.generatedAt.formatted(.iso8601)),
            "scores": .object([
                "ip_purity": report.scores.purity.map { .number(Double($0)) } ?? .null,
                "environment_consistency": report.scores.consistency.map { .number(Double($0)) } ?? .null,
                "consistency_coverage": .number(Double(report.scores.consistencyCoverage)),
            ]),
            "disclaimer": .string("启发式判断，不代表 Anthropic 官方结论；不保证账号通过或被封。"),
        ]

        if let ip = report.ip {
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
                "sources": .object([
                    "cloudflare": .string(ip.cloudflareCountryCode ?? ""),
                    "ipwho": .string(ip.ipwhoCountryCode ?? ""),
                    "proxycheck": .string(ip.proxycheckCountryCode ?? ""),
                ]),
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

        if let webrtc = report.webrtc {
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
            "timezone": .string(report.system.timezone),
            "utc_offset_seconds": .number(Double(report.system.utcOffsetSeconds)),
            "locale": .string(report.system.localeIdentifier),
            "region": .string(report.system.regionCode ?? ""),
            "languages": .array(report.system.languages.map { .string($0) }),
            "vendor_fonts": .array(report.system.vendorFonts.map { .string($0) }),
            "proxy_environment": .object(report.system.proxyEnvironment.mapValues { .string($0) }),
            "system_proxy": .bool(report.system.systemProxyEnabled),
            "vpn_interfaces": .array(report.system.vpnInterfaces.map { .string($0) }),
            "ipv6_addresses": .array(report.system.ipv6Addresses.map { .string($0) }),
            "default_browser": .string(report.system.defaultBrowser ?? ""),
            "default_browser_bundle": .string(report.system.defaultBrowserBundleID ?? ""),
        ])

        if let connectivity = report.connectivity {
            payload["connectivity"] = .object([
                "claude_ai_reachable": connectivity.claudeAIReachable.map { .bool($0) } ?? .null,
                "claude_ai_latency_ms": connectivity.claudeAILatencyMilliseconds.map { .number($0) } ?? .null,
                "api_reachable": connectivity.apiReachable.map { .bool($0) } ?? .null,
                "api_latency_ms": connectivity.apiLatencyMilliseconds.map { .number($0) } ?? .null,
            ])
        }

        payload["checks"] = .array(report.checks(lang: .chinese).map { check in
            .object([
                "id": .string(check.id.rawValue),
                "title": .string(ClaudeEnvironmentCopy.title(check.id, lang: .chinese)),
                "state": .string(check.state.rawValue),
                "value": .string(check.value),
                "detail": .string(check.detail),
            ])
        })

        if !report.errors.isEmpty {
            payload["errors"] = .array(report.errors.map { .string($0) })
        }

        return JSONValue.object(payload).prettyJSONString()
    }
}

// MARK: - 脱敏

private nonisolated func agentRedactedAddress(_ address: String) -> String {
    let v4 = address.split(separator: ".")
    if v4.count == 4 {
        return "\(v4[0]).\(v4[1]).\(v4[2]).x"
    }
    if address.contains(":") {
        let v6 = address.split(separator: ":", omittingEmptySubsequences: false)
        if v6.count >= 4 {
            return v6.prefix(4).joined(separator: ":") + "::x"
        }
    }
    return address
}

private nonisolated func agentRedactedProxyValue(_ value: String) -> String {
    guard let at = value.lastIndex(of: "@") else { return value }
    let head = value[..<at]
    let tail = value[value.index(after: at)...]
    if let scheme = head.range(of: "://") {
        return String(head[..<scheme.upperBound]) + "***@" + tail
    }
    return "***@" + tail
}

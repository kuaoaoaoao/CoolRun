import Foundation

// MARK: - 检查项

enum ClaudeEnvCheckID: String, CaseIterable, Identifiable, Codable, Sendable {
    case ip
    case purity
    case dns
    case webrtc
    case timezone
    case locale
    case fonts
    case browser
    case proxy
    case connectivity
    case ipv6

    nonisolated var id: String { rawValue }

    nonisolated var icon: String {
        switch self {
        case .ip: "location.circle.fill"
        case .purity: "checkmark.shield.fill"
        case .dns: "server.rack"
        case .webrtc: "dot.radiowaves.left.and.right"
        case .timezone: "clock.badge.checkmark"
        case .locale: "character.bubble.fill"
        case .fonts: "textformat"
        case .browser: "globe"
        case .proxy: "arrow.triangle.branch"
        case .connectivity: "bolt.horizontal.circle.fill"
        case .ipv6: "6.circle.fill"
        }
    }
}

enum ClaudeEnvState: String, Codable, Sendable {
    case ok
    case warning
    case risk
    case unavailable
    case skipped
}

struct ClaudeEnvCheck: Identifiable, Sendable {
    let id: ClaudeEnvCheckID
    let state: ClaudeEnvState
    let value: String
    let detail: String
    let fixSteps: [String]
}

// MARK: - 原始检测数据

struct ClaudeIPInfo: Codable, Sendable, Equatable {
    var address: String
    var countryCode: String
    var countryName: String
    var city: String?
    var region: String?
    var asn: String?
    var org: String?
    var isp: String?
    var timezone: String?
    /// 三家 IP 情报源各自判断的出口国家，用于交叉核对。
    var cloudflareCountryCode: String?
    var ipwhoCountryCode: String?
    var proxycheckCountryCode: String?
}

enum ClaudeNetworkType: String, Codable, Sendable {
    case residential
    case business
    case datacenter
    case vpn
    case proxy
    case tor
    case unknown
}

struct ClaudePurityInfo: Codable, Sendable, Equatable {
    var networkType: ClaudeNetworkType
    var proxy: Bool?
    var vpn: Bool?
    var tor: Bool?
    var risk: Int?
    var supportedRegion: Bool
    var deductions: [String]
    var score: Int
}

struct ClaudeDNSResolver: Codable, Sendable, Equatable, Identifiable {
    var ip: String
    var countryCode: String?
    var countryName: String?
    var asn: String?
    var org: String?

    nonisolated var id: String { ip }
}

struct ClaudeDNSLeakInfo: Codable, Sendable, Equatable {
    var egressIP: String?
    var resolvers: [ClaudeDNSResolver]
    var leaked: Bool
    var score: Int
}

struct ClaudeWebRTCInfo: Codable, Sendable, Equatable {
    var mappedIP: String?
    var mappedCountryCode: String?
    var sameCountry: Bool?
    var localAddresses: [String]
    var publicLocalAddresses: [String]
    var score: Int
}

struct ClaudeSystemInfo: Codable, Sendable, Equatable {
    var timezone: String
    var utcOffsetSeconds: Int
    var localeIdentifier: String
    var regionCode: String?
    var languages: [String]
    var vendorFonts: [String]
    var proxyEnvironment: [String: String]
    var systemProxyEnabled: Bool
    var vpnInterfaces: [String]
    var ipv6Addresses: [String]
    var defaultBrowser: String?
    var defaultBrowserBundleID: String?
}

extension ClaudeSystemInfo {
    /// 常见国产浏览器（含 macOS 客户端）的标识关键词。
    nonisolated static let domesticBrowserKeywords = [
        "qqbrowser", "qq浏览器", "mqqbrowser", "quark", "夸克", "ucbrowser", "ucweb", // i18n-allow: 浏览器标识关键词
        "qihoo", "360se", "360ee", "360浏览器", "sogou", "搜狗", "baidu", "百度", // i18n-allow: 浏览器标识关键词
        "2345", "lbbrowser", "liebao", "猎豹", "maxthon", "遨游", "micromessenger", "微信", // i18n-allow: 浏览器标识关键词
    ]

    nonisolated var isDomesticBrowser: Bool {
        let haystack = [defaultBrowser, defaultBrowserBundleID]
            .compactMap { $0 }
            .joined(separator: " ")
            .lowercased()
        guard !haystack.isEmpty else { return false }
        return Self.domesticBrowserKeywords.contains { haystack.contains($0) }
    }
}

struct ClaudeConnectivityInfo: Codable, Sendable, Equatable {
    var claudeAIReachable: Bool?
    var claudeAILatencyMilliseconds: Double?
    var apiReachable: Bool?
    var apiLatencyMilliseconds: Double?
}

struct ClaudeEnvironmentScores: Codable, Sendable, Equatable {
    /// 0–100，越高越像住宅 IP；nil 表示信誉源不可用。
    var purity: Int?
    /// 0–100，越高说明时区、语言、DNS、WebRTC 越一致；nil 表示有效项太少。
    var consistency: Int?
    /// 参与环境一致性评分的权重总和，满分 100。
    var consistencyCoverage: Int
}

struct ClaudeEnvironmentReport: Codable, Sendable {
    var generatedAt: Date
    var ip: ClaudeIPInfo?
    var purity: ClaudePurityInfo?
    var dns: ClaudeDNSLeakInfo?
    var webrtc: ClaudeWebRTCInfo?
    var system: ClaudeSystemInfo
    var connectivity: ClaudeConnectivityInfo?
    var scores: ClaudeEnvironmentScores
    var errors: [String]
}

// MARK: - Anthropic 支持地区

enum AnthropicRegions {
    /// 数据来自 anthropic.com/supported-countries，2026-11-12 生效。
    nonisolated static let snapshotDate = "2026-11-12"

    nonisolated static let supportedCodes: Set<String> = [
        "AD", "AE", "AG", "AL", "AM", "AO", "AR", "AT", "AU", "AZ", "BA", "BB", "BD", "BE", "BF",
        "BG", "BH", "BI", "BJ", "BN", "BO", "BR", "BS", "BT", "BW", "BZ", "CA", "CD", "CF", "CG",
        "CH", "CI", "CL", "CM", "CO", "CR", "CV", "CY", "CZ", "DE", "DJ", "DK", "DM", "DO", "DZ",
        "EC", "EE", "EG", "ER", "ES", "ET", "FI", "FJ", "FM", "FR", "GA", "GB", "GD", "GE", "GH",
        "GM", "GN", "GQ", "GR", "GT", "GW", "GY", "HN", "HR", "HT", "HU", "ID", "IE", "IL", "IN",
        "IQ", "IS", "IT", "JM", "JO", "JP", "KE", "KG", "KH", "KI", "KM", "KN", "KR", "KW", "KZ",
        "LA", "LB", "LC", "LI", "LK", "LR", "LS", "LT", "LU", "LV", "LY", "MA", "MC", "MD", "ME",
        "MG", "MH", "MK", "ML", "MN", "MR", "MT", "MU", "MV", "MW", "MX", "MY", "MZ", "NA", "NE",
        "NG", "NI", "NL", "NO", "NP", "NR", "NZ", "OM", "PA", "PE", "PG", "PH", "PK", "PL", "PS",
        "PT", "PW", "PY", "QA", "RO", "RS", "RW", "SA", "SB", "SC", "SD", "SE", "SG", "SI", "SK",
        "SL", "SM", "SN", "SO", "SR", "SS", "ST", "SV", "SZ", "TD", "TG", "TH", "TJ", "TL", "TM",
        "TN", "TO", "TR", "TT", "TV", "TW", "TZ", "UA", "UG", "US", "UY", "UZ", "VA", "VC", "VN",
        "VU", "WS", "ZA", "ZM", "ZW",
    ]

    nonisolated static func isSupported(_ code: String?) -> Bool {
        guard let code, !code.isEmpty else { return false }
        return supportedCodes.contains(code.uppercased())
    }
}

// MARK: - 评分

enum ClaudeEnvironmentScoring {
    private nonisolated static let hostingKeywords = [
        "amazon", "aws", "google cloud", "google llc", "microsoft", "azure", "digitalocean",
        "vultr", "linode", "hetzner", "ovh", "oracle", "alibaba", "aliyun", "tencent cloud",
        "contabo", "leaseweb", "choopa", "colocation", "datacenter", "data center", "hosting",
        "server", "cloud", "m247", "psychz", "quadranet", "cogent",
    ]

    nonisolated static func networkType(
        proxycheckType: String?,
        proxy: Bool?,
        vpn: Bool?,
        tor: Bool?,
        asn: String?,
        org: String?
    ) -> ClaudeNetworkType {
        let type = (proxycheckType ?? "").lowercased()
        if tor == true || type.contains("tor") { return .tor }
        if vpn == true || type.contains("vpn") { return .vpn }
        if proxy == true || type.contains("proxy") { return .proxy }
        if type.contains("business") { return .business }
        if type.contains("hosting") || type.contains("datacenter") || type.contains("data center") {
            return .datacenter
        }
        let haystack = [asn, org].compactMap { $0?.lowercased() }.joined(separator: " ")
        if hostingKeywords.contains(where: { haystack.contains($0) }) { return .datacenter }
        if proxycheckType == nil, proxy == nil, vpn == nil, tor == nil { return .unknown }
        return .residential
    }

    nonisolated static func purityScore(
        networkType: ClaudeNetworkType,
        risk: Int?,
        supportedRegion: Bool
    ) -> (score: Int, deductions: [String]) {
        var score = 100
        var deductions: [String] = []

        func deduct(_ points: Int, _ code: String) {
            score -= points
            deductions.append(code)
        }

        switch networkType {
        case .datacenter: deduct(35, "datacenter")
        case .business: deduct(15, "business")
        case .vpn: deduct(25, "vpn")
        case .proxy: deduct(25, "proxy")
        case .tor: deduct(40, "tor")
        case .residential, .unknown: break
        }

        if let risk {
            if risk >= 75 { deduct(20, "risk_high") }
            else if risk >= 50 { deduct(10, "risk_mid") }
        }
        if !supportedRegion { deduct(40, "unsupported_region") }

        return (max(0, min(100, score)), deductions)
    }

    /// 只有拿到信誉数据，或 ASN/组织名足以判定网络类型时，纯净度才有意义。
    /// 两者都缺失时返回 false，调用方应留空而不是给一个"未知=干净"的 100 分。
    nonisolated static func hasPuritySignal(
        networkType: ClaudeNetworkType,
        reputationAvailable: Bool
    ) -> Bool {
        reputationAvailable || networkType != .unknown
    }

    nonisolated static func dnsScore(
        resolvers: [ClaudeDNSResolver],
        egressCountryCode: String?
    ) -> (score: Int, leaked: Bool) {
        guard !resolvers.isEmpty else { return (0, false) }
        let egress = egressCountryCode?.uppercased()
        let mismatched = resolvers.filter { resolver in
            guard let code = resolver.countryCode?.uppercased(), !code.isEmpty else { return false }
            return code != egress
        }
        guard !mismatched.isEmpty else { return (20, false) }
        let hasUnsupported = mismatched.contains { !AnthropicRegions.isSupported($0.countryCode) }
        return (hasUnsupported ? 0 : 10, true)
    }

    nonisolated static func sameSubnet(_ lhs: String, _ rhs: String) -> Bool {
        let left = lhs.split(separator: ".")
        let right = rhs.split(separator: ".")
        guard left.count == 4, right.count == 4 else { return lhs == rhs }
        return left[0] == right[0] && left[1] == right[1] && left[2] == right[2]
    }

    nonisolated static func consistencyScore(
        report: ClaudeEnvironmentReport
    ) -> (score: Int?, coverage: Int) {
        var earned = 0
        var available = 0

        // 时区 25
        if let ipTimezone = report.ip?.timezone,
           let ipOffset = TimeZone(identifier: ipTimezone)?.secondsFromGMT(for: report.generatedAt) {
            available += 25
            if report.system.timezone == ipTimezone {
                earned += 25
            } else if report.system.utcOffsetSeconds == ipOffset {
                earned += 15
            }
        }

        // 语言 / 地区 20
        if let ipCountry = report.ip?.countryCode, !ipCountry.isEmpty {
            available += 20
            let region = report.system.regionCode?.uppercased()
            if region == ipCountry.uppercased() {
                earned += 20
            } else if let primary = report.system.languages.first, !primary.lowercased().hasPrefix("zh") {
                earned += 8
            }
        }

        // 字体指纹 12
        available += 12
        earned += fontFingerprintPoints(fonts: report.system.vendorFonts, ipCountry: report.ip?.countryCode)

        // 默认浏览器 8（读不到默认浏览器时不参与）
        if report.system.defaultBrowser != nil {
            available += 8
            if !report.system.isDomesticBrowser {
                earned += 8
            }
        }

        // DNS 20
        if let dns = report.dns {
            available += 20
            earned += dns.score
        }

        // WebRTC / STUN 15
        if let webrtc = report.webrtc, webrtc.mappedIP != nil {
            available += 15
            earned += webrtc.score * 15 / 20
        }

        guard available >= 60 else { return (nil, available) }
        return (Int((Double(earned) / Double(available) * 100).rounded()), available)
    }

    /// 国产厂商字体是较弱的中文环境指纹：出口在中国时不算冲突，出口在外时扣分。
    nonisolated static func fontFingerprintPoints(fonts: [String], ipCountry: String?) -> Int {
        guard !fonts.isEmpty else { return 12 }
        guard let country = ipCountry?.uppercased(), !country.isEmpty else { return 12 }
        if country == "CN" { return 12 }
        return fonts.count >= 2 ? 0 : 6
    }

    /// 公网 IPv6 判定，排除回环、ULA、链路/站点本地、文档地址和 IPv4 映射的私有地址。
    nonisolated static func isPublicIPv6(_ address: String) -> Bool {
        var raw = in6_addr()
        guard inet_pton(AF_INET6, address, &raw) == 1 else { return false }
        let bytes = withUnsafeBytes(of: raw) { Array($0) }
        guard bytes.count == 16 else { return false }
        if bytes.dropLast().allSatisfy({ $0 == 0 }) { return false }
        if bytes[0..<10].allSatisfy({ $0 == 0 }), bytes[10] == 0xFF, bytes[11] == 0xFF {
            return isPublicIPv4([bytes[12], bytes[13], bytes[14], bytes[15]])
        }
        if bytes[0] & 0xFE == 0xFC { return false }
        if bytes[0] == 0xFE, bytes[1] & 0xC0 == 0x80 { return false }
        if bytes[0] == 0xFE, bytes[1] & 0xC0 == 0xC0 { return false }
        if bytes[0] == 0x20, bytes[1] == 0x01, bytes[2] == 0x0D, bytes[3] == 0xB8 { return false }
        return true
    }

    nonisolated static func isPublicIPv4(_ bytes: [UInt8]) -> Bool {
        guard bytes.count == 4 else { return false }
        let a = bytes[0]
        let b = bytes[1]
        if a == 0 || a == 10 || a == 127 { return false }
        if a == 172, (16...31).contains(b) { return false }
        if a == 192, b == 168 { return false }
        if a == 169, b == 254 { return false }
        if a == 100, (64...127).contains(b) { return false }
        return true
    }
}

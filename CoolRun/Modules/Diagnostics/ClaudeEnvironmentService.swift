import CoolRunCore
import AppKit
import Foundation
import Network
import SystemConfiguration

// MARK: - 服务

@MainActor
enum ClaudeEnvironmentService {
    static func run(progress: @escaping @MainActor (String) -> Void = { _ in }) async -> ClaudeEnvironmentReport {
        var errors: [String] = []
        let system = systemInfo()

        progress(LocalizedString.l(
            AppSettings.shared.language,
            en: "Checking exit IP…", zh: "正在检测出口 IP…", ja: "出口 IP を確認中…", ko: "출구 IP 확인 중…"
        ))
        async let ipTask = fetchIPInfo()
        async let connectivityTask = fetchConnectivity()
        let lookup = await ipTask
        let ip = lookup?.info
        if ip == nil {
            errors.append(LocalizedString.l(
                AppSettings.shared.language,
                en: "Exit IP lookup failed", zh: "出口 IP 查询失败", ja: "出口 IP の取得に失敗", ko: "출구 IP 조회 실패"
            ))
        }
        let connectivity = await connectivityTask

        progress(LocalizedString.l(
            AppSettings.shared.language,
            en: "Checking DNS and STUN…", zh: "正在检测 DNS 和 STUN…", ja: "DNS と STUN を確認中…", ko: "DNS 및 STUN 확인 중…"
        ))
        async let dnsTask = fetchDNSLeak(egressCountryCode: ip?.countryCode)
        async let webrtcTask = fetchWebRTC(httpIP: ip?.address)
        let dns = await dnsTask
        let webrtc = await webrtcTask

        progress(LocalizedString.l(
            AppSettings.shared.language,
            en: "Calculating scores…", zh: "正在计算评分…", ja: "スコアを計算中…", ko: "점수 계산 중…"
        ))
        let purity = lookup.flatMap { makePurity(ip: $0.info, check: $0.check) }

        var report = ClaudeEnvironmentReport(
            generatedAt: Date(),
            ip: ip,
            purity: purity,
            dns: dns,
            webrtc: webrtc,
            system: system,
            connectivity: connectivity,
            scores: ClaudeEnvironmentScores(purity: purity?.score, consistency: nil, consistencyCoverage: 0),
            errors: errors
        )
        report.updateConsistency()
        return report
    }

    static func recheck(_ target: ClaudeRecheck, in old: ClaudeEnvironmentReport) async -> ClaudeEnvironmentReport {
        var report = old
        // DNS and STUN are relative to the current exit. Never compare a new sample with a stale exit.
        if target.refreshesExit {
            let lookup = await fetchIPInfo()
            report.updateExit(lookup?.info, purity: lookup.flatMap { makePurity(ip: $0.info, check: $0.check) })
            report.errors = lookup == nil ? [LocalizedString.l(AppSettings.shared.language,
                en: "Exit IP lookup failed", zh: "出口 IP 查询失败", ja: "出口 IP の取得に失敗", ko: "출구 IP 조회 실패")] : []
        }

        switch target {
        case .gateway:
            report.gateway = await ClaudeLocalGateway.inspect()
        case .check(.connectivity):
            report.connectivity = await fetchConnectivity()
        case .check(.ip), .check(.purity):
            break
        case .check(.dns):
            report.dns = await fetchDNSLeak(egressCountryCode: report.ip?.countryCode)
        case .check(.webrtc):
            report.webrtc = await fetchWebRTC(httpIP: report.ip?.address)
            report.system.ipv6Addresses = report.webrtc?.publicLocalAddresses ?? []
        case .check(.timezone):
            let zone = TimeZone.autoupdatingCurrent
            report.system.timezone = zone.identifier
            report.system.utcOffsetSeconds = zone.secondsFromGMT()
        case .check(.locale):
            report.system.localeIdentifier = Locale.autoupdatingCurrent.identifier
            report.system.regionCode = Locale.autoupdatingCurrent.region?.identifier
            report.system.languages = Locale.preferredLanguages
        case .check(.fonts):
            report.system.vendorFonts = vendorFonts()
        case .check(.browser):
            let browser = defaultBrowserApplication()
            report.system.defaultBrowser = browser?.name
            report.system.defaultBrowserBundleID = browser?.bundleID
        case .check(.proxy):
            report.system.proxyEnvironment = proxySettings()
            report.system.systemProxyEnabled = systemProxyEnabled()
            report.system.vpnInterfaces = localAddresses().vpn
        case .check(.ipv6):
            report.system.ipv6Addresses = localAddresses().publicIPv6
            report.webrtc?.publicLocalAddresses = report.system.ipv6Addresses
        }
        report.compare(with: old, target: target, at: Date())
        return report
    }

    // MARK: - 出口 IP

    private struct IPLookup {
        var info: ClaudeIPInfo
        var check: ProxyCheckResult?
    }

    private static func fetchIPInfo() async -> IPLookup? {
        if let trace = await cloudflareTrace() {
            let geo = await ipwhois(trace.ip)
            let check = await proxycheck(trace.ip)
            let info = ClaudeIPInfo(
                address: trace.ip,
                countryCode: geo?.countryCode ?? check?.countryCode ?? trace.loc ?? "",
                countryName: geo?.countryName ?? check?.countryName ?? trace.loc ?? "",
                city: geo?.city ?? check?.city,
                region: geo?.region ?? check?.region,
                asn: geo?.asn ?? check?.asn,
                org: geo?.org ?? check?.org,
                isp: geo?.isp ?? check?.org,
                timezone: geo?.timezone ?? check?.timezone,
                cloudflareCountryCode: trace.loc,
                ipwhoCountryCode: geo?.countryCode,
                proxycheckCountryCode: check?.countryCode
            )
            return IPLookup(info: info, check: check)
        }

        // Cloudflare 不通时，用 ipwho.is 自己解析出口。
        if let geo = await ipwhois(nil) {
            let check = await proxycheck(geo.ip)
            let info = ClaudeIPInfo(
                address: geo.ip,
                countryCode: geo.countryCode,
                countryName: geo.countryName,
                city: geo.city,
                region: geo.region,
                asn: geo.asn,
                org: geo.org,
                isp: geo.isp,
                timezone: geo.timezone ?? check?.timezone,
                cloudflareCountryCode: nil,
                ipwhoCountryCode: geo.countryCode,
                proxycheckCountryCode: check?.countryCode
            )
            return IPLookup(info: info, check: check)
        }
        return nil
    }

    private struct TraceResult: Sendable {
        var ip: String
        var loc: String?
    }

    private static func cloudflareTrace() async -> TraceResult? {
        guard let data = try? await request(URL(string: "https://1.1.1.1/cdn-cgi/trace")!, timeout: 6),
              let text = String(data: data, encoding: .utf8) else { return nil }
        var values: [String: String] = [:]
        for line in text.split(whereSeparator: \.isNewline) {
            let parts = line.split(separator: "=", maxSplits: 1)
            guard parts.count == 2 else { continue }
            values[String(parts[0])] = String(parts[1])
        }
        guard let ip = values["ip"], !ip.isEmpty else { return nil }
        return TraceResult(ip: ip, loc: values["loc"])
    }

    private struct GeoResult: Sendable {
        var ip: String
        var countryCode: String
        var countryName: String
        var city: String?
        var region: String?
        var asn: String?
        var org: String?
        var isp: String?
        var timezone: String?
    }

    private static func ipwhois(_ ip: String?) async -> GeoResult? {
        let target = ip ?? ""
        guard let url = URL(string: "https://ipwho.is/\(target)"),
              let data = try? await request(url, timeout: 8),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              (json["success"] as? Bool) != false,
              let address = json["ip"] as? String,
              let countryCode = json["country_code"] as? String else { return nil }

        let connection = json["connection"] as? [String: Any]
        let timezone = (json["timezone"] as? [String: Any])?["id"] as? String
        let asnNumber = connection?["asn"] as? Int
        return GeoResult(
            ip: address,
            countryCode: countryCode,
            countryName: json["country"] as? String ?? countryCode,
            city: json["city"] as? String,
            region: json["region"] as? String,
            asn: asnNumber.map { "AS\($0)" },
            org: connection?["org"] as? String,
            isp: connection?["isp"] as? String,
            timezone: timezone
        )
    }

    private struct ProxyCheckResult: Sendable {
        var countryCode: String?
        var countryName: String?
        var city: String?
        var region: String?
        var asn: String?
        var org: String?
        var timezone: String?
        var proxy: Bool?
        var vpn: Bool?
        var tor: Bool?
        var risk: Int?
        var type: String?
    }

    private static func proxycheck(_ ip: String) async -> ProxyCheckResult? {
        guard let url = URL(string: "https://proxycheck.io/v2/\(ip)?vpn=1&asn=1&risk=1"),
              let data = try? await request(url, timeout: 8),
              let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              (root["status"] as? String) == "ok",
              let payload = root[ip] as? [String: Any] else { return nil }

        func flag(_ value: Any?) -> Bool? {
            guard let text = value as? String else { return nil }
            return text.lowercased() == "yes"
        }
        return ProxyCheckResult(
            countryCode: payload["isocode"] as? String,
            countryName: payload["country"] as? String,
            city: payload["city"] as? String,
            region: payload["region"] as? String,
            asn: payload["asn"] as? String,
            org: (payload["organisation"] as? String) ?? (payload["provider"] as? String),
            timezone: payload["timezone"] as? String,
            proxy: flag(payload["proxy"]),
            vpn: flag(payload["vpn"]),
            tor: flag(payload["tor"]),
            risk: payload["risk"] as? Int,
            type: payload["type"] as? String
        )
    }

    private static func makePurity(ip: ClaudeIPInfo, check: ProxyCheckResult?) -> ClaudePurityInfo? {
        let type = ClaudeEnvironmentScoring.networkType(
            proxycheckType: check?.type,
            proxy: check?.proxy,
            vpn: check?.vpn,
            tor: check?.tor,
            asn: ip.asn,
            org: ip.org
        )
        guard ClaudeEnvironmentScoring.hasPuritySignal(networkType: type, reputationAvailable: check != nil) else {
            return nil
        }
        let supported = AnthropicRegions.isSupported(ip.countryCode)
        let score = ClaudeEnvironmentScoring.purityScore(
            networkType: type,
            risk: check?.risk,
            supportedRegion: supported
        )
        return ClaudePurityInfo(
            networkType: type,
            proxy: check?.proxy,
            vpn: check?.vpn,
            tor: check?.tor,
            risk: check?.risk,
            supportedRegion: supported,
            deductions: score.deductions,
            score: score.score
        )
    }

    // MARK: - DNS 泄漏

    private static func fetchDNSLeak(egressCountryCode: String?) async -> ClaudeDNSLeakInfo? {
        guard let id = await bashwsID() else { return nil }

        await withTaskGroup(of: Void.self) { group in
            for _ in 0..<10 {
                let host = "\(Int.random(in: 1_000_000_000...9_999_999_999)).\(id).bash.ws"
                guard let url = URL(string: "https://\(host)/css/z.css") else { continue }
                group.addTask {
                    _ = try? await request(url, timeout: 2.5)
                }
            }
        }

        try? await Task.sleep(for: .milliseconds(1_500))
        guard let url = URL(string: "https://bash.ws/dnsleak/test/\(id)?json=2"),
              let data = try? await request(url, timeout: 8),
              let rows = try? JSONSerialization.jsonObject(with: data) as? [[String: Any]] else {
            return nil
        }

        var egressIP: String?
        var resolvers: [ClaudeDNSResolver] = []
        var seen = Set<String>()
        for row in rows {
            guard let type = row["type"] as? String, let address = row["ip"] as? String else { continue }
            if type == "ip" {
                egressIP = address
                continue
            }
            guard type == "dns", !seen.contains(address) else { continue }
            seen.insert(address)
            resolvers.append(ClaudeDNSResolver(
                ip: address,
                countryCode: row["country"] as? String,
                countryName: row["country_name"] as? String,
                asn: row["asn"] as? String,
                org: row["org"] as? String
            ))
        }
        guard !resolvers.isEmpty else { return nil }
        let score = ClaudeEnvironmentScoring.dnsScore(
            resolvers: resolvers,
            egressCountryCode: egressCountryCode
        )
        return ClaudeDNSLeakInfo(
            egressIP: egressIP,
            resolvers: resolvers,
            leaked: score.leaked,
            score: score.score
        )
    }

    private static func bashwsID() async -> String? {
        guard let url = URL(string: "https://bash.ws/id"),
              let data = try? await request(url, timeout: 8),
              let text = String(data: data, encoding: .utf8)?
                .trimmingCharacters(in: .whitespacesAndNewlines),
              text.count >= 8, text.count <= 40,
              text.allSatisfy({ $0.isLetter || $0.isNumber }) else { return nil }
        return text
    }

    // MARK: - WebRTC / STUN

    private static func fetchWebRTC(httpIP: String?) async -> ClaudeWebRTCInfo? {
        let local = localAddresses()
        var mapped = await STUNProbe.mappedAddress(host: "stun.l.google.com", port: 19302)
        if mapped == nil {
            mapped = await STUNProbe.mappedAddress(host: "stun.cloudflare.com", port: 3478)
        }

        guard let mapped else {
            return ClaudeWebRTCInfo(
                mappedIP: nil,
                mappedCountryCode: nil,
                sameCountry: nil,
                localAddresses: [],
                publicLocalAddresses: local.publicIPv6,
                score: 0
            )
        }

        var sameCountry: Bool?
        var mappedCountry: String?
        if let httpIP, ClaudeEnvironmentScoring.sameSubnet(mapped, httpIP) {
            sameCountry = true
        } else if let geo = await ipwhois(mapped) {
            mappedCountry = geo.countryCode
            if let httpIP, let httpGeo = await ipwhois(httpIP) {
                sameCountry = httpGeo.countryCode == geo.countryCode
            }
        }

        let score: Int
        if let httpIP, ClaudeEnvironmentScoring.sameSubnet(mapped, httpIP) {
            score = 20
        } else if sameCountry == true {
            score = 12
        } else if sameCountry == false {
            score = 0
        } else {
            score = 8
        }

        return ClaudeWebRTCInfo(
            mappedIP: mapped,
            mappedCountryCode: mappedCountry,
            sameCountry: sameCountry,
            localAddresses: [],
            publicLocalAddresses: local.publicIPv6,
            score: score
        )
    }

    private struct LocalAddresses {
        var vpn: [String]
        var publicIPv6: [String]
    }

    nonisolated private static func localAddresses() -> LocalAddresses {
        var vpn: [String] = []
        var publicIPv6: [String] = []
        var pointer: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&pointer) == 0, let first = pointer else {
            return LocalAddresses(vpn: [], publicIPv6: [])
        }
        defer { freeifaddrs(first) }

        var cursor: UnsafeMutablePointer<ifaddrs>? = first
        while let entry = cursor {
            defer { cursor = entry.pointee.ifa_next }
            guard let addr = entry.pointee.ifa_addr else { continue }
            let family = addr.pointee.sa_family
            guard family == AF_INET || family == AF_INET6 else { continue }

            var host = [CChar](repeating: 0, count: Int(NI_MAXHOST))
            let length = socklen_t(addr.pointee.sa_len)
            guard getnameinfo(addr, length, &host, socklen_t(host.count), nil, 0, NI_NUMERICHOST) == 0 else {
                continue
            }
            let address = String(cString: host)
            guard !address.hasPrefix("127."), address != "::1",
                  !address.hasPrefix("169.254"), !address.lowercased().hasPrefix("fe80") else {
                continue
            }

            let name = String(cString: entry.pointee.ifa_name)

            if name.hasPrefix("utun") || name.hasPrefix("ipsec") || name.hasPrefix("tap")
                || name.hasPrefix("tun") || name.hasPrefix("ppp") {
                if !vpn.contains(name) { vpn.append(name) }
            }
            if family == AF_INET6, ClaudeEnvironmentScoring.isPublicIPv6(address) {
                publicIPv6.append(address)
            }
        }
        return LocalAddresses(vpn: vpn, publicIPv6: publicIPv6)
    }

    // MARK: - 系统环境

    private static func proxySettings() -> [String: String] {
        let environment = ProcessInfo.processInfo.environment
        let proxyKeys = ["HTTP_PROXY", "HTTPS_PROXY", "ALL_PROXY", "NO_PROXY",
                         "http_proxy", "https_proxy", "all_proxy", "no_proxy"]
        var proxyEnvironment: [String: String] = [:]
        for key in proxyKeys {
            if let value = environment[key], !value.isEmpty {
                proxyEnvironment[key] = ""
            }
        }

        return proxyEnvironment
    }

    private static func vendorFonts() -> [String] {
        let vendorKeywords = ["MiSans", "HarmonyOS Sans", "OPPO Sans", "vivo Sans", "Honor Sans",
                              "Alibaba PuHuiTi", "WPS", "FZ"]
        return NSFontManager.shared.availableFontFamilies.filter { family in
            vendorKeywords.contains { family.localizedCaseInsensitiveContains($0) }
        }
    }

    private static func systemInfo() -> ClaudeSystemInfo {
        let local = localAddresses()
        let browser = defaultBrowserApplication()
        return ClaudeSystemInfo(
            timezone: TimeZone.current.identifier,
            utcOffsetSeconds: TimeZone.current.secondsFromGMT(),
            localeIdentifier: Locale.current.identifier,
            regionCode: Locale.current.region?.identifier,
            languages: Locale.preferredLanguages,
            vendorFonts: vendorFonts(),
            proxyEnvironment: proxySettings(),
            systemProxyEnabled: systemProxyEnabled(),
            vpnInterfaces: local.vpn,
            ipv6Addresses: local.publicIPv6,
            defaultBrowser: browser?.name,
            defaultBrowserBundleID: browser?.bundleID
        )
    }

    private static func defaultBrowserApplication() -> (name: String, bundleID: String?)? {
        guard let probe = URL(string: "https://claude.ai"),
              let url = NSWorkspace.shared.urlForApplication(toOpen: probe) else { return nil }
        let bundle = Bundle(url: url)
        let name = (bundle?.object(forInfoDictionaryKey: "CFBundleDisplayName") as? String)
            ?? (bundle?.object(forInfoDictionaryKey: "CFBundleName") as? String)
            ?? url.deletingPathExtension().lastPathComponent
        return (name, bundle?.bundleIdentifier)
    }

    nonisolated private static func systemProxyEnabled() -> Bool {
        guard let proxies = SCDynamicStoreCopyProxies(nil) as? [String: Any] else { return false }
        let keys = [
            kSCPropNetProxiesHTTPEnable,
            kSCPropNetProxiesHTTPSEnable,
            kSCPropNetProxiesSOCKSEnable,
            kSCPropNetProxiesProxyAutoConfigEnable,
        ]
        return keys.contains { (proxies[$0 as String] as? Int) == 1 }
    }

    // MARK: - Claude 连通性

    private static func fetchConnectivity() async -> ClaudeConnectivityInfo {
        async let claude = probe(url: URL(string: "https://claude.ai")!)
        async let api = probe(url: URL(string: "https://api.anthropic.com")!)
        let (claudeResult, apiResult) = await (claude, api)
        return ClaudeConnectivityInfo(
            claudeAIReachable: claudeResult.status != nil,
            claudeAILatencyMilliseconds: claudeResult.latency,
            apiReachable: apiResult.status != nil,
            apiLatencyMilliseconds: apiResult.latency,
            webStatus: claudeResult.status, apiStatus: apiResult.status,
            webFailure: claudeResult.failure, apiFailure: apiResult.failure
        )
    }

    private static func probe(url: URL) async -> (status: Int?, latency: Double?, failure: ClaudeConnectivityInfo.Failure?) {
        var request = URLRequest(url: url)
        request.httpMethod = "HEAD"
        request.timeoutInterval = 8
        request.cachePolicy = .reloadIgnoringLocalCacheData
        let start = Date()
        do {
            let (_, response) = try await session.data(for: request, delegate: ClaudeNoRedirect())
            guard let http = response as? HTTPURLResponse else { return (nil, nil, .network) }
            return (http.statusCode, Date().timeIntervalSince(start) * 1000, nil)
        } catch {
            return (nil, nil, .init(error))
        }
    }

    private static let session: URLSession = {
        let config = URLSessionConfiguration.ephemeral
        config.urlCredentialStorage = nil
        config.httpCookieStorage = nil
        config.urlCache = nil
        return URLSession(configuration: config)
    }()

    // MARK: - 网络请求

    private static func request(_ url: URL, timeout: TimeInterval) async throws -> Data {
        var request = URLRequest(url: url)
        request.timeoutInterval = timeout
        // 出口 IP、信誉分和连接状态都必须是实时结果；proxycheck 等响应带 31 天缓存头。
        request.cachePolicy = .reloadIgnoringLocalCacheData
        request.setValue("CoolRun/1.0 (macOS environment check)", forHTTPHeaderField: "User-Agent")
        let (data, _) = try await session.data(for: request)
        return data
    }
}

// MARK: - STUN

enum STUNProbe {
    nonisolated static func mappedAddress(host: String, port: UInt16, timeout: TimeInterval = 3) async -> String? {
        guard let nwPort = NWEndpoint.Port(rawValue: port) else { return nil }
        return await withCheckedContinuation { continuation in
            let box = ContinuationBox(continuation)
            let queue = DispatchQueue(label: "com.coolrun.stun")
            let connection = NWConnection(host: NWEndpoint.Host(host), port: nwPort, using: .udp)

            var transaction = [UInt8](repeating: 0, count: 12)
            for index in 0..<12 { transaction[index] = UInt8.random(in: 0...255) }
            let packet: [UInt8] = [0x00, 0x01, 0x00, 0x00, 0x21, 0x12, 0xA4, 0x42] + transaction

            connection.stateUpdateHandler = { state in
                if case .ready = state {
                    connection.send(content: Data(packet), completion: .contentProcessed { _ in })
                }
            }
            connection.start(queue: queue)
            connection.receiveMessage { data, _, _, _ in
                let address = data.flatMap { parse($0, transaction: transaction) }
                box.finish(address)
                connection.cancel()
            }
            queue.asyncAfter(deadline: .now() + timeout) {
                box.finish(nil)
                connection.cancel()
            }
        }
    }

    nonisolated static func parse(_ data: Data, transaction: [UInt8]) -> String? {
        let bytes = [UInt8](data)
        guard bytes.count >= 20 else { return nil }
        func u16(_ offset: Int) -> UInt16 {
            UInt16(bytes[offset]) << 8 | UInt16(bytes[offset + 1])
        }
        var offset = 20
        while offset + 4 <= bytes.count {
            let attribute = u16(offset)
            let length = Int(u16(offset + 2))
            guard offset + 4 + length <= bytes.count else { break }
            if attribute == 0x0020 || attribute == 0x0001 {
                let family = bytes[offset + 5]
                if family == 0x01, length >= 8 {
                    var ip = Array(bytes[(offset + 8)..<(offset + 12)])
                    if attribute == 0x0020 {
                        let cookie: [UInt8] = [0x21, 0x12, 0xA4, 0x42]
                        for index in 0..<4 { ip[index] ^= cookie[index] }
                    }
                    return ip.map(String.init).joined(separator: ".")
                }
            }
            offset += 4 + ((length + 3) / 4) * 4
        }
        return nil
    }
}

private nonisolated final class ContinuationBox: @unchecked Sendable {
    private let lock = NSLock()
    private var continuation: CheckedContinuation<String?, Never>?

    nonisolated init(_ continuation: CheckedContinuation<String?, Never>) {
        self.continuation = continuation
    }

    nonisolated func finish(_ value: String?) {
        lock.lock()
        let pending = continuation
        continuation = nil
        lock.unlock()
        pending?.resume(returning: value)
    }
}

import CoolRunCore
import XCTest
import SwiftUI
import AppKit
import SQLite3
@testable import CoolRun

final class ClaudeEnvironmentTests: XCTestCase {

    // MARK: - 地区名单

    func testSupportedRegions() {
        XCTAssertTrue(AnthropicRegions.isSupported("US"))
        XCTAssertTrue(AnthropicRegions.isSupported("us"))
        XCTAssertTrue(AnthropicRegions.isSupported("TW"))
        XCTAssertTrue(AnthropicRegions.isSupported("JP"))
        XCTAssertFalse(AnthropicRegions.isSupported("CN"))
        XCTAssertFalse(AnthropicRegions.isSupported("HK"))
        XCTAssertFalse(AnthropicRegions.isSupported("MO"))
        XCTAssertFalse(AnthropicRegions.isSupported("RU"))
        XCTAssertFalse(AnthropicRegions.isSupported("IR"))
        XCTAssertFalse(AnthropicRegions.isSupported("KP"))
        XCTAssertFalse(AnthropicRegions.isSupported(nil))
        XCTAssertFalse(AnthropicRegions.isSupported(""))
    }

    // MARK: - IP 纯净度

    func testPurityScoreDeductsDatacenterAndUnsupportedRegion() {
        let result = ClaudeEnvironmentScoring.purityScore(
            networkType: .datacenter,
            risk: nil,
            supportedRegion: true
        )
        XCTAssertEqual(result.score, 65)
        XCTAssertTrue(result.deductions.contains("datacenter"))
    }

    func testPurityScoreStacksRiskAndRegion() {
        let result = ClaudeEnvironmentScoring.purityScore(
            networkType: .vpn,
            risk: 80,
            supportedRegion: false
        )
        XCTAssertEqual(result.score, 15)
        XCTAssertTrue(result.deductions.contains("vpn"))
        XCTAssertTrue(result.deductions.contains("risk_high"))
        XCTAssertTrue(result.deductions.contains("unsupported_region"))
    }

    func testPurityScoreNeverGoesNegative() {
        let result = ClaudeEnvironmentScoring.purityScore(
            networkType: .tor,
            risk: 90,
            supportedRegion: false
        )
        XCTAssertEqual(result.score, 0)
    }

    func testPuritySignalRequiresReputationOrType() {
        XCTAssertFalse(ClaudeEnvironmentScoring.hasPuritySignal(networkType: .unknown, reputationAvailable: false))
        XCTAssertTrue(ClaudeEnvironmentScoring.hasPuritySignal(networkType: .unknown, reputationAvailable: true))
        XCTAssertTrue(ClaudeEnvironmentScoring.hasPuritySignal(networkType: .datacenter, reputationAvailable: false))
        XCTAssertTrue(ClaudeEnvironmentScoring.hasPuritySignal(networkType: .residential, reputationAvailable: true))
    }

    func testNetworkTypePrefersWorstSignal() {
        XCTAssertEqual(
            ClaudeEnvironmentScoring.networkType(
                proxycheckType: "VPN",
                proxy: true,
                vpn: true,
                tor: nil,
                asn: nil,
                org: nil
            ),
            .vpn
        )
        XCTAssertEqual(
            ClaudeEnvironmentScoring.networkType(
                proxycheckType: "Hosting",
                proxy: nil,
                vpn: nil,
                tor: nil,
                asn: nil,
                org: nil
            ),
            .datacenter
        )
        XCTAssertEqual(
            ClaudeEnvironmentScoring.networkType(
                proxycheckType: nil,
                proxy: nil,
                vpn: nil,
                tor: nil,
                asn: "AS13335",
                org: "Cloudflare"
            ),
            .datacenter
        )
        XCTAssertEqual(
            ClaudeEnvironmentScoring.networkType(
                proxycheckType: "Business",
                proxy: nil,
                vpn: nil,
                tor: nil,
                asn: nil,
                org: nil
            ),
            .business
        )
    }

    // MARK: - DNS

    private func resolver(_ ip: String, _ country: String?) -> ClaudeDNSResolver {
        ClaudeDNSResolver(ip: ip, countryCode: country, countryName: nil, asn: nil, org: nil)
    }

    func testDNSAllSameCountryIsClean() {
        let result = ClaudeEnvironmentScoring.dnsScore(
            resolvers: [resolver("1.1.1.1", "US"), resolver("8.8.8.8", "US")],
            egressCountryCode: "US"
        )
        XCTAssertEqual(result.score, 20)
        XCTAssertFalse(result.leaked)
    }

    func testDNSMismatchInSupportedCountryIsWarning() {
        let result = ClaudeEnvironmentScoring.dnsScore(
            resolvers: [resolver("1.1.1.1", "US"), resolver("9.9.9.9", "DE")],
            egressCountryCode: "US"
        )
        XCTAssertEqual(result.score, 10)
        XCTAssertTrue(result.leaked)
    }

    func testDNSResolverInUnsupportedCountryIsRisk() {
        let result = ClaudeEnvironmentScoring.dnsScore(
            resolvers: [resolver("1.1.1.1", "US"), resolver("114.114.114.114", "CN")],
            egressCountryCode: "US"
        )
        XCTAssertEqual(result.score, 0)
        XCTAssertTrue(result.leaked)
    }

    // MARK: - 子网

    func testSameSubnet() {
        XCTAssertTrue(ClaudeEnvironmentScoring.sameSubnet("142.249.39.123", "142.249.39.48"))
        XCTAssertFalse(ClaudeEnvironmentScoring.sameSubnet("142.249.39.123", "142.249.40.48"))
        XCTAssertTrue(ClaudeEnvironmentScoring.sameSubnet("::1", "::1"))
    }

    // MARK: - 一致性

    private func report(
        ipCountry: String = "US",
        ipTimezone: String = "America/Los_Angeles",
        systemTimezone: String = "America/Los_Angeles",
        utcOffset: Int = -8 * 3600,
        region: String = "US",
        language: String = "en-US",
        resolverCountry: String = "US",
        webrtcScore: Int = 20
    ) -> ClaudeEnvironmentReport {
        ClaudeEnvironmentReport(
            generatedAt: Date(timeIntervalSince1970: 1_800_000_000),
            ip: ClaudeIPInfo(
                address: "142.249.39.48",
                countryCode: ipCountry,
                countryName: "United States",
                city: "Los Angeles",
                region: "California",
                asn: "AS153371",
                org: "Example",
                isp: "Example",
                timezone: ipTimezone
            ),
            purity: nil,
            dns: ClaudeDNSLeakInfo(
                egressIP: "142.249.39.48",
                resolvers: [resolver("1.1.1.1", resolverCountry)],
                leaked: resolverCountry != ipCountry,
                score: resolverCountry == ipCountry ? 20 : 0
            ),
            webrtc: ClaudeWebRTCInfo(
                mappedIP: "142.249.39.123",
                mappedCountryCode: ipCountry,
                sameCountry: true,
                localAddresses: [],
                publicLocalAddresses: [],
                score: webrtcScore
            ),
            system: ClaudeSystemInfo(
                timezone: systemTimezone,
                utcOffsetSeconds: utcOffset,
                localeIdentifier: "en_US",
                regionCode: region,
                languages: [language],
                vendorFonts: [],
                proxyEnvironment: [:],
                systemProxyEnabled: false,
                vpnInterfaces: [],
                ipv6Addresses: [],
                defaultBrowser: "Safari",
                defaultBrowserBundleID: "com.apple.Safari"
            ),
            connectivity: nil,
            scores: ClaudeEnvironmentScores(purity: 82, consistency: 91, consistencyCoverage: 100),
            errors: []
        )
    }

    func testConsistencyIsFullWhenEverythingMatches() {
        let result = ClaudeEnvironmentScoring.consistencyScore(report: report())
        XCTAssertEqual(result.score, 100)
        XCTAssertEqual(result.coverage, 100)
    }

    func testConsistencyDropsForChinaEnvironmentWithUSExit() {
        let result = ClaudeEnvironmentScoring.consistencyScore(report: report(
            systemTimezone: "Asia/Shanghai",
            utcOffset: 8 * 3600,
            region: "CN",
            language: "zh-Hans-CN",
            resolverCountry: "CN"
        ))
        XCTAssertEqual(result.score, 35)
    }

    func testConsistencyDropsWithVendorFontsOutsideChina() {
        var sample = report()
        sample.system.vendorFonts = ["MiSans", "WPS"]
        let result = ClaudeEnvironmentScoring.consistencyScore(report: sample)
        XCTAssertEqual(result.score, 88)
        XCTAssertEqual(result.coverage, 100)
    }

    func testConsistencyNormalizesPartialCoverage() {
        var partial = report()
        partial.dns = nil
        partial.webrtc = nil
        let result = ClaudeEnvironmentScoring.consistencyScore(report: partial)
        XCTAssertEqual(result.coverage, 65)
        XCTAssertEqual(result.score, 100)
    }

    func testFontFingerprintPoints() {
        XCTAssertEqual(ClaudeEnvironmentScoring.fontFingerprintPoints(fonts: [], ipCountry: "US"), 12)
        XCTAssertEqual(ClaudeEnvironmentScoring.fontFingerprintPoints(fonts: ["MiSans"], ipCountry: "US"), 6)
        XCTAssertEqual(ClaudeEnvironmentScoring.fontFingerprintPoints(fonts: ["MiSans", "WPS"], ipCountry: "US"), 0)
        XCTAssertEqual(ClaudeEnvironmentScoring.fontFingerprintPoints(fonts: ["MiSans", "WPS"], ipCountry: "CN"), 12)
        XCTAssertEqual(ClaudeEnvironmentScoring.fontFingerprintPoints(fonts: ["MiSans"], ipCountry: nil), 12)
    }

    func testPublicIPv6Detection() {
        XCTAssertTrue(ClaudeEnvironmentScoring.isPublicIPv6("2001:4860:4860::8888"))
        XCTAssertTrue(ClaudeEnvironmentScoring.isPublicIPv6("2400:3200::1"))
        XCTAssertFalse(ClaudeEnvironmentScoring.isPublicIPv6("::1"))
        XCTAssertFalse(ClaudeEnvironmentScoring.isPublicIPv6("fe80::1"))
        XCTAssertFalse(ClaudeEnvironmentScoring.isPublicIPv6("fd12:3456:789a::1"))
        XCTAssertFalse(ClaudeEnvironmentScoring.isPublicIPv6("2001:db8::1"))
        XCTAssertFalse(ClaudeEnvironmentScoring.isPublicIPv6("::ffff:192.168.1.1"))
        XCTAssertTrue(ClaudeEnvironmentScoring.isPublicIPv6("::ffff:8.8.8.8"))
        XCTAssertFalse(ClaudeEnvironmentScoring.isPublicIPv6("not-an-ip"))
    }

    // MARK: - STUN 解析

    func testSTUNParsesXORMappedAddress() {
        let transaction: [UInt8] = Array(repeating: 0xAB, count: 12)
        var packet: [UInt8] = [0x01, 0x01, 0x00, 0x0C, 0x21, 0x12, 0xA4, 0x42] + transaction
        // 203.0.113.7:50000 XOR 0x2112A442
        packet += [0x00, 0x20, 0x00, 0x08, 0x00, 0x01, 0xE2, 0x42, 234, 18, 213, 69]
        XCTAssertEqual(STUNProbe.parse(Data(packet), transaction: transaction), "203.0.113.7")
    }

    func testSTUNRejectsShortPacket() {
        XCTAssertNil(STUNProbe.parse(Data([0x01, 0x01]), transaction: []))
    }

    // MARK: - 展示

    func testChecksCoverEveryCategory() {
        let checks = report().checks(lang: .chinese)
        XCTAssertEqual(Set(checks.map(\.id)), Set(ClaudeEnvCheckID.allCases))
    }

    func testVendorFontsOutsideChinaWarn() {
        var sample = report()
        sample.system.vendorFonts = ["MiSans", "WPS"]
        let fonts = sample.checks(lang: .chinese).first { $0.id == .fonts }
        XCTAssertEqual(fonts?.state, .warning)
    }

    func testDomesticBrowserOutsideChinaWarns() {
        var sample = report()
        sample.system.defaultBrowser = "QQ浏览器"
        sample.system.defaultBrowserBundleID = "com.tencent.QQBrowser"
        let browser = sample.checks(lang: .chinese).first { $0.id == .browser }
        XCTAssertEqual(browser?.state, .warning)
        XCTAssertTrue(sample.system.isDomesticBrowser)
    }

    func testIPSourceDisagreementWarns() {
        var sample = report()
        sample.ip?.cloudflareCountryCode = "US"
        sample.ip?.ipwhoCountryCode = "US"
        sample.ip?.proxycheckCountryCode = "CA"
        let ip = sample.checks(lang: .chinese).first { $0.id == .ip }
        XCTAssertEqual(ip?.state, .warning)
    }

    func testUnsupportedExitProducesRiskVerdict() {
        var unsupported = report(ipCountry: "CN", ipTimezone: "Asia/Shanghai")
        unsupported.scores = ClaudeEnvironmentScores(purity: 20, consistency: 50, consistencyCoverage: 100)
        XCTAssertEqual(unsupported.verdict(lang: .chinese).state, .risk)
    }

    // MARK: - Agent 脱敏

    @MainActor
    func testAgentSummaryRedactsAddressesAndProxyCredentials() {
        var sample = report()
        sample.ip?.address = "142.249.39.48"
        sample.webrtc?.mappedIP = "142.249.39.123"
        sample.webrtc?.localAddresses = ["192.168.1.10", "10.0.0.2"]
        sample.system.proxyEnvironment = ["HTTPS_PROXY": "http://user:pass@127.0.0.1:7890"]
        sample.system.ipv6Addresses = ["2001:db8:abcd:1234:5678:9abc:def0:1234"]

        sample.system.vpnInterfaces = ["10.20.30.40"]
        sample.webrtc?.publicLocalAddresses = ["2001:db8::123"]
        sample.errors = ["private host"]
        sample.gateway = ClaudeLocalGateway(route: .ccSwitch, port: 15721, healthy: true)
        let summary = sample.agentSummary()

        XCTAssertFalse(summary.contains("142.249.39.48"))
        XCTAssertFalse(summary.contains("142.249.39.123"))
        XCTAssertFalse(summary.contains("142.249.39."))
        XCTAssertFalse(summary.contains("5678:9abc:def0:1234"))
        XCTAssertFalse(summary.contains("2001:db8"))
        XCTAssertFalse(summary.contains("user:pass"))
        for value in ["127.0.0.1", "10.20.30.40", "1.1.1.1", "private host", "15721"] {
            XCTAssertFalse(summary.contains(value))
        }
        XCTAssertTrue(summary.contains("country_counts"))
        XCTAssertFalse(summary.contains("192.168.1.10"))
    }

    func testEndpointStatusAndLegacyReports() throws {
        var sample = report()
        sample.connectivity = ClaudeConnectivityInfo(claudeAIReachable: true, apiReachable: true)
        let legacy = try JSONEncoder().encode(sample)
        let loaded = try JSONDecoder().decode(ClaudeEnvironmentReport.self, from: legacy)
        XCTAssertNil(loaded.gateway)
        XCTAssertNil(loaded.previousScores)
        XCTAssertEqual(loaded.connectivity?.state, .unavailable)
        sample.connectivity?.webStatus = 403
        sample.connectivity?.apiStatus = 404
        let check = sample.checks(lang: .chinese).first { $0.id == .connectivity }
        XCTAssertEqual(check?.state, .warning)
        XCTAssertTrue(check?.value.contains("403") == true)
        XCTAssertTrue(check?.value.contains("404") == true)
        sample.connectivity?.apiStatus = 503
        XCTAssertEqual(sample.connectivity?.state, .risk)
        sample.connectivity?.webStatus = 200
        sample.connectivity?.apiStatus = 204
        XCTAssertEqual(sample.connectivity?.state, .ok)
        sample.connectivity?.apiStatus = nil
        sample.connectivity?.apiFailure = .init(URLError(.serverCertificateUntrusted))
        XCTAssertEqual(sample.connectivity?.apiFailure, .tls)
        XCTAssertEqual(sample.connectivity?.state, .warning)
        XCTAssertEqual(ClaudeConnectivityInfo.Failure(URLError(.timedOut)), .timeout)
        XCTAssertEqual(ClaudeConnectivityInfo.Failure(URLError(.cannotFindHost)), .dns)
    }

    func testDNSAndTunnelDoNotImplyRouting() {
        var sample = report(resolverCountry: "CN")
        sample.system.vpnInterfaces = ["utun1"]
        sample.system.proxyEnvironment = ["NO_PROXY": "localhost"]
        let checks = sample.checks(lang: .chinese)
        XCTAssertEqual(checks.first { $0.id == .proxy }?.state, .unavailable)
        XCTAssertEqual(checks.first { $0.id == .dns }?.state, .warning)
        XCTAssertEqual(checks.first { $0.id == .dns }?.value, "CN × 1")
        sample.dns?.resolvers = [resolver("1.1.1.1", nil)]
        XCTAssertEqual(ClaudeEnvironmentScoring.consistencyScore(report: sample).coverage, 80)
        XCTAssertEqual(sample.checks(lang: .chinese).first { $0.id == .dns }?.state, .unavailable)
    }

    func testLocalGatewayUsesOnlyMatchingClaudeProxyRequests() throws {
        let home = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: home) }
        let claude = home.appendingPathComponent(".claude")
        let cc = home.appendingPathComponent(".cc-switch")
        for dir in [claude, cc] {
            try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        }
        let now = Date(timeIntervalSince1970: 1_000_000)
        func inspect(_ endpoint: String) throws -> ClaudeLocalGateway {
            let data = try JSONSerialization.data(withJSONObject: ["env": ["ANTHROPIC_BASE_URL": endpoint]])
            try data.write(to: claude.appendingPathComponent("settings.json"))
            return ClaudeLocalGateway.read(home: home, now: now)
        }
        XCTAssertEqual(try inspect("https://api.anthropic.com").route, .standard)
        XCTAssertEqual(try inspect("https://127.0.0.1.example.org/").route, .custom)
        let address = "http://127.0.0.1:15721"
        XCTAssertEqual(try inspect(address).route, .local)
        let database = cc.appendingPathComponent("cc-switch.db")
        XCTAssertFalse(FileManager.default.fileExists(atPath: database.path))
        var db: OpaquePointer?
        XCTAssertEqual(sqlite3_open(database.path, &db), SQLITE_OK)
        defer { sqlite3_close(db) }
        let sql = """
            CREATE TABLE proxy_config(app_type,listen_port,enabled,proxy_enabled);
            INSERT INTO proxy_config VALUES ('claude',15721,1,1);
            CREATE TABLE proxy_request_logs(app_type,data_source,status_code,output_tokens,first_token_ms,created_at);
            INSERT INTO proxy_request_logs VALUES
            ('claude','proxy',200,9,120,999999), ('claude','proxy',503,0,10,999980),
            ('claude','proxy',200,0,30,999970), ('claude','proxy',200,5,80,900000),
            ('claude','session_log',200,1,10,999990), ('codex','proxy',200,1,10,999990),
            ('claude','proxy',502,0,10,300000), ('claude','proxy',200,1,10,1000001);
            """
        XCTAssertEqual(sqlite3_exec(db, sql, nil, nil, nil), SQLITE_OK)
        XCTAssertEqual(try inspect("http://localhost:15722").route, .local)
        let result = try inspect(address)
        XCTAssertEqual(result.route, .ccSwitch)
        XCTAssertEqual(result.day?.total, 3)
        XCTAssertEqual(result.day?.withOutput, 1)
        XCTAssertEqual(result.day?.meanFirstTokenMS, 120)
        XCTAssertEqual(result.week?.total, 4)
        XCTAssertEqual(result.week?.successRate, 50)
        XCTAssertEqual(result.week?.failures, [503: 1])
        XCTAssertEqual(result.week?.lastFailure, Date(timeIntervalSince1970: 999980))
        XCTAssertEqual(result.week?.meanFirstTokenMS, 100)
        XCTAssertEqual(result.week?.latest, Date(timeIntervalSince1970: 999999))
        XCTAssertNil(ClaudeRequestStats().successRate)
    }

    func testReviewComparesOnlyFreshObservations() throws {
        let now = Date(timeIntervalSince1970: 1_801_000_000)
        var old = report()
        old.connectivity = ClaudeConnectivityInfo(webStatus: 403, apiStatus: 404)
        old.gateway = ClaudeLocalGateway(route: .ccSwitch, healthy: false)
        var new = old
        new.connectivity = ClaudeConnectivityInfo(webStatus: 200, apiStatus: 204)
        new.compare(with: old, target: .check(.connectivity), at: now)
        let comparison = try XCTUnwrap(new.reviews?["connectivity"])
        XCTAssertEqual(comparison.previous, .warning)
        XCTAssertEqual(comparison.checkedAt, now)
        XCTAssertEqual(comparison.result(.ok, lang: .chinese), "已恢复")
        XCTAssertEqual(comparison.result(.warning, lang: .chinese), "仍需核对")
        XCTAssertEqual(comparison.result(.unavailable, lang: .chinese), "未能确认")
        XCTAssertNil(new.reviews?["dns"])
        XCTAssertNil(new.reviews?["gateway"])
        XCTAssertEqual(new.generatedAt, old.generatedAt)
        var next = new
        next.gateway?.healthy = true
        next.compare(with: new, target: .gateway, at: now.addingTimeInterval(60))
        let saved = try JSONDecoder().decode(ClaudeEnvironmentReport.self, from: JSONEncoder().encode(next))
        XCTAssertEqual(saved.reviews?["gateway"]?.previous, .risk)
        XCTAssertEqual(saved.reviews?["connectivity"]?.checkedAt, now)
        XCTAssertNil(saved.previousScores)
        XCTAssertFalse(saved.agentSummary().contains("gateway"))
        var full = next
        full.compare(with: next, target: nil, at: now)
        XCTAssertEqual(full.reviews?.count, ClaudeEnvCheckID.allCases.count + 1)
    }

    func testExitChangeInvalidatesOnlyDependentSamples() {
        let old = report()
        var new = old
        new.updateExit(old.ip, purity: old.purity)
        XCTAssertEqual(new.dns, old.dns)
        XCTAssertEqual(new.webrtc, old.webrtc)
        var exit = old.ip
        exit?.address = "203.0.113.9"
        new.updateExit(exit, purity: old.purity)
        new.updateConsistency()
        new.compare(with: old, target: .check(.ip), at: Date())
        XCTAssertNil(new.dns)
        XCTAssertNil(new.webrtc)
        XCTAssertNil(new.reviews?["dns"])
        XCTAssertEqual(new.scores.consistencyCoverage, 65)
        XCTAssertEqual(new.previousScores, old.scores)
        XCTAssertNotNil(new.reviews?["purity"])
        XCTAssertEqual(new.system, old.system)
    }

    @MainActor
    func testSingleLocalCheckPreservesNetworkAndGateway() async {
        var old = report()
        old.system.timezone = "Invalid/Zone"
        old.gateway = ClaudeLocalGateway(route: .custom)
        old.connectivity = ClaudeConnectivityInfo(webStatus: 403, apiStatus: 404)
        let new = await ClaudeEnvironmentService.recheck(.check(.timezone), in: old)
        XCTAssertEqual(new.system.timezone, TimeZone.autoupdatingCurrent.identifier)
        XCTAssertEqual(new.ip?.address, old.ip?.address)
        XCTAssertEqual(new.connectivity, old.connectivity)
        XCTAssertEqual(new.dns, old.dns)
        XCTAssertEqual(new.webrtc, old.webrtc)
        XCTAssertEqual(new.gateway?.route, .custom)
        XCTAssertEqual(new.reviews?.count, 1)
        XCTAssertNotNil(new.reviews?["timezone"])
    }

    func testGuidanceDependsOnFailureAndLanguage() {
        for lang in AppLanguage.allCases {
            for id in ClaudeEnvCheckID.allCases {
                XCTAssertGreaterThanOrEqual(ClaudeEnvironmentCopy.guidance(id, lang: lang).count, 2)
            }
        }
        let mixed = ClaudeConnectivityInfo(webStatus: 403, apiFailure: .tls)
        let steps = ClaudeEnvironmentCopy.guidance(.connectivity, lang: .chinese, response: mixed).joined()
        XCTAssertTrue(steps.contains("TLS"))
        XCTAssertTrue(steps.contains("HEAD"))
        let gateway = ClaudeLocalGateway(route: .ccSwitch, healthy: false,
                                         day: ClaudeRequestStats(total: 2, failures: [503: 2]))
        let help = gateway.guidance(.chinese).joined()
        XCTAssertTrue(help.contains("503"))
        XCTAssertTrue(help.contains("端口"))
        XCTAssertEqual(ClaudeDestination.forCheck(.timezone), .dateTime)
        XCTAssertEqual(ClaudeDestination.forCheck(.dns), .network)
        XCTAssertEqual(ClaudeDestination.forCheck(.locale), .language)
        XCTAssertEqual(ClaudeDestination.forCheck(.browser), .desktop)
    }

    @MainActor
    func testSettingsLinksUseOnlyKnownSystemPanes() throws {
        for destination in [ClaudeDestination.network, .dateTime, .desktop, .language] {
            let link = try XCTUnwrap(destination.url)
            XCTAssertEqual(link.scheme, "x-apple.systempreferences")
            XCTAssertTrue(link.absoluteString.hasPrefix("x-apple.systempreferences:com.apple."))
            XCTAssertNotNil(NSWorkspace.shared.urlForApplication(toOpen: link))
        }
    }

    // MARK: - 渲染

    @MainActor
    func testSectionRendersAtPanelSize() throws {
        var sample = report()
        sample.generatedAt = Date()
        sample.system.timezone = "Asia/Singapore"
        sample.system.regionCode = "SG"
        sample.system.languages = ["en-SG"]
        sample.dns = ClaudeDNSLeakInfo(egressIP: nil, resolvers: [resolver("192.0.2.1", "US"), resolver("192.0.2.2", "CN")], leaked: true, score: 0)
        sample.purity = ClaudePurityInfo(networkType: .datacenter, supportedRegion: true, deductions: ["datacenter"], score: 65)
        sample.scores = ClaudeEnvironmentScores(purity: 65, consistency: 43, consistencyCoverage: 100)
        sample.connectivity = ClaudeConnectivityInfo(webStatus: 403, apiStatus: 404)
        sample.gateway = ClaudeLocalGateway(route: .ccSwitch, port: 15721, healthy: true,
                                            day: ClaudeRequestStats(total: 134, withOutput: 119),
                                            week: ClaudeRequestStats(total: 1064, withOutput: 917))
        sample.previousScores = ClaudeEnvironmentScores(purity: 65, consistency: 33, consistencyCoverage: 85)
        try capture(sample, name: "section")
        try capture(sample, name: "http", check: .connectivity, height: 740)
        sample.gateway?.healthy = false
        sample.reviews = ["gateway": ClaudeReview(previous: .ok, checkedAt: sample.generatedAt)]
        sample.gateway?.day?.failures = [503: 15]
        sample.gateway?.week?.failures = [502: 5, 503: 142]
        sample.gateway?.week?.lastFailure = sample.generatedAt.addingTimeInterval(-600)
        try capture(sample, name: "gateway", gatewayExpanded: true)
        sample.gateway?.healthy = true
        sample.reviews = ["gateway": ClaudeReview(previous: .risk, checkedAt: sample.generatedAt)]
        try capture(sample, name: "restored", gatewayExpanded: true)
    }

    @MainActor
    private func capture(_ sample: ClaudeEnvironmentReport, name: String, check: ClaudeEnvCheckID? = nil,
                         gatewayExpanded: Bool = false, height requestedHeight: CGFloat? = nil) throws {
        let height = requestedHeight ?? ViewMode.panelContentHeight
        let view = ClaudeEnvironmentSectionView(previewReport: sample, expandedCheck: check, gatewayExpanded: gatewayExpanded)
            .frame(width: ViewMode.panelContentWidth, height: height)
            .background(Color(nsColor: .windowBackgroundColor))
            .environment(\.colorScheme, .light)
        let hosting = NSHostingView(rootView: view)
        hosting.frame = NSRect(x: 0, y: 0, width: ViewMode.panelContentWidth, height: height)
        hosting.layoutSubtreeIfNeeded()

        let representation = try XCTUnwrap(
            hosting.bitmapImageRepForCachingDisplay(in: hosting.bounds)
        )
        hosting.cacheDisplay(in: hosting.bounds, to: representation)
        let data = try XCTUnwrap(representation.representation(using: .png, properties: [:]))
        try data.write(to: URL(fileURLWithPath: "/tmp/claude-env-\(name).png"))
    }

    // MARK: - 联网集成（默认跳过）

    @MainActor
    func testLiveScanWhenEnabled() async throws {
        guard FileManager.default.fileExists(atPath: "/tmp/coolrun-live-env-test") else {
            throw XCTSkip("创建 /tmp/coolrun-live-env-test 才会跑联网检测")
        }
        let report = await ClaudeEnvironmentService.run()
        XCTAssertNotNil(report.ip, "应能读到出口 IP")
        XCTAssertNotNil(report.scores.purity, "应能算出 IP 纯净度")
        XCTAssertNotNil(report.dns, "应能拿到 DNS 泄漏结果")
        XCTAssertNotNil(report.webrtc?.mappedIP, "应能拿到 STUN 映射地址")
        try? report.agentSummary().write(
            toFile: "/tmp/coolrun-live-env-report.json",
            atomically: true,
            encoding: .utf8
        )
        print("LIVE ENV REPORT\n\(report.agentSummary())")
    }
}

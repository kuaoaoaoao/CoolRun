import XCTest
import SwiftUI
import AppKit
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

        let summary = sample.agentSummary()

        XCTAssertFalse(summary.contains("142.249.39.48"))
        XCTAssertFalse(summary.contains("142.249.39.123"))
        XCTAssertTrue(summary.contains("142.249.39.x"))
        XCTAssertFalse(summary.contains("5678:9abc:def0:1234"))
        XCTAssertTrue(summary.contains("2001:db8:abcd:1234::x"))
        XCTAssertFalse(summary.contains("user:pass"))
        XCTAssertTrue(summary.contains("http://***@127.0.0.1:7890"))
        XCTAssertFalse(summary.contains("192.168.1.10"))
    }

    // MARK: - 渲染

    @MainActor
    func testSectionRendersAtPanelSize() throws {
        let view = ClaudeEnvironmentSectionView(previewReport: report())
            .frame(width: ViewMode.panelContentWidth, height: ViewMode.panelContentHeight)
            .background(Color(nsColor: .windowBackgroundColor))
            .environment(\.colorScheme, .light)
        let hosting = NSHostingView(rootView: view)
        hosting.frame = NSRect(x: 0, y: 0, width: ViewMode.panelContentWidth, height: ViewMode.panelContentHeight)
        hosting.layoutSubtreeIfNeeded()

        let representation = try XCTUnwrap(
            hosting.bitmapImageRepForCachingDisplay(in: hosting.bounds)
        )
        hosting.cacheDisplay(in: hosting.bounds, to: representation)
        let data = try XCTUnwrap(representation.representation(using: .png, properties: [:]))
        try data.write(to: URL(fileURLWithPath: "/tmp/claude-env-section.png"))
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

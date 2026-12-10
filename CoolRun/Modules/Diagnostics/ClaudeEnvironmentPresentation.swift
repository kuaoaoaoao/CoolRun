import Foundation

struct ClaudeEnvironmentVerdict {
    let state: ClaudeEnvState
    let title: String
    let detail: String
}

enum ClaudeEnvironmentCopy {
    nonisolated static func text(_ lang: AppLanguage, en: String, zh: String, ja: String, ko: String) -> String {
        LocalizedString.l(lang, en: en, zh: zh, ja: ja, ko: ko)
    }

    static func title(_ id: ClaudeEnvCheckID, lang: AppLanguage) -> String {
        switch id {
        case .ip: text(lang, en: "Exit IP", zh: "出口 IP", ja: "出口 IP", ko: "출구 IP")
        case .purity: text(lang, en: "IP purity", zh: "IP 纯净度", ja: "IP 純度", ko: "IP 순도")
        case .dns: text(lang, en: "DNS leak", zh: "DNS 泄漏", ja: "DNS リーク", ko: "DNS 누출")
        case .webrtc: text(lang, en: "WebRTC / STUN", zh: "WebRTC / STUN", ja: "WebRTC / STUN", ko: "WebRTC / STUN")
        case .timezone: text(lang, en: "Timezone", zh: "时区一致性", ja: "タイムゾーン", ko: "시간대 일치")
        case .locale: text(lang, en: "Language & region", zh: "语言与地区", ja: "言語と地域", ko: "언어 및 지역")
        case .proxy: text(lang, en: "Proxy coverage", zh: "代理覆盖", ja: "プロキシ範囲", ko: "프록시 범위")
        case .connectivity: text(lang, en: "Claude reachability", zh: "Claude 连通性", ja: "Claude 接続", ko: "Claude 연결")
        case .ipv6: text(lang, en: "IPv6 leak", zh: "IPv6 泄漏", ja: "IPv6 リーク", ko: "IPv6 누출")
        }
    }

    static func stateName(_ state: ClaudeEnvState, lang: AppLanguage) -> String {
        switch state {
        case .ok: text(lang, en: "OK", zh: "正常", ja: "正常", ko: "정상")
        case .warning: text(lang, en: "Check", zh: "注意", ja: "注意", ko: "주의")
        case .risk: text(lang, en: "Risk", zh: "风险", ja: "リスク", ko: "위험")
        case .unavailable: text(lang, en: "N/A", zh: "未检测", ja: "未検出", ko: "미검출")
        case .skipped: text(lang, en: "Skipped", zh: "跳过", ja: "スキップ", ko: "건너뜀")
        }
    }

    static func networkTypeName(_ type: ClaudeNetworkType, lang: AppLanguage) -> String {
        switch type {
        case .residential: text(lang, en: "Residential", zh: "住宅", ja: "住宅", ko: "주거용")
        case .business: text(lang, en: "Business", zh: "商业", ja: "法人", ko: "기업용")
        case .datacenter: text(lang, en: "Datacenter", zh: "机房", ja: "データセンター", ko: "데이터센터")
        case .vpn: text(lang, en: "VPN", zh: "VPN", ja: "VPN", ko: "VPN")
        case .proxy: text(lang, en: "Proxy", zh: "代理", ja: "プロキシ", ko: "프록시")
        case .tor: text(lang, en: "Tor", zh: "Tor", ja: "Tor", ko: "Tor")
        case .unknown: text(lang, en: "Unknown", zh: "未知", ja: "不明", ko: "알 수 없음")
        }
    }

    static func guidance(_ id: ClaudeEnvCheckID, lang: AppLanguage) -> [String] {
        switch id {
        case .ip:
            return [
                text(lang, en: "Use a residential IP in a supported region.", zh: "换到 Anthropic 支持地区的住宅 IP。", ja: "Anthropic 対応地域の住宅 IP を使ってください。", ko: "Anthropic 지원 지역의 주거용 IP를 사용하세요."),
                text(lang, en: "Avoid free VPNs and shared proxy pools.", zh: "避免免费 VPN 和共享代理池。", ja: "無料 VPN や共有プロキシを避けてください。", ko: "무료 VPN과 공유 프록시를 피하세요."),
                text(lang, en: "Run the check again after switching nodes.", zh: "切换节点后重新检测。", ja: "ノード切替後に再チェックしてください。", ko: "노드를 바꾼 뒤 다시 검사하세요."),
            ]
        case .purity:
            return [
                text(lang, en: "Prefer residential or mobile exits.", zh: "优先使用住宅或移动网络出口。", ja: "住宅またはモバイル回線の出口を優先してください。", ko: "주거용 또는 모바일 회선 출구를 우선하세요."),
                text(lang, en: "Avoid datacenter, VPN and Tor exits when signing in.", zh: "登录账号时避免机房、VPN、Tor 出口。", ja: "ログイン時はデータセンター・VPN・Tor の出口を避けてください。", ko: "로그인할 때 데이터센터·VPN·Tor 출구를 피하세요."),
                text(lang, en: "Do not share one exit across many accounts.", zh: "不要多个账号共用同一出口。", ja: "複数アカウントで同じ出口を共有しないでください。", ko: "여러 계정이 같은 출구를 공유하지 마세요."),
            ]
        case .dns:
            return [
                text(lang, en: "Set DNS to 1.1.1.1 / 8.8.8.8, or let the VPN handle DNS.", zh: "把 DNS 改成 1.1.1.1 / 8.8.8.8，或让 VPN 接管 DNS。", ja: "DNS を 1.1.1.1 / 8.8.8.8 にするか、VPN に任せてください。", ko: "DNS를 1.1.1.1 / 8.8.8.8로 바꾸거나 VPN이 처리하게 하세요."),
                text(lang, en: "Disable split DNS that sends queries to a local resolver.", zh: "关闭会把查询发往本地解析器的分流 DNS。", ja: "ローカルリゾルバへ問い合わせる分割 DNS を無効にしてください。", ko: "로컬 리졸버로 질의를 보내는 분할 DNS를 끄세요."),
                text(lang, en: "Flush cache: sudo dscacheutil -flushcache; sudo killall -HUP mDNSResponder", zh: "刷新缓存：sudo dscacheutil -flushcache; sudo killall -HUP mDNSResponder", ja: "キャッシュ消去: sudo dscacheutil -flushcache; sudo killall -HUP mDNSResponder", ko: "캐시 비우기: sudo dscacheutil -flushcache; sudo killall -HUP mDNSResponder"),
            ]
        case .webrtc:
            return [
                text(lang, en: "Use TUN/global mode so STUN traffic also goes through the proxy.", zh: "开启 TUN/全局模式，让 STUN 流量也走代理。", ja: "TUN/グローバルモードで STUN 通信もプロキシ経由にしてください。", ko: "TUN/전역 모드로 STUN 트래픽도 프록시를 통하게 하세요."),
                text(lang, en: "In Chrome, set WebRTC IP handling to disable non-proxied UDP.", zh: "Chrome 可把 WebRTC IP 处理策略设为「禁用非代理 UDP」。", ja: "Chrome では WebRTC IP ポリシーを「非プロキシ UDP を無効化」にしてください。", ko: "Chrome에서는 WebRTC IP 처리 정책을 '비프록시 UDP 비활성화'로 설정하세요."),
                text(lang, en: "If the VPN does not carry IPv6, disable IPv6 on the active interface.", zh: "如果 VPN 不接管 IPv6，关闭当前网卡的 IPv6。", ja: "VPN が IPv6 を扱わない場合は、使用中インターフェースの IPv6 を無効にしてください。", ko: "VPN이 IPv6를 처리하지 않으면 활성 인터페이스의 IPv6를 끄세요."),
            ]
        case .timezone:
            return [
                text(lang, en: "Set the Mac timezone to match the exit IP's timezone.", zh: "把 Mac 时区改成与出口 IP 一致。", ja: "Mac のタイムゾーンを出口 IP に合わせてください。", ko: "Mac 시간대를 출구 IP와 같게 설정하세요."),
                text(lang, en: "Or switch to a node in your current timezone.", zh: "或者换到与你当前时区相同的节点。", ja: "現在のタイムゾーンと同じノードに切り替えてください。", ko: "또는 현재 시간대와 같은 노드로 바꾸세요."),
                text(lang, en: "Restart Claude Code after changing the timezone.", zh: "改完后重启 Claude Code。", ja: "変更後に Claude Code を再起動してください。", ko: "변경 후 Claude Code를 다시 시작하세요."),
            ]
        case .locale:
            return [
                text(lang, en: "Set system region and preferred language to match the exit region.", zh: "把系统地区和首选语言改成与出口地区一致。", ja: "システムの地域と言語を出口地域に合わせてください。", ko: "시스템 지역과 기본 언어를 출구 지역에 맞추세요."),
                text(lang, en: "Remove unused Chinese input methods or fonts if you want a cleaner fingerprint.", zh: "如果希望指纹更干净，可移除不用的中文输入法和字体。", ja: "よりきれいな指紋にしたい場合は未使用の中国語入力やフォントを外してください。", ko: "더 깨끗한 지문을 원하면 쓰지 않는 중국어 입력기와 글꼴을 제거하세요."),
                text(lang, en: "Changing the region affects App Store and iCloud; decide deliberately.", zh: "改地区会影响 App Store 和 iCloud，请自行权衡。", ja: "地域変更は App Store と iCloud に影響します。意図して行ってください。", ko: "지역 변경은 App Store와 iCloud에 영향을 줍니다. 신중히 결정하세요."),
            ]
        case .proxy:
            return [
                text(lang, en: "Set HTTPS_PROXY / ALL_PROXY in your shell profile for terminal tools.", zh: "在 shell 配置里设置 HTTPS_PROXY / ALL_PROXY，让终端工具走代理。", ja: "シェル設定で HTTPS_PROXY / ALL_PROXY を設定してください。", ko: "셸 설정에 HTTPS_PROXY / ALL_PROXY를 설정하세요."),
                text(lang, en: "Or enable TUN/global mode in the VPN client.", zh: "或者在 VPN 客户端开启 TUN/全局模式。", ja: "または VPN クライアントで TUN/グローバルモードを有効にしてください。", ko: "또는 VPN 클라이언트에서 TUN/전역 모드를 켜세요."),
                text(lang, en: "Verify: curl https://1.1.1.1/cdn-cgi/trace", zh: "验证：curl https://1.1.1.1/cdn-cgi/trace", ja: "確認: curl https://1.1.1.1/cdn-cgi/trace", ko: "확인: curl https://1.1.1.1/cdn-cgi/trace"),
            ]
        case .connectivity:
            return [
                text(lang, en: "Confirm the exit region is on Anthropic's supported list.", zh: "确认出口地区在 Anthropic 支持名单内。", ja: "出口地域が Anthropic の対応リストにあるか確認してください。", ko: "출구 지역이 Anthropic 지원 목록에 있는지 확인하세요."),
                text(lang, en: "Try another node if TLS fails or latency is very high.", zh: "TLS 失败或延迟很高时换一个节点。", ja: "TLS 失敗や高遅延の場合は別ノードを試してください。", ko: "TLS 실패나 높은 지연이면 다른 노드를 시도하세요."),
                text(lang, en: "Make sure the proxy covers both the app and the terminal.", zh: "确认代理覆盖了 App 和终端。", ja: "アプリとターミナルの両方がプロキシ対象か確認してください。", ko: "앱과 터미널 모두 프록시 대상인지 확인하세요."),
            ]
        case .ipv6:
            return [
                text(lang, en: "Disable IPv6 on the active interface, or make the VPN carry IPv6.", zh: "关闭当前网卡的 IPv6，或让 VPN 接管 IPv6。", ja: "使用中インターフェースの IPv6 を無効にするか、VPN に IPv6 を扱わせてください。", ko: "활성 인터페이스의 IPv6를 끄거나 VPN이 IPv6를 처리하게 하세요."),
                text(lang, en: "Check the IPv6 exit separately: curl -6 https://ifconfig.co", zh: "用 curl -6 https://ifconfig.co 单独检查 IPv6 出口。", ja: "IPv6 出口を個別確認: curl -6 https://ifconfig.co", ko: "IPv6 출구를 따로 확인: curl -6 https://ifconfig.co"),
                text(lang, en: "Run the check again after changing.", zh: "改完后重新检测。", ja: "変更後に再チェックしてください。", ko: "변경 후 다시 검사하세요."),
            ]
        }
    }
}

extension ClaudeEnvironmentReport {
    func checks(lang: AppLanguage) -> [ClaudeEnvCheck] {
        var result: [ClaudeEnvCheck] = []
        let ipCountry = ip?.countryCode.uppercased()
        let supported = AnthropicRegions.isSupported(ip?.countryCode)

        // 出口 IP
        if let ip {
            let state: ClaudeEnvState = supported ? .ok : .risk
            let location = [ip.countryName, ip.city, ip.region].compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: " · ")
            var detail = [ip.address, location]
            if let asn = ip.asn { detail.append(asn) }
            if let org = ip.org { detail.append(org) }
            if let timezone = ip.timezone { detail.append(timezone) }
            result.append(ClaudeEnvCheck(
                id: .ip,
                state: state,
                value: supported ? location : "\(location) · \(ClaudeEnvironmentCopy.text(lang, en: "unsupported", zh: "不支持", ja: "非対応", ko: "미지원"))",
                detail: detail.joined(separator: " · "),
                fixSteps: state == .ok ? [] : ClaudeEnvironmentCopy.guidance(.ip, lang: lang)
            ))
        } else {
            result.append(ClaudeEnvCheck(
                id: .ip,
                state: .unavailable,
                value: ClaudeEnvironmentCopy.text(lang, en: "No response", zh: "没有返回", ja: "応答なし", ko: "응답 없음"),
                detail: ClaudeEnvironmentCopy.text(lang, en: "Cloudflare and ipwho.is did not answer.", zh: "Cloudflare 和 ipwho.is 都没有返回。", ja: "Cloudflare と ipwho.is が応答しませんでした。", ko: "Cloudflare와 ipwho.is가 응답하지 않았습니다."),
                fixSteps: ClaudeEnvironmentCopy.guidance(.ip, lang: lang)
            ))
        }

        // IP 纯净度
        if let purity {
            let state: ClaudeEnvState = purity.score >= 80 ? .ok : (purity.score >= 60 ? .warning : .risk)
            var parts = [
                "\(purity.score)/100",
                ClaudeEnvironmentCopy.networkTypeName(purity.networkType, lang: lang),
            ]
            if let risk = purity.risk { parts.append("risk \(risk)") }
            var detail = [
                ClaudeEnvironmentCopy.text(lang, en: "Supported region: ", zh: "支持地区：", ja: "対応地域：", ko: "지원 지역: ") + (purity.supportedRegion ? "✓" : "✗")
            ]
            if !purity.deductions.isEmpty {
                detail.append(ClaudeEnvironmentCopy.text(lang, en: "Deductions: ", zh: "扣分项：", ja: "減点：", ko: "감점: ") + purity.deductions.joined(separator: ", "))
            }
            result.append(ClaudeEnvCheck(
                id: .purity,
                state: state,
                value: parts.joined(separator: " · "),
                detail: detail.joined(separator: "\n"),
                fixSteps: ClaudeEnvironmentCopy.guidance(.purity, lang: lang)
            ))
        } else {
            result.append(ClaudeEnvCheck(
                id: .purity,
                state: .unavailable,
                value: ClaudeEnvironmentCopy.text(lang, en: "No reputation data", zh: "没有信誉数据", ja: "評判データなし", ko: "평판 데이터 없음"),
                detail: ClaudeEnvironmentCopy.text(lang, en: "proxycheck.io did not answer; no score is invented.", zh: "proxycheck.io 没有返回，不会编造分数。", ja: "proxycheck.io が応答せず、スコアは作りません。", ko: "proxycheck.io가 응답하지 않아 점수를 만들지 않습니다."),
                fixSteps: ClaudeEnvironmentCopy.guidance(.purity, lang: lang)
            ))
        }

        // DNS
        if let dns {
            let state: ClaudeEnvState = dns.leaked ? (dns.score == 0 ? .risk : .warning) : .ok
            let countries = Set(dns.resolvers.compactMap { $0.countryCode?.uppercased() })
            let value = dns.leaked
                ? ClaudeEnvironmentCopy.text(lang, en: "\(dns.resolvers.count) resolvers · leak", zh: "\(dns.resolvers.count) 个解析器 · 有泄漏", ja: "\(dns.resolvers.count) 件 · リークあり", ko: "\(dns.resolvers.count)개 · 누출 있음")
                : ClaudeEnvironmentCopy.text(lang, en: "\(dns.resolvers.count) resolvers · consistent", zh: "\(dns.resolvers.count) 个解析器 · 与出口一致", ja: "\(dns.resolvers.count) 件 · 出口と一致", ko: "\(dns.resolvers.count)개 · 출구와 일치")
            let list = dns.resolvers.prefix(5).map { resolver -> String in
                let country = resolver.countryName ?? resolver.countryCode ?? "?"
                let org = resolver.org ?? resolver.asn ?? ""
                return "\(resolver.ip) · \(country)\(org.isEmpty ? "" : " · \(org)")"
            }.joined(separator: "\n")
            let detail = [
                ClaudeEnvironmentCopy.text(lang, en: "Resolver countries: ", zh: "解析器国家：", ja: "リゾルバ国：", ko: "리졸버 국가: ") + countries.sorted().joined(separator: ", "),
                list,
            ].joined(separator: "\n")
            result.append(ClaudeEnvCheck(id: .dns, state: state, value: value, detail: detail, fixSteps: ClaudeEnvironmentCopy.guidance(.dns, lang: lang)))
        } else {
            result.append(ClaudeEnvCheck(
                id: .dns,
                state: .unavailable,
                value: ClaudeEnvironmentCopy.text(lang, en: "Test did not complete", zh: "检测未完成", ja: "テスト未完了", ko: "검사 미완료"),
                detail: ClaudeEnvironmentCopy.text(lang, en: "bash.ws did not return a usable result. Try again later.", zh: "bash.ws 没有返回可用结果，稍后再试。", ja: "bash.ws が有効な結果を返しませんでした。後で再試行してください。", ko: "bash.ws가 유효한 결과를 반환하지 않았습니다. 나중에 다시 시도하세요."),
                fixSteps: ClaudeEnvironmentCopy.guidance(.dns, lang: lang)
            ))
        }

        // WebRTC
        if let webrtc, let mapped = webrtc.mappedIP {
            let state: ClaudeEnvState = webrtc.score >= 20 ? .ok : (webrtc.score > 0 ? .warning : .risk)
            var detail = [
                ClaudeEnvironmentCopy.text(lang, en: "STUN mapped: ", zh: "STUN 映射：", ja: "STUN マップ：", ko: "STUN 매핑: ") + mapped,
            ]
            if let httpIP = ip?.address {
                detail.append(ClaudeEnvironmentCopy.text(lang, en: "HTTP exit: ", zh: "HTTP 出口：", ja: "HTTP 出口：", ko: "HTTP 출구: ") + httpIP)
            }
            if let country = webrtc.mappedCountryCode {
                detail.append(ClaudeEnvironmentCopy.text(lang, en: "Mapped country: ", zh: "映射国家：", ja: "マップ国：", ko: "매핑 국가: ") + country)
            }
            if !webrtc.publicLocalAddresses.isEmpty {
                detail.append(ClaudeEnvironmentCopy.text(lang, en: "Public local IPv6: ", zh: "公网本地 IPv6：", ja: "公開ローカル IPv6：", ko: "공인 로컬 IPv6: ") + webrtc.publicLocalAddresses.prefix(3).joined(separator: ", "))
            }
            result.append(ClaudeEnvCheck(id: .webrtc, state: state, value: mapped, detail: detail.joined(separator: "\n"), fixSteps: ClaudeEnvironmentCopy.guidance(.webrtc, lang: lang)))
        } else {
            result.append(ClaudeEnvCheck(
                id: .webrtc,
                state: .unavailable,
                value: ClaudeEnvironmentCopy.text(lang, en: "STUN unavailable", zh: "STUN 不可用", ja: "STUN 利用不可", ko: "STUN 사용 불가"),
                detail: ClaudeEnvironmentCopy.text(lang, en: "No STUN response. The network may block UDP.", zh: "没有 STUN 响应，网络可能封锁了 UDP。", ja: "STUN 応答なし。UDP が遮断されている可能性があります。", ko: "STUN 응답이 없습니다. 네트워크가 UDP를 차단했을 수 있습니다."),
                fixSteps: ClaudeEnvironmentCopy.guidance(.webrtc, lang: lang)
            ))
        }

        // 时区
        if let ipTimezone = ip?.timezone {
            let match = system.timezone == ipTimezone
            let sameOffset = TimeZone(identifier: ipTimezone)?.secondsFromGMT(for: generatedAt) == system.utcOffsetSeconds
            let state: ClaudeEnvState = match ? .ok : (sameOffset ? .warning : .risk)
            let value = "\(system.timezone) ↔ \(ipTimezone)"
            let detail = match
                ? ClaudeEnvironmentCopy.text(lang, en: "System timezone matches the exit IP.", zh: "系统时区与出口 IP 一致。", ja: "システムのタイムゾーンが出口 IP と一致しています。", ko: "시스템 시간대가 출구 IP와 일치합니다.")
                : ClaudeEnvironmentCopy.text(lang, en: "System timezone differs from the exit IP. Claude Code reportedly reads the system timezone.", zh: "系统时区与出口 IP 不一致。Claude Code 被报告会读取系统时区。", ja: "システムのタイムゾーンが出口 IP と異なります。Claude Code はシステムのタイムゾーンを読むと報告されています。", ko: "시스템 시간대가 출구 IP와 다릅니다. Claude Code가 시스템 시간대를 읽는다는 보고가 있습니다.")
            result.append(ClaudeEnvCheck(id: .timezone, state: state, value: value, detail: detail, fixSteps: state == .ok ? [] : ClaudeEnvironmentCopy.guidance(.timezone, lang: lang)))
        } else {
            result.append(ClaudeEnvCheck(id: .timezone, state: .unavailable, value: system.timezone, detail: ClaudeEnvironmentCopy.text(lang, en: "Exit IP timezone is unknown.", zh: "不知道出口 IP 的时区。", ja: "出口 IP のタイムゾーンが不明です。", ko: "출구 IP 시간대를 알 수 없습니다."), fixSteps: ClaudeEnvironmentCopy.guidance(.timezone, lang: lang)))
        }

        // 语言 / 地区
        if let ipCountry {
            let region = system.regionCode?.uppercased()
            let primary = system.languages.first?.lowercased() ?? ""
            let regionMatch = region == ipCountry
            let chinese = primary.hasPrefix("zh")
            let state: ClaudeEnvState = regionMatch ? .ok : (chinese ? .risk : .warning)
            let value = "\(region ?? "?") · \(system.languages.first ?? "?")"
            let detail: String
            if regionMatch {
                detail = ClaudeEnvironmentCopy.text(lang, en: "System region matches the exit country.", zh: "系统地区与出口国家一致。", ja: "システム地域が出口国と一致しています。", ko: "시스템 지역이 출구 국가와 일치합니다.")
            } else if chinese {
                detail = ClaudeEnvironmentCopy.text(lang, en: "Chinese is the primary language while the exit IP is outside China.", zh: "首选语言是中文，而出口 IP 不在中国。", ja: "第一言語が中国語で、出口 IP は中国外です。", ko: "기본 언어가 중국어인데 출구 IP는 중국 밖입니다.")
            } else {
                detail = ClaudeEnvironmentCopy.text(lang, en: "System region differs from the exit country.", zh: "系统地区与出口国家不一致。", ja: "システム地域が出口国と異なります。", ko: "시스템 지역이 출구 국가와 다릅니다.")
            }
            result.append(ClaudeEnvCheck(id: .locale, state: state, value: value, detail: detail, fixSteps: state == .ok ? [] : ClaudeEnvironmentCopy.guidance(.locale, lang: lang)))
        } else {
            result.append(ClaudeEnvCheck(id: .locale, state: .unavailable, value: system.languages.first ?? "?", detail: ClaudeEnvironmentCopy.text(lang, en: "Exit country is unknown.", zh: "不知道出口国家。", ja: "出口国が不明です。", ko: "출구 국가를 알 수 없습니다."), fixSteps: ClaudeEnvironmentCopy.guidance(.locale, lang: lang)))
        }

        // 代理覆盖
        let proxyCount = system.proxyEnvironment.count + (system.systemProxyEnabled ? 1 : 0) + (system.vpnInterfaces.isEmpty ? 0 : 1)
        let proxyState: ClaudeEnvState = proxyCount > 0 ? .ok : .warning
        var proxyParts: [String] = []
        if !system.proxyEnvironment.isEmpty { proxyParts.append(system.proxyEnvironment.keys.sorted().joined(separator: ", ")) }
        if system.systemProxyEnabled { proxyParts.append(ClaudeEnvironmentCopy.text(lang, en: "system proxy", zh: "系统代理", ja: "システムプロキシ", ko: "시스템 프록시")) }
        if !system.vpnInterfaces.isEmpty { proxyParts.append(ClaudeEnvironmentCopy.text(lang, en: "VPN interface", zh: "VPN 网卡", ja: "VPN インターフェース", ko: "VPN 인터페이스")) }
        result.append(ClaudeEnvCheck(
            id: .proxy,
            state: proxyState,
            value: proxyParts.isEmpty
                ? ClaudeEnvironmentCopy.text(lang, en: "Not detected", zh: "未发现", ja: "未検出", ko: "미검출")
                : proxyParts.joined(separator: " · "),
            detail: proxyState == .ok
                ? ClaudeEnvironmentCopy.text(lang, en: "Terminal/app traffic appears to have a proxy path.", zh: "终端/应用看起来有代理路径。", ja: "ターミナル/アプリにプロキシ経路があるようです。", ko: "터미널/앱에 프록시 경로가 있는 것으로 보입니다.")
                : ClaudeEnvironmentCopy.text(lang, en: "No proxy env var, system proxy or VPN interface was found. Router-level proxies are invisible here.", zh: "没有发现代理环境变量、系统代理或 VPN 网卡。路由器级代理在这里看不到。", ja: "プロキシ環境変数・システムプロキシ・VPN インターフェースが見つかりません。ルーター級プロキシはここでは見えません。", ko: "프록시 환경 변수, 시스템 프록시, VPN 인터페이스를 찾지 못했습니다. 라우터급 프록시는 여기서 보이지 않습니다."),
            fixSteps: proxyState == .ok ? [] : ClaudeEnvironmentCopy.guidance(.proxy, lang: lang)
        ))

        // 连通性
        if let connectivity {
            let reachable = [connectivity.claudeAIReachable, connectivity.apiReachable].compactMap { $0 }
            let state: ClaudeEnvState = reachable.allSatisfy { $0 } ? .ok : (reachable.contains(true) ? .warning : .risk)
            var parts: [String] = []
            if let latency = connectivity.claudeAILatencyMilliseconds { parts.append("claude.ai \(Int(latency)) ms") }
            if let latency = connectivity.apiLatencyMilliseconds { parts.append("api \(Int(latency)) ms") }
            result.append(ClaudeEnvCheck(
                id: .connectivity,
                state: state,
                value: parts.isEmpty ? ClaudeEnvironmentCopy.text(lang, en: "No response", zh: "没有响应", ja: "応答なし", ko: "응답 없음") : parts.joined(separator: " · "),
                detail: state == .ok
                    ? ClaudeEnvironmentCopy.text(lang, en: "Both endpoints answered.", zh: "两个端点都有响应。", ja: "両方のエンドポイントが応答しました。", ko: "두 엔드포인트 모두 응답했습니다.")
                    : ClaudeEnvironmentCopy.text(lang, en: "One or both endpoints did not answer.", zh: "一个或两个端点没有响应。", ja: "片方または両方が応答しませんでした。", ko: "하나 또는 둘 다 응답하지 않았습니다."),
                fixSteps: state == .ok ? [] : ClaudeEnvironmentCopy.guidance(.connectivity, lang: lang)
            ))
        } else {
            result.append(ClaudeEnvCheck(id: .connectivity, state: .unavailable, value: "—", detail: ClaudeEnvironmentCopy.text(lang, en: "Connectivity probe did not run.", zh: "连通性检测没有运行。", ja: "接続テストは実行されませんでした。", ko: "연결 검사가 실행되지 않았습니다."), fixSteps: ClaudeEnvironmentCopy.guidance(.connectivity, lang: lang)))
        }

        // IPv6
        if system.ipv6Addresses.isEmpty {
            result.append(ClaudeEnvCheck(
                id: .ipv6,
                state: .ok,
                value: ClaudeEnvironmentCopy.text(lang, en: "No public IPv6", zh: "没有公网 IPv6", ja: "公開 IPv6 なし", ko: "공인 IPv6 없음"),
                detail: ClaudeEnvironmentCopy.text(lang, en: "No public IPv6 address is exposed by the active interfaces.", zh: "当前网卡没有暴露公网 IPv6 地址。", ja: "使用中インターフェースに公開 IPv6 はありません。", ko: "활성 인터페이스에 공인 IPv6 주소가 없습니다."),
                fixSteps: []
            ))
        } else {
            result.append(ClaudeEnvCheck(
                id: .ipv6,
                state: .warning,
                value: system.ipv6Addresses.prefix(2).joined(separator: ", "),
                detail: ClaudeEnvironmentCopy.text(lang, en: "A public IPv6 address is present. If the VPN does not carry IPv6, traffic may bypass the proxy.", zh: "存在公网 IPv6。如果 VPN 不接管 IPv6，流量可能绕过代理。", ja: "公開 IPv6 があります。VPN が IPv6 を扱わない場合、通信がプロキシを迂回する可能性があります。", ko: "공인 IPv6 주소가 있습니다. VPN이 IPv6를 처리하지 않으면 트래픽이 프록시를 우회할 수 있습니다."),
                fixSteps: ClaudeEnvironmentCopy.guidance(.ipv6, lang: lang)
            ))
        }

        return result
    }

    func verdict(lang: AppLanguage) -> ClaudeEnvironmentVerdict {
        guard let ip else {
            return ClaudeEnvironmentVerdict(
                state: .unavailable,
                title: ClaudeEnvironmentCopy.text(lang, en: "Could not read the exit IP", zh: "读不到出口 IP", ja: "出口 IP を取得できません", ko: "출구 IP를 읽을 수 없음"),
                detail: ClaudeEnvironmentCopy.text(lang, en: "Check the network and run again.", zh: "检查网络后重新检测。", ja: "ネットワークを確認して再実行してください。", ko: "네트워크를 확인하고 다시 실행하세요.")
            )
        }
        if !AnthropicRegions.isSupported(ip.countryCode) {
            return ClaudeEnvironmentVerdict(
                state: .risk,
                title: ClaudeEnvironmentCopy.text(lang, en: "Exit is outside supported regions", zh: "出口不在 Anthropic 支持地区", ja: "出口が Anthropic 対応地域外です", ko: "출구가 Anthropic 지원 지역 밖입니다"),
                detail: ClaudeEnvironmentCopy.text(lang, en: "Anthropic lists this country as unsupported. Switch to a supported region.", zh: "Anthropic 名单里这个国家不受支持，请换到支持地区。", ja: "Anthropic のリストでこの国は非対応です。対応地域へ切り替えてください。", ko: "Anthropic 목록에서 이 국가는 미지원입니다. 지원 지역으로 바꾸세요.")
            )
        }
        if scores.purity == nil, scores.consistency == nil {
            return ClaudeEnvironmentVerdict(
                state: .unavailable,
                title: ClaudeEnvironmentCopy.text(lang, en: "Not enough data", zh: "数据不足", ja: "データ不足", ko: "데이터 부족"),
                detail: ClaudeEnvironmentCopy.text(lang, en: "Third-party sources did not answer. No score is invented.", zh: "第三方数据源没有返回，不会编造分数。", ja: "外部ソースが応答しませんでした。スコアは作りません。", ko: "외부 소스가 응답하지 않았습니다. 점수를 만들지 않습니다.")
            )
        }
        if let purity = scores.purity, purity < 55 {
            return ClaudeEnvironmentVerdict(
                state: .risk,
                title: ClaudeEnvironmentCopy.text(lang, en: "IP purity is low", zh: "IP 纯净度偏低", ja: "IP 純度が低い", ko: "IP 순도가 낮음"),
                detail: ClaudeEnvironmentCopy.text(lang, en: "Datacenter, VPN or a high risk score was detected. See the checks below.", zh: "检测到机房、VPN 或较高风险分。看下面的检查项。", ja: "データセンター・VPN・高リスクが検出されました。下の項目を確認してください。", ko: "데이터센터, VPN 또는 높은 위험 점수가 감지되었습니다. 아래 항목을 확인하세요.")
            )
        }
        if let consistency = scores.consistency, consistency < 45 {
            return ClaudeEnvironmentVerdict(
                state: .risk,
                title: ClaudeEnvironmentCopy.text(lang, en: "Environment is badly inconsistent", zh: "环境一致性很低", ja: "環境の一貫性がかなり低い", ko: "환경 일관성이 매우 낮음"),
                detail: ClaudeEnvironmentCopy.text(lang, en: "Timezone, language, DNS or STUN strongly disagrees with the exit IP.", zh: "时区、语言、DNS 或 STUN 与出口 IP 明显不一致。", ja: "タイムゾーン・言語・DNS・STUN が出口 IP と大きく食い違っています。", ko: "시간대, 언어, DNS 또는 STUN이 출구 IP와 크게 다릅니다.")
            )
        }
        if let consistency = scores.consistency, consistency < 60 {
            return ClaudeEnvironmentVerdict(
                state: .warning,
                title: ClaudeEnvironmentCopy.text(lang, en: "Environment is inconsistent", zh: "环境一致性偏低", ja: "環境の一貫性が低い", ko: "환경 일관성이 낮음"),
                detail: ClaudeEnvironmentCopy.text(lang, en: "Timezone, language, DNS or STUN disagrees with the exit IP.", zh: "时区、语言、DNS 或 STUN 与出口 IP 不一致。", ja: "タイムゾーン・言語・DNS・STUN が出口 IP と一致しません。", ko: "시간대, 언어, DNS 또는 STUN이 출구 IP와 일치하지 않습니다.")
            )
        }
        return ClaudeEnvironmentVerdict(
            state: .ok,
            title: ClaudeEnvironmentCopy.text(lang, en: "Environment looks consistent", zh: "环境看起来一致", ja: "環境は一貫しています", ko: "환경이 일관됩니다"),
            detail: ClaudeEnvironmentCopy.text(lang, en: "Heuristic only — not an Anthropic verdict.", zh: "仅为启发式判断，不是 Anthropic 的结论。", ja: "あくまでヒューリスティックで、Anthropic の判定ではありません。", ko: "휴리스틱일 뿐 Anthropic의 판정이 아닙니다.")
        )
    }
}

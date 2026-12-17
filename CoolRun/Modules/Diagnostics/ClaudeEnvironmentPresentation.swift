import CoolRunCore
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
        case .dns: text(lang, en: "DNS regions", zh: "DNS 解析地区", ja: "DNS の地域", ko: "DNS 지역")
        case .webrtc: text(lang, en: "STUN (UDP)", zh: "STUN 出口", ja: "STUN 出口", ko: "STUN 출구")
        case .timezone: text(lang, en: "Timezone", zh: "时区一致性", ja: "タイムゾーン", ko: "시간대 일치")
        case .locale: text(lang, en: "Language & region", zh: "语言与地区", ja: "言語と地域", ko: "언어 및 지역")
        case .fonts: text(lang, en: "Font fingerprint", zh: "字体指纹", ja: "フォント指紋", ko: "글꼴 지문")
        case .browser: text(lang, en: "Default browser", zh: "默认浏览器", ja: "既定のブラウザ", ko: "기본 브라우저")
        case .proxy: text(lang, en: "Proxy settings", zh: "代理设置", ja: "プロキシ設定", ko: "프록시 설정")
        case .connectivity: text(lang, en: "Official endpoints", zh: "官方域名响应", ja: "公式サイトの応答", ko: "공식 도메인 응답")
        case .ipv6: text(lang, en: "Public IPv6", zh: "公网 IPv6", ja: "公開 IPv6", ko: "공인 IPv6")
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

    static func guidance(_ id: ClaudeEnvCheckID, lang: AppLanguage, response: ClaudeConnectivityInfo? = nil) -> [String] {
        switch id {
        case .ip:
            return [
                text(lang, en: "Open Network and check that your active connection is online.", zh: "打开「网络」，确认正在使用的连接已接通。", ja: "「ネットワーク」で使用中の接続を確認します。", ko: "네트워크에서 현재 연결이 활성 상태인지 확인하세요."),
                text(lang, en: "Recheck the exit. If sources disagree, compare the region with your network provider’s records.", zh: "复检出口。若来源仍有分歧，向网络服务商核对出口地区。", ja: "出口を再確認し、判定が異なる場合は事業者に地域を確認します。", ko: "출구를 재검사하고 결과가 다르면 통신사에 지역을 확인하세요."),
            ]
        case .purity:
            return [
                text(lang, en: "Check the network type and deductions above. A hosting network can lower this estimate.", zh: "查看上方的网络类型和扣分项，机房网络会影响估分。", ja: "ネットワーク種別と減点項目を確認します。データセンターでは推定値が下がります。", ko: "네트워크 유형과 감점 항목을 확인하세요. 데이터센터는 점수에 영향을 줍니다."),
                text(lang, en: "Recheck after reconnecting. For service errors, check the gateway request history separately.", zh: "网络恢复后复检。遇到调用失败时，另查网关请求记录。", ja: "再接続後に再確認します。利用時のエラーはゲートウェイの履歴で調べます。", ko: "다시 연결한 후 재검사하세요. 호출 오류는 게이트웨이 기록에서 확인하세요."),
            ]
        case .dns:
            return [
                text(lang, en: "Select the active network, open Details → DNS and check the listed servers.", zh: "在「网络」选择当前连接，打开「详细信息 → DNS」，查看服务器列表。", ja: "使用中の接続で「詳細 → DNS」を開き、サーバを確認します。", ko: "현재 네트워크의 세부사항 → DNS에서 서버를 확인하세요."),
                text(lang, en: "Compare with your network or VPN policy. Different countries alone do not prove a leak.", zh: "与网络管理员或 VPN 的 DNS 规则核对。跨地区解析本身不能证明泄漏。", ja: "管理者や VPN の DNS 方針と照合します。地域差だけで漏洩は判断できません。", ko: "관리자 또는 VPN의 DNS 정책과 비교하세요. 지역 차이만으로 유출을 판단할 수 없습니다."),
                text(lang, en: "Recheck DNS and compare the region counts with the current exit.", zh: "复检 DNS，比较各地区数量和当前出口。", ja: "DNS を再確認し、地域別の件数と出口を比べます。", ko: "DNS를 재검사하고 지역별 개수와 출구를 비교하세요."),
            ]
        case .webrtc:
            return [
                text(lang, en: "Confirm that the current network permits UDP. A missing STUN response is inconclusive.", zh: "确认当前网络是否允许 UDP。未收到 STUN 响应时暂时无法判断。", ja: "UDP が許可されているか確認します。STUN の応答がなければ判定できません。", ko: "UDP가 허용되는지 확인하세요. STUN 응답이 없으면 판단할 수 없습니다."),
                text(lang, en: "Recheck the UDP and HTTP exits. Browser WebRTC needs a separate check.", zh: "复检并对比 UDP 与 HTTP 出口。浏览器 WebRTC 需要单独验证。", ja: "UDP と HTTP の出口を再確認します。ブラウザの WebRTC は別途確認します。", ko: "UDP와 HTTP 출구를 다시 비교하세요. 브라우저 WebRTC는 별도로 확인하세요."),
            ]
        case .timezone:
            return [
                text(lang, en: "In Date & Time, confirm that the clock and time zone match your actual location.", zh: "在「日期与时间」核对当前时间和实际所在地的时区。", ja: "「日付と時刻」で現地時刻と時間帯を確認します。", ko: "날짜 및 시간에서 실제 위치의 시각과 시간대를 확인하세요."),
                text(lang, en: "If correct, keep it. A remote exit may use another time zone. Recheck after correcting the clock.", zh: "设置正确就保留，远程出口可能有时差。校正时间后复检。", ja: "正しければ変更不要です。出口との時差はあり得ます。修正後に再確認します。", ko: "정확하면 유지하세요. 출구와 시차가 있을 수 있습니다. 수정 후 재검사하세요."),
            ]
        case .locale:
            return [
                text(lang, en: "In Language & Region, check your preferred languages and region.", zh: "在「语言与地区」查看首选语言和地区。", ja: "「言語と地域」で優先する言語と地域を確認します。", ko: "언어 및 지역에서 선호 언어와 지역을 확인하세요."),
                text(lang, en: "Keep your own preferences. Recheck only if you corrected an unintended setting.", zh: "按自己的使用习惯保留设置。只有纠正了误设才需要复检。", ja: "好みの設定を維持し、誤設定を修正した場合のみ再確認します。", ko: "원하는 설정을 유지하고 잘못된 설정을 고쳤을 때만 재검사하세요."),
            ]
        case .fonts:
            return [
                text(lang, en: "Look up the listed families in Font Book if needed.", zh: "如需确认，在「字体册」搜索上方字体名称。", ja: "必要なら「Font Book」で表示されたフォントを検索します。", ko: "필요하면 서체 관리자에서 표시된 서체를 검색하세요."),
                text(lang, en: "Keep fonts you use. Font names cannot confirm access or account status.", zh: "保留常用字体。字体名称无法判断服务或账号是否可用。", ja: "使用中のフォントは残してください。名前だけでは利用可否は分かりません。", ko: "사용하는 글꼴을 유지하세요. 이름으로 서비스나 계정 상태를 판단할 수 없습니다."),
            ]
        case .browser:
            return [
                text(lang, en: "In Desktop & Dock, check the default web browser.", zh: "在「桌面与程序坞」核对默认网页浏览器。", ja: "「デスクトップと Dock」でデフォルトのブラウザを確認します。", ko: "데스크탑 및 Dock에서 기본 웹 브라우저를 확인하세요."),
                text(lang, en: "If links already open as expected, no change is needed. Recheck after a change.", zh: "链接打开正常就无需更改。调整默认浏览器后再复检。", ja: "意図したブラウザで開けば変更不要です。変更した場合は再確認します。", ko: "링크가 정상적으로 열리면 그대로 두세요. 변경한 경우 재검사하세요."),
            ]
        case .proxy:
            return [
                text(lang, en: "Select the active connection in Network → Details → Proxies. Check whether a proxy is expected.", zh: "在「网络 → 当前连接 → 详细信息 → 代理」核对是否需要代理。", ja: "「ネットワーク → 接続 → 詳細 → プロキシ」で必要な設定を確認します。", ko: "네트워크 → 현재 연결 → 세부사항 → 프록시에서 설정을 확인하세요."),
                text(lang, en: "If using a client, compare its connection log with Claude Code requests. A tunnel alone cannot confirm the route.", zh: "使用代理客户端时，在连接记录中核对 Claude Code 请求。仅凭隧道网卡无法判断实际路由。", ja: "クライアントの履歴と Claude Code の通信を照合します。トンネルだけでは経路は分かりません。", ko: "클라이언트 기록에서 Claude Code 요청을 확인하세요. 터널만으로 경로를 확인할 수 없습니다."),
                text(lang, en: "Recheck settings. If no proxy is needed, leave it off.", zh: "复检设置。无需代理时保持关闭即可。", ja: "設定を再確認します。不要ならオフのままで構いません。", ko: "설정을 재검사하세요. 프록시가 필요 없으면 꺼 두세요."),
            ]
        case .ipv6:
            return [
                text(lang, en: "Open Network → active connection → Details → TCP/IP. Check IPv6 configuration.", zh: "打开「网络 → 当前连接 → 详细信息 → TCP/IP」，查看 IPv6 配置。", ja: "「ネットワーク → 接続 → 詳細 → TCP/IP」で IPv6 を確認します。", ko: "네트워크 → 현재 연결 → 세부사항 → TCP/IP에서 IPv6를 확인하세요."),
                text(lang, en: "A public address alone does not prove a leak. Confirm routing with your administrator before making changes.", zh: "公网地址本身不能证明泄漏。先向网络管理员核对路由，再决定是否需要调整。", ja: "公開アドレスだけでは漏洩を判断できません。変更前に管理者に経路を確認します。", ko: "공인 주소만으로 유출을 판단할 수 없습니다. 변경 전에 관리자에게 경로를 확인하세요."),
            ]
        case .connectivity:
            let failures = [response?.webFailure, response?.apiFailure].compactMap { $0 }
            let codes = [response?.webStatus, response?.apiStatus].compactMap { $0 }
            var advice: [String] = []
            if failures.contains(.tls) {
                advice.append(text(lang, en: "Check the system clock and certificate trust with your administrator. Keep TLS validation on.", zh: "核对系统时间，向管理员确认受信任证书。保留 TLS 校验。", ja: "時刻と証明書の信頼を確認します。TLS 検証は有効のままにします。", ko: "시각과 인증서 신뢰를 확인하세요. TLS 검증은 유지하세요."))
            }
            if failures.contains(.dns) {
                advice.append(text(lang, en: "Check the active network’s DNS settings, then retry name resolution.", zh: "在当前网络的「详细信息 → DNS」中核对解析设置。", ja: "使用中の接続の「詳細 → DNS」を確認します。", ko: "현재 연결의 세부사항 → DNS를 확인하세요."))
            }
            if failures.contains(.timeout) || failures.contains(.network) {
                advice.append(text(lang, en: "Check that the network is online and review any proxy connection errors.", zh: "确认网络已连接，在代理客户端检查是否出现超时或断线。", ja: "接続状態とプロキシのタイムアウトや切断を確認します。", ko: "네트워크 연결과 프록시 시간 초과 또는 연결 해제를 확인하세요."))
            }
            if codes.contains(403) || codes.contains(404) {
                advice.append(text(lang, en: "A root path may refuse HEAD or be absent. Check whether normal browser access and existing requests work.", zh: "根路径可能拒绝 HEAD 或没有页面。核对浏览器能否正常打开，以及实际请求有无输出。", ja: "ルートで HEAD が拒否されることがあります。ブラウザと実際の応答を確認します。", ko: "루트가 HEAD를 거부하거나 없을 수 있습니다. 브라우저 및 실제 요청 결과를 확인하세요."))
            }
            if codes.contains(where: { $0 >= 500 }) {
                advice.append(text(lang, en: "Compare the failure time with the provider’s incident history. Avoid repeated retries.", zh: "按故障时间核对服务商的运行记录，避免连续重试。", ja: "発生時刻とサービス障害履歴を照合し、連続再試行を避けます。", ko: "발생 시각과 서비스 장애 기록을 비교하고 반복 재시도는 피하세요."))
            }
            if advice.isEmpty {
                advice.append(text(lang, en: "Check both HTTP results. Root responses alone cannot verify sign-in or model access.", zh: "核对两个域名的响应。根路径状态无法验证登录或模型调用。", ja: "両方の応答を確認します。ルートだけではログインやモデル利用は確認できません。", ko: "두 응답을 확인하세요. 루트 응답으로 로그인이나 모델 사용은 확인할 수 없습니다."))
            }
            advice.append(text(lang, en: "Recheck the official endpoints. Check local gateway health separately.", zh: "复检官方域名。使用本机网关时，单独复检网关。", ja: "公式サイトを再確認します。ローカルゲートウェイは別に確認します。", ko: "공식 도메인을 재검사하고 로컬 게이트웨이는 별도로 확인하세요."))
            return advice
        }
    }

}

extension ClaudeEnvironmentReport {
    func checks(lang: AppLanguage) -> [ClaudeEnvCheck] {
        var result: [ClaudeEnvCheck] = []
        let ipCountry = ip?.countryCode.uppercased()
        let supported = AnthropicRegions.isSupported(ip?.countryCode)

        // 连通性
        if let connectivity {
            func response(_ code: Int?, _ failure: ClaudeConnectivityInfo.Failure?) -> String {
                if let code { return String(code) }
                switch failure {
                case .dns: return "DNS"
                case .tls: return "TLS"
                case .timeout: return ClaudeEnvironmentCopy.text(lang, en: "Timeout", zh: "超时", ja: "タイムアウト", ko: "시간 초과")
                case .network: return ClaudeEnvironmentCopy.text(lang, en: "Offline", zh: "连接失败", ja: "接続失敗", ko: "연결 실패")
                case nil: return "—"
                }
            }
            func timing(_ latency: Double?) -> String {
                latency.map { " · \(Int($0)) ms" } ?? ""
            }
            let web = response(connectivity.webStatus, connectivity.webFailure)
            let api = response(connectivity.apiStatus, connectivity.apiFailure)
            let note = ClaudeEnvironmentCopy.text(lang, en: "Unauthenticated HEAD requests to /. Sign-in and model access are untested.", zh: "仅向根路径发送无凭据 HEAD 请求。未验证登录和模型调用。", ja: "ルートへの認証なし HEAD のみ。ログインやモデル利用は未確認です。", ko: "루트에 인증 없이 HEAD만 요청했습니다. 로그인 및 모델 사용은 확인하지 않았습니다.")
            result.append(ClaudeEnvCheck(
                id: .connectivity, state: connectivity.state,
                value: "claude.ai \(web) · API \(api)",
                detail: "claude.ai  \(web)\(timing(connectivity.claudeAILatencyMilliseconds))\napi.anthropic.com  \(api)\(timing(connectivity.apiLatencyMilliseconds))\n\(note)",
                fixSteps: connectivity.state == .ok ? [] : ClaudeEnvironmentCopy.guidance(.connectivity, lang: lang, response: connectivity)
            ))
        } else {
            result.append(ClaudeEnvCheck(id: .connectivity, state: .unavailable, value: "—", detail: ClaudeEnvironmentCopy.text(lang, en: "Connectivity probe did not run.", zh: "连通性检测没有运行。", ja: "接続テストは実行されませんでした。", ko: "연결 검사가 실행되지 않았습니다."), fixSteps: ClaudeEnvironmentCopy.guidance(.connectivity, lang: lang)))
        }

        // 出口 IP
        if let ip {
            let sources: [(name: String, code: String)] = [
                ("Cloudflare", ip.cloudflareCountryCode),
                ("ipwho.is", ip.ipwhoCountryCode),
                ("proxycheck.io", ip.proxycheckCountryCode),
            ].compactMap { entry in
                guard let code = entry.1, !code.isEmpty else { return nil }
                return (entry.0, code.uppercased())
            }
            let distinctCodes = Set(sources.map(\.code))
            let state: ClaudeEnvState
            if !supported {
                state = .risk
            } else if distinctCodes.count > 1 {
                state = .warning
            } else {
                state = .ok
            }
            let location = [ip.countryName, ip.city, ip.region].compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: " · ")
            var detail = [ip.address, location]
            if let asn = ip.asn { detail.append(asn) }
            if let org = ip.org { detail.append(org) }
            if let timezone = ip.timezone { detail.append(timezone) }
            if !sources.isEmpty {
                detail.append(ClaudeEnvironmentCopy.text(lang, en: "Sources: ", zh: "来源：", ja: "ソース：", ko: "소스: ") + sources.map { "\($0.name) \($0.code)" }.joined(separator: " · "))
            }
            if distinctCodes.count > 1 {
                detail.append(ClaudeEnvironmentCopy.text(lang, en: "Sources disagree on the exit country.", zh: "多个来源对出口国家的判断不一致。", ja: "ソース間で出口国の判定が一致しません。", ko: "소스마다 출구 국가 판단이 다릅니다."))
            }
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
            let counts = dns.countryCounts
            let comparable = ipCountry?.isEmpty == false && counts.keys.contains { !$0.isEmpty && $0 != "?" }
            let state: ClaudeEnvState = !comparable ? .unavailable : (dns.leaked ? .warning : .ok)
            let value = counts.sorted { $0.key < $1.key }.map { "\($0.key) × \($0.value)" }.joined(separator: " · ")
            let list = dns.resolvers.prefix(5).map { resolver -> String in
                let country = resolver.countryName ?? resolver.countryCode ?? "?"
                let org = resolver.org ?? resolver.asn ?? ""
                return "\(resolver.ip) · \(country)\(org.isEmpty ? "" : " · \(org)")"
            }.joined(separator: "\n")
            let detail = [value, list].joined(separator: "\n")
            result.append(ClaudeEnvCheck(id: .dns, state: state, value: value, detail: detail,
                                         fixSteps: state == .ok ? [] : ClaudeEnvironmentCopy.guidance(.dns, lang: lang)))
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
            let state: ClaudeEnvState = match ? .ok : .warning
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
            let state: ClaudeEnvState = regionMatch ? .ok : .warning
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

        // 字体指纹
        let vendorFonts = system.vendorFonts
        let cnExit = ipCountry == "CN"
        let fontsState: ClaudeEnvState = vendorFonts.isEmpty || cnExit ? .ok : .warning
        let fontValue: String
        if vendorFonts.isEmpty {
            fontValue = ClaudeEnvironmentCopy.text(lang, en: "No vendor fonts", zh: "未发现厂商字体", ja: "ベンダーフォントなし", ko: "제조사 글꼴 없음")
        } else {
            let head = vendorFonts.prefix(2).joined(separator: ", ")
            fontValue = vendorFonts.count > 2 ? "\(head) +\(vendorFonts.count - 2)" : head
        }
        let fontsDetail: String
        if vendorFonts.isEmpty {
            fontsDetail = ClaudeEnvironmentCopy.text(
                lang,
                en: "No MiSans, HarmonyOS Sans, WPS or Founder fonts were found.",
                zh: "没有发现 MiSans、HarmonyOS Sans、WPS、方正等厂商字体。",
                ja: "MiSans、HarmonyOS Sans、WPS、方正などのフォントは見つかりませんでした。",
                ko: "MiSans, HarmonyOS Sans, WPS, 方正 같은 제조사 글꼴을 찾지 못했습니다."
            )
        } else if cnExit {
            fontsDetail = ClaudeEnvironmentCopy.text(
                lang,
                en: "Vendor fonts are present and the exit is in China, so this is not an extra conflict.",
                zh: "发现厂商字体，且出口在中国，不算额外冲突。",
                ja: "ベンダーフォントがあり、出口も中国のため追加の矛盾ではありません。",
                ko: "제조사 글꼴이 있고 출구도 중국이라 추가 충돌은 아닙니다."
            )
        } else {
            fontsDetail = ClaudeEnvironmentCopy.text(
                lang,
                en: "\(vendorFonts.count) vendor font families found. They usually come with Chinese apps and form a weak China fingerprint when the exit is elsewhere.",
                zh: "发现 \(vendorFonts.count) 个厂商字体家族。它们通常随国产应用安装，出口不在中国时会形成较弱的中文环境指纹。",
                ja: "ベンダーフォントが \(vendorFonts.count) ファミリーあります。中国製アプリに付属することが多く、出口が中国外だと弱い中国環境の指紋になります。",
                ko: "제조사 글꼴 \(vendorFonts.count)개 패밀리가 있습니다. 보통 중국 앱과 함께 설치되며 출구가 중국 밖이면 약한 중국 환경 지문이 됩니다."
            )
        }
        result.append(ClaudeEnvCheck(
            id: .fonts,
            state: fontsState,
            value: fontValue,
            detail: fontsDetail,
            fixSteps: fontsState == .ok ? [] : ClaudeEnvironmentCopy.guidance(.fonts, lang: lang)
        ))

        // 默认浏览器
        if let browser = system.defaultBrowser {
            let domestic = system.isDomesticBrowser
            let browserState: ClaudeEnvState = domestic && !cnExit ? .warning : .ok
            let browserDetail: String
            if domestic {
                browserDetail = ClaudeEnvironmentCopy.text(
                    lang,
                    en: "The default browser is commonly used in mainland China. Signing in to claude.ai from it may look inconsistent with the exit region.",
                    zh: "默认浏览器是中国大陆常见客户端。用它登录 claude.ai 可能与出口地区不一致。",
                    ja: "既定のブラウザは中国本土でよく使われるものです。claude.ai へのログインが出口地域と一致しない可能性があります。",
                    ko: "기본 브라우저는 중국 본토에서 흔히 쓰이는 클라이언트입니다. claude.ai 로그인이 출구 지역과 맞지 않아 보일 수 있습니다."
                )
            } else {
                browserDetail = ClaudeEnvironmentCopy.text(
                    lang,
                    en: "The default browser is not a known domestic Chinese client.",
                    zh: "默认浏览器不是已知的大陆国产客户端。",
                    ja: "既定のブラウザは既知の中国製クライアントではありません。",
                    ko: "기본 브라우저는 알려진 중국 클라이언트가 아닙니다."
                )
            }
            result.append(ClaudeEnvCheck(
                id: .browser,
                state: browserState,
                value: browser,
                detail: browserDetail,
                fixSteps: browserState == .ok ? [] : ClaudeEnvironmentCopy.guidance(.browser, lang: lang)
            ))
        } else {
            result.append(ClaudeEnvCheck(
                id: .browser,
                state: .unavailable,
                value: "—",
                detail: ClaudeEnvironmentCopy.text(lang, en: "Could not read the default browser.", zh: "读不到默认浏览器。", ja: "既定のブラウザを取得できません。", ko: "기본 브라우저를 읽을 수 없습니다."),
                fixSteps: ClaudeEnvironmentCopy.guidance(.browser, lang: lang)
            ))
        }

        // 代理覆盖
        let proxyState: ClaudeEnvState = system.hasProxySettings ? .ok : .unavailable
        var proxyParts: [String] = []
        let variables = system.proxyEnvironment.keys.filter { $0.lowercased() != "no_proxy" }
        if !variables.isEmpty { proxyParts.append(variables.sorted().joined(separator: ", ")) }
        if system.systemProxyEnabled { proxyParts.append(ClaudeEnvironmentCopy.text(lang, en: "system proxy", zh: "系统代理", ja: "システムプロキシ", ko: "시스템 프록시")) }
        if !system.vpnInterfaces.isEmpty { proxyParts.append(ClaudeEnvironmentCopy.text(lang, en: "VPN interface", zh: "VPN 网卡", ja: "VPN インターフェース", ko: "VPN 인터페이스")) }
        result.append(ClaudeEnvCheck(
            id: .proxy,
            state: proxyState,
            value: proxyParts.isEmpty
                ? ClaudeEnvironmentCopy.text(lang, en: "Not detected", zh: "未发现", ja: "未検出", ko: "미검출")
                : proxyParts.joined(separator: " · "),
            detail: ClaudeEnvironmentCopy.text(lang, en: "Settings and tunnel interfaces cannot verify the route used by Claude Code.", zh: "这里只列出代理设置和隧道网卡，Claude Code 的实际路由尚未验证。", ja: "設定やトンネルだけでは Claude Code の実際の経路は分かりません。", ko: "설정과 터널만으로 Claude Code의 실제 경로를 확인할 수 없습니다."),
            fixSteps: ClaudeEnvironmentCopy.guidance(.proxy, lang: lang)
        ))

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
        if connectivity?.state == .risk {
            return ClaudeEnvironmentVerdict(
                state: .warning,
                title: ClaudeEnvironmentCopy.text(lang, en: "Review official endpoints", zh: "请核对官方域名响应", ja: "公式サイトの応答を確認", ko: "공식 도메인 응답 확인"),
                detail: ClaudeEnvironmentCopy.text(lang, en: "Expand the HTTP results below. A custom gateway may use a different route.", zh: "展开下方响应查看错误。自定义网关可能使用其他网络路径。", ja: "下の応答を開いてください。ゲートウェイは別経路の場合があります。", ko: "아래 응답을 펼쳐 보세요. 게이트웨이 경로는 다를 수 있습니다.")
            )
        }
        guard let consistency = scores.consistency else {
            return ClaudeEnvironmentVerdict(
                state: .unavailable,
                title: ClaudeEnvironmentCopy.text(lang, en: "Partial results", zh: "仅获得部分结果", ja: "一部の結果のみ", ko: "일부 결과만 확인됨"),
                detail: ClaudeEnvironmentCopy.text(lang, en: "Too few signals to compare.", zh: "可用检测项不足，暂时无法比较一致性。", ja: "比較に必要な情報が不足しています。", ko: "일관성을 비교할 정보가 부족합니다.")
            )
        }
        if consistency < 60 {
            return ClaudeEnvironmentVerdict(
                state: .warning,
                title: ClaudeEnvironmentCopy.text(lang, en: "Environment is inconsistent", zh: "环境一致性偏低", ja: "環境の一貫性が低い", ko: "환경 일관성이 낮음"),
                detail: ClaudeEnvironmentCopy.text(lang, en: "Timezone, language, DNS or STUN disagrees with the exit IP.", zh: "时区、语言、DNS 或 STUN 与出口 IP 不一致。", ja: "タイムゾーン・言語・DNS・STUN が出口 IP と一致しません。", ko: "시간대, 언어, DNS 또는 STUN이 출구 IP와 일치하지 않습니다.")
            )
        }
        if connectivity?.state == .warning {
            return ClaudeEnvironmentVerdict(
                state: .warning,
                title: ClaudeEnvironmentCopy.text(lang, en: "Check HTTP responses", zh: "请核对 HTTP 响应", ja: "HTTP 応答を確認", ko: "HTTP 응답 확인"),
                detail: ClaudeEnvironmentCopy.text(lang, en: "Root URLs may reject HEAD requests. Check actual requests separately.", zh: "根路径可能拒绝 HEAD 请求，请结合实际调用记录判断。", ja: "ルートで HEAD を拒否する場合があります。実際の履歴も確認してください。", ko: "루트가 HEAD 요청을 거부할 수 있습니다. 실제 요청 기록도 확인하세요.")
            )
        }
        return ClaudeEnvironmentVerdict(
            state: .ok,
            title: ClaudeEnvironmentCopy.text(lang, en: "Environment looks consistent", zh: "环境看起来一致", ja: "環境は一貫しています", ko: "환경이 일관됩니다"),
            detail: ClaudeEnvironmentCopy.text(lang, en: "Heuristic only — not an Anthropic verdict.", zh: "仅为启发式判断，不是 Anthropic 的结论。", ja: "あくまでヒューリスティックで、Anthropic の判定ではありません。", ko: "휴리스틱일 뿐 Anthropic의 판정이 아닙니다.")
        )
    }
}

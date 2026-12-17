import CoolRunCore
import AppKit

enum ClaudeDestination: Equatable {
    case network, dateTime, language, desktop, fontBook, ccSwitch, flClash

    static func forCheck(_ id: ClaudeEnvCheckID) -> Self {
        switch id {
        case .timezone: .dateTime
        case .locale: .language
        case .browser: .desktop
        case .fonts: .fontBook
        case .ip, .purity, .dns, .webrtc, .proxy, .connectivity, .ipv6: .network
        }
    }

    var url: URL? {
        let pane: String
        switch self {
        case .network: pane = "com.apple.Network-Settings.extension"
        case .dateTime: pane = "com.apple.Date-Time-Settings.extension"
        case .language: pane = "com.apple.Localization-Settings.extension"
        case .desktop: pane = "com.apple.Desktop-Settings.extension"
        case .fontBook: return NSWorkspace.shared.urlForApplication(withBundleIdentifier: "com.apple.FontBook")
        case .ccSwitch: return NSWorkspace.shared.urlForApplication(withBundleIdentifier: "com.ccswitch.desktop")
        case .flClash: return NSWorkspace.shared.urlForApplication(withBundleIdentifier: "com.follow.clash")
        }
        return URL(string: "x-apple.systempreferences:\(pane)")
    }

    func label(_ lang: AppLanguage) -> String {
        switch self {
        case .network: ClaudeEnvironmentCopy.text(lang, en: "Network settings", zh: "网络设置", ja: "ネットワーク設定", ko: "네트워크 설정")
        case .dateTime: ClaudeEnvironmentCopy.text(lang, en: "Date & Time", zh: "日期与时间", ja: "日付と時刻", ko: "날짜 및 시간")
        case .language: ClaudeEnvironmentCopy.text(lang, en: "Language & Region", zh: "语言与地区", ja: "言語と地域", ko: "언어 및 지역")
        case .desktop: ClaudeEnvironmentCopy.text(lang, en: "Desktop & Dock", zh: "桌面与程序坞", ja: "デスクトップと Dock", ko: "데스크탑 및 Dock")
        case .fontBook: ClaudeEnvironmentCopy.text(lang, en: "Font Book", zh: "字体册", ja: "Font Book", ko: "서체 관리자")
        case .ccSwitch: "CC Switch"
        case .flClash: "FlClash"
        }
    }
}

extension ClaudeEnvCheck {
    var isReference: Bool {
        state != .ok && [.fonts, .browser, .timezone, .locale, .ipv6, .proxy].contains(id)
    }

    func badge(_ lang: AppLanguage) -> String {
        if state == .ok { return ClaudeEnvironmentCopy.stateName(.ok, lang: lang) }
        if isReference {
            return ClaudeEnvironmentCopy.text(lang, en: "Info", zh: "仅供参考", ja: "参考", ko: "참고")
        }
        return state == .risk
            ? ClaudeEnvironmentCopy.text(lang, en: "Action needed", zh: "需要处理", ja: "要対応", ko: "조치 필요")
            : ClaudeEnvironmentCopy.text(lang, en: "Review", zh: "建议检查", ja: "要確認", ko: "확인 권장")
    }
}

extension ClaudeReview {
    func result(_ current: ClaudeEnvState, lang: AppLanguage) -> String {
        switch current {
        case .ok where previous == .risk || previous == .warning:
            ClaudeEnvironmentCopy.text(lang, en: "Resolved", zh: "已恢复", ja: "解消済み", ko: "복구됨")
        case .ok:
            ClaudeEnvironmentCopy.stateName(.ok, lang: lang)
        case .unavailable, .skipped:
            ClaudeEnvironmentCopy.text(lang, en: "Unverified", zh: "未能确认", ja: "未確認", ko: "미확인")
        case .warning, .risk:
            previous == .warning || previous == .risk
                ? ClaudeEnvironmentCopy.text(lang, en: "Still needs review", zh: "仍需核对", ja: "引き続き要確認", ko: "추가 확인 필요")
                : ClaudeEnvironmentCopy.text(lang, en: "Needs review", zh: "需核对", ja: "要確認", ko: "확인 필요")
        }
    }
}

extension ClaudeLocalGateway {
    func guidance(_ lang: AppLanguage) -> [String] {
        guard route == .ccSwitch else {
            return [
                ClaudeEnvironmentCopy.text(lang, en: "Check the Claude Code user setting ANTHROPIC_BASE_URL. Keep credentials private.", zh: "核对 Claude Code 用户配置中的 ANTHROPIC_BASE_URL，勿分享密钥。", ja: "Claude Code の ANTHROPIC_BASE_URL を確認します。鍵は共有しないでください。", ko: "Claude Code의 ANTHROPIC_BASE_URL을 확인하고 키를 공유하지 마세요."),
                ClaudeEnvironmentCopy.text(lang, en: "If using CC Switch, compare the Claude proxy port and recheck. Custom servers are not contacted.", zh: "使用 CC Switch 时，核对 Claude 代理的监听端口后复检。不会请求自定义远程接口。", ja: "CC Switch 使用時はポートを確認し再検査します。外部のカスタム API には接続しません。", ko: "CC Switch 사용 시 포트를 확인하고 다시 검사하세요. 외부 사용자 지정 API에 연결하지 않습니다.")
            ]
        }
        var steps: [String] = []
        if healthy != true {
            steps.append(ClaudeEnvironmentCopy.text(lang, en: "Open CC Switch and check that the Claude proxy is running.", zh: "打开 CC Switch，确认 Claude 代理服务已启动。", ja: "CC Switch で Claude プロキシの起動を確認します。", ko: "CC Switch에서 Claude 프록시 실행 여부를 확인하세요."))
            steps.append(ClaudeEnvironmentCopy.text(lang, en: "Match its listening port to the Claude Code user endpoint.", zh: "对照 Claude Code 用户配置，确认监听端口一致。", ja: "Claude Code の設定と待受ポートを照合します。", ko: "Claude Code 설정과 수신 포트를 비교하세요."))
        }
        if let stats = week ?? day, stats.total > stats.withOutput {
            if stats.failures[502] != nil || stats.failures[503] != nil {
                steps.append(ClaudeEnvironmentCopy.text(lang, en: "For 502/503, match the error time with the upstream provider’s incident history.", zh: "出现 502 或 503 时，按报错时间核对上游服务商的故障记录。", ja: "502・503 の発生時刻を上流の障害履歴と照合します。", ko: "502 또는 503 발생 시각과 상위 서비스 장애 기록을 비교하세요."))
            }
            steps.append(ClaudeEnvironmentCopy.text(lang, en: "Check later responses in the request log. Earlier retries still affect the success rate.", zh: "在请求记录里查看后续调用是否有输出。此前重试仍计入成功率。", ja: "その後の応答を履歴で確認します。以前の再試行も集計されます。", ko: "기록에서 후속 출력을 확인하세요. 이전 재시도도 통계에 포함됩니다."))
        } else if (day?.total ?? 0) == 0 {
            steps.append(ClaudeEnvironmentCopy.text(lang, en: "Confirm proxy logging is available. Without records, model availability is unknown.", zh: "核对是否有代理请求记录。无记录时无法判断模型是否可用。", ja: "プロキシの記録を確認します。記録がないと利用可否は分かりません。", ko: "프록시 기록을 확인하세요. 기록이 없으면 이용 가능 여부를 판단할 수 없습니다."))
        }
        steps.append(ClaudeEnvironmentCopy.text(lang, en: "Recheck local health and counts. No model request is sent.", zh: "复检本机服务与统计，不发送模型请求。", ja: "ローカルの状態と統計を再確認します。モデルへの送信はありません。", ko: "로컬 상태와 통계를 재검사합니다. 모델 요청은 보내지 않습니다."))
        return steps
    }
}

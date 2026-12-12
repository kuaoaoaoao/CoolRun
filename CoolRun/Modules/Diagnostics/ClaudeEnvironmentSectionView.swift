import AppKit
import SwiftUI

struct ClaudeEnvironmentSectionView: View {
    @State private var model = ClaudeEnvironmentViewModel.shared
    @ObservedObject private var settings = AppSettings.shared
    @Environment(\.colorScheme) private var colorScheme
    @State private var expanded: Set<ClaudeEnvCheckID> = []
    @State private var showsTutorials = false

    private let previewReport: ClaudeEnvironmentReport?

    init(previewReport: ClaudeEnvironmentReport? = nil) {
        self.previewReport = previewReport
    }

    private var lang: AppLanguage { settings.language }

    var body: some View {
        ScrollView {
            VStack(spacing: 10) {
                header

                if model.isScanning {
                    scanningCard
                } else if let report = previewReport ?? model.report {
                    reportContent(report)
                } else {
                    introCard
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
        }
        .sheet(isPresented: $showsTutorials) {
            ClaudeEnvironmentTutorialSheet(lang: lang)
        }
    }

    // MARK: - 头部

    private var header: some View {
        HStack(spacing: 9) {
            Image(systemName: "shield.lefthalf.filled")
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(AppTheme.accent)
                .frame(width: 30, height: 30)
                .background(AppTheme.accent.opacity(0.13), in: RoundedRectangle(cornerRadius: 8, style: .continuous))

            VStack(alignment: .leading, spacing: 2) {
                Text(ClaudeEnvironmentCopy.text(lang, en: "Claude Environment", zh: "Claude 环境体检", ja: "Claude 環境チェック", ko: "Claude 환경 점검"))
                    .font(.subheadline.weight(.bold))
                Text(ClaudeEnvironmentCopy.text(lang, en: "On demand · stays on this Mac", zh: "按需检测 · 结果只在本机", ja: "オンデマンド · この Mac 内のみ", ko: "필요할 때 실행 · 이 Mac에만 저장"))
                    .font(.caption2)
                    .foregroundStyle(AppTheme.textSecondary(colorScheme))
            }

            Spacer()

            Button {
                model.scan()
            } label: {
                Image(systemName: "arrow.clockwise")
                    .font(.system(size: 12, weight: .medium))
            }
            .buttonStyle(.borderless)
            .disabled(model.isScanning)
            .help(ClaudeEnvironmentCopy.text(lang, en: "Run again", zh: "重新检测", ja: "再実行", ko: "다시 검사"))
            .accessibilityLabel(ClaudeEnvironmentCopy.text(lang, en: "Run check again", zh: "重新检测", ja: "再チェック", ko: "다시 검사"))
        }
        .padding(10)
        .appCardSurface(cornerRadius: 11, showsShadow: false)
    }

    // MARK: - 首次进入

    private var introCard: some View {
        VStack(spacing: 12) {
            Image(systemName: "shield.checkered")
                .font(.system(size: 34, weight: .regular))
                .foregroundStyle(AppTheme.accent)

            Text(ClaudeEnvironmentCopy.text(lang, en: "Check your Claude environment", zh: "检查你的 Claude 使用环境", ja: "Claude 利用環境を確認", ko: "Claude 사용 환경 확인"))
                .font(.system(size: 13, weight: .semibold))

            Text(ClaudeEnvironmentCopy.text(
                lang,
                en: "Exit IP, IP purity, DNS leak, WebRTC/STUN, timezone, language, vendor fonts, default browser and proxy coverage. Nothing runs in the background.",
                zh: "出口 IP、IP 纯净度、DNS 泄漏、WebRTC/STUN、时区、语言、厂商字体、默认浏览器和代理覆盖。不会后台扫描。",
                ja: "出口 IP、IP 純度、DNS リーク、WebRTC/STUN、タイムゾーン、言語、ベンダーフォント、既定のブラウザ、プロキシ範囲を確認します。バックグラウンドでは動きません。",
                ko: "출구 IP, IP 순도, DNS 누출, WebRTC/STUN, 시간대, 언어, 제조사 글꼴, 기본 브라우저, 프록시 범위를 확인합니다. 백그라운드에서는 실행되지 않습니다."
            ))
            .font(.system(size: 11))
            .foregroundStyle(AppTheme.textSecondary(colorScheme))
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)

            Button {
                model.scan()
            } label: {
                Label(
                    ClaudeEnvironmentCopy.text(lang, en: "Start check", zh: "开始检测", ja: "チェック開始", ko: "검사 시작"),
                    systemImage: "magnifyingglass"
                )
                .font(.system(size: 12, weight: .semibold))
            }
            .buttonStyle(.borderedProminent)
            .tint(AppTheme.accent)
            .controlSize(.small)

            VStack(alignment: .leading, spacing: 3) {
                Text(ClaudeEnvironmentCopy.text(lang, en: "This check contacts", zh: "检测会访问", ja: "アクセス先", ko: "접속 대상"))
                    .font(.system(size: 9, weight: .semibold))
                    .foregroundStyle(AppTheme.textSecondary(colorScheme))
                VStack(alignment: .leading, spacing: 1) {
                    Text("Cloudflare · ipwho.is · proxycheck.io · bash.ws")
                    Text("STUN · stun.l.google.com / stun.cloudflare.com")
                    Text("Anthropic · claude.ai / api.anthropic.com")
                }
                .font(.system(size: 9))
                .foregroundStyle(AppTheme.textSecondary(colorScheme))
                .fixedSize(horizontal: false, vertical: true)
                Text(ClaudeEnvironmentCopy.text(
                    lang,
                    en: "Only the minimum requests are sent. Nothing is uploaded to CoolRun.",
                    zh: "只发送完成检测所需的最小请求，不会上传到 CoolRun。",
                    ja: "必要最小限のリクエストのみ送信し、CoolRun へはアップロードしません。",
                    ko: "검사에 필요한 최소 요청만 보내며 CoolRun으로 업로드하지 않습니다."
                ))
                .font(.system(size: 9))
                .foregroundStyle(AppTheme.textSecondary(colorScheme))
            }
            .padding(8)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.secondary.opacity(0.06), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
        }
        .padding(16)
        .frame(maxWidth: .infinity)
        .appCardSurface(cornerRadius: 12, showsShadow: false)
    }

    private var scanningCard: some View {
        HStack(spacing: 9) {
            ProgressView().controlSize(.small)
            VStack(alignment: .leading, spacing: 2) {
                Text(model.progressText ?? ClaudeEnvironmentCopy.text(lang, en: "Checking…", zh: "正在检测…", ja: "チェック中…", ko: "검사 중…"))
                    .font(.system(size: 11, weight: .medium))
                Text(ClaudeEnvironmentCopy.text(lang, en: "Usually takes 10–20 seconds.", zh: "通常需要 10–20 秒。", ja: "通常 10〜20 秒かかります。", ko: "보통 10~20초 걸립니다."))
                    .font(.system(size: 9))
                    .foregroundStyle(AppTheme.textSecondary(colorScheme))
            }
            Spacer()
        }
        .padding(12)
        .appCardSurface(cornerRadius: 12, showsShadow: false)
    }

    // MARK: - 报告

    @ViewBuilder
    private func reportContent(_ report: ClaudeEnvironmentReport) -> some View {
        let verdict = report.verdict(lang: lang)
        let checks = report.checks(lang: lang)

        verdictCard(verdict)

        HStack(alignment: .top, spacing: 8) {
            scoreTile(
                title: ClaudeEnvironmentCopy.text(lang, en: "IP purity", zh: "IP 纯净度", ja: "IP 純度", ko: "IP 순도"),
                value: report.scores.purity
            )
            scoreTile(
                title: ClaudeEnvironmentCopy.text(lang, en: "Consistency", zh: "环境一致性", ja: "一貫性", ko: "일관성"),
                value: report.scores.consistency,
                footnote: consistencyCoverageNote(report)
            )
        }

        VStack(spacing: 0) {
            ForEach(Array(checks.enumerated()), id: \.element.id) { index, check in
                checkRow(check)
                if index < checks.count - 1 {
                    Divider().opacity(0.35).padding(.leading, 34)
                }
            }
        }
        .appCardSurface(cornerRadius: 12, showsShadow: false)

        actionRow(report)

        Text(ClaudeEnvironmentCopy.text(
            lang,
            en: "Heuristic only, not an Anthropic verdict. Supported-region list as of \(AnthropicRegions.snapshotDate).",
            zh: "仅为启发式判断，不代表 Anthropic 的官方结论。支持地区名单截至 \(AnthropicRegions.snapshotDate)。",
            ja: "あくまでヒューリスティックで、Anthropic の判定ではありません。対応地域リストは \(AnthropicRegions.snapshotDate) 時点。",
            ko: "휴리스틱일 뿐 Anthropic의 판정이 아닙니다. 지원 지역 목록은 \(AnthropicRegions.snapshotDate) 기준."
        ))
        .font(.system(size: 9))
        .foregroundStyle(.tertiary)
        .multilineTextAlignment(.center)
        .fixedSize(horizontal: false, vertical: true)
        .padding(.horizontal, 6)
    }

    private func verdictCard(_ verdict: ClaudeEnvironmentVerdict) -> some View {
        let tint = color(for: verdict.state)
        return HStack(alignment: .top, spacing: 9) {
            Image(systemName: icon(for: verdict.state))
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(tint)
            VStack(alignment: .leading, spacing: 3) {
                Text(verdict.title)
                    .font(.system(size: 12, weight: .semibold))
                Text(verdict.detail)
                    .font(.system(size: 10))
                    .foregroundStyle(AppTheme.textSecondary(colorScheme))
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .padding(11)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(tint.opacity(0.08), in: RoundedRectangle(cornerRadius: 11, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 11, style: .continuous)
                .stroke(tint.opacity(0.22), lineWidth: 1)
        }
    }

    private func scoreTile(title: String, value: Int?, footnote: String? = nil) -> some View {
        let tint = value.map(scoreColor) ?? Color.secondary
        return VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.system(size: 9, weight: .semibold))
                .foregroundStyle(AppTheme.textSecondary(colorScheme))
                .textCase(.uppercase)
            HStack(alignment: .firstTextBaseline, spacing: 2) {
                Text(value.map(String.init) ?? "—")
                    .font(.system(size: 22, weight: .semibold, design: .rounded))
                    .monospacedDigit()
                Text("/100")
                    .font(.system(size: 9))
                    .foregroundStyle(AppTheme.textSecondary(colorScheme))
            }
            ProgressView(value: Double(value ?? 0), total: 100)
                .tint(tint)
                .scaleEffect(x: 1, y: 0.65, anchor: .center)
            if let footnote {
                Text(footnote)
                    .font(.system(size: 8))
                    .foregroundStyle(AppTheme.textSecondary(colorScheme))
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .appCardSurface(cornerRadius: 10, showsShadow: false)
    }

    private func consistencyCoverageNote(_ report: ClaudeEnvironmentReport) -> String? {
        let coverage = report.scores.consistencyCoverage
        guard report.scores.consistency != nil, coverage < 100 else { return nil }
        return ClaudeEnvironmentCopy.text(
            lang,
            en: "Based on \(coverage)% of the weights",
            zh: "仅覆盖 \(coverage)% 权重",
            ja: "重みの \(coverage)% のみ反映",
            ko: "가중치 \(coverage)%만 반영"
        )
    }

    private func checkRow(_ check: ClaudeEnvCheck) -> some View {
        let isExpanded = expanded.contains(check.id)
        let tint = color(for: check.state)
        return Button {
            withAnimation(.easeInOut(duration: 0.16)) {
                if isExpanded {
                    expanded.remove(check.id)
                } else {
                    expanded.insert(check.id)
                }
            }
        } label: {
            VStack(spacing: 0) {
                HStack(spacing: 8) {
                    Circle()
                        .fill(tint)
                        .frame(width: 6, height: 6)

                    Image(systemName: check.id.icon)
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(AppTheme.textSecondary(colorScheme))
                        .frame(width: 16)

                    VStack(alignment: .leading, spacing: 2) {
                        Text(ClaudeEnvironmentCopy.title(check.id, lang: lang))
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(.primary)
                        Text(check.value)
                            .font(.system(size: 10))
                            .foregroundStyle(AppTheme.textSecondary(colorScheme))
                            .lineLimit(1)
                    }

                    Spacer(minLength: 4)

                    Text(ClaudeEnvironmentCopy.stateName(check.state, lang: lang))
                        .font(.system(size: 9, weight: .semibold))
                        .foregroundStyle(tint)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(tint.opacity(0.11), in: Capsule())

                    Image(systemName: isExpanded ? "chevron.up" : "chevron.down")
                        .font(.system(size: 9, weight: .semibold))
                        .foregroundStyle(.tertiary)
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 8)

                if isExpanded {
                    VStack(alignment: .leading, spacing: 7) {
                        Text(check.detail)
                            .font(.system(size: 10))
                            .foregroundStyle(AppTheme.textSecondary(colorScheme))
                            .fixedSize(horizontal: false, vertical: true)
                            .textSelection(.enabled)

                        if !check.fixSteps.isEmpty {
                            VStack(alignment: .leading, spacing: 4) {
                                Text(ClaudeEnvironmentCopy.text(lang, en: "How to fix", zh: "怎么处理", ja: "対処方法", ko: "해결 방법"))
                                    .font(.system(size: 9, weight: .semibold))
                                    .foregroundStyle(AppTheme.textSecondary(colorScheme))
                                ForEach(Array(check.fixSteps.enumerated()), id: \.offset) { index, step in
                                    HStack(alignment: .top, spacing: 5) {
                                        Text("\(index + 1).")
                                            .font(.system(size: 9, weight: .semibold))
                                            .foregroundStyle(AppTheme.accent)
                                        Text(step)
                                            .font(.system(size: 10))
                                            .fixedSize(horizontal: false, vertical: true)
                                            .textSelection(.enabled)
                                    }
                                }
                            }
                        }
                    }
                    .padding(.horizontal, 10)
                    .padding(.bottom, 9)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func actionRow(_ report: ClaudeEnvironmentReport) -> some View {
        HStack(spacing: 6) {
            Button {
                model.scan()
            } label: {
                Label(
                    ClaudeEnvironmentCopy.text(lang, en: "Again", zh: "重新检测", ja: "再実行", ko: "다시 검사"),
                    systemImage: "arrow.clockwise"
                )
                .font(.system(size: 11, weight: .medium))
            }
            .buttonStyle(.bordered)
            .controlSize(.small)

            Button {
                openAgent(report)
            } label: {
                Label(
                    ClaudeEnvironmentCopy.text(lang, en: "Ask AI", zh: "AI 解读", ja: "AI 解説", ko: "AI 해석"),
                    systemImage: "sparkles"
                )
                .font(.system(size: 11, weight: .medium))
            }
            .buttonStyle(.borderedProminent)
            .tint(AppTheme.accent)
            .controlSize(.small)

            Button {
                showsTutorials = true
            } label: {
                Image(systemName: "book")
                    .font(.system(size: 11, weight: .medium))
            }
            .buttonStyle(.bordered)
            .controlSize(.small)
            .help(ClaudeEnvironmentCopy.text(lang, en: "Cleanup guide", zh: "清理教程", ja: "掃除ガイド", ko: "정리 가이드"))

            Spacer()
        }
    }

    // MARK: - Agent

    private func openAgent(_ report: ClaudeEnvironmentReport) {
        AgentCoordinator.shared.draft = agentPrompt(report)
        AppNavigationRouter.shared.open(.aiAssistant)
    }

    private func agentPrompt(_ report: ClaudeEnvironmentReport) -> String {
        var lines: [String] = []
        lines.append("帮我解读这份 Claude 环境体检报告，按风险从高到低给出可执行的清理步骤。")  // i18n-allow: Agent 提示词
        lines.append("不要重新运行 claude_env_snapshot，直接基于下面的报告分析。")  // i18n-allow: Agent 提示词
        lines.append("这些是启发式判断，请在结论里说明不代表 Anthropic 官方判定。")  // i18n-allow: Agent 提示词
        lines.append("")
        lines.append("分数：IP 纯净度 \(report.scores.purity.map(String.init) ?? "未检测")/100，环境一致性 \(report.scores.consistency.map(String.init) ?? "未检测")/100。")  // i18n-allow: Agent 提示词
        if let ip = report.ip {
            lines.append("出口：\(redact(ip.address)) · \(ip.countryName) · \(ip.org ?? ip.isp ?? "未知") · \(ip.timezone ?? "时区未知")")  // i18n-allow: Agent 提示词
        }
        lines.append("系统：\(report.system.timezone) · \(report.system.regionCode ?? "?") · \(report.system.languages.first ?? "?")")  // i18n-allow: Agent 提示词
        if let dns = report.dns {
            lines.append("DNS：\(dns.leaked ? "有泄漏" : "与出口一致")，解析器国家 \(Set(dns.resolvers.compactMap { $0.countryCode }).sorted().joined(separator: "/"))")  // i18n-allow: Agent 提示词
        }
        if let webrtc = report.webrtc {
            lines.append("STUN：映射 \(redact(webrtc.mappedIP ?? "未取到"))")  // i18n-allow: Agent 提示词
        }
        lines.append("代理：\(report.system.proxyEnvironment.keys.sorted().joined(separator: ", "))\(report.system.systemProxyEnabled ? " 系统代理" : "")\(report.system.vpnInterfaces.isEmpty ? "" : " VPN 网卡")")  // i18n-allow: Agent 提示词
        lines.append("")
        lines.append("检查项：")  // i18n-allow: Agent 提示词
        for check in report.checks(lang: .chinese) {
            lines.append("- \(ClaudeEnvironmentCopy.title(check.id, lang: .chinese))：\(ClaudeEnvironmentCopy.stateName(check.state, lang: .chinese)) — \(check.value)")  // i18n-allow: Agent 提示词
        }
        lines.append("")
        lines.append("请给一份分步骤的清理清单，命令要能直接复制。不要执行任何命令，只给建议。")  // i18n-allow: Agent 提示词
        return lines.joined(separator: "\n")
    }

    private func redact(_ ip: String) -> String {
        let parts = ip.split(separator: ".")
        guard parts.count == 4 else { return ip }
        return "\(parts[0]).\(parts[1]).\(parts[2]).x"
    }

    // MARK: - 颜色

    private func color(for state: ClaudeEnvState) -> Color {
        switch state {
        case .ok: AppTheme.healthy
        case .warning: AppTheme.warning
        case .risk: AppTheme.critical
        case .unavailable, .skipped: .secondary
        }
    }

    private func icon(for state: ClaudeEnvState) -> String {
        switch state {
        case .ok: "checkmark.seal.fill"
        case .warning: "exclamationmark.triangle.fill"
        case .risk: "xmark.octagon.fill"
        case .unavailable, .skipped: "questionmark.circle"
        }
    }

    private func scoreColor(_ value: Int) -> Color {
        if value >= 80 { return AppTheme.healthy }
        if value >= 60 { return AppTheme.warning }
        return AppTheme.critical
    }
}

// MARK: - 教程

struct ClaudeEnvironmentTutorialSheet: View {
    let lang: AppLanguage
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text(ClaudeEnvironmentCopy.text(lang, en: "Cleanup guide", zh: "Claude 环境清理教程", ja: "Claude 環境クリーンアップ", ko: "Claude 환경 정리 가이드"))
                    .font(.headline)
                Spacer()
                Button(ClaudeEnvironmentCopy.text(lang, en: "Done", zh: "完成", ja: "完了", ko: "완료")) {
                    dismiss()
                }
                .keyboardShortcut(.defaultAction)
            }
            .padding(16)

            Divider()

            ScrollView {
                VStack(alignment: .leading, spacing: 10) {
                    Text(ClaudeEnvironmentCopy.text(
                        lang,
                        en: "These are general heuristics, not an Anthropic product. Change one layer at a time and re-run the check.",
                        zh: "这些是通用启发式建议，不是 Anthropic 的产品。每次只改一层，改完重新检测。",
                        ja: "一般的なヒューリスティックであり、Anthropic の製品ではありません。一度に一層だけ変更し、再チェックしてください。",
                        ko: "일반적인 휴리스틱이며 Anthropic 제품이 아닙니다. 한 번에 한 계층만 바꾸고 다시 검사하세요."
                    ))
                    .font(.system(size: 11))
                    .foregroundStyle(AppTheme.textSecondary(colorScheme))
                    .fixedSize(horizontal: false, vertical: true)

                    ForEach(ClaudeEnvCheckID.allCases) { id in
                        let steps = ClaudeEnvironmentCopy.guidance(id, lang: lang)
                        if !steps.isEmpty {
                            tutorialCard(id: id, steps: steps)
                        }
                    }
                }
                .padding(16)
            }
        }
        .frame(width: 430, height: 580)
    }

    private func tutorialCard(id: ClaudeEnvCheckID, steps: [String]) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Label(ClaudeEnvironmentCopy.title(id, lang: lang), systemImage: id.icon)
                .font(.system(size: 12, weight: .semibold))

            ForEach(Array(steps.enumerated()), id: \.offset) { index, step in
                HStack(alignment: .top, spacing: 6) {
                    Text("\(index + 1).")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(AppTheme.accent)
                    Text(step)
                        .font(.system(size: 11))
                        .fixedSize(horizontal: false, vertical: true)
                        .textSelection(.enabled)
                }
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .appCardSurface(cornerRadius: 10, showsShadow: false)
    }
}

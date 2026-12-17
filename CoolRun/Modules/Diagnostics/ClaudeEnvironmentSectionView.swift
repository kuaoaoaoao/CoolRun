import CoolRunCore
import AppKit
import SwiftUI

struct ClaudeEnvironmentSectionView: View {
    @State private var model = ClaudeEnvironmentViewModel.shared
    @ObservedObject private var settings = AppSettings.shared
    @Environment(\.colorScheme) private var colorScheme
    @State private var expanded: Set<ClaudeEnvCheckID> = []
    @State private var showsTutorials = false
    @State private var showRequests = false
    @State private var openError = false

    private let previewReport: ClaudeEnvironmentReport?

    init(previewReport: ClaudeEnvironmentReport? = nil, expandedCheck: ClaudeEnvCheckID? = nil, gatewayExpanded: Bool = false) {
        self.previewReport = previewReport
        _expanded = State(initialValue: expandedCheck.map { [$0] } ?? [])
        _showRequests = State(initialValue: gatewayExpanded)
    }

    private var lang: AppLanguage { settings.language }

    private var timestamp: Date.FormatStyle {
        Date.FormatStyle(date: .abbreviated, time: .shortened, locale: lang.locale)
    }

    private var dayLabel: String {
        ClaudeEnvironmentCopy.text(lang, en: "24 h", zh: "24 小时", ja: "24 時間", ko: "24시간")
    }

    private var weekLabel: String {
        ClaudeEnvironmentCopy.text(lang, en: "7 d", zh: "7 天", ja: "7 日", ko: "7일")
    }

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
        .alert(ClaudeEnvironmentCopy.text(lang, en: "Could not open the app or settings. Open it manually and follow the steps.", zh: "无法打开应用或设置，请按步骤手动打开。", ja: "開けませんでした。手順に従って手動で開いてください。", ko: "열 수 없습니다. 안내에 따라 직접 열어 주세요."), isPresented: $openError) {
            Button(ClaudeEnvironmentCopy.text(lang, en: "OK", zh: "知道了", ja: "OK", ko: "확인")) {}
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
                Text((previewReport ?? model.report).map {
                    ClaudeEnvironmentCopy.text(lang, en: "Full scan", zh: "完整检测", ja: "全体検査", ko: "전체 검사") + " · " + $0.generatedAt.formatted(timestamp)
                } ?? ClaudeEnvironmentCopy.text(lang, en: "Manual check", zh: "仅手动检测", ja: "手動チェック", ko: "수동 검사"))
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
            .disabled(model.isBusy)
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
                en: "Check network and official endpoints. Read the Claude Code user endpoint and, for CC Switch, local health and 7-day request counts. No model call.",
                zh: "检查网络和官方域名，识别 Claude Code 用户配置。使用 CC Switch 时读取本机健康状态和近 7 天请求统计，不调用模型。",
                ja: "ネットワークと公式サイト、Claude Code のユーザー設定を確認。CC Switch 利用時はローカルの稼働状況と 7 日間の統計を確認します。モデル呼び出しはありません。",
                ko: "네트워크, 공식 도메인 및 Claude Code 사용자 설정을 확인합니다. CC Switch 사용 시 로컬 상태와 7일 통계를 읽습니다. 모델 호출은 없습니다."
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

        gatewayCard(report.gateway ?? ClaudeLocalGateway(route: .unknown), report: report)

        verdictCard(verdict)

        HStack(alignment: .top, spacing: 8) {
            scoreTile(
                title: ClaudeEnvironmentCopy.text(lang, en: "IP purity", zh: "IP 纯净度", ja: "IP 純度", ko: "IP 순도"),
                value: report.scores.purity,
                previous: report.previousScores?.purity,
                footnote: report.purity.map { ClaudeEnvironmentCopy.networkTypeName($0.networkType, lang: lang) }
            )
            scoreTile(
                title: ClaudeEnvironmentCopy.text(lang, en: "Consistency", zh: "环境一致性", ja: "一貫性", ko: "일관성"),
                value: report.scores.consistency,
                previous: report.previousScores?.consistency,
                previousCoverage: report.previousScores?.consistencyCoverage,
                footnote: consistencyCoverageNote(report)
            )
        }

        VStack(spacing: 0) {
            ForEach(Array(checks.enumerated()), id: \.element.id) { index, check in
                checkRow(check, report: report)
                if index < checks.count - 1 {
                    Divider().opacity(0.35).padding(.leading, 34)
                }
            }
        }
        .appCardSurface(cornerRadius: 12, showsShadow: false)

        actionRow(report)
            .disabled(model.isBusy)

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

    private func gatewayCard(_ gateway: ClaudeLocalGateway, report: ClaudeEnvironmentReport) -> some View {
        VStack(alignment: .leading, spacing: 7) {
            Button {
                showRequests.toggle()
            } label: {
                VStack(alignment: .leading, spacing: 7) {
                    HStack {
                        Label("Claude Code", systemImage: "terminal")
                            .font(.system(size: 11, weight: .semibold))
                        Spacer(minLength: 4)
                        Text(routeLabel(gateway))
                            .font(.system(size: 10, weight: .medium))
                            .foregroundStyle(gateway.healthy.map { $0 ? AppTheme.healthy : AppTheme.warning } ?? AppTheme.textSecondary(colorScheme))
                            .multilineTextAlignment(.trailing)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    HStack(spacing: 8) {
                        Image(systemName: showRequests ? "chevron.down" : "chevron.right")
                            .foregroundStyle(.secondary)
                        if gateway.route == .ccSwitch {
                            Text(ClaudeEnvironmentCopy.text(lang, en: "Success", zh: "成功率", ja: "成功率", ko: "성공률"))
                            Spacer(minLength: 0)
                            Text(dayLabel + "  " + percentage(gateway.day))
                            Text(weekLabel + "  " + percentage(gateway.week))
                        } else {
                            Text(ClaudeEnvironmentCopy.text(lang, en: "Check user settings", zh: "核对用户配置", ja: "ユーザー設定を確認", ko: "사용자 설정 확인"))
                            Spacer(minLength: 0)
                        }
                    }
                    .monospacedDigit()
                    .frame(minHeight: 20)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityValue(showRequests
                ? ClaudeEnvironmentCopy.text(lang, en: "Expanded", zh: "已展开", ja: "展開中", ko: "펼침")
                : ClaudeEnvironmentCopy.text(lang, en: "Collapsed", zh: "已折叠", ja: "折りたたみ", ko: "접힘"))
            if showRequests {
                Divider()
                if let port = gateway.port {
                    Text(ClaudeEnvironmentCopy.text(lang, en: "Configured local port", zh: "用户配置的本机端口", ja: "設定されたローカルポート", ko: "설정된 로컬 포트") + "  " + String(port))
                        .monospacedDigit()
                }
                if gateway.route == .ccSwitch {
                    requestDetails(dayLabel, gateway.day)
                    requestDetails(weekLabel, gateway.week)
                    if let last = gateway.week?.latest {
                        Text(ClaudeEnvironmentCopy.text(lang, en: "Last request", zh: "最近请求", ja: "最終リクエスト", ko: "최근 요청") + "  " + last.formatted(timestamp))
                    }
                    if let last = gateway.week?.lastFailure {
                        Text(ClaudeEnvironmentCopy.text(lang, en: "Last non-2xx", zh: "最近非 2xx 响应", ja: "最後の 2xx 以外の応答", ko: "마지막 2xx 외 응답") + "  " + last.formatted(timestamp))
                    }
                    Text(ClaudeEnvironmentCopy.text(lang, en: "Success requires 2xx with output. Retries count separately.", zh: "返回 2xx 且有输出才算成功，重试单独计数。", ja: "出力のある 2xx を成功とし、再試行も含みます。", ko: "출력이 있는 2xx만 성공으로 계산하며 재시도도 포함합니다."))
                        .foregroundStyle(.secondary)
                }
                guidance(gateway.guidance(lang))
                controls(.gateway, state: gateway.healthState, report: report)
            }
        }
        .font(.system(size: 10))
        .padding(10)
        .appCardSurface(cornerRadius: 11, showsShadow: false)
    }

    private func routeLabel(_ gateway: ClaudeLocalGateway) -> String {
        switch gateway.route {
        case .ccSwitch:
            let health = gateway.healthy == true
                ? ClaudeEnvironmentCopy.text(lang, en: "Local service OK", zh: "本机服务正常", ja: "ローカル正常", ko: "로컬 정상")
                : ClaudeEnvironmentCopy.text(lang, en: "Health unconfirmed", zh: "健康检查未通过", ja: "稼働未確認", ko: "상태 미확인")
            return "CC Switch · " + health
        case .standard:
            return ClaudeEnvironmentCopy.text(lang, en: "Default user endpoint", zh: "用户配置 · 默认接口", ja: "既定の接続先", ko: "기본 엔드포인트")
        case .custom:
            return ClaudeEnvironmentCopy.text(lang, en: "Custom · untested", zh: "自定义接口 · 未探测", ja: "カスタム · 未確認", ko: "사용자 지정 · 미확인")
        case .local:
            return ClaudeEnvironmentCopy.text(lang, en: "Local · untested", zh: "本地接口 · 未探测", ja: "ローカル · 未確認", ko: "로컬 · 미확인")
        case .unknown:
            return ClaudeEnvironmentCopy.text(lang, en: "User settings unavailable", zh: "未读取到用户配置", ja: "設定を取得できません", ko: "설정 확인 불가")
        }
    }

    private func percentage(_ stats: ClaudeRequestStats?) -> String {
        stats?.successRate.map { String(format: "%.1f%%", $0) } ?? "—"
    }

    @ViewBuilder
    private func requestDetails(_ period: String, _ stats: ClaudeRequestStats?) -> some View {
        if let stats, stats.total > 0 {
            let errors = stats.failures.sorted { $0.key < $1.key }.map { "HTTP \($0.key) × \($0.value)" }
            let empty = stats.total - stats.withOutput - stats.failures.values.reduce(0, +)
            let emptyLabel = ClaudeEnvironmentCopy.text(lang, en: "No output", zh: "无输出", ja: "出力なし", ko: "출력 없음")
            let details = errors + (empty > 0 ? ["\(emptyLabel) × \(empty)"] : [])
            Text(([period, "\(stats.withOutput)/\(stats.total)"] + details).joined(separator: " · "))
                .monospacedDigit()
            if let mean = stats.meanFirstTokenMS {
                Text(ClaudeEnvironmentCopy.text(lang, en: "Mean first token", zh: "平均首字耗时", ja: "初回トークン平均", ko: "평균 첫 토큰 시간") + String(format: "  %.2f s", mean / 1000))
            }
        } else {
            Text(period + "  " + (stats == nil
                ? ClaudeEnvironmentCopy.text(lang, en: "Stats unavailable", zh: "统计不可用", ja: "統計を取得できません", ko: "통계 없음")
                : ClaudeEnvironmentCopy.text(lang, en: "No requests", zh: "暂无请求", ja: "リクエストなし", ko: "요청 없음")))
        }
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

    private func scoreTile(title: String, value: Int?, previous: Int?, previousCoverage: Int? = nil, footnote: String? = nil) -> some View {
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
            if let previous {
                let suffix = previousCoverage.map { " · \($0)%" } ?? ""
                Text(ClaudeEnvironmentCopy.text(lang, en: "Previous \(previous)", zh: "上次 \(previous)", ja: "前回 \(previous)", ko: "이전 \(previous)") + suffix)
                    .font(.system(size: 9))
                    .foregroundStyle(AppTheme.textSecondary(colorScheme))
            }
            ProgressView(value: Double(value ?? 0), total: 100)
                .tint(tint)
                .scaleEffect(x: 1, y: 0.65, anchor: .center)
            if let footnote {
                Text(footnote)
                    .font(.system(size: 9))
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
        return ClaudeEnvironmentCopy.text(
            lang,
            en: "Coverage \(coverage)%",
            zh: "权重覆盖 \(coverage)%",
            ja: "対象の重み \(coverage)%",
            ko: "가중치 반영률 \(coverage)%"
        )
    }

    private func checkRow(_ check: ClaudeEnvCheck, report: ClaudeEnvironmentReport) -> some View {
        let isExpanded = expanded.contains(check.id)
        let tint = check.isReference ? Color.secondary : color(for: check.state)
        let review = report.reviews?[check.id.rawValue]
        let badge = review.flatMap { prior in
            check.state == .ok && (prior.previous == .warning || prior.previous == .risk)
                ? prior.result(check.state, lang: lang) : nil
        } ?? check.badge(lang)
        return VStack(spacing: 0) {
            Button {
                withAnimation(.easeInOut(duration: 0.16)) {
                    if isExpanded { expanded.remove(check.id) } else { expanded.insert(check.id) }
                }
            } label: {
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
                            .lineLimit(2)
                            .fixedSize(horizontal: false, vertical: true)
                    }

                    Spacer(minLength: 4)

                    Text(badge)
                        .fixedSize()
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

                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            if isExpanded {
                VStack(alignment: .leading, spacing: 7) {
                    Text(check.detail)
                        .font(.system(size: 10))
                        .foregroundStyle(AppTheme.textSecondary(colorScheme))
                        .fixedSize(horizontal: false, vertical: true)
                        .textSelection(.enabled)
                    if check.state != .ok {
                        guidance(check.fixSteps)
                    }
                    controls(.check(check.id), state: check.state, report: report)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 10)
                .padding(.bottom, 10)
            }
        }
    }

    private func guidance(_ steps: [String]) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(ClaudeEnvironmentCopy.text(lang, en: "Next steps", zh: "怎么处理", ja: "対処方法", ko: "해결 방법"))
                .fontWeight(.semibold)
            ForEach(Array(steps.enumerated()), id: \.offset) { index, step in
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text("\(index + 1).").foregroundStyle(AppTheme.accent).monospacedDigit()
                    Text(step).fixedSize(horizontal: false, vertical: true).textSelection(.enabled)
                }
            }
        }
        .font(.system(size: 10))
    }

    @ViewBuilder
    private func controls(_ target: ClaudeRecheck, state: ClaudeEnvState, report: ClaudeEnvironmentReport) -> some View {
        if let review = report.reviews?[target.key] {
            let before = review.previous.flatMap { $0 == state ? nil : ClaudeEnvironmentCopy.stateName($0, lang: lang) + " → " } ?? ""
            Text(before + review.result(state, lang: lang) + " · " + review.checkedAt.formatted(timestamp))
                .font(.system(size: 10))
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        if target.refreshesExit {
            Text(ClaudeEnvironmentCopy.text(lang, en: "Includes exit IP and reputation. A new exit resets old DNS and STUN results.", zh: "同时核对出口和 IP 信誉。更换出口后，旧 DNS 和 STUN 结果会失效。", ja: "出口と IP 評価も確認します。出口変更時は古い DNS と STUN の結果を破棄します。", ko: "출구와 IP 평판도 확인합니다. 출구가 바뀌면 이전 DNS 및 STUN 결과는 초기화됩니다."))
                .font(.system(size: 9))
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 6) { buttons(target) }.fixedSize()
            VStack(alignment: .leading, spacing: 5) { buttons(target) }
        }
        .controlSize(.small)
        .font(.system(size: 10))
    }

    @ViewBuilder
    private func buttons(_ target: ClaudeRecheck) -> some View {
        Button {
            if previewReport == nil { model.recheck(target) }
        } label: {
            if model.rechecking == target {
                Text(ClaudeEnvironmentCopy.text(lang, en: "Checking…", zh: "复检中…", ja: "確認中…", ko: "검사 중…"))
            } else {
                Label(ClaudeEnvironmentCopy.text(lang, en: "Recheck", zh: "单项复检", ja: "再確認", ko: "다시 검사"), systemImage: "arrow.clockwise")
            }
        }
        .buttonStyle(.borderedProminent)
        .disabled(model.isBusy)

        switch target {
        case .gateway:
            destinationButton(.ccSwitch)
        case .check(let id):
            destinationButton(.forCheck(id))
            if id == .proxy { destinationButton(.flClash) }
            if id == .connectivity { destinationButton(.ccSwitch) }
        }
    }

    @ViewBuilder
    private func destinationButton(_ destination: ClaudeDestination) -> some View {
        if let url = destination.url {
            Button {
                if !NSWorkspace.shared.open(url) { openError = true }
            } label: {
                Label(destination.label(lang), systemImage: "arrow.up.forward")
            }
            .buttonStyle(.bordered)
        }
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
            .help(ClaudeEnvironmentCopy.text(lang, en: "Troubleshooting", zh: "排查指南", ja: "掃除ガイド", ko: "정리 가이드"))

            Spacer()
        }
    }

    // MARK: - Agent

    private func openAgent(_ report: ClaudeEnvironmentReport) {
        AgentCoordinator.shared.draft = agentPrompt(report)
        AppNavigationRouter.shared.open(.aiAssistant)
    }

    private func agentPrompt(_ report: ClaudeEnvironmentReport) -> String {
        let prompt = ClaudeEnvironmentCopy.text(
            lang,
            en: "Interpret this Claude check without running commands or scanning again. HTTP status alone cannot verify model access. DNS geography alone cannot prove a leak.",
            zh: "请解读这份 Claude 体检摘要，优先给出可验证的建议。不要再次扫描或执行命令。官方域名的 HTTP 状态不能验证模型调用，跨地区 DNS 也不能单独证明泄漏。",
            ja: "再スキャンやコマンド実行はせずに結果を解説してください。HTTP 応答だけでモデル利用、DNS の地域だけで漏洩は判断できません。",
            ko: "명령 실행이나 재검사 없이 결과를 설명하세요. HTTP 상태만으로 모델 사용을, DNS 지역만으로 유출을 판단할 수 없습니다."
        )
        return prompt + "\n\n" + report.agentSummary()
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
                Text(ClaudeEnvironmentCopy.text(lang, en: "Troubleshooting", zh: "Claude 环境排查", ja: "Claude 環境の確認", ko: "Claude 환경 문제 해결"))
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

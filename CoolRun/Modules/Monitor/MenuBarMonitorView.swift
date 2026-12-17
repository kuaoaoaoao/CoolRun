import CoolRunCore
import SwiftUI
import Observation
import Combine

@MainActor
@Observable
final class PopoverPinState {
    var isPinned = false
}

struct MenuBarMonitorView: View {
    @State private var viewModel: SystemMonitorViewModel
    // 重启后回到上次使用的模块；若该模块已被隐藏则落到第一个可见模块
    @State private var viewMode: ViewMode = AppSettings.shared.initialViewMode
    @Bindable private var pinState: PopoverPinState
    private let onPinChange: (Bool) -> Void
    private let onOpenSettings: () -> Void
    /// 切换模块时通知宿主调整 popover 尺寸（各模块画布大小不同）。
    /// 现在同时传递测量后的实际内容尺寸，实现高度自适应。
    private let onViewModeChange: ((ViewMode, CGSize) -> Void)?
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.openSettings) private var openSettings
    @ObservedObject private var router = AppNavigationRouter.shared
    @ObservedObject private var settings = AppSettings.shared
    @ObservedObject private var progressStore = EnglishProgressStore.shared
    @State private var goldStore = GoldPriceStore.shared
    @State private var tradeStore = GoldTradeStore.shared
    @State private var classicHeight: CGFloat = 0
    @State private var calendarHeight: CGFloat = 0
    @State private var navigationHeight: CGFloat = 0

    private var showsClassicMonitor: Bool {
        viewMode == .monitor && settings.monitorLayout == .classic
    }

    private var panelContentSize: CGSize {
        let standard = viewMode.panelContentSize
        let contentHeight = viewMode == .calendar ? calendarHeight : (showsClassicMonitor ? classicHeight : 0)
        guard contentHeight > 0, navigationHeight > 0 else { return standard }
        return CGSize(width: standard.width, height: min(standard.height, contentHeight + navigationHeight + 6))
    }

    init(
        viewModel: SystemMonitorViewModel,
        pinState: PopoverPinState,
        onPinChange: @escaping (Bool) -> Void,
        onOpenSettings: @escaping () -> Void = {},
        onViewModeChange: ((ViewMode, CGSize) -> Void)? = nil
    ) {
        _viewModel = State(initialValue: viewModel)
        _pinState = Bindable(wrappedValue: pinState)
        self.onPinChange = onPinChange
        self.onOpenSettings = onOpenSettings
        self.onViewModeChange = onViewModeChange
    }

    var body: some View {
        VStack(spacing: 0) {
            VStack(spacing: 6) {
                navigationRail

                if Analytics.isConfigured && !settings.hasAnalyticsPreference {
                    analyticsChoice
                }
            }
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { navigationHeight = $0 }
            .padding(.bottom, 6)

            moduleContent
        }
        .frame(width: panelContentSize.width, height: panelContentSize.height, alignment: .top)
        .padding(ViewMode.panelOuterInset)
        .onChange(of: panelContentSize, initial: true) { _, size in
            onViewModeChange?(viewMode, size)
        }
        .onChange(of: viewMode) { _, newValue in
            settings.lastViewModeRaw = newValue.rawValue
            Analytics.capture(.viewTabSwitched, properties: ["tab": newValue.rawValue])
            // 新模块会重建 NSScrollView，等布局完成后重新应用浮层细滚动条
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) {
                NotificationCenter.default.post(name: .coolRunRefreshScrollerStyle, object: nil)
            }
        }
        // 当前模块在设置中被隐藏时，自动切到第一个可见模块
        .onChange(of: settings.visibleTabRaws) { _, _ in
            if !settings.isTabVisible(viewMode) {
                viewMode = settings.visibleViewModes.first ?? .monitor
            }
        }
        .onReceive(router.$request.compactMap { $0 }) { request in
            viewMode = request.mode
        }
        .background {
            if !showsClassicMonitor {
                Rectangle().fill(.ultraThinMaterial)
            }
        }
    }

    private var navigationRail: some View {
        ModuleNavigationRail(selection: $viewMode, todayAttention: todayAttention) {
            HStack(spacing: 2) {
                if settings.quickSearchEnabled {
                    toolbarButton("magnifyingglass", title: searchHelp) {
                        QuickSearchController.shared.show()
                    }
                }

                toolbarButton(pinState.isPinned ? "pin.fill" : "pin", title: pinHelp, isActive: pinState.isPinned) {
                    withAnimation(reduceMotion ? nil : .snappy(duration: 0.2)) {
                        pinState.isPinned.toggle()
                    }
                    onPinChange(pinState.isPinned)
                }

                toolbarButton("gearshape", title: LocalizedString.common("settings")) {
                    onOpenSettings()
                    openSettings()
                }
                .keyboardShortcut(",", modifiers: .command)
            }
        }
    }

    private var analyticsChoice: some View {
        VStack(alignment: .leading, spacing: 7) {
            Text(LocalizedString.settings("share_analytics"))
                .font(.system(size: 12, weight: .semibold))
            Text(LocalizedString.settings("analytics_choice_note"))
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 8) {
                Spacer(minLength: 0)
                Button(LocalizedString.settings("analytics_decline")) { settings.analyticsEnabled = false }
                Button(LocalizedString.settings("analytics_accept")) { settings.analyticsEnabled = true }
            }
            .controlSize(.small)
        }
        .padding(10)
        .appCardSurface(cornerRadius: 9, showsShadow: false)
    }

    private var moduleContent: some View {
        Group {
            switch viewMode {
            case .today:
                TodayOverviewView(snapshot: viewModel.snapshot)
            case .monitor:
                MonitorPanel(
                    snapshot: viewModel.snapshot,
                    cpuHistory: viewModel.cpuHistory,
                    memoryHistory: viewModel.memoryHistory,
                    downloadHistory: viewModel.downloadHistory,
                    uploadHistory: viewModel.uploadHistory,
                    cpuTempHistory: viewModel.cpuTempHistory,
                    gpuTempHistory: viewModel.gpuTempHistory,
                    onClassicHeightChange: { classicHeight = $0 }
                )
            case .gold:
                GoldAnalysisView()
            case .calendar:
                CalendarView(onContentHeightChange: { calendarHeight = $0 })
            case .english:
                EnglishLearningView()
            case .notes:
                NotesView()
            case .clipboard:
                ClipboardHistoryView()
            case .diagnostics:
                DiagnosticsView()
            case .aiAssistant:
                AIAssistantView()
            }
        }
        .id(viewMode)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .transition(.opacity.combined(with: .scale(scale: 0.985)))
    }

    private func toolbarButton(_ icon: String, title: String, isActive: Bool = false, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(isActive ? AppTheme.warning : AppTheme.textSecondary(colorScheme))
                .hitTarget(width: 26, height: 30)
                .background(isActive ? AppTheme.warning.opacity(0.14) : .clear, in: RoundedRectangle(cornerRadius: 7))
        }
        .buttonStyle(PressableButtonStyle(scale: 0.94, reduceMotion: reduceMotion))
        .help(title)
        .accessibilityLabel(title)
    }

    private var searchHelp: String {
        LocalizedString.l(settings.language, en: "Search CoolRun (⌥⌘K)", zh: "搜索 CoolRun（⌥⌘K）", ja: "CoolRun を検索（⌥⌘K）", ko: "CoolRun 검색 (⌥⌘K)")
    }

    private var pinHelp: String {
        LocalizedString.common(pinState.isPinned ? "unpin_popover" : "pin_popover")
    }

    private var todayAttention: TodaySeverity? {
        TodaySummaryBuilder.maximumSeverity(in: TodaySummaryBuilder.current(
            snapshot: viewModel.snapshot,
            settings: settings,
            progressStore: progressStore,
            goldStore: goldStore,
            tradeStore: tradeStore
        ))
    }
}

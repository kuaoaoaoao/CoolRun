import CoolRunCore
import SwiftUI
import Combine
import AppKit
import Observation

// MARK: - 视图模式

enum ViewMode: String, CaseIterable, Sendable {
    case today
    case monitor
    case gold
    case calendar
    case english
    case clipboard
    case notes
    case aiAssistant
    case diagnostics

    var icon: String {
        switch self {
        case .today: return "sun.max.fill"
        case .monitor: return "chart.bar.fill"
        case .gold: return "chart.line.uptrend.xyaxis"
        case .calendar: return "calendar"
        case .english: return "character.book.closed"
        case .notes: return "note.text"
        case .clipboard: return "doc.on.clipboard"
        case .diagnostics: return "stethoscope"
        case .aiAssistant: return "brain.head.profile"
        }
    }

    var displayName: String {
        switch self {
        case .today: return LocalizedString.l(AppSettings.shared.language, en: "Today", zh: "今天", ja: "今日", ko: "오늘")
        case .monitor: return LocalizedString.calendar("monitor")
        case .gold: return LocalizedString.goldPrice("gold_price")
        case .calendar: return LocalizedString.calendar("calendar")
        case .english: return LocalizedString.english("english")
        case .notes: return LocalizedString.l(AppSettings.shared.language, en: "Notes", zh: "备忘录", ja: "メモ", ko: "메모")
        case .clipboard: return LocalizedString.l(AppSettings.shared.language, en: "Clipboard", zh: "剪切板", ja: "クリップボード", ko: "클립보드")
        case .diagnostics: return LocalizedString.l(AppSettings.shared.language, en: "Diagnostics", zh: "诊断", ja: "診断", ko: "진단")
        case .aiAssistant: return LocalizedString.l(AppSettings.shared.language, en: "AI", zh: "AI", ja: "AI", ko: "AI")
        }
    }

    var keyboardShortcut: KeyEquivalent {
        switch self {
        case .today: return "0"
        case .monitor: return "1"
        case .gold: return "2"
        case .calendar: return "3"
        case .english: return "4"
        case .clipboard: return "5"
        case .notes: return "6"
        case .aiAssistant: return "7"
        case .diagnostics: return "8"
        }
    }

    /// 面板外边距，需与 `MenuBarMonitorView` 的 `.padding(panelOuterInset)` 保持一致。
    static let panelOuterInset: CGFloat = 8

    /// 所有模块共用的面板宽度（不含外边距）。
    /// 宽度在全模块间保持一致，切换标签时窗口不会左右跳动。
    static let panelContentWidth: CGFloat = 344

    /// 面板的默认高度与自适应模块的高度上限（不含外边距）。
    static let panelContentHeight: CGFloat = 520

    /// 各模块在菜单栏面板中的内容尺寸（不含外边距）。
    var panelContentSize: CGSize {
        CGSize(width: Self.panelContentWidth, height: Self.panelContentHeight)
    }

    /// `NSPopover.contentSize` 需要的总尺寸（内容 + 两侧外边距）。
    var panelSize: CGSize {
        CGSize(
            width: panelContentSize.width + Self.panelOuterInset * 2,
            height: panelContentSize.height + Self.panelOuterInset * 2
        )
    }

    /// 默认在导航栏显示的模块，其余模块需在设置中手动开启。
    static let defaultVisible: Set<ViewMode> = [.monitor, .gold, .notes, .clipboard]

    /// 可见模块集合的结构版本。**新增模块时 +1**，并在 `modulesAdded(after:)` 里登记。
    /// 老用户机器上已存过 `visible_tabs`，不做迁移的话新模块永远不会出现。
    static let visibleTabsSchemaVersion = 2

    /// 某个结构版本之后新增的模块，用于升级时并入老用户的可见集合。
    static func modulesAdded(after schema: Int) -> [ViewMode] {
        if schema < 2 { return [.aiAssistant] }
        return []
    }
}

struct ContentView: View {
    @State private var viewModel = SystemMonitorViewModel()
    // 重启后回到上次使用的模块；若该模块已被隐藏则落到第一个可见模块
    @State private var viewMode: ViewMode = AppSettings.shared.initialViewMode
    @Environment(\.colorScheme) private var colorScheme
    @ObservedObject private var router = AppNavigationRouter.shared
    @ObservedObject private var settings = AppSettings.shared
    @ObservedObject private var progressStore = EnglishProgressStore.shared
    @State private var goldStore = GoldPriceStore.shared
    @State private var tradeStore = GoldTradeStore.shared

    var body: some View {
        VStack(spacing: 0) {
            ModuleNavigationRail(selection: $viewMode, todayAttention: todayAttention)
                .padding(.bottom, 8)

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
                        gpuTempHistory: viewModel.gpuTempHistory
                    )
                case .gold:
                    GoldAnalysisView()
                case .calendar:
                    CalendarView()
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
            .transition(.opacity.combined(with: .scale(scale: 0.985)))
        }
        .padding(8)
        .background(AppTheme.canvas(colorScheme))
        .onAppear { viewModel.start() }
        .onReceive(router.$request.compactMap { $0 }) { request in
            viewMode = request.mode
        }
        .onDisappear { viewModel.stop() }
        .onChange(of: viewMode) { _, newValue in
            AppSettings.shared.lastViewModeRaw = newValue.rawValue
            Analytics.capture(.viewTabSwitched, properties: ["tab": newValue.rawValue])
            // 切换模块后滚动视图会重建，重新应用浮层细滚动条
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

// MARK: - 全局模块导航

struct ModuleNavigationRail<Trailing: View>: View {
    @Binding var selection: ViewMode
    @ViewBuilder let trailing: Trailing
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ObservedObject private var settings = AppSettings.shared
    @State private var hoveredMode: ViewMode?
    var todayAttention: TodaySeverity?

    init(
        selection: Binding<ViewMode>,
        todayAttention: TodaySeverity? = nil,
        @ViewBuilder trailing: () -> Trailing
    ) {
        _selection = selection
        self.todayAttention = todayAttention
        self.trailing = trailing()
    }

    private var hiddenModes: [ViewMode] {
        ViewMode.allCases.filter { !settings.isTabVisible($0) }
    }

    private var moreModulesTitle: String {
        LocalizedString.l(settings.language, en: "More modules", zh: "更多模块", ja: "その他のモジュール", ko: "더 많은 모듈")
    }

    var body: some View {
        HStack(spacing: 3) {
            ViewThatFits(in: .horizontal) {
                moduleTabs(showIcons: true)
                    .fixedSize(horizontal: true, vertical: false)
                moduleTabs(showIcons: false, showSelectionIcon: true)
                    .fixedSize(horizontal: true, vertical: false)
                moduleTabs(showIcons: false)
                    .fixedSize(horizontal: true, vertical: false)
                scrollingTabs
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            if !hiddenModes.isEmpty {
                moreModulesMenu
            }

            trailing
                .fixedSize(horizontal: true, vertical: false)
        }
        .padding(.vertical, 3)
        .padding(.horizontal, 3)
        .animation(reduceMotion ? nil : .easeOut(duration: 0.12), value: hoveredMode)
    }

    private var scrollingTabs: some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal) {
                moduleTabs(showIcons: false)
            }
            .frame(height: 29)
            .onChange(of: selection, initial: true) { _, mode in
                proxy.scrollTo(mode)
            }
        }
    }

    private func moduleTabs(showIcons: Bool, showSelectionIcon: Bool = false) -> some View {
        HStack(spacing: 2) {
            ForEach(settings.visibleViewModes, id: \.self) { mode in
                moduleButton(mode, showIcon: showIcons || (showSelectionIcon && mode == selection))
                    .id(mode)
            }
        }
    }

    private func moduleButton(_ mode: ViewMode, showIcon: Bool) -> some View {
        let isSelected = selection == mode
        let shortcut = "⌘\(mode.keyboardShortcut.character)"
        return Button {
            select(mode)
        } label: {
            HStack(spacing: 3) {
                if showIcon {
                    Image(systemName: mode.icon)
                        .font(.system(size: 11, weight: .semibold))
                }

                Text(mode.displayName)
                    .font(.system(size: 11, weight: .medium))
                    .lineLimit(1)
                    .minimumScaleFactor(0.9)
            }
            .overlay(alignment: .topTrailing) {
                if mode == .today, let todayAttention, todayAttention >= .warning {
                    Circle()
                        .fill(todayAttention.color)
                        .frame(width: 5, height: 5)
                        .offset(x: 4, y: -2)
                        .allowsHitTesting(false)
                }
            }
            .foregroundStyle(isSelected ? AppTheme.accent : AppTheme.textSecondary(colorScheme))
            .padding(.horizontal, showIcon ? 4 : 2)
            .frame(minWidth: showIcon ? 44 : 30, minHeight: 29)
            .background {
                RoundedRectangle(cornerRadius: 6)
                    .fill(isSelected ? AppTheme.selectionSurface(colorScheme) : AppTheme.accent.opacity(hoveredMode == mode ? 0.07 : 0))
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(PressableButtonStyle(scale: 0.96, reduceMotion: reduceMotion))
        .keyboardShortcut(mode.keyboardShortcut, modifiers: .command)
        .help("\(mode.displayName) (\(shortcut))")
        .accessibilityLabel(mode.displayName)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .onHover { isHovering in
            if isHovering {
                hoveredMode = mode
            } else if hoveredMode == mode {
                hoveredMode = nil
            }
        }
    }

    private var moreModulesMenu: some View {
        let isSelected = !settings.isTabVisible(selection)
        return Menu {
            ForEach(hiddenModes, id: \.self) { mode in
                Button {
                    select(mode)
                } label: {
                    Label(mode.displayName, systemImage: selection == mode ? "checkmark" : mode.icon)
                }
            }
        } label: {
            Image(systemName: "ellipsis")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(isSelected ? AppTheme.accent : AppTheme.textSecondary(colorScheme))
                .hitTarget(width: 27, height: 30)
                .background(isSelected ? AppTheme.selectionSurface(colorScheme) : .clear, in: RoundedRectangle(cornerRadius: 7))
        }
        .menuStyle(.borderlessButton)
        .menuIndicator(.hidden)
        .menuOrder(.fixed)
        .fixedSize()
        .help(moreModulesTitle)
        .accessibilityLabel(moreModulesTitle)
        .accessibilityValue(isSelected ? selection.displayName : "")
    }

    private func select(_ mode: ViewMode) {
        guard selection != mode else { return }
        withAnimation(reduceMotion ? nil : .easeOut(duration: 0.16)) {
            selection = mode
        }
    }
}

extension ModuleNavigationRail where Trailing == EmptyView {
    init(selection: Binding<ViewMode>, todayAttention: TodaySeverity? = nil) {
        self.init(selection: selection, todayAttention: todayAttention) { EmptyView() }
    }
}


struct ContentView_Previews: PreviewProvider {
    static var previews: some View {
        ContentView()
            .frame(width: ViewMode.monitor.panelSize.width, height: 360)
    }
}

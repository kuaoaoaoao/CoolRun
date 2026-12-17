import CoolRunCore
#if os(macOS)
import AppKit
import Carbon
import Observation
import SwiftUI
import os.log

private let logger = Logger(subsystem: "com.coolrun.search", category: "quickSearch")

// MARK: - 状态

/// 搜索面板的状态。视图只负责画，选中/执行都在这里。
@MainActor
@Observable
final class QuickSearchModel {
    var query = "" {
        didSet { recompute() }
    }

    var category: QuickSearchCategory? {
        didSet {
            if oldValue != category { recompute() }
        }
    }

    private(set) var results: [QuickSearchItem] = []
    private(set) var selection = 0
    private(set) var focusTrigger = 0

    @ObservationIgnored private var allItems: [QuickSearchItem] = []

    /// 面板打开时重建索引：数据变了（新笔记、新剪贴）下次打开就能搜到。
    func reload() {
        allItems = QuickSearchIndex.build()
        category = nil
        query = ""
        focusTrigger &+= 1
    }

    private func recompute() {
        results = QuickSearchIndex.rank(allItems, query: query, category: category)
        selection = 0
    }

    func move(by delta: Int) {
        guard !results.isEmpty else { return }
        let next = selection + delta
        selection = min(results.count - 1, max(0, next))
    }

    func select(_ index: Int) {
        guard results.indices.contains(index) else { return }
        selection = index
    }

    var selectedItem: QuickSearchItem? {
        results.indices.contains(selection) ? results[selection] : nil
    }

    /// 执行结果。返回后调用方负责把面板关掉。
    func perform(_ item: QuickSearchItem, pasteIfPossible: Bool = true) {
        switch item.action {
        case .openModule(let mode):
            AppNavigationRouter.shared.open(mode)

        case .openNote(let id):
            NotesStore.shared.pendingOpenNoteID = id
            AppNavigationRouter.shared.open(.notes)

        case .copyText(let text):
            if pasteIfPossible {
                ClipboardQuickPasteController.pasteTextToActiveApp(text)
            } else {
                let pasteboard = NSPasteboard.general
                pasteboard.clearContents()
                pasteboard.setString(text, forType: .string)
                NSHapticFeedbackManager.defaultPerformer.perform(.generic, performanceTime: .default)
            }

        case .copyClipboardEntry(let id):
            if pasteIfPossible {
                ClipboardQuickPasteController.pasteClipboardEntry(id: id)
            } else if ClipboardHistoryStore.shared.copyToPasteboard(id: id) {
                NSHapticFeedbackManager.defaultPerformer.perform(.generic, performanceTime: .default)
            }

        case .runRecipe(let id):
            guard let recipe = AgentRecipeStore.shared.recipe(id: id) else { return }
            AppNavigationRouter.shared.open(.aiAssistant)
            if recipe.needsInput {
                // 需要用户补一句话的场景卡：只把提示词填进输入框，别替他按回车。
                AgentCoordinator.shared.draft = recipe.prompt + " "
            } else {
                AgentCoordinator.shared.send(recipe.prompt)
            }

        case .runTool(let name):
            AppNavigationRouter.shared.open(.aiAssistant)
            AgentCoordinator.shared.runToolDirectly(name: name, arguments: .object([:]))
        }
    }
}

// MARK: - 窗口

/// 无边框但要能输入，所以自己声明 `canBecomeKey`。
final class QuickSearchPanel: NSPanel {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }
}

// MARK: - 控制器

@MainActor
final class QuickSearchController {
    static let shared = QuickSearchController()

    private(set) var isVisible = false
    /// 面板是不是当前接收键盘的窗口（调试和自动化检查用）。
    var isKey: Bool { panel?.isKeyWindow ?? false }

    @ObservationIgnored private var panel: QuickSearchPanel?
    @ObservationIgnored private var keyMonitor: Any?
    @ObservationIgnored private var resignObserver: NSObjectProtocol?
    @ObservationIgnored private var hotKeyRef: EventHotKeyRef?
    @ObservationIgnored private var handlerInstalled = false

    let model = QuickSearchModel()

    private enum EventID {
        static let signature: FourCharCode = {
            let scalars = Array("CQSR".unicodeScalars)
            return FourCharCode(scalars[0].value) << 24
                | FourCharCode(scalars[1].value) << 16
                | FourCharCode(scalars[2].value) << 8
                | FourCharCode(scalars[3].value)
        }()
        static let hotKey: UInt32 = 1
    }

    static let panelSize = NSSize(width: 432, height: 380)

    private init() {}

    // MARK: 热键

    func start() {
        guard AppSettings.shared.quickSearchEnabled else {
            stop()
            return
        }
        registerHotKey()
    }

    /// 关掉统一搜索：注销热键、收起面板。设置里关开关时调用。
    func stop() {
        if let hotKeyRef {
            UnregisterEventHotKey(hotKeyRef)
            self.hotKeyRef = nil
        }
        hide()
    }

    private func registerHotKey() {
        var ref: EventHotKeyRef?
        let status = RegisterEventHotKey(
            UInt32(kVK_ANSI_K),
            UInt32(cmdKey | optionKey),
            EventHotKeyID(signature: EventID.signature, id: EventID.hotKey),
            GetApplicationEventTarget(),
            0,
            &ref
        )
        guard status == noErr, let ref else {
            logger.info("quick search hotkey unavailable: \(status, privacy: .public)")
            return
        }
        hotKeyRef = ref
        installHandlerIfNeeded()
    }

    private func installHandlerIfNeeded() {
        guard !handlerInstalled else { return }
        var spec = EventTypeSpec(
            eventClass: OSType(kEventClassKeyboard),
            eventKind: UInt32(kEventHotKeyPressed)
        )
        let handler: EventHandlerUPP = { _, event, _ in
            var hotKeyID = EventHotKeyID()
            let status = GetEventParameter(
                event,
                EventParamName(kEventParamDirectObject),
                EventParamType(typeEventHotKeyID),
                nil,
                MemoryLayout<EventHotKeyID>.size,
                nil,
                &hotKeyID
            )
            guard status == noErr,
                  hotKeyID.signature == EventID.signature,
                  hotKeyID.id == EventID.hotKey
            else {
                return noErr
            }
            Task { @MainActor in
                QuickSearchController.shared.toggle()
            }
            return noErr
        }
        InstallEventHandler(GetApplicationEventTarget(), handler, 1, &spec, nil, nil)
        handlerInstalled = true
    }

    // MARK: 显示

    func toggle() {
        isVisible ? hide() : show()
    }

    func show() {
        model.reload()

        let panel = panel ?? makePanel()
        self.panel = panel

        if let screen = NSScreen.main {
            let frame = screen.visibleFrame
            let origin = NSPoint(
                x: frame.midX - Self.panelSize.width / 2,
                y: frame.maxY - Self.panelSize.height - 120
            )
            panel.setFrame(NSRect(origin: origin, size: Self.panelSize), display: false)
        }

        panel.makeKeyAndOrderFront(nil)
        isVisible = true
        installKeyMonitor()
    }

    func hide() {
        panel?.orderOut(nil)
        isVisible = false
        removeKeyMonitor()
    }

    private func makePanel() -> QuickSearchPanel {
        let panel = QuickSearchPanel(
            contentRect: NSRect(origin: .zero, size: Self.panelSize),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        panel.level = .floating
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.isMovableByWindowBackground = true
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        panel.contentView = NSHostingView(rootView: QuickSearchView(model: model, controller: self))

        resignObserver = NotificationCenter.default.addObserver(
            forName: NSWindow.didResignKeyNotification,
            object: panel,
            queue: .main
        ) { _ in
            MainActor.assumeIsolated {
                QuickSearchController.shared.hide()
            }
        }

        return panel
    }

    // MARK: 键盘

    private func installKeyMonitor() {
        guard keyMonitor == nil else { return }
        keyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            var swallow = false
            MainActor.assumeIsolated {
                swallow = QuickSearchController.shared.handle(event)
            }
            return swallow ? nil : event
        }
    }

    private func removeKeyMonitor() {
        if let keyMonitor {
            NSEvent.removeMonitor(keyMonitor)
        }
        keyMonitor = nil
    }

    /// 上下键选、回车执行、esc 关。文本框自己会用左右键，别抢。
    private func handle(_ event: NSEvent) -> Bool {
        guard let panel, panel.isKeyWindow else { return false }
        // 输入法候选词也用方向键和回车，组合期间交给文本编辑器。
        if let editor = panel.firstResponder as? NSTextView, editor.hasMarkedText() { return false }
        switch Int(event.keyCode) {
        case 53:  // esc
            hide()
            return true
        case 125:  // ↓
            model.move(by: 1)
            return true
        case 126:  // ↑
            model.move(by: -1)
            return true
        case 36, 76:  // return / enter
            if let item = model.selectedItem {
                let copyOnly = event.modifierFlags.contains(.command)
                hide()
                model.perform(item, pasteIfPossible: !copyOnly)
            }
            return true
        default:
            return false
        }
    }
}

// MARK: - 视图

struct QuickSearchView: View {
    @Bindable var model: QuickSearchModel
    let controller: QuickSearchController

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @FocusState private var fieldFocused: Bool
    @ObservedObject private var appSettings = AppSettings.shared

    private var lang: AppLanguage { appSettings.language }

    var body: some View {
        VStack(spacing: 0) {
            VStack(spacing: 0) {
                searchRow
                categoryFilters
            }
            .background(Color.primary.opacity(colorScheme == .dark ? 0.04 : 0.025))

            Rectangle()
                .fill(AppTheme.stroke(colorScheme))
                .frame(height: 1)

            if model.results.isEmpty {
                emptyState
            } else {
                ScrollViewReader { proxy in
                    ScrollView(.vertical) {
                        LazyVStack(spacing: 1) {
                            ForEach(Array(model.results.enumerated()), id: \.element.id) { index, item in
                                Button {
                                    controller.hide()
                                    model.perform(item)
                                } label: {
                                    row(item, isSelected: index == model.selection)
                                }
                                .buttonStyle(.plain)
                                .onHover { isHovering in
                                    if isHovering { model.select(index) }
                                }
                                .accessibilityAddTraits(index == model.selection ? .isSelected : [])
                                .id(item.id)
                            }
                        }
                        .padding(.vertical, 4)
                    }
                    .onChange(of: model.selectedItem?.id) { _, id in
                        if let id {
                            withAnimation(reduceMotion ? nil : .easeOut(duration: 0.12)) {
                                proxy.scrollTo(id)
                            }
                        }
                    }
                }
            }

            footer
        }
        .frame(width: QuickSearchController.panelSize.width, height: QuickSearchController.panelSize.height)
        .background(.regularMaterial)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(AppTheme.stroke(colorScheme), lineWidth: 1)
                .allowsHitTesting(false)
        )
        .onAppear { fieldFocused = true }
        .onChange(of: model.focusTrigger) { _, _ in fieldFocused = true }
    }

    private var searchRow: some View {
        HStack(spacing: 9) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(.secondary)

            TextField(
                LocalizedString.l(
                    lang,
                    en: "Search CoolRun",
                    zh: "搜索 CoolRun",
                    ja: "CoolRun を検索",
                    ko: "CoolRun 검색"
                ),
                text: $model.query
            )
            .textFieldStyle(.plain)
            .font(.system(size: 15))
            .focused($fieldFocused)
            .onSubmit {
                if let item = model.selectedItem {
                    controller.hide()
                    model.perform(item)
                }
            }

            if !model.query.isEmpty {
                Button {
                    model.query = ""
                    fieldFocused = true
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(.secondary)
                        .hitTarget(width: 24, height: 24)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(LocalizedString.l(lang, en: "Clear search", zh: "清除搜索", ja: "検索をクリア", ko: "검색 지우기"))
            }
        }
        .frame(minHeight: 24)
        .padding(.horizontal, 13)
        .padding(.vertical, 7)
    }

    private var categoryFilters: some View {
        HStack(spacing: 4) {
            filterButton(nil, title: LocalizedString.l(lang, en: "All", zh: "全部", ja: "すべて", ko: "전체"))
            ForEach(QuickSearchCategory.allCases, id: \.self) { category in
                filterButton(category, title: category.title(lang))
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 12)
        .padding(.bottom, 6)
    }

    private func filterButton(_ category: QuickSearchCategory?, title: String) -> some View {
        let isSelected = model.category == category
        return Button {
            model.category = category
            fieldFocused = true
        } label: {
            Text(title)
                .font(.system(size: 11, weight: isSelected ? .semibold : .medium))
                .foregroundStyle(isSelected ? Color.primary : Color.secondary)
                .padding(.horizontal, 8)
                .frame(minHeight: 26)
                .background(
                    isSelected ? AppTheme.selectionSurface(colorScheme) : Color.clear,
                    in: RoundedRectangle(cornerRadius: 6)
                )
                .contentShape(Rectangle())
        }
        .buttonStyle(PressableButtonStyle(scale: 0.97, reduceMotion: reduceMotion))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private func row(_ item: QuickSearchItem, isSelected: Bool) -> some View {
        HStack(spacing: 10) {
            Image(systemName: item.symbol)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(isSelected ? Color.accentColor : Color.secondary)
                .frame(width: 25, height: 25)
                .background(
                    RoundedRectangle(cornerRadius: 5, style: .continuous)
                        .fill(isSelected ? AppTheme.selectionSurface(colorScheme) : AppTheme.elevatedSurface(colorScheme))
                )

            VStack(alignment: .leading, spacing: 1) {
                Text(item.title)
                    .font(.system(size: 13, weight: .medium))
                    .lineLimit(1)
                if !item.detail.isEmpty {
                    Text(item.detail)
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }

            Spacer(minLength: 8)

            if !item.hint.isEmpty {
                Text(item.hint)
                    .font(.system(size: 10, design: .monospaced))
                    .foregroundStyle(.secondary)
            }

            if model.category == nil {
                Text(item.category.title(lang))
                    .font(.system(size: 10))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .fixedSize()
            }
        }
        .foregroundStyle(.primary)
        .padding(.horizontal, 10)
        .frame(minHeight: item.detail.isEmpty ? 30 : 39)
        .background(
            RoundedRectangle(cornerRadius: 7, style: .continuous)
                .fill(isSelected ? AppTheme.selectionSurface(colorScheme) : Color.clear)
        )
        .contentShape(Rectangle())
        .padding(.horizontal, 6)
    }

    private var emptyState: some View {
        VStack(spacing: 7) {
            Spacer()
            Image(systemName: "magnifyingglass")
                .font(.system(size: 22, weight: .light))
                .foregroundStyle(.tertiary)
            Text(LocalizedString.l(
                lang,
                en: "Nothing matches",
                zh: "没找到相关的东西",
                ja: "見つかりません",
                ko: "결과 없음"
            ))
            .font(.system(size: 11.5))
            .foregroundStyle(.secondary)
            Spacer()
        }
        .frame(maxWidth: .infinity)
    }

    private var footer: some View {
        HStack(spacing: 10) {
            if let item = model.selectedItem {
                keyHint("↑↓", LocalizedString.l(lang, en: "Choose", zh: "选择", ja: "選択", ko: "선택"))
                keyHint("⏎", actionTitle(for: item))
            }
            keyHint("esc", LocalizedString.l(lang, en: "close", zh: "关闭", ja: "閉じる", ko: "닫기"))
            Spacer()
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 6)
        .background(AppTheme.chromeSurface(colorScheme))
        .overlay(alignment: .top) {
            Rectangle().fill(AppTheme.stroke(colorScheme)).frame(height: 1)
        }
    }

    private func actionTitle(for item: QuickSearchItem) -> String {
        switch item.action {
        case .openModule, .openNote:
            LocalizedString.l(lang, en: "Open", zh: "打开", ja: "開く", ko: "열기")
        case .copyText, .copyClipboardEntry:
            LocalizedString.l(lang, en: "Copy", zh: "复制", ja: "コピー", ko: "복사")
        case .runRecipe:
            LocalizedString.l(lang, en: "Use action", zh: "使用动作", ja: "アクションを使う", ko: "액션 사용")
        case .runTool:
            LocalizedString.l(lang, en: "Run", zh: "执行", ja: "実行", ko: "실행")
        }
    }

    private func keyHint(_ key: String, _ label: String) -> some View {
        HStack(spacing: 3) {
            Text(key)
                .font(.system(size: 9, weight: .semibold))
                .padding(.horizontal, 4)
                .padding(.vertical, 1)
                .background(
                    RoundedRectangle(cornerRadius: 3, style: .continuous)
                        .fill(Color.primary.opacity(0.07))
                )
            Text(label)
                .font(.system(size: 9))
                .foregroundStyle(.secondary)
        }
    }
}
#endif

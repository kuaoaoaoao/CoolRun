import CoolRunCore
import AVFoundation
import SwiftUI
import UserNotifications

// MARK: - 设置窗口

struct SettingsView: View {
    static let contentSize = CGSize(width: 660, height: 500)

    @Environment(\.openURL) var openURL
    @Environment(\.colorScheme) var colorScheme
    @Environment(\.accessibilityReduceMotion) var reduceMotion
    @ObservedObject var settings = AppSettings.shared
    @ObservedObject var textbookStore = EnglishTextbookStore.shared
    @ObservedObject var launchAtLogin = LaunchAtLoginManager.shared
    @ObservedObject var reminderCenter = LocalReminderCenter.shared
    @State var selectedCategory: SettingsCategory = .general
    // 系统通知权限被拒时在到价提醒开关下提示，避免用户以为开了就能收到
    @State var notificationPermissionDenied = false
    @AppStorage(ClipboardQuickPasteController.enabledDefaultsKey) var quickPasteEnabled = false
    @AppStorage("pet.enabled") var petEnabled = true
    @State var quickPasteAccessibilityGranted = AXIsProcessTrusted()

    var body: some View {
        HStack(spacing: 0) {
            settingsSidebar

            Rectangle()
                .fill(AppTheme.stroke(colorScheme))
                .frame(width: 1)

            GeometryReader { pane in
                VStack(spacing: 0) {
                    contentHeader

                    Divider()

                    ScrollView(.vertical) {
                        categoryContent
                            .frame(minWidth: 0, maxWidth: .infinity, alignment: .topLeading)
                            .padding(.horizontal, 20)
                            .padding(.vertical, 18)
                            .frame(width: pane.size.width, alignment: .topLeading)
                    }
                    .id(selectedCategory)
                }
                .clipped()
            }
            .onAppear { trackCategory() }
            .onChange(of: selectedCategory) { _, _ in trackCategory() }
        }
        .frame(width: Self.contentSize.width, height: Self.contentSize.height)
        .background(AppTheme.canvas(colorScheme))
        .navigationTitle(Text(verbatim: LocalizedString.settings("window_title", lang: settings.language)))
    }

    @ViewBuilder private var categoryContent: some View {
        switch selectedCategory {
        case .general: generalContent
        case .monitors: monitorsContent
        case .reminders: remindersContent
        case .menubar: menubarContent
        case .english: englishContent
        case .ai: aiContent
        case .plugins: pluginsContent
        case .data: dataContent
        case .about: aboutContent
        }
    }

    private func trackCategory() {
        Analytics.capture(.settingsCategoryOpened, properties: ["tab": selectedCategory.rawValue])
    }

    // MARK: - Sidebar

    private var settingsSidebar: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 9) {
                Image(nsImage: NSApp.applicationIconImage)
                    .resizable()
                    .frame(width: 30, height: 30)
                    .clipShape(RoundedRectangle(cornerRadius: 8))
                    .accessibilityHidden(true)

                Text("CoolRun")
                    .font(.system(size: 15, weight: .semibold))
            }
            .padding(.horizontal, 5)

            ScrollView(.vertical) {
                sidebarGroups
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 14)
        .frame(width: 158)
        .frame(maxHeight: .infinity, alignment: .topLeading)
        .background(.ultraThinMaterial)
    }

    private var sidebarGroups: some View {
        VStack(alignment: .leading, spacing: 12) {
            sidebarGroup(
                LocalizedString.l(settings.language, en: "App", zh: "应用", ja: "アプリ", ko: "앱"),
                categories: [.general, .menubar, .reminders]
            )
            sidebarGroup(
                LocalizedString.l(settings.language, en: "Features", zh: "功能", ja: "機能", ko: "기능"),
                categories: [.monitors, .english, .ai, .plugins]
            )
            sidebarGroup(
                LocalizedString.l(settings.language, en: "Manage", zh: "管理", ja: "管理", ko: "관리"),
                categories: [.data, .about]
            )
        }
    }

    private func sidebarGroup(_ title: String, categories: [SettingsCategory]) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.caption.weight(.medium))
                .foregroundStyle(AppTheme.textSecondary(colorScheme))
                .padding(.horizontal, 9)
                .accessibilityAddTraits(.isHeader)

            ForEach(categories) { category in
                let isSelected = selectedCategory == category
                Button {
                    selectedCategory = category
                } label: {
                    HStack(spacing: 7) {
                        Image(systemName: category.icon)
                            .font(.system(size: 13, weight: .medium))
                            .foregroundStyle(isSelected ? AppTheme.accent : AppTheme.textSecondary(colorScheme))
                            .frame(width: 19)
                        Text(category.displayName(lang: settings.language))
                            .font(.system(size: 13, weight: isSelected ? .semibold : .regular))
                            .fixedSize(horizontal: false, vertical: true)
                        Spacer(minLength: 0)
                    }
                    .padding(.horizontal, 7)
                    .padding(.vertical, 5)
                    .frame(minHeight: 29)
                    .background(isSelected ? AppTheme.selectionSurface(colorScheme) : .clear, in: RoundedRectangle(cornerRadius: 7))
                    .contentShape(Rectangle())
                }
                .buttonStyle(PressableButtonStyle(scale: 1, reduceMotion: reduceMotion))
                .accessibilityLabel(category.displayName(lang: settings.language))
                .accessibilityAddTraits(isSelected ? .isSelected : [])
            }
        }
    }

    private var contentHeader: some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(selectedCategory.displayName(lang: settings.language))
                .font(.system(size: 20, weight: .semibold))
                .tracking(-0.5)
                .accessibilityAddTraits(.isHeader)

            Text(selectedCategory.subtitle(lang: settings.language))
                .font(.system(size: 13))
                .foregroundStyle(AppTheme.textSecondary(colorScheme))
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 20)
        .padding(.vertical, 13)
        .background(AppTheme.chromeSurface(colorScheme))
    }
}

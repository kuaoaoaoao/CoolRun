import CoolRunCore
import SwiftUI

// MARK: - 数据与关于

extension SettingsView {
    var dataContent: some View {
        VStack(spacing: 16) {
            // 数据备份与迁移
            DataBackupCard()

            // 应用更新检查
            UpdateCheckCard()

            // 节假日数据更新
            HolidayUpdateCard()
        }
    }

    // MARK: - 关于内容

    var aboutContent: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 12) {
                Image(nsImage: NSApp.applicationIconImage)
                    .resizable()
                    .frame(width: 38, height: 38)
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                    .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: 3) {
                    HStack(alignment: .firstTextBaseline, spacing: 7) {
                        Text("CoolRun")
                            .font(.system(size: 20, weight: .semibold))
                        Text(AppVersion.current.displayText)
                            .font(.subheadline.monospacedDigit())
                            .foregroundStyle(.secondary)
                            .textSelection(.enabled)
                            .accessibilityLabel("\(LocalizedString.settings("version")) \(AppVersion.current.displayText)")
                    }

                    Text(LocalizedString.settings("supported_macos"))
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .layoutPriority(1)

                Spacer(minLength: 8)

                CheckForUpdatesButton(title: LocalizedString.settings("check_update"))
            }
            .padding(14)
            .appCardSurface(cornerRadius: 12, showsShadow: false)

            VStack(spacing: 0) {
                LinkRow(
                    icon: "globe",
                    label: LocalizedString.settings("project_home"),
                    url: AppLinks.repository
                )
                Divider().padding(.horizontal, 14)
                LinkRow(
                    icon: "clock.arrow.circlepath",
                    label: LocalizedString.settings("release_history"),
                    url: AppLinks.releases
                )
                Divider().padding(.horizontal, 14)
                LinkRow(
                    icon: "hand.raised.fill",
                    label: LocalizedString.settings("privacy_policy"),
                    url: AppLinks.privacy
                )
                Divider().padding(.horizontal, 14)
                LinkRow(
                    icon: "ladybug.fill",
                    label: LocalizedString.settings("report_issue"),
                    url: AppLinks.issues
                )
                Divider().padding(.horizontal, 14)
                LinkRow(
                    icon: "envelope.fill",
                    label: LocalizedString.settings("email_feedback"),
                    url: AppLinks.feedback,
                    detail: AppLinks.feedbackEmail
                )
            }
            .appCardSurface(cornerRadius: 12, showsShadow: false)

            Text("\(LocalizedString.settings("author")) · kuaoaoaoao")
                .font(.caption)
                .foregroundStyle(.secondary)
                .padding(.horizontal, 14)
        }
    }
}

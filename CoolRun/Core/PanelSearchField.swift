import CoolRunCore
import SwiftUI

struct PanelSearchField: View {
    @Binding var text: String
    let placeholder: String
    let language: AppLanguage

    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        HStack(spacing: 7) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(AppTheme.textSecondary(colorScheme))
                .accessibilityHidden(true)

            AppKitTextField(text: $text, placeholder: placeholder, font: .systemFont(ofSize: 12), showsBezel: false)
                .frame(height: 24)

            if !text.isEmpty {
                Button {
                    text = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(AppTheme.textSecondary(colorScheme))
                        .hitTarget(width: 24, height: 24)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(LocalizedString.l(language, en: "Clear search", zh: "清除搜索", ja: "検索をクリア", ko: "검색 지우기"))
            }
        }
        .padding(.horizontal, 9)
        .padding(.vertical, 4)
        .appCardSurface(cornerRadius: 8, showsShadow: false)
    }
}

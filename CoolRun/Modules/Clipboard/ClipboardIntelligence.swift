import Foundation
import CoolRunCore

/// 剪贴内容分类逻辑位于 `CoolRunCore.ClipClassifier` / `ClipKind`。
/// 这里只保留 App 层的本地化展示文案，供 macOS / iOS / watchOS 共享同一套分类结果。
extension ClipKind {
    nonisolated func title(_ language: AppLanguage) -> String {
        switch self {
        case .link:
            return LocalizedString.l(language, en: "Links", zh: "链接", ja: "リンク", ko: "링크")
        case .command:
            return LocalizedString.l(language, en: "Commands", zh: "命令", ja: "コマンド", ko: "명령")
        case .code:
            return LocalizedString.l(language, en: "Code", zh: "代码", ja: "コード", ko: "コード")
        case .number:
            return LocalizedString.l(language, en: "Numbers", zh: "数字", ja: "数値", ko: "숫자")
        case .long:
            return LocalizedString.l(language, en: "Long text", zh: "长文", ja: "長文", ko: "장문")
        case .image:
            return LocalizedString.l(language, en: "Images", zh: "图片", ja: "画像", ko: "이미지")
        case .files:
            return LocalizedString.l(language, en: "Files", zh: "文件", ja: "ファイル", ko: "파일")
        case .text:
            return LocalizedString.l(language, en: "Text", zh: "普通文字", ja: "テキスト", ko: "텍스트")
        }
    }
}

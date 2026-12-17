import CoolRunCore
import SwiftUI
import UIKit

struct IOSClipboardView: View {
    @EnvironmentObject private var settings: IOSSettings
    @State private var store = IOSClipboardStore.shared
    @Environment(\.colorScheme) private var colorScheme

    private var lang: AppLanguage { settings.language }

    var body: some View {
        ScrollView {
            VStack(spacing: 12) {
                actionCard
                if let error = store.errorMessage {
                    Text(error)
                        .font(.caption)
                        .foregroundStyle(.red)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                if store.entries.isEmpty {
                    ContentUnavailableView(
                        lang.t("No clipboard items", "还没有剪切板记录", "クリップボード履歴なし", "클립보드 기록 없음"),
                        systemImage: "doc.on.clipboard",
                        description: Text(lang.t("Tap Save from clipboard to add text or images.", "点击「保存当前剪切板」保存文字或图片。", "「クリップボードから保存」でテキストや画像を追加します。", "클립보드에서 저장을 눌러 텍스트나 이미지를 추가하세요."))
                    )
                } else {
                    LazyVStack(spacing: 10) {
                        ForEach(store.entries) { entry in
                            entryCard(entry)
                        }
                    }
                }
            }
            .padding()
        }
        .background(Color(.systemGroupedBackground))
        .navigationTitle(lang.t("Clipboard", "剪切板", "クリップボード", "클립보드"))
        .onAppear {
            store.drainSharedInbox()
            store.load()
            store.pruneExpired()
        }
        .refreshable {
            store.load()
            store.pruneExpired()
        }
    }

    private var actionCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            Button {
                store.captureFromPasteboard()
            } label: {
                Label(lang.t("Save from clipboard", "保存当前剪切板", "クリップボードから保存", "클립보드에서 저장"), systemImage: "doc.on.clipboard")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            Text(lang.t(
                "iOS requires your tap before reading the clipboard. Unpinned images expire after \(settings.clipboardMediaRetentionDays) days.",
                "iOS 需要你主动点击才会读取剪切板。未固定的图片会在 \(settings.clipboardMediaRetentionDays) 天后自动清理。",
                "iOS ではタップした時だけクリップボードを読みます。固定されていない画像は \(settings.clipboardMediaRetentionDays) 日後に削除されます。",
                "iOS에서는 탭해야만 클립보드를 읽습니다. 고정되지 않은 이미지는 \(settings.clipboardMediaRetentionDays)일 후 삭제됩니다."
            ))
            .font(.caption)
            .foregroundStyle(.secondary)
        }
        .iosCard(colorScheme)
    }

    private func entryCard(_ entry: ClipboardHistoryEntry) -> some View {
        let kind = ClipClassifier.kind(of: entry)
        return VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .top, spacing: 10) {
                if entry.kind == .image,
                   let fileName = entry.imageFileName,
                   let image = UIImage(contentsOfFile: store.imageURL(for: fileName).path) {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFill()
                        .frame(width: 52, height: 52)
                        .clipShape(RoundedRectangle(cornerRadius: 8))
                } else {
                    Image(systemName: kind.symbol)
                        .font(.title3)
                        .foregroundStyle(IOSTheme.accent)
                        .frame(width: 34, height: 34)
                        .background(IOSTheme.accent.opacity(0.12), in: RoundedRectangle(cornerRadius: 8))
                }
                VStack(alignment: .leading, spacing: 4) {
                    Text(entry.text)
                        .font(.subheadline)
                        .lineLimit(entry.kind == .text ? 4 : 1)
                    Text("\(kind.title(lang)) · \(entry.copiedAt.formatted(date: .abbreviated, time: .shortened))")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
                Spacer(minLength: 0)
                if entry.isPinned {
                    Image(systemName: "pin.fill")
                        .font(.caption)
                        .foregroundStyle(IOSTheme.gold)
                }
            }
            HStack(spacing: 8) {
                Button {
                    store.copyBack(entry)
                } label: {
                    Label(lang.t("Copy", "复制", "コピー", "복사"), systemImage: "doc.on.doc")
                }
                .buttonStyle(.bordered)
                Button {
                    store.togglePin(id: entry.id)
                } label: {
                    Label(entry.isPinned ? lang.t("Unpin", "取消固定", "固定解除", "고정 해제") : lang.t("Pin", "固定", "固定", "고정"), systemImage: entry.isPinned ? "pin.slash" : "pin")
                }
                .buttonStyle(.bordered)
                Spacer()
                Button(role: .destructive) {
                    store.delete(id: entry.id)
                } label: {
                    Image(systemName: "trash")
                }
                .buttonStyle(.bordered)
            }
            .font(.caption)
        }
        .iosCard(colorScheme)
    }
}

private extension ClipKind {
    func title(_ language: AppLanguage) -> String {
        switch self {
        case .link: return language.t("Link", "链接", "リンク", "링크")
        case .command: return language.t("Command", "命令", "コマンド", "명령")
        case .code: return language.t("Code", "代码", "コード", "코드")
        case .number: return language.t("Number", "数字", "数値", "숫자")
        case .long: return language.t("Long text", "长文", "長文", "긴 글")
        case .image: return language.t("Image", "图片", "画像", "이미지")
        case .files: return language.t("Files", "文件", "ファイル", "파일")
        case .text: return language.t("Text", "文本", "テキスト", "텍스트")
        }
    }
}

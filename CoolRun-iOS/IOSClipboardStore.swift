import CoolRunCore
import Foundation
import Observation
import UIKit

@MainActor
@Observable
final class IOSClipboardStore {
    static let shared = IOSClipboardStore()

    var entries: [ClipboardHistoryEntry] = []
    var errorMessage: String?

    @ObservationIgnored private let fileURL = GoldDataStorage.fileURL(named: "clipboard_history.json")
    @ObservationIgnored private let imageDirectory: URL = {
        let dir = GoldDataStorage.fileURL(named: "clipboard_images")
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }()
    @ObservationIgnored private let encoder: JSONEncoder = {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return encoder
    }()
    @ObservationIgnored private let decoder: JSONDecoder = {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return decoder
    }()

    private init() {
        load()
    }

    func load() {
        guard let data = try? Data(contentsOf: fileURL),
              let archive = try? decoder.decode(ClipboardHistoryArchive.self, from: data) else { return }
        entries = archive.entries.sorted(by: ClipboardRetention.precedes)
    }

    func imageURL(for fileName: String) -> URL {
        imageDirectory.appendingPathComponent(fileName)
    }

    /// 用户主动点击「读取剪贴板」时才访问 UIPasteboard（iOS 会弹系统粘贴提示）。
    func captureFromPasteboard() {
        errorMessage = nil
        let pasteboard = UIPasteboard.general
        if pasteboard.hasImages, let image = pasteboard.image {
            captureImage(image)
            return
        }
        if let string = pasteboard.string {
            captureText(string)
            return
        }
        errorMessage = LocalizationDefaults.currentLanguage.t(
            "Nothing to save from the clipboard",
            "剪贴板里没有可保存的内容",
            "クリップボードに保存できる内容がありません",
            "클립보드에 저장할 내용이 없습니다"
        )
    }

    func captureText(_ text: String) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        let clamped = ClipboardLimits.clampedText(
            trimmed,
            marker: "\n…",
        )
        let entry = ClipboardHistoryEntry(text: clamped, copiedAt: Date())
        insert(entry)
    }

    func captureImage(_ image: UIImage) {
        guard let (data, width, height) = encodeImage(image) else {
            errorMessage = LocalizationDefaults.currentLanguage.t(
                "Failed to encode image",
                "图片编码失败",
                "画像のエンコードに失敗しました",
                "이미지 인코딩 실패"
            )
            return
        }
        let fileName = UUID().uuidString + ".png"
        let url = imageURL(for: fileName)
        do {
            try data.write(to: url, options: .atomic)
            let entry = ClipboardHistoryEntry(
                text: "Image \(width)×\(height)",
                copiedAt: Date(),
                imageFileName: fileName,
                imageWidth: width,
                imageHeight: height
            )
            insert(entry)
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func togglePin(id: UUID) {
        guard let index = entries.firstIndex(where: { $0.id == id }) else { return }
        entries[index].isPinned.toggle()
        persist()
    }

    func delete(id: UUID) {
        guard let index = entries.firstIndex(where: { $0.id == id }) else { return }
        if let fileName = entries[index].imageFileName {
            try? FileManager.default.removeItem(at: imageURL(for: fileName))
        }
        entries.remove(at: index)
        persist()
    }

    func copyBack(_ entry: ClipboardHistoryEntry) {
        let pasteboard = UIPasteboard.general
        if let fileName = entry.imageFileName,
           let image = UIImage(contentsOfFile: imageURL(for: fileName).path) {
            pasteboard.image = image
        } else {
            pasteboard.string = entry.text
        }
    }

    /// 消费分享扩展写入 App Group 收件箱的内容。
    func drainSharedInbox() {
        let items = SharedInboxStore.loadAll()
        guard !items.isEmpty else { return }
        SharedInboxStore.clear()
        var changed = false
        for item in items {
            switch item.destination {
            case .clipboard:
                if let data = item.imageData, let image = UIImage(data: data) {
                    captureImage(image)
                    changed = true
                } else if !item.text.isEmpty {
                    captureText(item.text)
                    changed = true
                }
            case .notes:
                if !item.text.isEmpty {
                    _ = NotesStore.shared.saveNote(title: "", body: item.text, groupID: nil)
                    changed = true
                }
            }
        }
        if changed {
            WatchSyncBridge.shared.sendSnapshot()
        }
    }

    func pruneExpired() {
        let days = IOSSettings.shared.clipboardMediaRetentionDays
        let now = Date()
        let expired = entries.filter { ClipboardRetention.isExpired($0, retentionDays: days, now: now) }
        guard !expired.isEmpty else { return }
        for entry in expired {
            if let fileName = entry.imageFileName {
                try? FileManager.default.removeItem(at: imageURL(for: fileName))
            }
        }
        entries.removeAll { entry in expired.contains(where: { $0.id == entry.id }) }
        persist()
    }

    private func insert(_ entry: ClipboardHistoryEntry) {
        let merged = ClipboardRetention.retained(entries + [entry], limit: IOSSettings.shared.clipboardHistoryLimit)
        // Remove image files of entries that were trimmed away.
        let keptFiles = Set(merged.compactMap(\.imageFileName))
        for old in entries {
            if let fileName = old.imageFileName, !keptFiles.contains(fileName) {
                try? FileManager.default.removeItem(at: imageURL(for: fileName))
            }
        }
        entries = merged
        persist()
    }

    private func encodeImage(_ image: UIImage) -> (Data, Int, Int)? {
        let maxDimension = CGFloat(ClipboardLimits.imageMaxPixelDimension)
        let longest = max(image.size.width, image.size.height)
        let scale = longest > maxDimension ? maxDimension / longest : 1
        let targetSize = CGSize(width: max(1, image.size.width * scale), height: max(1, image.size.height * scale))
        let format = UIGraphicsImageRendererFormat.default()
        format.scale = 1
        let renderer = UIGraphicsImageRenderer(size: targetSize, format: format)
        let resized = renderer.image { _ in
            image.draw(in: CGRect(origin: .zero, size: targetSize))
        }
        guard var data = resized.pngData() else { return nil }
        if data.count > ClipboardLimits.imageByteLimit {
            guard let jpeg = resized.jpegData(compressionQuality: 0.75), jpeg.count <= ClipboardLimits.imageByteLimit else {
                return nil
            }
            data = jpeg
        }
        return (data, Int(targetSize.width), Int(targetSize.height))
    }

    private func persist() {
        let archive = ClipboardHistoryArchive(version: 1, entries: entries)
        guard let data = try? encoder.encode(archive) else { return }
        try? data.write(to: fileURL, options: .atomic)
    }
}

import Foundation

public enum ClipboardEntryKind: String, Codable, Sendable {
    case text
    case image
    case files
}

public struct ClipboardHistoryEntry: Codable, Identifiable, Equatable, Sendable {
    public let id: UUID
    public var text: String
    public var copiedAt: Date
    public var isPinned: Bool
    public var imageFileName: String?
    public var imageWidth: Int?
    public var imageHeight: Int?
    public var filePaths: [String]?

    public init(
        id: UUID = UUID(),
        text: String,
        copiedAt: Date = Date(),
        isPinned: Bool = false,
        imageFileName: String? = nil,
        imageWidth: Int? = nil,
        imageHeight: Int? = nil,
        filePaths: [String]? = nil
    ) {
        self.id = id
        self.text = text
        self.copiedAt = copiedAt
        self.isPinned = isPinned
        self.imageFileName = imageFileName
        self.imageWidth = imageWidth
        self.imageHeight = imageHeight
        self.filePaths = filePaths
    }

    public var kind: ClipboardEntryKind {
        if let filePaths, !filePaths.isEmpty { return .files }
        if imageFileName != nil { return .image }
        return .text
    }

    public var dedupeKey: String {
        switch kind {
        case .files:
            return "files:" + (filePaths ?? []).sorted().joined(separator: "\n")
        case .image:
            return "image:" + (imageFileName ?? "")
        case .text:
            return "text:" + text
        }
    }
}

public struct ClipboardHistoryArchive: Codable, Sendable {
    public var version: Int
    public var entries: [ClipboardHistoryEntry]

    public init(version: Int = 1, entries: [ClipboardHistoryEntry] = []) {
        self.version = version
        self.entries = entries
    }
}

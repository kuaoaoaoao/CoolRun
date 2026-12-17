import Foundation

/// 分享扩展写入、主 App 消费的收件箱条目。
public struct SharedInboxItem: Codable, Identifiable, Sendable {
    public enum Destination: String, Codable, Sendable {
        case clipboard
        case notes
    }

    public let id: UUID
    public var destination: Destination
    public var text: String
    public var imageData: Data?
    public var createdAt: Date

    public init(
        id: UUID = UUID(),
        destination: Destination,
        text: String = "",
        imageData: Data? = nil,
        createdAt: Date = Date()
    ) {
        self.id = id
        self.destination = destination
        self.text = text
        self.imageData = imageData
        self.createdAt = createdAt
    }
}

/// App Group 共享收件箱：扩展进程写入，主 App 启动/回前台时 drain。
public enum SharedInboxStore {
    private static let key = "coolrun_shared_inbox"

    public static func append(_ item: SharedInboxItem) {
        var items = loadAll()
        items.append(item)
        save(items)
    }

    public static func loadAll() -> [SharedInboxItem] {
        guard let data = UserDefaults(suiteName: WidgetSharedStore.appGroup)?.data(forKey: key) else { return [] }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return (try? decoder.decode([SharedInboxItem].self, from: data)) ?? []
    }

    public static func clear() {
        UserDefaults(suiteName: WidgetSharedStore.appGroup)?.removeObject(forKey: key)
    }

    private static func save(_ items: [SharedInboxItem]) {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        guard let data = try? encoder.encode(items) else { return }
        UserDefaults(suiteName: WidgetSharedStore.appGroup)?.set(data, forKey: key)
    }
}

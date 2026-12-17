import CoolRunCore
import Foundation
import SQLite3

nonisolated struct ClaudeRequestStats: Codable, Sendable {
    var total = 0
    var withOutput = 0
    var failures: [Int: Int] = [:]
    var meanFirstTokenMS: Double?
    var latest: Date?
    var lastFailure: Date?

    var successRate: Double? {
        total > 0 ? 100 * Double(withOutput) / Double(total) : nil
    }
}

nonisolated struct ClaudeLocalGateway: Codable, Sendable {
    enum Route: String, Codable, Sendable {
        case standard, custom, local, ccSwitch, unknown
    }

    let route: Route
    var port: Int?
    var healthy: Bool?
    var day: ClaudeRequestStats?
    var week: ClaudeRequestStats?

    var healthState: ClaudeEnvState {
        guard route == .ccSwitch, let healthy else { return .unavailable }
        return healthy ? .ok : .risk
    }

    // Only the manual panel scan reads local configuration. Never send a request to a user-supplied URL.
    static func inspect(home: URL = FileManager.default.homeDirectoryForCurrentUser, now: Date = Date()) async -> Self {
        var result = await Task.detached(priority: .utility) { read(home: home, now: now) }.value
        guard result.route == .ccSwitch, let port = result.port,
              let url = URL(string: "http://127.0.0.1:\(port)/health") else { return result }
        let configuration = URLSessionConfiguration.ephemeral
        configuration.httpCookieStorage = nil
        configuration.urlCredentialStorage = nil
        configuration.connectionProxyDictionary = [:]
        let session = URLSession(configuration: configuration)
        defer { session.invalidateAndCancel() }
        do {
            let request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 2)
            let (data, response) = try await session.data(for: request, delegate: ClaudeNoRedirect())
            let status = (try? JSONDecoder().decode(Health.self, from: data))?.status.lowercased()
            result.healthy = (response as? HTTPURLResponse)?.statusCode == 200 && ["ok", "healthy", "running"].contains(status ?? "")
        } catch {
            result.healthy = false
        }
        return result
    }

    private struct Health: Decodable { let status: String }
    private struct Settings: Decodable {
        struct Environment: Decodable { let ANTHROPIC_BASE_URL: String? }
        let env: Environment?
    }

    static func read(home: URL, now: Date) -> Self {
        let file = home.appendingPathComponent(".claude/settings.json")
        guard let data = try? Data(contentsOf: file),
              let settings = try? JSONDecoder().decode(Settings.self, from: data) else { return Self(route: .unknown) }
        guard let raw = settings.env?.ANTHROPIC_BASE_URL, !raw.isEmpty else { return Self(route: .standard) }
        guard let url = URLComponents(string: raw), let host = url.host?.lowercased(),
              ["http", "https"].contains(url.scheme?.lowercased() ?? "") else { return Self(route: .unknown) }
        if host == "api.anthropic.com", url.scheme == "https", url.port == nil || url.port == 443 {
            return Self(route: .standard)
        }
        guard ["127.0.0.1", "localhost", "::1", "[::1]"].contains(host) else { return Self(route: .custom) }
        let local = Self(route: .local, port: url.port)
        guard host == "127.0.0.1" || host == "localhost", url.scheme == "http",
              let port = url.port, (1...65535).contains(port) else { return local }

        var db: OpaquePointer?
        defer { sqlite3_close(db) }
        let path = home.appendingPathComponent(".cc-switch/cc-switch.db").path
        guard sqlite3_open_v2(path, &db, SQLITE_OPEN_READONLY, nil) == SQLITE_OK else { return local }
        sqlite3_busy_timeout(db, 150)
        var statement: OpaquePointer?
        defer { sqlite3_finalize(statement) }
        let query = "SELECT listen_port FROM proxy_config WHERE app_type='claude' AND enabled=1 AND proxy_enabled=1"
        guard sqlite3_prepare_v2(db, query, -1, &statement, nil) == SQLITE_OK,
              sqlite3_step(statement) == SQLITE_ROW, sqlite3_column_int64(statement, 0) == port else { return local }
        var result = Self(route: .ccSwitch, port: port)
        let end = Int64(now.timeIntervalSince1970)
        result.day = stats(db, from: end - 86400, to: end)
        result.week = stats(db, from: end - 7 * 86400, to: end)
        return result
    }

    // Aggregate in SQLite. Session imports would count the same requests twice.
    private static func stats(_ db: OpaquePointer?, from: Int64, to: Int64) -> ClaudeRequestStats? {
        let sql = """
            SELECT status_code, COUNT(*), SUM(output_tokens > 0), MAX(created_at),
                   SUM(CASE WHEN output_tokens > 0 AND first_token_ms > 0 THEN first_token_ms ELSE 0 END),
                   SUM(output_tokens > 0 AND first_token_ms > 0)
            FROM proxy_request_logs
            WHERE app_type = 'claude' AND data_source = 'proxy' AND created_at BETWEEN ? AND ?
            GROUP BY status_code
            """
        var statement: OpaquePointer?
        defer { sqlite3_finalize(statement) }
        guard sqlite3_prepare_v2(db, sql, -1, &statement, nil) == SQLITE_OK else { return nil }
        sqlite3_bind_int64(statement, 1, from)
        sqlite3_bind_int64(statement, 2, to)
        var result = ClaudeRequestStats()
        var sum = 0.0, count = 0.0
        while true {
            let step = sqlite3_step(statement)
            if step == SQLITE_DONE { break }
            guard step == SQLITE_ROW else { return nil }
            let status = Int(sqlite3_column_int(statement, 0))
            let n = Int(sqlite3_column_int64(statement, 1))
            result.total += n
            let latest = Date(timeIntervalSince1970: sqlite3_column_double(statement, 3))
            result.latest = max(result.latest ?? latest, latest)
            if (200..<300).contains(status) {
                result.withOutput += Int(sqlite3_column_int64(statement, 2))
                sum += sqlite3_column_double(statement, 4)
                count += sqlite3_column_double(statement, 5)
            } else {
                result.failures[status] = n
                result.lastFailure = max(result.lastFailure ?? latest, latest)
            }
        }
        result.meanFirstTokenMS = count > 0 ? sum / count : nil
        return result
    }
}

nonisolated final class ClaudeNoRedirect: NSObject, URLSessionTaskDelegate {
    func urlSession(_ session: URLSession, task: URLSessionTask, willPerformHTTPRedirection response: HTTPURLResponse,
                    newRequest request: URLRequest, completionHandler: @escaping @Sendable (URLRequest?) -> Void) {
        completionHandler(nil)
    }
}

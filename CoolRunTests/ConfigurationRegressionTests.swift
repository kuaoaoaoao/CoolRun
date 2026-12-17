import CoolRunCore
import XCTest
@testable import CoolRun

@MainActor
final class ConfigurationRegressionTests: XCTestCase {
    func testAgentCredentialOnlyAppliesToItsProtocolAndEndpoint() throws {
        let suite = "CoolRun.ConfigurationRegression.\(UUID())"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        defaults.set(AgentWireProtocol.openAIChat.rawValue, forKey: "agent.protocol")
        defaults.set("https://first.example/v1", forKey: "agent.baseURL")
        var secrets = ["agent.apiKey": "legacy-example-key"]
        func makeSettings() -> AgentSettings {
            AgentSettings(
                defaults: defaults,
                loadSecret: { secrets[$0] },
                saveSecret: { value, account in
                    secrets[account] = value
                    return true
                }
            )
        }

        let settings = makeSettings()
        XCTAssertEqual(try settings.makeConfig().apiKey, "legacy-example-key")
        settings.baseURL = "https://second.example/v1"
        XCTAssertThrowsError(try settings.makeConfig())
        XCTAssertThrowsError(try makeSettings().makeConfig())
        settings.apiKey = "new-example-key"
        XCTAssertEqual(try makeSettings().makeConfig().apiKey, "new-example-key")
        settings.selectProtocol(.anthropicMessages)
        XCTAssertThrowsError(try settings.makeConfig())
        XCTAssertThrowsError(try makeSettings().makeConfig())

        settings.protocolKind = .openAIChat
        XCTAssertEqual(try settings.makeConfig().apiKey, "new-example-key")
        defaults.set(LLMProviderKind.openai.rawValue, forKey: "llm.activeKind")
        defaults.set("https://second.example/v1", forKey: "llm.openai.baseURL")
        settings.adoptFromAssistant()
        XCTAssertTrue(settings.apiKey.isEmpty)
        XCTAssertThrowsError(try settings.makeConfig())
    }

    func testTestingUnsavedConnectionLeavesActiveProviderAndEndpointIntact() async throws {
        let suite = "CoolRun.ConfigurationRegression.\(UUID())"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let service = LLMService(defaults: defaults)
        XCTAssertTrue(service.configure(kind: .ollama, apiKey: "", baseURL: "http://localhost:11434", model: "saved"))

        let result = await service.testConnection(
            kind: .ollama, apiKey: "", baseURL: "invalid-relative-endpoint", model: "draft"
        )
        guard case .failure = result else { return XCTFail("Invalid endpoints must fail validation.") }
        XCTAssertEqual(service.currentConfiguration()?.baseURL, "http://localhost:11434")
        XCTAssertEqual(service.currentConfiguration()?.model, "saved")
    }
}

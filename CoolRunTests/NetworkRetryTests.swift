import CoolRunCore
import XCTest
@testable import CoolRun

final class NetworkRetryTests: XCTestCase {

    private func seconds(_ duration: Duration) -> Double {
        Double(duration.components.seconds)
            + Double(duration.components.attoseconds) / 1_000_000_000_000_000_000
    }

    func testDefaultStrategyBacksOffFromSubSecondBase() {
        let strategy = RetryStrategy.default
        XCTAssertEqual(seconds(strategy.delay(for: 1)), 0.5, accuracy: 0.0001)
        XCTAssertEqual(seconds(strategy.delay(for: 2)), 1.0, accuracy: 0.0001)
        XCTAssertEqual(seconds(strategy.delay(for: 3)), 2.0, accuracy: 0.0001)
    }

    func testDelayGrowsAndIsCapped() {
        let strategy = RetryStrategy.default
        let delays = (1...8).map { seconds(strategy.delay(for: $0)) }
        for (previous, next) in zip(delays, delays.dropFirst()) {
            XCTAssertGreaterThanOrEqual(next, previous)
        }
        XCTAssertEqual(delays.last ?? .nan, 8.0, accuracy: 0.0001)
    }

    func testGoldPriceStrategyUsesItsSubSecondBase() {
        let strategy = RetryStrategy.goldPrice
        XCTAssertEqual(seconds(strategy.delay(for: 1)), 0.3, accuracy: 0.0001)
        XCTAssertEqual(seconds(strategy.delay(for: 2)), 0.6, accuracy: 0.0001)
        XCTAssertEqual(seconds(strategy.delay(for: 6)), 5.0, accuracy: 0.0001)
    }

    func testConservativeStrategyStartsAtOneSecond() {
        let strategy = RetryStrategy.conservative
        XCTAssertEqual(seconds(strategy.delay(for: 1)), 1.0, accuracy: 0.0001)
        XCTAssertEqual(seconds(strategy.delay(for: 2)), 2.0, accuracy: 0.0001)
        XCTAssertEqual(seconds(strategy.delay(for: 10)), 10.0, accuracy: 0.0001)
    }
}

import Foundation
import XCTest
@testable import MagicBoardShared

final class CompanionRouteTests: XCTestCase {
    func testUpgradeDoesNotForwardLegacyEnabledConfiguration() throws {
        let json = """
        {"enabled":true,"host":"example.local","port":52088,"workMode":"fullKeyboard","targetOS":"windows","pulseDurationMs":20}
        """
        let decoded = try JSONDecoder().decode(CompanionConfig.self, from: Data(json.utf8))
        XCTAssertTrue(decoded.enabled)
        XCTAssertEqual(decoded.workMode, .fullKeyboard)
        XCTAssertEqual(decoded.route, .local)
        let unknown = json.dropLast() + ",\"selectedRoute\":\"unknown\"}"
        XCTAssertEqual(try JSONDecoder().decode(CompanionConfig.self, from: Data(unknown.utf8)).route, .local)
    }

    func testAppGroupRouteRoundTrip() throws {
        let name = "MagicBoardTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }
        var settings = BoardSettings.standard
        settings.companion.enabled = true
        XCTAssertEqual(settings.companion.route, .local)
        for route in [CompanionRoute.remoteKeys, .remoteFull, .local] {
            settings.companion.route = route
            SharedConfig.svcfg(settings, defaults: defaults)
            XCTAssertEqual(SharedConfig.ldcfg(defaults: defaults).companion.route, route)
        }
    }

    func testCloseOrChangeTargetRevokesRemoteRoute() {
        var config = CompanionConfig(enabled: true, host: "first.local")
        config.route = .remoteFull
        config.pulseDurationMs = 32
        XCTAssertEqual(config.route, .remoteFull)
        config.enabled = false
        config.route = .remoteKeys
        config.enabled = true
        XCTAssertEqual(config.route, .local)
        config.route = .remoteFull
        config.host = "next.local"
        XCTAssertEqual(config.route, .local)
        config.route = .remoteKeys
        config.targetOS = .windows
        XCTAssertEqual(config.route, .local)
        config.route = .remoteFull
        config.port = 53000
        XCTAssertEqual(config.route, .local)
        config.port = 0
        config.route = .remoteFull
        XCTAssertEqual(config.route, .local)
        config.port = 52088
        config.host = "  "
        config.route = .remoteKeys
        XCTAssertEqual(config.route, .local)
    }
}

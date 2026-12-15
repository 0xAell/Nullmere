import NullmereLiveStage
import XCTest

/// The two apps share the same account naming rule. No keychain or
/// server is touched when checking it.
final class LiveDoorTests: XCTestCase {
    private func key(_ text: String) throws -> String {
        try XCTUnwrap(LiveDoor.address(text), text).identityKey
    }

    func testShippedAndDocumentedLocalRealmsKeepTheirExistingAccounts() throws {
        XCTAssertEqual(try key("https://maincloud.spacetimedb.com/nullmere"), "maincloud.spacetimedb.com/nullmere")
        XCTAssertEqual(try key("HTTPS://MAINCLOUD.SPACETIMEDB.COM:443/nullmere/"), "maincloud.spacetimedb.com/nullmere")
        XCTAssertEqual(try key("http://127.0.0.1:3000/nullmere"), "127.0.0.1/nullmere")
        XCTAssertEqual(try key("http://localhost:3000/nullmere"), "localhost/nullmere")
    }

    func testOnlyTheSameOriginAndDatabaseMayReuseAnAccount() throws {
        for host in ["127.0.0.1", "localhost", "maincloud.spacetimedb.com", "example.test", "[::1]"] {
            let origins = ["http://\(host)", "https://\(host)", "http://\(host):443", "http://\(host):3000",
                           "http://\(host):3001", "https://\(host):3000", "https://\(host):65535"]
            let keys = try origins.map { try key("\($0)/realm") }
            XCTAssertEqual(Set(keys).count, origins.count, host)
        }
        XCTAssertEqual(try key("http://EXAMPLE.test:80/realm/"), try key("http://example.test/realm"))
        XCTAssertEqual(try key("https://example.test:443/realm"), try key("https://example.test/realm"))
        XCTAssertNotEqual(try key("https://example.test/Realm"), try key("https://example.test/realm"))
        XCTAssertNotEqual(try key("https://example.test/realm"), "example.test/realm", "Custom servers cannot claim an ambiguous old key.")
        XCTAssertEqual(try key("https://example.test:8443/realm?build=1#play"), "https://example.test:8443/realm")
    }

    func testAddressesRejectUserInfoAndInvalidPorts() {
        for authority in ["user@host", "user:pass@host", "@host", ":pass@host", "%FF@host", "host:", "host:0", "host:-1",
                          "host:abc", "host:65536", "host:9999999999999999999999999", "[::1]:", "[::1]:65536"] {
            XCTAssertNil(LiveDoor.address("https://\(authority)/realm"), authority)
        }
    }
}

import XCTest
@testable import PokeCatch

final class PokeCatchTests: XCTestCase {
    func testIncompleteConnectHeaderWaitsForMoreData() throws {
        XCTAssertNil(try ConnectRequest.parse(Data("CONNECT cqmth.asia:443 HTTP/1.1\r\n".utf8)))
    }

    func testConnectPreservesFollowingBytes() throws {
        var data = Data("CONNECT cqmth.asia:443 HTTP/1.1\r\nHost: cqmth.asia:443\r\n\r\n".utf8)
        let payload = Data([0x16, 0x03, 0x01, 0x00])
        data.append(payload)
        let request = try XCTUnwrap(ConnectRequest.parse(data))
        XCTAssertEqual(request.host, "cqmth.asia")
        XCTAssertEqual(request.remaining, payload)
    }

    func testRejectsPlainHttpAndUnexpectedPorts() {
        for header in ["GET https://cqmth.asia/ HTTP/1.1", "CONNECT cqmth.asia:22 HTTP/1.1"] {
            XCTAssertThrowsError(try ConnectRequest.parse(Data((header + "\r\n\r\n").utf8)))
        }
    }

    func testRejectsOversizedHeader() {
        XCTAssertThrowsError(try ConnectRequest.parse(Data(repeating: 65, count: 16_385)))
    }

    func testDNSAcceptsAddressAfterCname() throws {
        let response = #"{"Status":0,"Answer":[{"type":5,"data":"edge.example."},{"type":1,"data":"192.0.2.1"}]}"#
        XCTAssertEqual(try DNSResolver.parse(Data(response.utf8)), ["192.0.2.1"])
    }

    func testDNSRejectsFailureAndInvalidAddresses() {
        for response in [#"{"Status":3}"#, #"{"Status":0,"Answer":[]}"#,
                         #"{"Status":0,"Answer":[{"type":1,"data":"999.0.0.1"}]}"#] {
            XCTAssertThrowsError(try DNSResolver.parse(Data(response.utf8)))
        }
    }
    func testServerSelectionURLsAndSpeedSupport() {
        XCTAssertEqual(GameServer.domestic.url.absoluteString, "https://cqmth.asia/")
        XCTAssertEqual(GameServer.international.url.absoluteString, "https://pokecatch-online.app/")
        XCTAssertTrue(GameServer.domestic.supportsSpeed)
        XCTAssertFalse(GameServer.international.supportsSpeed)
    }

    func testAdaptsUniqueKnownSpeedExpression() throws {
        let result = try XCTUnwrap(GameSpeedAdapter.adapt(GameSpeedAdapter.original))
        XCTAssertTrue(result.hasPrefix("window.__POKECATCH_NATIVE_SPEED_READY__=true;"))
        XCTAssertTrue(result.contains("enabled === true"))
        XCTAssertNil(GameSpeedAdapter.adapt("unknown game"))
        XCTAssertNil(GameSpeedAdapter.adapt(GameSpeedAdapter.original + GameSpeedAdapter.original))
    }

    func testScriptTransportRestrictsSourceAndPreservesQuery() {
        let url = URL(string: "pokecatch-script://cqmth.asia/bundle/app.a123.js?v=abc")!
        XCTAssertEqual(GameSpeedAdapter.sourceURL(for: url)?.absoluteString,
                       "https://cqmth.asia/bundle/app.a123.js?v=abc")
        for address in ["pokecatch-script://example.com/bundle/app.a123.js",
                        "pokecatch-script://cqmth.asia/account.js",
                        "pokecatch-script://cqmth.asia:8443/bundle/app.a123.js",
                        "https://cqmth.asia/bundle/app.a123.js"] {
            XCTAssertNil(GameSpeedAdapter.sourceURL(for: URL(string: address)!))
        }
    }

}

import XCTest
@testable import Pause

/// Records every request URLSession tries to make and fails it, so a test can prove none happened.
final class RecordingURLProtocol: URLProtocol {
    private static let lock = NSLock()
    private static var recorded: [URL] = []
    static var requests: [URL] { lock.withLock { recorded } }
    static func reset() { lock.withLock { recorded = [] } }

    override class func canInit(with request: URLRequest) -> Bool {
        lock.withLock { recorded.append(request.url ?? URL(fileURLWithPath: "/")) }
        return true
    }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
    override func startLoading() { client?.urlProtocol(self, didFailWithError: URLError(.notConnectedToInternet)) }
    override func stopLoading() {}
}

@MainActor
final class NetworkGuardTests: XCTestCase {
    override func setUp() {
        super.setUp()
        RecordingURLProtocol.reset()
        URLProtocol.registerClass(RecordingURLProtocol.self)
    }

    override func tearDown() {
        URLProtocol.unregisterClass(RecordingURLProtocol.self)
        super.tearDown()
    }

    func testDefaultLaunchMakesNoNetworkRequest() async throws {
        let model = AppModel()
        await model.reconcileSession()
        try await Task.sleep(for: .milliseconds(500))
        XCTAssertEqual(RecordingURLProtocol.requests, [], "The default build must not touch the network at launch")
    }

    func testSocialAndAccountServicesAreNotBuiltByDefault() throws {
        #if PAUSE_SOCIAL
        throw XCTSkip("PAUSE_SOCIAL is on in this build")
        #else
        let labels = Mirror(reflecting: AppModel()).children.compactMap(\.label)
        XCTAssertFalse(labels.contains("social"))
        XCTAssertFalse(labels.contains("auth"))
        #endif
    }
}

final class NetworkAuditTests: XCTestCase {
    func testAuditCountsWebRequestsWithoutHandlingThem() throws {
        let before = NetworkAudit.requestCount
        let request = URLRequest(url: try XCTUnwrap(URL(string: "https://example.com/")))
        XCTAssertFalse(NetworkAudit.canInit(with: request), "The audit must never intercept traffic")
        XCTAssertEqual(NetworkAudit.requestCount, before + 1)
        XCTAssertFalse(NetworkAudit.canInit(with: URLRequest(url: URL(fileURLWithPath: "/tmp/x"))))
        XCTAssertEqual(NetworkAudit.requestCount, before + 1, "Local file reads are not web requests")
    }

    func testInventoryCoversEveryStore() {
        let ids = Set(DataInventory.items.map(\.id))
        XCTAssertEqual(ids.count, DataInventory.items.count)
        XCTAssertTrue(ids.isSuperset(of: ["focusJournal", "sessions", "routines", "preferences", "activeSession", "researchExport"]))
    }
}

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

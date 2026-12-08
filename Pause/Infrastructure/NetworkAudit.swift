import Foundation

/// Counts web requests the app tries to make through URLSession, so the Promises screen can show the number live.
/// It only observes: `canInit` always returns false, so no request is intercepted, blocked or changed.
/// Coverage: requests through `URLSession.shared` and other sessions that use registered protocol classes.
final class NetworkAudit: URLProtocol {
    private static let lock = NSLock()
    private static var seen = 0

    static var requestCount: Int { lock.withLock { seen } }

    /// Call once at launch.
    static func start() { URLProtocol.registerClass(NetworkAudit.self) }

    override class func canInit(with request: URLRequest) -> Bool {
        if let scheme = request.url?.scheme?.lowercased(), ["http", "https", "ws", "wss"].contains(scheme) {
            lock.withLock { seen += 1 }
        }
        return false
    }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
    override func startLoading() {}
    override func stopLoading() {}
}

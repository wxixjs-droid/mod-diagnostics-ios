import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

@MainActor
public final class ModDiagnostics {
    public enum Event: String, Encodable {
        case started, settingsOpened, tabBarReady, tabBarUnavailable, manualTest
        case styleChanged, styleRestored
    }

    public enum SendError: Error {
        case invalidReceiver
        case receiverRejected(Int)
        case invalidResponse
    }

    private struct Entry: Encodable {
        let event: Event
        let at: Date
    }

    private struct Report: Encodable {
        let schema = 1
        let source = "ios"
        let version: String
        let events: [Entry]
    }

    private let version: String
    private var entries: [Entry] = []

    public init(version: String) {
        self.version = version
    }

    public func record(_ event: Event) {
        entries.append(Entry(event: event, at: Date()))
        if entries.count > 50 { entries.removeFirst() }
    }

    // Call from the explicit "Send report" action in the settings UI.
    // Configure the full receiver URL and key at runtime.
    public func send(to receiver: URL, accessKey: String) async throws {
        guard let scheme = receiver.scheme, ["http", "https"].contains(scheme),
              receiver.host != nil, receiver.path == "/report",
              receiver.user == nil, receiver.password == nil,
              receiver.query == nil, receiver.fragment == nil else {
            throw SendError.invalidReceiver
        }
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        var request = URLRequest(url: receiver, timeoutInterval: 8)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue(accessKey, forHTTPHeaderField: "X-Report-Key")
        request.httpBody = try encoder.encode(Report(version: version, events: entries))
        let configuration = URLSessionConfiguration.ephemeral
        let session = URLSession(configuration: configuration, delegate: NoRedirect(), delegateQueue: nil)
        defer { session.finishTasksAndInvalidate() }
        let (_, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse else { throw SendError.invalidResponse }
        guard http.statusCode == 201 else { throw SendError.receiverRejected(http.statusCode) }
    }
}

private final class NoRedirect: NSObject, URLSessionTaskDelegate {
    func urlSession(_ session: URLSession, task: URLSessionTask,
                    willPerformHTTPRedirection response: HTTPURLResponse,
                    newRequest request: URLRequest,
                    completionHandler: @escaping (URLRequest?) -> Void) {
        completionHandler(nil)
    }
}

import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
@testable import EventsCore

/// The server's own contract files, not copies: see contracts/api.
func fixture(_ name: String) throws -> Data {
    var root = URL(filePath: #filePath)
    for _ in 0..<6 { root.deleteLastPathComponent() }
    return try Data(contentsOf: root.appending(path: "contracts/api/\(name).json"))
}

func decode<T: Decodable>(_ type: T.Type, _ name: String) throws -> T {
    try JSON.decoder.decode(type, from: fixture(name))
}

/// The fully populated contract event, with fields replaced.
func event(_ changes: [String: Any?] = [:]) throws -> Event {
    var json = try JSONSerialization.jsonObject(with: fixture("event_full")) as! [String: Any]
    for (key, value) in changes { json[key] = value ?? NSNull() }
    return try JSON.decoder.decode(Event.self, from: JSONSerialization.data(withJSONObject: json))
}

/// Records requests and answers them all the same way.
actor StubServer {
    private(set) var requests: [URLRequest] = []
    let status: Int
    let body: Data

    init(status: Int = 200, body: Data = Data()) {
        self.status = status
        self.body = body
    }

    func respond(to request: URLRequest) -> (Data, URLResponse) {
        requests.append(request)
        return (body, HTTPURLResponse(url: request.url!, statusCode: status, httpVersion: nil, headerFields: nil)!)
    }

    nonisolated func client(token: String? = nil) -> APIClient {
        APIClient(
            baseURL: URL(string: "https://api.test")!, token: { token }, transport: { await self.respond(to: $0) })
    }
}

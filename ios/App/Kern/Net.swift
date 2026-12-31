import Foundation

struct NetFout: Error { let code: Int }

/// Alle verzoeken aan onze server. Zonder cookies en zonder cache op schijf.
enum Net {
    static let sessie: URLSession = {
        let c = URLSessionConfiguration.ephemeral
        c.httpShouldSetCookies = false; c.httpCookieAcceptPolicy = .never; c.urlCache = nil; c.timeoutIntervalForRequest = 40
        return URLSession(configuration: c)
    }()
    static func haal(_ r: URLRequest) async throws -> Data {
        let (d, a) = try await sessie.data(for: r), code = (a as? HTTPURLResponse)?.statusCode ?? 0
        guard (200..<300).contains(code) else { throw NetFout(code: code) }
        return d
    }
}

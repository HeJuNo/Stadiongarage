import Foundation

enum APIError: LocalizedError {
    case http(Int, APIErrorBody?)
    case decoding(Error)
    case transport(Error)

    var errorDescription: String? {
        switch self {
        case .http(let code, let body):
            if let msg = body?.message, !msg.isEmpty { return msg }
            switch body?.error_code {
            case "incorrect_code", "invalid_code": return "Der Code ist nicht korrekt."
            case "unauthorized": return "Bitte erneut anmelden."
            default: return "Serverfehler (\(code))."
            }
        case .decoding: return "Die Antwort des Servers konnte nicht gelesen werden."
        case .transport(let e): return e.localizedDescription
        }
    }

    var statusCode: Int? {
        if case .http(let c, _) = self { return c }
        return nil
    }
}

/// Spiegelt den HTTP-Interceptor des Web-Portals:
/// - jede Anfrage trägt `Authorization: Token <token>` und `Accept-Language`
/// - jede Antwort (auch Fehler) kann in `meta.session_token` einen neuen Token liefern
actor APIClient {
    static let baseURL = URL(string: "https://stadiongarage.arivo.app")!

    private let session: URLSession
    private(set) var token: String?

    init() {
        let cfg = URLSessionConfiguration.default
        cfg.httpCookieStorage = nil
        cfg.httpShouldSetCookies = false
        session = URLSession(configuration: cfg)
        token = Keychain.load("session_token")
    }

    func setToken(_ t: String?) {
        token = t
        if let t { Keychain.save(t, for: "session_token") } else { Keychain.delete("session_token") }
    }

    // MARK: Kern

    @discardableResult
    func send(_ method: String, _ path: String, body: [String: Any]? = nil) async throws -> Data {
        var req = URLRequest(url: URL(string: path, relativeTo: Self.baseURL)!)
        req.httpMethod = method
        req.setValue("application/json", forHTTPHeaderField: "Accept")
        req.setValue(Locale.current.language.languageCode?.identifier == "en" ? "en" : "de",
                     forHTTPHeaderField: "Accept-Language")
        if let token { req.setValue("Token \(token)", forHTTPHeaderField: "Authorization") }
        if let body {
            req.setValue("application/json", forHTTPHeaderField: "Content-Type")
            req.httpBody = try JSONSerialization.data(withJSONObject: body)
        }

        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await session.data(for: req)
        } catch {
            throw APIError.transport(error)
        }
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0

        // Token aus meta übernehmen – auch bei Fehlerantworten (z. B. 401 mit offenem Login-Flow)
        if let meta = try? JSONDecoder().decode(APIErrorBody.self, from: data).meta {
            if let t = meta.session_token, !t.isEmpty { setToken(t) }
            else if meta.is_authenticated == false, status == 410 { setToken(nil) }
        }

        guard (200..<300).contains(status) else {
            throw APIError.http(status, try? JSONDecoder().decode(APIErrorBody.self, from: data))
        }
        return data
    }

    func get<T: Decodable>(_ path: String, as: T.Type = T.self) async throws -> T {
        let data = try await send("GET", path)
        do { return try APIDate.decoder.decode(T.self, from: data) }
        catch { throw APIError.decoding(error) }
    }
}

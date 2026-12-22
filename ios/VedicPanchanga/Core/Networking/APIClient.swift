import Foundation

/// A non-2xx response. `code` is the backend's `detail` string (snake_case
/// for the accounts endpoints, e.g. "invalid_credentials") so the UI can map
/// it to a localized `auth_error_<code>` message.
struct APIError: LocalizedError, Equatable {
    var status: Int
    var code: String
    var errorDescription: String? { code }

    /// The request never reached the server (offline, DNS, timeout).
    static let offline = APIError(status: 0, code: "network")
}

/// Typed wrapper around the backend's `/api` routes. Mirrors
/// frontend/src/lib/api.ts. The session cookie (`vp_session`) lives in the
/// shared cookie storage, so signing in persists across launches.
struct APIClient {
    static let shared = APIClient()

    private let session: URLSession
    private let base: URL

    init(base: URL = AppConfig.apiBaseURL, session: URLSession = .shared) {
        self.base = base
        self.session = session
    }

    static let decoder: JSONDecoder = {
        let d = JSONDecoder()
        d.keyDecodingStrategy = .convertFromSnakeCase
        return d
    }()

    private static let encoder: JSONEncoder = {
        let e = JSONEncoder()
        e.keyEncodingStrategy = .convertToSnakeCase
        return e
    }()

    // MARK: Plumbing

    private func makeRequest(_ path: String, query: [String: String?] = [:], method: String = "GET",
                             body: Data? = nil) -> URLRequest {
        var comps = URLComponents(url: base.appending(path: "api" + path), resolvingAgainstBaseURL: false)!
        let items = query.compactMap { k, v in v.map { URLQueryItem(name: k, value: $0) } }
        if !items.isEmpty { comps.queryItems = items.sorted { $0.name < $1.name } }
        var req = URLRequest(url: comps.url!)
        req.httpMethod = method
        req.timeoutInterval = 60
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        if !AppConfig.apiKey.isEmpty { req.setValue(AppConfig.apiKey, forHTTPHeaderField: "X-API-Key") }
        req.httpBody = body
        return req
    }

    private func data(for req: URLRequest) async throws -> Data {
        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await session.data(for: req)
        } catch is CancellationError {
            throw CancellationError()
        } catch let error as URLError where error.code == .cancelled {
            throw CancellationError()
        } catch {
            throw APIError.offline
        }
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        guard (200..<300).contains(status) else {
            struct Detail: Decodable { var detail: String? }
            let code = (try? JSONDecoder().decode(Detail.self, from: data))?.detail ?? "http_\(status)"
            throw APIError(status: status, code: code)
        }
        return data
    }

    private func get<T: Decodable>(_ path: String, _ query: [String: String?] = [:]) async throws -> T {
        try Self.decoder.decode(T.self, from: await data(for: makeRequest(path, query: query)))
    }

    private func send<T: Decodable>(_ method: String, _ path: String, _ body: (some Encodable)?) async throws -> T {
        let payload = try body.map { try Self.encoder.encode($0) }
        return try Self.decoder.decode(T.self, from: await data(for: makeRequest(path, method: method, body: payload)))
    }

    private func send<T: Decodable>(_ method: String, _ path: String) async throws -> T {
        try await send(method, path, Optional<String>.none)
    }

    private func place(_ loc: LocationChoice) -> [String: String?] {
        ["latitude": String(loc.latitude), "longitude": String(loc.longitude), "timezone": loc.timezone]
    }

    // MARK: Calculators

    func panchang(_ loc: LocationChoice, date: String) async throws -> PanchangData {
        try await get("/get-panchang", place(loc).merging(["date": date, "detailed": "true"]) { $1 })
    }

    func chart(_ req: CalculateRequest) async throws -> ChartData {
        try await send("POST", "/calculate", req)
    }

    func ayanamsaOptions() async throws -> [IDLabel] { try await get("/ayanamsa-options") }
    func muhurtaPurposes() async throws -> [IDLabel] { try await get("/muhurta-purposes") }

    func findMuhurtas(_ req: MuhurtaRequest) async throws -> MuhurtaResponse {
        try await send("POST", "/find-muhurta", req)
    }

    func festivals(_ loc: LocationChoice, year: Int) async throws -> FestivalsResponse {
        try await get("/festivals", place(loc).merging(["year": String(year)]) { $1 })
    }

    func monthCalendar(_ loc: LocationChoice, year: Int, month: Int) async throws -> MonthCalendarResponse {
        try await get("/month-calendar", place(loc).merging(["year": String(year), "month": String(month)]) { $1 })
    }

    struct TransitOptions: Equatable {
        var signs = true
        var nakshatras = true
        var retrograde = true
        var moon = false
        var moonNakshatras = false
    }

    func transits(_ loc: LocationChoice, start: String, end: String, options: TransitOptions) async throws -> TransitsResponse {
        var q = place(loc)
        q["start_date"] = start
        q["end_date"] = end
        if !options.signs { q["include_signs"] = "false" }
        if !options.nakshatras { q["include_nakshatras"] = "false" }
        if !options.retrograde { q["include_retrograde"] = "false" }
        if options.moon { q["include_moon"] = "true" }
        if options.moonNakshatras { q["moon_nakshatras"] = "true" }
        return try await get("/transits", q)
    }

    /// Rough location from the caller's IP; nil when the server cannot tell.
    func geoIP() async -> GeoIPResponse? { try? await get("/geo-ip") }

    /// The printable kundali report (PDF bytes).
    func printPDF(_ req: PrintPdfRequest) async throws -> Data {
        var r = makeRequest("/print-pdf", method: "POST", body: try Self.encoder.encode(req))
        r.timeoutInterval = 120
        return try await data(for: r)
    }

    // MARK: Accounts

    func authConfig() async throws -> AuthConfig { try await get("/auth/config") }
    func me() async throws -> AuthUser? { try await (get("/auth/me") as UserEnvelope).user }

    private func user(_ path: String, _ body: [String: String?], method: String = "POST") async throws -> AuthUser {
        let env: UserEnvelope = try await send(method, path, body.compactMapValues { $0 })
        guard let user = env.user else { throw APIError(status: 500, code: "internal") }
        return user
    }

    func signup(email: String, password: String, name: String?) async throws -> AuthUser {
        try await user("/auth/signup", ["email": email, "password": password, "name": name])
    }

    func login(email: String, password: String) async throws -> AuthUser {
        try await user("/auth/login", ["email": email, "password": password])
    }

    func loginGoogle(idToken: String) async throws -> AuthUser {
        try await user("/auth/google", ["credential": idToken])
    }

    func loginApple(identityToken: String, name: String?, code: String?) async throws -> AuthUser {
        try await user("/auth/apple", ["identity_token": identityToken, "name": name, "authorization_code": code])
    }

    func logout() async throws { let _: UserEnvelope = try await send("POST", "/auth/logout") }

    func forgotPassword(email: String) async throws {
        let _: OKEnvelope = try await send("POST", "/auth/forgot-password", ["email": email])
    }

    func changePassword(current: String?, new: String) async throws -> AuthUser {
        // Sent by hand: the keys are already snake_case and `current` may be null.
        struct Body: Encodable { var currentPassword: String?; var newPassword: String }
        let env: UserEnvelope = try await send("POST", "/auth/change-password", Body(currentPassword: current, newPassword: new))
        guard let user = env.user else { throw APIError(status: 500, code: "internal") }
        return user
    }

    func deleteAccount() async throws { let _: UserEnvelope = try await send("DELETE", "/auth/account") }

    func charts() async throws -> ChartsEnvelope { try await get("/charts") }

    func createChart(_ input: SavedChartInput) async throws -> SavedChart {
        try await (send("POST", "/charts", input) as ChartEnvelope).chart
    }

    func updateChart(_ id: String, _ input: SavedChartInput) async throws -> SavedChart {
        try await (send("PUT", "/charts/\(id)", input) as ChartEnvelope).chart
    }

    func deleteChart(_ id: String) async throws {
        let _: OKEnvelope = try await send("DELETE", "/charts/\(id)")
    }

    /// Hands a StoreKit signed transaction (JWS) to the backend, which
    /// verifies it with Apple's certificate chain and updates Premium.
    func submitAppleTransaction(jws: String) async throws -> AuthUser {
        try await user("/billing/apple/transaction", ["signed_transaction": jws])
    }
}

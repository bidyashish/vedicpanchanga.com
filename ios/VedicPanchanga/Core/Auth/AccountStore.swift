import Observation

/// Sign-in state for the whole app. Mirrors the website's AuthProvider:
/// accounts are optional on the server, so everything here degrades to
/// "signed out, accounts hidden" when `/api/auth/config` says disabled.
@Observable
final class AccountStore {
    enum Status { case loading, ready }

    private(set) var status: Status = .loading
    private(set) var config: AuthConfig?
    private(set) var user: AuthUser?
    private let api = APIClient.shared

    var enabled: Bool { config?.enabled ?? false }
    var isPremium: Bool { user?.isPremium ?? false }

    func bootstrap() async {
        config = try? await api.authConfig()
        if enabled { user = try? await api.me() }
        status = .ready
    }

    func refresh() async {
        guard enabled else { return }
        if let fresh = try? await api.me() { user = fresh }
    }

    func login(email: String, password: String) async throws { user = try await api.login(email: email, password: password) }

    func signup(email: String, password: String, name: String) async throws {
        user = try await api.signup(email: email, password: password, name: name.isEmpty ? nil : name)
    }

    func loginGoogle(idToken: String) async throws { user = try await api.loginGoogle(idToken: idToken) }

    func loginApple(identityToken: String, name: String?, code: String?) async throws {
        user = try await api.loginApple(identityToken: identityToken, name: name, code: code)
    }

    func changePassword(current: String?, new: String) async throws {
        user = try await api.changePassword(current: current, new: new)
    }

    func logout() async {
        try? await api.logout()
        user = nil
    }

    func deleteAccount() async throws {
        try await api.deleteAccount()
        user = nil
    }

    /// Called by PremiumStore after the backend has accepted a purchase.
    func adopt(_ fresh: AuthUser) { user = fresh }
}

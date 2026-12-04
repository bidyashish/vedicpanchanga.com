import AuthenticationServices
import CryptoKit
import Foundation
import SwiftUI

/// Google sign-in without Google's SDK: the standard OAuth "installed app"
/// flow (authorization code + PKCE) in the system web sign-in sheet. The
/// resulting ID token goes to the backend, which verifies it exactly like the
/// website's Google button credential.
enum GoogleSignIn {
    static var available: Bool { !AppConfig.googleClientID.isEmpty }

    struct Failed: Error {}

    private static func base64URL(_ data: Data) -> String {
        data.base64EncodedString().replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_").replacingOccurrences(of: "=", with: "")
    }

    /// Runs the flow and returns Google's ID token. Throws `CancellationError`
    /// when the user closes the sheet.
    static func idToken(using session: WebAuthenticationSession) async throws -> String {
        let clientID = AppConfig.googleClientID
        let scheme = AppConfig.googleRedirectScheme
        let redirect = "\(scheme):/oauth2redirect"
        let verifier = base64URL(Data((0..<48).map { _ in UInt8.random(in: 0...255) }))
        let challenge = base64URL(Data(SHA256.hash(data: Data(verifier.utf8))))
        let state = UUID().uuidString

        var components = URLComponents(string: "https://accounts.google.com/o/oauth2/v2/auth")!
        components.queryItems = [
            .init(name: "client_id", value: clientID), .init(name: "redirect_uri", value: redirect),
            .init(name: "response_type", value: "code"), .init(name: "scope", value: "openid email profile"),
            .init(name: "code_challenge", value: challenge), .init(name: "code_challenge_method", value: "S256"),
            .init(name: "state", value: state),
        ]
        let callback: URL
        do {
            callback = try await session.authenticate(using: components.url!, callback: .customScheme(scheme),
                                                      additionalHeaderFields: [:])
        } catch let error as ASWebAuthenticationSessionError where error.code == .canceledLogin {
            throw CancellationError()
        }
        let items = URLComponents(url: callback, resolvingAgainstBaseURL: false)?.queryItems ?? []
        guard items.first(where: { $0.name == "state" })?.value == state,
              let code = items.first(where: { $0.name == "code" })?.value else { throw Failed() }

        var request = URLRequest(url: URL(string: "https://oauth2.googleapis.com/token")!)
        request.httpMethod = "POST"
        request.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        var form = URLComponents()
        form.queryItems = [
            .init(name: "client_id", value: clientID), .init(name: "code", value: code),
            .init(name: "code_verifier", value: verifier), .init(name: "grant_type", value: "authorization_code"),
            .init(name: "redirect_uri", value: redirect),
        ]
        request.httpBody = Data((form.percentEncodedQuery ?? "").utf8)
        let (data, _) = try await URLSession.shared.data(for: request)
        struct TokenResponse: Decodable { var id_token: String? }
        guard let token = try? JSONDecoder().decode(TokenResponse.self, from: data).id_token else { throw Failed() }
        return token
    }
}

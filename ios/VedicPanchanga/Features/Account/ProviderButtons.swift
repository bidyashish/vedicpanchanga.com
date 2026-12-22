import AuthenticationServices
import SwiftUI

/// The one-tap sign-in buttons (Apple, Google), whichever the server has
/// switched on. Each button is its own view, so inside a `List` / `Form` they
/// become separate rows. Shared by `AuthSheet` and the account card on More.
struct ProviderButtons: View {
    @Environment(I18n.self) private var i18n
    @Environment(AccountStore.self) private var account
    @Environment(\.webAuthenticationSession) private var webSession
    @Environment(\.colorScheme) private var scheme

    @Binding var busy: Bool
    @Binding var errorKey: String?
    /// Outside a list the Google button needs its own background to match Apple's.
    var filled = false

    /// Whether any button would render for this server configuration.
    static func available(_ config: AuthConfig?) -> Bool {
        (config?.apple ?? false) || (config?.googleClientId != nil && GoogleSignIn.available)
    }

    var body: some View {
        if account.config?.apple ?? false {
            SignInWithAppleButton(.continue) { request in
                request.requestedScopes = [.fullName, .email]
            } onCompletion: { result in
                handleApple(result)
            }
            .signInWithAppleButtonStyle(scheme == .dark ? .white : .black)
            // Apple draws the label itself, in the device language, not the in-app one.
            .frame(height: 48)
            .clipShape(.rect(cornerRadius: 12))
            .listRowInsets(EdgeInsets(top: 8, leading: 16, bottom: 8, trailing: 16))
        }
        if account.config?.googleClientId != nil && GoogleSignIn.available {
            Button {
                run(fallback: "auth_error_google") {
                    let token = try await GoogleSignIn.idToken(using: webSession)
                    try await account.loginGoogle(idToken: token)
                }
            } label: {
                Label(i18n.t("app_google"), systemImage: "g.circle.fill")
                    .fontWeight(.medium).frame(maxWidth: .infinity, minHeight: filled ? 48 : 32)
                    .background(filled ? Color(.secondarySystemGroupedBackground) : .clear, in: .rect(cornerRadius: 12))
            }
        }
    }

    private func handleApple(_ result: Result<ASAuthorization, Error>) {
        guard case .success(let authorization) = result,
              let credential = authorization.credential as? ASAuthorizationAppleIDCredential,
              let token = credential.identityToken.flatMap({ String(data: $0, encoding: .utf8) }) else {
            if case .failure(let error) = result, (error as? ASAuthorizationError)?.code == .canceled { return }
            errorKey = "auth_error_apple"
            return
        }
        // Apple only sends the name the first time this Apple ID signs in.
        let full = credential.fullName.map { PersonNameComponentsFormatter().string(from: $0) } ?? ""
        // One-time code the server trades for the token it revokes on account deletion.
        let code = credential.authorizationCode.flatMap { String(data: $0, encoding: .utf8) }
        run(fallback: "auth_error_apple") {
            try await account.loginApple(identityToken: token, name: full.isEmpty ? nil : full, code: code)
        }
    }

    private func run(fallback: String, _ work: @escaping () async throws -> Void) {
        errorKey = nil
        busy = true
        Task {
            defer { busy = false }
            do { try await work() }
            catch is CancellationError {}
            catch let error as APIError { errorKey = i18n.authErrorKey(error, fallback: fallback) }
            catch { errorKey = fallback }
        }
    }
}

/// The account block at the top of the More tab. Signed out it invites the
/// visitor to sign in with one tap; signed in it is the profile row.
struct AccountCard: View {
    @Environment(I18n.self) private var i18n
    @Environment(AccountStore.self) private var account

    @State private var busy = false
    @State private var errorKey: String?
    @State private var emailSheet = false

    var body: some View {
        if let user = account.user {
            Section {
                NavigationLink(value: MoreScreen.Route.account) {
                    HStack(spacing: 12) {
                        Image(systemName: "person.crop.circle.fill")
                            .font(.system(size: 44)).foregroundStyle(.tint)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(user.name.flatMap { $0.isEmpty ? nil : $0 } ?? i18n.t("nav_account"))
                                .font(.headline)
                            Text(user.email).font(.subheadline).foregroundStyle(.secondary).lineLimit(1)
                            if user.isPremium {
                                Label(i18n.t("acct_plan_premium"), systemImage: "star.fill")
                                    .font(.caption.weight(.semibold)).foregroundStyle(Color.vpSuccess)
                            }
                        }
                    }
                    .padding(.vertical, 4)
                }
            }
        } else {
            Section {
                VStack(spacing: 8) {
                    Image(systemName: "person.crop.circle.badge.plus")
                        .font(.system(size: 40)).foregroundStyle(.tint)
                    Text(i18n.t("auth_modal_title_signup")).font(.title3.weight(.semibold))
                    Text(i18n.t("auth_modal_blurb")).font(.subheadline).foregroundStyle(.secondary)
                }
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 8)
                ProviderButtons(busy: $busy, errorKey: $errorKey)
                Button { emailSheet = true } label: {
                    Label(i18n.t("app_continue_email"), systemImage: "envelope.fill")
                        .fontWeight(.medium).frame(maxWidth: .infinity, minHeight: 32)
                }
                // On the button, not the section: a section hands the modifier to every row.
                .sheet(isPresented: $emailSheet) { AuthSheet() }
                if let errorKey {
                    Text(i18n.t(errorKey)).font(.subheadline).foregroundStyle(Color.vpDanger)
                }
            }
            .disabled(busy)
        }
    }
}

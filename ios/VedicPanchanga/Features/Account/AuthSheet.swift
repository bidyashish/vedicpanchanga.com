import AuthenticationServices
import SwiftUI

/// Sign in / sign up sheet: Apple, Google and email + password, whichever the
/// server has switched on (`/api/auth/config`).
struct AuthSheet: View {
    @Environment(I18n.self) private var i18n
    @Environment(AccountStore.self) private var account
    @Environment(\.dismiss) private var dismiss
    @Environment(\.webAuthenticationSession) private var webSession
    @Environment(\.colorScheme) private var scheme

    /// Why the sheet opened ("auth_reason_save"), shown above the form.
    var reasonKey: String?

    enum Mode { case signIn, signUp, forgot }
    @State private var mode: Mode = .signIn
    @State private var email = ""
    @State private var password = ""
    @State private var name = ""
    @State private var busy = false
    @State private var errorKey: String?
    @State private var resetSent = false

    private var config: AuthConfig? { account.config }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    VStack(alignment: .leading, spacing: 6) {
                        Text(i18n.t(reasonKey ?? "auth_modal_blurb")).font(.subheadline).foregroundStyle(.secondary)
                    }
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets())
                }
                if mode != .forgot { providers }
                if config?.emailPassword ?? false { emailForm }
                if let errorKey {
                    Section { Text(i18n.t(errorKey)).foregroundStyle(Color.vpDanger).font(.subheadline) }
                }
                Section {
                    Text(termsNotice).font(.footnote).foregroundStyle(.secondary)
                        .listRowBackground(Color.clear)
                }
            }
            .disabled(busy)
            .overlay { if busy { ProgressView(i18n.t("auth_working")).padding(20).background(.regularMaterial, in: .rect(cornerRadius: 16)) } }
            .navigationTitle(i18n.t(mode == .signUp ? "auth_modal_title_signup" : mode == .forgot ? "auth_forgot_title" : "auth_modal_title_signin"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(i18n.t("pd_close"), systemImage: "xmark") { dismiss() }
                }
            }
            .onChange(of: account.user) { _, user in if user != nil { dismiss() } }
        }
    }

    private var termsNotice: AttributedString {
        let site = AppConfig.siteURL.absoluteString
        let text = i18n.t("auth_terms_notice", "[\(i18n.t("footer_terms"))](\(site)/terms)", "[\(i18n.t("footer_privacy"))](\(site)/privacy)")
        return (try? AttributedString(markdown: text)) ?? AttributedString(text)
    }

    @ViewBuilder
    private var providers: some View {
        let apple = config?.apple ?? false
        let google = config?.googleClientId != nil && GoogleSignIn.available
        if apple || google {
            Section {
                if apple {
                    SignInWithAppleButton(.continue) { request in
                        request.requestedScopes = [.fullName, .email]
                    } onCompletion: { result in
                        handleApple(result)
                    }
                    .signInWithAppleButtonStyle(scheme == .dark ? .white : .black)
                    .frame(height: 48)
                    .listRowInsets(EdgeInsets())
                }
                if google {
                    Button {
                        run(fallback: "auth_error_google") {
                            let token = try await GoogleSignIn.idToken(using: webSession)
                            try await account.loginGoogle(idToken: token)
                        }
                    } label: {
                        Label(i18n.t("app_google"), systemImage: "g.circle.fill")
                            .fontWeight(.medium).frame(maxWidth: .infinity, minHeight: 32)
                    }
                }
            }
        }
    }

    @ViewBuilder
    private var emailForm: some View {
        Section {
            TextField(i18n.t("auth_email"), text: $email)
                .textContentType(.emailAddress).keyboardType(.emailAddress)
                .textInputAutocapitalization(.never).autocorrectionDisabled()
            if mode != .forgot {
                SecureField(i18n.t(mode == .signUp ? "auth_new_password" : "auth_password"), text: $password)
                    .textContentType(mode == .signUp ? .newPassword : .password)
            }
            if mode == .signUp {
                TextField(i18n.t("auth_name"), text: $name).textContentType(.name)
            }
        } footer: {
            if mode == .signUp { Text(i18n.t("auth_password_hint")) }
            if mode == .forgot { Text(i18n.t(resetSent ? "auth_reset_sent" : "auth_forgot_hint")) }
        }
        Section {
            Button(action: submit) {
                Text(i18n.t(mode == .signUp ? "auth_create_account" : mode == .forgot ? "auth_send_reset" : "auth_sign_in"))
                    .fontWeight(.semibold).frame(maxWidth: .infinity)
            }
            .disabled(email.isEmpty || (mode != .forgot && password.isEmpty))
            switch mode {
            case .signIn:
                Button(i18n.t("auth_no_account") + " " + i18n.t("auth_sign_up")) { switchTo(.signUp) }
                if config?.passwordReset ?? false { Button(i18n.t("auth_forgot")) { switchTo(.forgot) } }
            case .signUp:
                Button(i18n.t("auth_have_account") + " " + i18n.t("auth_sign_in")) { switchTo(.signIn) }
            case .forgot:
                Button(i18n.t("auth_back_to_sign_in")) { switchTo(.signIn) }
            }
        }
    }

    private func switchTo(_ new: Mode) {
        mode = new
        errorKey = nil
        resetSent = false
    }

    private func submit() {
        let mail = email.trimmingCharacters(in: .whitespaces)
        run(fallback: "auth_error_generic") {
            switch mode {
            case .signIn: try await account.login(email: mail, password: password)
            case .signUp: try await account.signup(email: mail, password: password, name: name.trimmingCharacters(in: .whitespaces))
            case .forgot:
                try await APIClient.shared.forgotPassword(email: mail)
                resetSent = true
            }
        }
    }

    private func handleApple(_ result: Result<ASAuthorization, Error>) {
        guard case .success(let authorization) = result,
              let credential = authorization.credential as? ASAuthorizationAppleIDCredential,
              let token = credential.identityToken.flatMap({ String(data: $0, encoding: .utf8) }) else {
            if case .failure(let error) = result, (error as? ASAuthorizationError)?.code == .canceled { return }
            errorKey = "auth_error_generic"
            return
        }
        // Apple only sends the name the first time this Apple ID signs in.
        let full = credential.fullName.map { PersonNameComponentsFormatter().string(from: $0) } ?? ""
        run(fallback: "auth_error_generic") {
            try await account.loginApple(identityToken: token, name: full.isEmpty ? nil : full)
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

extension I18n {
    /// Maps a backend error code ("invalid_credentials") to its `auth_error_*` string key.
    func authErrorKey(_ error: APIError, fallback: String = "auth_error_generic") -> String {
        if error.status == 0 { return "app_error_network" }
        if error.status == 429 { return "auth_error_rate_limited" }
        let key = "auth_error_\(error.code)"
        return has(key) ? key : fallback
    }
}

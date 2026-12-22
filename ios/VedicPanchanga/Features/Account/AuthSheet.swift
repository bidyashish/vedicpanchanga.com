import SwiftUI

/// Sign in / sign up sheet: Apple, Google and email + password, whichever the
/// server has switched on (`/api/auth/config`).
struct AuthSheet: View {
    @Environment(I18n.self) private var i18n
    @Environment(AccountStore.self) private var account
    @Environment(\.dismiss) private var dismiss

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
    @FocusState private var passwordFocused: Bool

    private var config: AuthConfig? { account.config }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 20) {
                    header
                    if config?.emailPassword ?? false { emailForm }
                    if let errorKey {
                        Label(i18n.t(errorKey), systemImage: "exclamationmark.circle.fill")
                            .font(.subheadline).foregroundStyle(Color.vpDanger)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    if mode != .forgot && ProviderButtons.available(config) {
                        if config?.emailPassword ?? false { orDivider }
                        VStack(spacing: 12) { ProviderButtons(busy: $busy, errorKey: $errorKey, filled: true) }
                    }
                    if config?.emailPassword ?? false { modeSwitch }
                    Text(termsNotice).font(.footnote).foregroundStyle(.secondary).multilineTextAlignment(.center)
                }
                .frame(maxWidth: 440)
                .padding(.horizontal, 24)
                .padding(.bottom, 24)
                .frame(maxWidth: .infinity)
            }
            .scrollDismissesKeyboard(.interactively)
            .pageBackground()
            .disabled(busy)
            .overlay { if busy { ProgressView(i18n.t("auth_working")).padding(20).background(.regularMaterial, in: .rect(cornerRadius: 16)) } }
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

    private var title: String {
        i18n.t(mode == .signUp ? "auth_modal_title_signup" : mode == .forgot ? "auth_forgot_title" : "auth_modal_title_signin")
    }

    private var header: some View {
        VStack(spacing: 10) {
            Image(systemName: mode == .forgot ? "key.fill" : "sun.horizon.fill")
                .font(.system(size: 32)).foregroundStyle(Color.vpPrimary)
                .frame(width: 72, height: 72)
                .background(Color.vpPrimary.opacity(0.14), in: .circle)
                .accessibilityHidden(true)
            Text(title).font(.title2.bold()).accessibilityAddTraits(.isHeader)
            Text(i18n.t(mode == .forgot ? (resetSent ? "auth_reset_sent" : "auth_forgot_hint") : reasonKey ?? "auth_modal_blurb"))
                .font(.subheadline).foregroundStyle(.secondary)
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity)
    }

    private var orDivider: some View {
        HStack(spacing: 12) {
            VStack { Divider() }
            Text(i18n.t("auth_or")).font(.footnote).foregroundStyle(.secondary)
            VStack { Divider() }
        }
    }

    private func field(_ content: some View) -> some View {
        content
            .padding(.horizontal, 16)
            .frame(minHeight: 50)
            .background(Color(.secondarySystemGroupedBackground), in: .rect(cornerRadius: 14))
            .overlay { RoundedRectangle(cornerRadius: 14).strokeBorder(Color(.separator).opacity(0.5)) }
    }

    private var emailForm: some View {
        VStack(spacing: 12) {
            if mode == .signUp {
                field(TextField(i18n.t("auth_name"), text: $name).textContentType(.name))
            }
            field(TextField(i18n.t("auth_email"), text: $email)
                .textContentType(.emailAddress).keyboardType(.emailAddress)
                .textInputAutocapitalization(.never).autocorrectionDisabled())
            if mode != .forgot {
                // Not `.newPassword`: the strong-password suggestion swallows typed characters.
                field(SecureField(i18n.t(mode == .signUp ? "auth_new_password" : "auth_password"), text: $password)
                    .textContentType(.password)
                    .focused($passwordFocused))
            }
            if mode == .signUp {
                Text(i18n.t("auth_password_hint")).font(.footnote).foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 4)
            }
            if mode == .signIn && (config?.passwordReset ?? false) {
                Button(i18n.t("auth_forgot")) { switchTo(.forgot) }
                    .font(.subheadline)
                    .frame(maxWidth: .infinity, alignment: .trailing)
            }
            Button(action: submit) {
                Text(i18n.t(mode == .signUp ? "auth_create_account" : mode == .forgot ? "auth_send_reset" : "auth_sign_in"))
                    .fontWeight(.semibold).frame(maxWidth: .infinity, minHeight: 34)
            }
            .buttonStyle(.borderedProminent)
            .buttonBorderShape(.roundedRectangle(radius: 14))
            .disabled(!canSubmit)
        }
        // The keyboard covers the button, so return submits too.
        .submitLabel(.go)
        .onSubmit { if canSubmit { submit() } else if !email.isEmpty { passwordFocused = true } }
    }

    private var canSubmit: Bool { !email.isEmpty && (mode == .forgot || !password.isEmpty) }

    /// The line that moves between signing in and signing up.
    private var modeSwitch: some View {
        Group {
            switch mode {
            case .signIn:
                Button(i18n.t("auth_no_account") + " " + i18n.t("auth_sign_up")) { switchTo(.signUp) }
            case .signUp:
                Button(i18n.t("auth_have_account") + " " + i18n.t("auth_sign_in")) { switchTo(.signIn) }
            case .forgot:
                Button(i18n.t("auth_back_to_sign_in")) { switchTo(.signIn) }
            }
        }
        .font(.subheadline.weight(.medium))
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

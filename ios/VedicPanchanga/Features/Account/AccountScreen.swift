import StoreKit
import SwiftUI

/// Profile, plan, security and account deletion. Mirrors the website's /account page.
struct AccountScreen: View {
    @Environment(I18n.self) private var i18n
    @Environment(AccountStore.self) private var account
    @Environment(PremiumStore.self) private var premium

    @State private var signingIn = false
    @State private var currentPassword = ""
    @State private var newPassword = ""
    @State private var passwordNote: (key: String, ok: Bool)?
    @State private var confirmingDelete = false
    @State private var managing = false
    @State private var busy = false

    var body: some View {
        Form {
            if !account.enabled {
                Section { Text(i18n.t(account.status == .loading ? "loading" : "auth_error_disabled")).foregroundStyle(.secondary) }
            } else if let user = account.user {
                profile(user)
                plan(user)
                security(user)
                Section {
                    Button(i18n.t("auth_sign_out"), systemImage: "rectangle.portrait.and.arrow.right") {
                        Task { await account.logout() }
                    }
                }
                Section {
                    Button(i18n.t("acct_delete_confirm"), systemImage: "trash", role: .destructive) { confirmingDelete = true }
                } header: {
                    Text(i18n.t("acct_danger"))
                } footer: {
                    // Only the user can cancel an App Store subscription, so do not claim the deletion does.
                    Text(i18n.t(user.billingProvider == "apple" ? "app_delete_hint_app_store" : "acct_delete_hint"))
                }
            } else {
                Section {
                    Text(i18n.t("acct_signin_prompt")).foregroundStyle(.secondary)
                    Button(i18n.t("auth_sign_in"), systemImage: "person.crop.circle") { signingIn = true }
                } footer: {
                    Text(i18n.t("auth_modal_blurb"))
                }
            }
        }
        .disabled(busy)
        .navigationTitle(i18n.t("acct_title"))
        .sheet(isPresented: $signingIn) { AuthSheet() }
        .manageSubscriptionsSheet(isPresented: $managing)
        .confirmationDialog(i18n.t("acct_delete_prompt"), isPresented: $confirmingDelete, titleVisibility: .visible) {
            Button(i18n.t("acct_delete_confirm"), role: .destructive) {
                Task {
                    busy = true
                    defer { busy = false }
                    try? await account.deleteAccount()
                }
            }
        }
        .refreshable { await account.refresh() }
        .task { await account.refresh() }
    }

    @ViewBuilder
    private func profile(_ user: AuthUser) -> some View {
        Section {
            if let name = user.name, !name.isEmpty { LabeledContent(i18n.t("auth_name").components(separatedBy: "(")[0].trimmingCharacters(in: .whitespaces), value: name) }
            LabeledContent(i18n.t("auth_email"), value: user.email)
        } header: {
            Text(i18n.t("acct_signed_in_as"))
        } footer: {
            let since = VPDate.format(user.createdAt, "d MMM y", .current, i18n.locale)
            let provider = ["google", "apple", "email"].contains(user.provider) ? i18n.t("acct_provider_\(user.provider)") : ""
            Text([provider, i18n.t("acct_member_since", since)].filter { !$0.isEmpty }.joined(separator: " · "))
        }
    }

    @ViewBuilder
    private func plan(_ user: AuthUser) -> some View {
        Section {
            LabeledContent(i18n.t("acct_plan")) {
                Pill(text: i18n.t(user.isPremium ? "acct_plan_premium" : "acct_plan_free"), tint: user.isPremium ? .vpSuccess : .secondary)
            }
            if user.isPremium {
                if let until = user.premiumUntil {
                    Text(i18n.t(user.cancelAtPeriodEnd ? "acct_cancels" : "acct_renews", VPDate.format(until, "d MMM y", .current, i18n.locale)))
                        .font(.subheadline).foregroundStyle(.secondary)
                }
                if user.billingProvider == "apple" {
                    Button(i18n.t("app_manage_subscription"), systemImage: "creditcard") { managing = true }
                } else if user.hasBilling {
                    // A plan bought on the website is managed there (Stripe portal).
                    Link(destination: AppConfig.siteURL.appendingPathComponent("account")) {
                        Label(i18n.t("acct_manage_billing"), systemImage: "safari")
                    }
                }
            } else if premium.available {
                ForEach(premium.products, id: \.id) { product in
                    Button {
                        Task { await premium.purchase(product) }
                    } label: {
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(i18n.t(product.id == AppConfig.productYearly ? "acct_plan_yearly" : "acct_plan_monthly")).fontWeight(.semibold)
                                Text(i18n.t("acct_upgrade")).font(.caption).foregroundStyle(.secondary)
                            }
                            Spacer()
                            Text(product.displayPrice).fontWeight(.semibold).monospacedDigit()
                        }
                    }
                }
                Button(i18n.t("app_restore"), systemImage: "arrow.clockwise") { Task { await premium.restore() } }
            } else {
                Text(i18n.t("acct_billing_unavailable")).font(.subheadline).foregroundStyle(.secondary)
            }
            if let key = premium.errorKey {
                Text(i18n.t(key)).font(.subheadline).foregroundStyle(Color.vpDanger)
            }
        } footer: {
            VStack(alignment: .leading, spacing: 6) {
                Text(user.isPremium ? i18n.t("acct_premium_desc", account.config?.premiumChartLimit ?? user.chartLimit)
                     : premium.available ? i18n.t("app_premium_hint", account.config?.premiumChartLimit ?? 200) : i18n.t("acct_free_desc", user.chartLimit))
                if !user.isPremium, premium.available {
                    HStack(spacing: 16) {
                        Link(i18n.t("footer_terms"), destination: AppConfig.siteURL.appendingPathComponent("terms"))
                        Link(i18n.t("footer_privacy"), destination: AppConfig.siteURL.appendingPathComponent("privacy"))
                    }
                }
            }
        }
        .disabled(premium.busy)
    }

    @ViewBuilder
    private func security(_ user: AuthUser) -> some View {
        Section {
            if user.hasPassword {
                SecureField(i18n.t("acct_current_password"), text: $currentPassword).textContentType(.password)
            }
            SecureField(i18n.t("auth_new_password"), text: $newPassword).textContentType(.password)
            Button(i18n.t(user.hasPassword ? "acct_change_password" : "auth_set_password")) {
                Task {
                    busy = true
                    defer { busy = false }
                    do {
                        try await account.changePassword(current: user.hasPassword ? currentPassword : nil, new: newPassword)
                        currentPassword = ""
                        newPassword = ""
                        passwordNote = ("acct_password_changed", true)
                    } catch let error as APIError {
                        passwordNote = (i18n.authErrorKey(error), false)
                    } catch {
                        passwordNote = ("auth_error_generic", false)
                    }
                }
            }
            .disabled(newPassword.count < 8 || (user.hasPassword && currentPassword.isEmpty))
            if let note = passwordNote {
                Text(i18n.t(note.key)).font(.subheadline).foregroundStyle(note.ok ? Color.vpSuccess : Color.vpDanger)
            }
        } header: {
            Text(i18n.t("acct_security"))
        } footer: {
            Text(i18n.t(user.hasPassword || user.provider != "google" ? "auth_password_hint" : "acct_set_password_hint"))
        }
    }
}

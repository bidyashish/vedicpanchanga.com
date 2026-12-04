import Observation
import StoreKit

/// Premium subscription through the App Store (StoreKit 2).
///
/// The app never decides Premium on its own. A purchase yields a transaction
/// signed by Apple; the app posts that to the backend, which verifies the
/// signature chain and writes `premium_until` on the signed-in user. The UI
/// then reads `AccountStore.isPremium` like the website does.
@Observable
final class PremiumStore {
    private(set) var products: [Product] = []
    private(set) var busy = false
    /// An `auth_error_*` / `app_*` key describing the last failure, if any.
    var errorKey: String?

    private var account: AccountStore?
    private var updates: Task<Void, Never>?

    /// Loads the products and starts listening for renewals and purchases
    /// approved outside the app (Ask to Buy, another device).
    func start(account: AccountStore) async {
        self.account = account
        updates?.cancel()
        updates = Task { [weak self] in
            for await result in Transaction.updates {
                await self?.deliver(result)
            }
        }
        guard !AppConfig.productIDs.isEmpty else { return }
        let loaded = (try? await Product.products(for: AppConfig.productIDs)) ?? []
        // Yearly first, like the website's plan picker.
        products = loaded.sorted { $0.price > $1.price }
    }

    var available: Bool { !products.isEmpty && (account?.config?.appleBilling ?? false) }

    func purchase(_ product: Product) async {
        guard let user = account?.user else { return }
        busy = true
        defer { busy = false }
        errorKey = nil
        do {
            var options: Set<Product.PurchaseOption> = []
            // Ties the App Store subscription to this account for server notifications.
            if let token = UUID(uuidString: user.id) { options.insert(.appAccountToken(token)) }
            switch try await product.purchase(options: options) {
            case .success(let result): await deliver(result)
            case .pending, .userCancelled: break
            @unknown default: break
            }
        } catch {
            errorKey = "app_purchase_failed"
        }
    }

    /// "Restore purchases": re-sync with the App Store and resubmit what it holds.
    func restore() async {
        busy = true
        defer { busy = false }
        errorKey = nil
        try? await AppStore.sync()
        var found = false
        for await result in Transaction.currentEntitlements {
            found = true
            await deliver(result)
        }
        if !found { errorKey = "app_restore_none" }
    }

    private func deliver(_ result: VerificationResult<Transaction>) async {
        // Only signed-in users can hold Premium; an unverified result is ignored
        // locally and would be rejected by the server anyway.
        guard case .verified(let transaction) = result, let account, account.user != nil else { return }
        do {
            account.adopt(try await APIClient.shared.submitAppleTransaction(jws: result.jwsRepresentation))
            await transaction.finish()
        } catch let error as APIError where error.status == 409 {
            // Either this account already has a (web) Premium plan, or the App
            // Store subscription already belongs to another account.
            errorKey = error.code == "already_premium" ? "acct_already_premium" : "app_purchase_other_account"
            await transaction.finish()
        } catch {
            // Left unfinished: StoreKit redelivers it on the next launch.
            errorKey = "app_purchase_failed"
        }
    }
}

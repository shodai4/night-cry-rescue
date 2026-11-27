import Foundation
import StoreKit

/// 買い切りの Pro。全サウンド・フローの編集をひらく。
@MainActor
final class ProStore: ObservableObject {
    static let productID = "com.shodai4.nightcryrescue.pro"
    static let priceNote = "買い切り"

    @Published private(set) var product: Product?
    @Published private(set) var hasPurchased = false
    @Published private(set) var isLoading = false
    @Published var message: String?

    /// 実機で全機能を確かめるための、確認用の切り替え。
    @Published var previewEnabled: Bool {
        didSet { defaults.set(previewEnabled, forKey: Self.previewKey) }
    }

    private let defaults: UserDefaults
    private var updatesTask: Task<Void, Never>?

    private static let previewKey = "ncr.proPreview"

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        self.previewEnabled = defaults.bool(forKey: Self.previewKey)
    }

    var isPro: Bool {
        hasPurchased || previewEnabled
    }

    var priceText: String? {
        product?.displayPrice
    }

    // MARK: - 起動

    func start() async {
        if updatesTask == nil {
            updatesTask = Task { [weak self] in
                await self?.observeTransactions()
            }
        }
        await refreshEntitlement()
        if product == nil { await loadProduct() }
    }

    // MARK: - 読み込み・購入・復元

    func loadProduct() async {
        isLoading = true
        defer { isLoading = false }
        do {
            let products = try await Product.products(for: [Self.productID])
            product = products.first
            if product == nil {
                message = "Proの情報を読み込めませんでした。通信の状態をご確認ください。"
            }
        } catch {
            message = "Proの情報を読み込めませんでした。"
        }
    }

    func purchase() async {
        if product == nil { await loadProduct() }
        guard let product else { return }

        isLoading = true
        defer { isLoading = false }
        do {
            let result = try await product.purchase()
            switch result {
            case .success(let verification):
                let transaction = try verified(verification)
                await transaction.finish()
                hasPurchased = true
                message = "Proをひらきました。"
            case .pending:
                message = "購入の承認を待っています。"
            case .userCancelled:
                break
            @unknown default:
                break
            }
        } catch {
            message = "購入を完了できませんでした。"
        }
    }

    func restore() async {
        isLoading = true
        defer { isLoading = false }
        do {
            try await AppStore.sync()
            await refreshEntitlement()
            message = hasPurchased ? "Proを復元しました。" : "購入は見つかりませんでした。"
        } catch {
            message = "復元できませんでした。"
        }
    }

    func refreshEntitlement() async {
        var owned = false
        for await result in Transaction.currentEntitlements {
            guard case .verified(let transaction) = result else { continue }
            if transaction.productID == Self.productID, transaction.revocationDate == nil {
                owned = true
            }
        }
        hasPurchased = owned
    }

    // MARK: - 裏側

    private func observeTransactions() async {
        for await result in Transaction.updates {
            guard case .verified(let transaction) = result else { continue }
            if transaction.productID == Self.productID {
                hasPurchased = transaction.revocationDate == nil
            }
            await transaction.finish()
        }
    }

    private func verified<T>(_ result: VerificationResult<T>) throws -> T {
        switch result {
        case .unverified:
            throw PurchaseError.unverified
        case .verified(let safe):
            return safe
        }
    }

    enum PurchaseError: Error {
        case unverified
    }
}

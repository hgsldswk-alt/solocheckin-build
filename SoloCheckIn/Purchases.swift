import Combine
import Foundation
import StoreKit

@MainActor
final class Purchases: ObservableObject {
    static let proID = "com.hgsldswk.solocheckin.pro"
    private static let legacyTrialID = "com.hgsldswk.solocheckin.trial"
    @Published private(set) var pro: Product?
    @Published private(set) var busy = false
    @Published var message: String?
    var onChange: (() async -> Void)?
    private var updates: Task<Void, Never>?
    private var entitlementUpdate: Task<Void, Error>?

    func start() async {
        guard !Launch.testing, !Launch.isFree, updates == nil else { return }
        updates = Task { [weak self] in
            for await result in Transaction.updates {
                guard !Task.isCancelled else { return }
                if case let .verified(transaction) = result,
                   [Self.proID, Self.legacyTrialID].contains(transaction.productID) {
                    await self?.syncEntitlements()
                    await transaction.finish()
                }
            }
        }
        await syncEntitlements()
    }

    func load() async {
        guard !Launch.testing, !Launch.isFree, pro == nil else { return }
        do {
            let products = try await Product.products(for: [Self.proID])
            pro = products.first { $0.id == Self.proID && $0.type == .nonConsumable }
            if pro == nil { message = "purchase.unavailable" }
            else if message == "purchase.unavailable" { message = nil }
        } catch { message = "purchase.unavailable" }
    }

    func buyPro() async {
        guard !busy, let pro else { return }
        busy = true
        message = nil
        defer { busy = false }
        do {
            switch try await pro.purchase() {
            case .success(let result):
                guard case let .verified(transaction) = result, transaction.productID == Self.proID
                else { throw LocalError.invalid }
                try await updateEntitlements(purchase: transaction.revocationDate == nil)
                await transaction.finish()
            case .pending: message = "purchase.pending"
            case .userCancelled: break
            @unknown default: message = "purchase.unavailable"
            }
        } catch { message = "purchase.unavailable" }
    }

    func restore() async {
        guard !busy, !Launch.testing else { return }
        busy = true
        message = nil
        defer { busy = false }
        do {
            try await AppStore.sync()
            try await updateEntitlements()
            message = "purchase.restored"
        } catch { message = "purchase.unavailable" }
    }

    private func syncEntitlements() async {
        do { try await updateEntitlements() }
        catch { message = "purchase.unavailable" }
    }

    private func updateEntitlements(purchase: Bool? = nil) async throws {
        let previous = entitlementUpdate
        let task = Task { @MainActor in
            _ = await previous?.result
            try await readEntitlements(purchase: purchase)
        }
        entitlementUpdate = task
        try await task.value
    }

    private func readEntitlements(purchase: Bool?) async throws {
        var bought = false
        var claimed: Date?
        var uncertainPro = false
        for await result in Transaction.currentEntitlements {
            switch result {
            case .verified(let transaction):
                guard transaction.revocationDate == nil, !transaction.isUpgraded else { continue }
                if transaction.productID == Self.proID { bought = true }
                if transaction.productID == Self.legacyTrialID {
                    claimed = min(claimed ?? transaction.originalPurchaseDate, transaction.originalPurchaseDate)
                }
            case .unverified(let transaction, _):
                if transaction.productID == Self.proID { uncertainPro = true }
            }
        }
        let value = bought, receipt = claimed, uncertain = uncertainPro
        _ = try await LocalStore.update {
            if let purchase { $0.entitlement.purchasedPro = purchase }
            else if !uncertain { $0.entitlement.purchasedPro = value }
            if let receipt { $0.entitlement.restoreLegacyTrial(at: receipt) }
        }
        await onChange?()
    }
}

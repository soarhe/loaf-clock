import Foundation
import LoafClockCore
import Observation
#if canImport(StoreKit)
import StoreKit
#endif

@MainActor
@Observable
public final class StoreKitManager {
    public private(set) var currentTier: SubscriptionTier = .free
    public private(set) var hasCheckedEntitlements: Bool = false
    public private(set) var hasActiveAnnualSubscription: Bool = false
    public private(set) var hasLifetimeOwnership: Bool = false

    /// 严格从 StoreKit Product 读取本地化价格；未加载成功时为 nil，绝不展示硬编码占位价格
    public private(set) var annualDisplayPrice: String?
    public private(set) var lifetimeDisplayPrice: String?
    /// 仅在产品确实配置了 freeTrial 推介优惠且当前账户符合资格时返回真实周期文案（如 "7-Day"）
    public private(set) var freeTrialDurationText: String?

    public private(set) var isCatalogLoading: Bool = false
    public private(set) var isTransactionInFlight: Bool = false
    public private(set) var catalogLoadFailed: Bool = false
    public private(set) var statusMessage: String?

    public var isEligibleForFreeTrial: Bool {
        freeTrialDurationText != nil
    }

    #if canImport(StoreKit)
    private var annualProduct: Product?
    private var lifetimeProduct: Product?
    private var inFlightEntitlementTask: Task<Void, Never>?
    @ObservationIgnored
    private nonisolated(unsafe) var updatesTask: Task<Void, Never>?
    #endif

    public init() {
        #if canImport(StoreKit)
        updatesTask = listenForTransactionUpdates()
        Task {
            // 关键解耦：立即离线核验本地已购权益，绝不等待网络商品目录
            await refreshEntitlements()
            await loadProducts()
        }
        #else
        hasCheckedEntitlements = true
        #endif
    }

    deinit {
        #if canImport(StoreKit)
        updatesTask?.cancel()
        #endif
    }

    /// 回到前台或重新打开付费墙时调用：同时对账本地权益并按需重试加载商品
    public func reconcileOnForeground() async {
        #if canImport(StoreKit)
        await refreshEntitlements()
        if annualProduct == nil || lifetimeProduct == nil {
            await loadProducts()
        } else {
            await refreshTrialEligibility()
        }
        #endif
    }

    public func loadProducts() async {
        #if canImport(StoreKit)
        guard !isCatalogLoading else { return }
        isCatalogLoading = true
        catalogLoadFailed = false
        defer { isCatalogLoading = false }

        do {
            let products = try await Product.products(for: EntitlementPolicy.allProductIDs)
            var foundAnnual: Product?
            var foundLifetime: Product?
            for p in products {
                if p.id == EntitlementPolicy.annualProductID {
                    foundAnnual = p
                } else if p.id == EntitlementPolicy.lifetimeProductID {
                    foundLifetime = p
                }
            }
            annualProduct = foundAnnual
            lifetimeProduct = foundLifetime
            annualDisplayPrice = foundAnnual?.displayPrice
            lifetimeDisplayPrice = foundLifetime?.displayPrice
            catalogLoadFailed = (foundAnnual == nil && foundLifetime == nil)
            await refreshTrialEligibility()
            if catalogLoadFailed {
                statusMessage = "Unable to load App Store plans right now. Check your connection and tap Retry."
            } else {
                statusMessage = nil
            }
        } catch {
            catalogLoadFailed = true
            statusMessage = "Unable to connect to the App Store. Please check your connection and try again."
        }
        #endif
    }

    public func purchaseAnnual() async -> Bool {
        #if canImport(StoreKit)
        guard !isTransactionInFlight else { return false }
        guard let product = annualProduct else {
            await loadProducts()
            guard let retried = annualProduct else {
                statusMessage = "Annual plan is temporarily unavailable. Please try again later."
                return false
            }
            return await purchase(retried)
        }
        return await purchase(product)
        #else
        return false
        #endif
    }

    public func purchaseLifetime() async -> Bool {
        #if canImport(StoreKit)
        guard !isTransactionInFlight else { return false }
        guard let product = lifetimeProduct else {
            await loadProducts()
            guard let retried = lifetimeProduct else {
                statusMessage = "Lifetime plan is temporarily unavailable. Please try again later."
                return false
            }
            return await purchase(retried)
        }
        return await purchase(product)
        #else
        return false
        #endif
    }

    public func restorePurchases() async -> Bool {
        #if canImport(StoreKit)
        guard !isTransactionInFlight else { return false }
        isTransactionInFlight = true
        defer { isTransactionInFlight = false }
        do {
            try await AppStore.sync()
            await refreshEntitlements()
            await refreshTrialEligibility()
            if currentTier != .free {
                statusMessage = "Purchases restored."
                return true
            } else {
                statusMessage = "No active LoafClock Pro purchases were found for this Apple Account."
                return false
            }
        } catch {
            statusMessage = "Could not restore purchases. Please check your connection and try again."
            return false
        }
        #else
        return false
        #endif
    }

    #if canImport(StoreKit)
    private func purchase(_ product: Product) async -> Bool {
        isTransactionInFlight = true
        defer { isTransactionInFlight = false }
        do {
            let result = try await product.purchase()
            switch result {
            case .success(let verification):
                let transaction = try checkVerified(verification)
                await refreshEntitlements()
                await transaction.finish()
                await refreshEntitlements()
                await refreshTrialEligibility()
                if currentTier != .free {
                    statusMessage = "LoafClock Pro unlocked."
                    return true
                } else {
                    statusMessage = "Purchase received, but entitlement is still syncing. Tap Restore Purchases if needed."
                    return false
                }
            case .userCancelled:
                statusMessage = nil
                return false
            case .pending:
                statusMessage = "Purchase is pending approval (e.g. Ask to Buy)."
                return false
            @unknown default:
                return false
            }
        } catch {
            statusMessage = "Purchase could not be completed. Please try again."
            return false
        }
    }

    public func refreshEntitlements() async {
        if let existing = inFlightEntitlementTask {
            await existing.value
            return
        }
        let task = Task { @MainActor in
            var foundLifetime = false
            var foundAnnual = false

            for await result in Transaction.currentEntitlements {
                guard let transaction = try? checkVerified(result), transaction.revocationDate == nil else { continue }
                if transaction.productID == EntitlementPolicy.lifetimeProductID {
                    foundLifetime = true
                } else if transaction.productID == EntitlementPolicy.annualProductID {
                    foundAnnual = true
                }
            }

            hasLifetimeOwnership = foundLifetime
            hasActiveAnnualSubscription = foundAnnual
            if foundLifetime {
                currentTier = .proLifetime
            } else if foundAnnual {
                currentTier = .proAnnual
            } else {
                currentTier = .free
            }
            hasCheckedEntitlements = true
        }
        inFlightEntitlementTask = task
        await task.value
        inFlightEntitlementTask = nil
    }

    private func refreshTrialEligibility() async {
        guard let annual = annualProduct,
              let sub = annual.subscription,
              let intro = sub.introductoryOffer,
              intro.paymentMode == .freeTrial else {
            freeTrialDurationText = nil
            return
        }
        let eligible = await sub.isEligibleForIntroOffer
        guard eligible else {
            freeTrialDurationText = nil
            return
        }
        freeTrialDurationText = formatSubscriptionPeriod(intro.period)
    }

    private func formatSubscriptionPeriod(_ period: Product.SubscriptionPeriod) -> String {
        let count = period.value
        switch period.unit {
        case .day: return count == 1 ? "1-Day" : "\(count)-Day"
        case .week: return count == 1 ? "7-Day" : "\(count * 7)-Day"
        case .month: return count == 1 ? "1-Month" : "\(count)-Month"
        case .year: return count == 1 ? "1-Year" : "\(count)-Year"
        @unknown default: return "Free"
        }
    }

    private func listenForTransactionUpdates() -> Task<Void, Never> {
        Task.detached { [weak self] in
            for await result in Transaction.updates {
                guard let self else { return }
                if case .verified(let transaction) = result {
                    await self.refreshEntitlements()
                    await transaction.finish()
                    await self.refreshEntitlements()
                    await self.refreshTrialEligibility()
                }
            }
        }
    }

    private func checkVerified<T>(_ result: VerificationResult<T>) throws -> T {
        switch result {
        case .unverified:
            throw NSError(domain: "LoafClock.StoreKit", code: 1, userInfo: [NSLocalizedDescriptionKey: "Unverified transaction"])
        case .verified(let safe):
            return safe
        }
    }
    #endif
}

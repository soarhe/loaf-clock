import Foundation

public enum SubscriptionTier: String, Codable, Sendable {
    case free
    case proAnnual     // Auto-renewable annual plan
    case proLifetime   // One-time non-consumable purchase
}

/// 透明且可验证的权益策略：
/// - Free：完整 14 天养酵母向导 + 免费启动 2 次动态烘焙排程 + 随时导出 JSON 数据
/// - Pro：无限次动态烘焙排程（年订或买断），历史数据与养酵母向导永久免费可读可导出
public enum EntitlementPolicy {
    public static let freeBakeLimit = 2
    public static let annualProductID = "com.loafclock.pro.annual"
    public static let lifetimeProductID = "com.loafclock.pro.lifetime"
    public static let allProductIDs = [annualProductID, lifetimeProductID]

    /// 法律条款与隐私政策 URL（Guideline 3.1.2 / 5.1.1 必填，已指向真实可访问的 GitHub Pages）
    public static let standardEULAURL = URL(string: "https://www.apple.com/legal/internet-services/itunes/dev/stdeula/")!
    public static let privacyPolicyURL = URL(string: "https://soarhe.github.io/loaf-clock/privacy.html")!

    /// 以「已启动的烘焙次数」计数，防止第 11 步取消后无限绕过免费额度
    public static func canStartNewBake(tier: SubscriptionTier, usedBakesCount: Int) -> Bool {
        if tier != .free { return true }
        return usedBakesCount < freeBakeLimit
    }

    public static func remainingFreeBakes(tier: SubscriptionTier, usedBakesCount: Int) -> Int {
        if tier != .free { return Int.max }
        return max(0, freeBakeLimit - usedBakesCount)
    }

    public static func canUseStarterGuide(tier: SubscriptionTier) -> Bool {
        true
    }

    public static func canExportAllData(tier: SubscriptionTier) -> Bool {
        true
    }
}

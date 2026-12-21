import Foundation

public struct ScaledIngredient: Identifiable, Equatable, Sendable {
    public let id: String
    public let name: String
    public let grams: Double
    public let bakerPercent: Double
    public let usDisplay: String

    public func formatted(in unit: UnitSystem) -> String {
        switch unit {
        case .grams:
            return grams >= 10 ? "\(Int(grams.rounded())) g" : String(format: "%.1f g", grams)
        case .usCups:
            return usDisplay
        }
    }
}

/// 面包师百分比与 g ↔ US cup/tsp 近似体积换算（建议精确烘焙优先使用克重）
public enum BakerMath {
    /// 行业常见近似密度：白面/全麦 1 cup ≈ 120g | 无麸质混合粉 ≈ 140g | 水 ≈ 237g | 活跃酵种 ≈ 227g | 细盐 1 tsp ≈ 6g
    public static func ingredients(for recipe: RecipePreset, loafCount: Int = 1) -> [ScaledIngredient] {
        let count = max(1, min(10, loafCount))
        let flour = recipe.flourGrams * Double(count)
        let water = flour * (recipe.hydrationPercent / 100.0)
        let starter = flour * (recipe.starterPercent / 100.0)
        let salt = flour * (recipe.saltPercent / 100.0)

        let flourLabel: String
        let flourGramsPerCup: Double
        let starterLabel: String
        switch recipe.style {
        case .classicCountry:
            flourLabel = "Bread Flour"
            flourGramsPerCup = 120.0
            starterLabel = "Active Sourdough Starter"
        case .wholeWheatBlend:
            flourLabel = "Bread + Whole Wheat Flour (50/50)"
            flourGramsPerCup = 120.0
            starterLabel = "Active Sourdough Starter"
        case .glutenFree:
            flourLabel = "Gluten-Free Bread Flour Blend"
            flourGramsPerCup = 140.0
            starterLabel = "Active Gluten-Free Starter"
        }

        return [
            ScaledIngredient(
                id: "flour",
                name: flourLabel,
                grams: flour,
                bakerPercent: 100.0,
                usDisplay: formatCups(flour / flourGramsPerCup)
            ),
            ScaledIngredient(
                id: "water",
                name: "Warm Water",
                grams: water,
                bakerPercent: recipe.hydrationPercent,
                usDisplay: formatCups(water / 237.0)
            ),
            ScaledIngredient(
                id: "starter",
                name: starterLabel,
                grams: starter,
                bakerPercent: recipe.starterPercent,
                usDisplay: formatCups(starter / 227.0)
            ),
            ScaledIngredient(
                id: "salt",
                name: "Fine Sea Salt",
                grams: salt,
                bakerPercent: recipe.saltPercent,
                usDisplay: formatTeaspoons(salt / 6.0)
            ),
        ]
    }

    public static func formatCups(_ cups: Double) -> String {
        let safe = sanitizeFinite(cups, fallback: 0, min: 0, max: 1000)
        let quarters = Int((safe * 4.0).rounded())
        let whole = quarters / 4
        let rem = quarters % 4
        let frac: String
        switch rem {
        case 1: frac = "¼"
        case 2: frac = "½"
        case 3: frac = "¾"
        default: frac = ""
        }
        if whole == 0 && frac.isEmpty { return "< ¼ cup" }
        if whole == 0 { return "\(frac) cup" }
        if frac.isEmpty { return whole == 1 ? "1 cup" : "\(whole) cups" }
        return "\(whole) \(frac) cups"
    }

    public static func formatTeaspoons(_ tsp: Double) -> String {
        let safe = sanitizeFinite(tsp, fallback: 0.25, min: 0, max: 500)
        let quarters = max(1, Int((safe * 4.0).rounded()))
        let whole = quarters / 4
        let rem = quarters % 4
        let frac: String
        switch rem {
        case 1: frac = "¼"
        case 2: frac = "½"
        case 3: frac = "¾"
        default: frac = ""
        }
        if whole == 0 { return "\(frac) tsp" }
        if frac.isEmpty { return "\(whole) tsp" }
        return "\(whole) \(frac) tsp"
    }
}

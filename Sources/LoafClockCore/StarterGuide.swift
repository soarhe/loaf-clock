import Foundation

public struct StarterStageGuide: Identifiable, Sendable {
    public let id: Int
    public let dayRange: String
    public let title: String
    public let ratio: String
    public let expectedLook: String
    public let tip: String
}

public struct StarterTroubleshootCard: Identifiable, Sendable {
    public let id: String
    public let symptom: String
    public let diagnosis: String
    public let action: String
}

/// 14 天新手养酵母结构化向导 + 真实排查卡（拒绝伪 AI 胡乱打分）
public enum StarterGuide {
    public static let stages: [StarterStageGuide] = [
        StarterStageGuide(
            id: 1,
            dayRange: "Day 1–2",
            title: "Wake Up Wild Yeast",
            ratio: "50g Flour + 50g Warm Water",
            expectedLook: "Thick pancake batter, little to no bubbles yet.",
            tip: "Keep around 72–76°F (22–24°C). Use unbleached flour."
        ),
        StarterStageGuide(
            id: 2,
            dayRange: "Day 3–4",
            title: "False Rise & Bacteria Shift",
            ratio: "Discard half → Feed 1:1:1 (50g/50g/50g)",
            expectedLook: "Sudden big rise followed by quiet slump + tangy/funky smell.",
            tip: "Do NOT panic when activity drops on Day 4—good yeast is taking over."
        ),
        StarterStageGuide(
            id: 3,
            dayRange: "Day 5–9",
            title: "Build Consistent Rhythm",
            ratio: "Feed 1:2:2 every 24h (or 12h if warm)",
            expectedLook: "Steady webbing bubbles, creamy yogurt smell, 1.5x–2x rise.",
            tip: "Mark jar height with a rubber band right after feeding."
        ),
        StarterStageGuide(
            id: 4,
            dayRange: "Day 10–14",
            title: "Bake-Ready Peak Test",
            ratio: "Feed 1:2:2",
            expectedLook: "Predictably doubles (2x+) in 4–6 hours for 3 days straight.",
            tip: "Ready to bake your first Country Boule!"
        ),
    ]

    public static let troubleshootCards: [StarterTroubleshootCard] = [
        StarterTroubleshootCard(
            id: "hooch",
            symptom: "Grey/clear liquid on top (Hooch)",
            diagnosis: "Your starter is hungry, NOT dead.",
            action: "Pour off or stir in liquid, discard down to 30g, and feed 1:2:2."
        ),
        StarterTroubleshootCard(
            id: "acetone",
            symptom: "Strong nail-polish / acetone smell",
            diagnosis: "Underfed or kitchen is too warm.",
            action: "Switch to a higher 1:3:3 feed ratio for 2 days to rebalance acidity."
        ),
        StarterTroubleshootCard(
            id: "pink",
            symptom: "Pink, orange, or fuzzy mold streaks",
            diagnosis: "Harmful bacterial/mold contamination.",
            action: "Discard entire jar immediately, sanitize glass with boiling water, and restart."
        ),
        StarterTroubleshootCard(
            id: "flat",
            symptom: "No rise after Day 5",
            diagnosis: "Usually too cold (<68°F) or chlorinated tap water.",
            action: "Use filtered water at 78°F and place jar in off-oven with the light on."
        ),
    ]

    public static func stage(forDay day: Int) -> StarterStageGuide {
        switch day {
        case ...2: return stages[0]
        case 3...4: return stages[1]
        case 5...9: return stages[2]
        default: return stages[3]
        }
    }
}

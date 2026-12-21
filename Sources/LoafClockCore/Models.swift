import Foundation

public enum UnitSystem: String, Codable, CaseIterable, Sendable {
    case grams = "g"
    case usCups = "cups"
}

public enum TemperatureUnit: String, Codable, CaseIterable, Sendable {
    case fahrenheit = "°F"
    case celsius = "°C"
}

public enum FlourStyle: String, Codable, CaseIterable, Identifiable, Sendable {
    case classicCountry = "Classic Country"
    case wholeWheatBlend = "50% Whole Wheat"
    case glutenFree = "Gluten-Free Sourdough"

    public var id: String { rawValue }

    /// 相对经典白面的一发速度系数（全麦发酵更快，无麸质需略短且少折叠防散架）
    public var fermentationSpeedFactor: Double {
        switch self {
        case .classicCountry: return 1.0
        case .wholeWheatBlend: return 0.85
        case .glutenFree: return 0.80
        }
    }

    public var defaultFoldCount: Int {
        switch self {
        case .classicCountry: return 4
        case .wholeWheatBlend: return 4
        case .glutenFree: return 1 // 无麸质面团无面筋网，仅做一次轻柔整理
        }
    }
}

@inline(__always)
internal func sanitizeFinite(_ value: Double, fallback: Double, min minVal: Double, max maxVal: Double) -> Double {
    guard value.isFinite else { return fallback }
    return Swift.min(maxVal, Swift.max(minVal, value))
}

public struct RecipePreset: Codable, Identifiable, Equatable, Hashable, Sendable {
    public let id: UUID
    public var name: String
    public var style: FlourStyle
    public var flourGrams: Double
    public var hydrationPercent: Double
    public var starterPercent: Double
    public var saltPercent: Double
    public var coldProofHours: Double

    public init(
        id: UUID = UUID(),
        name: String,
        style: FlourStyle,
        flourGrams: Double,
        hydrationPercent: Double,
        starterPercent: Double = 20.0,
        saltPercent: Double = 2.0,
        coldProofHours: Double = 12.0
    ) {
        self.id = id
        self.name = name
        self.style = style
        self.flourGrams = sanitizeFinite(flourGrams, fallback: 500, min: 100, max: 5000)
        self.hydrationPercent = sanitizeFinite(hydrationPercent, fallback: 72, min: 50, max: 120)
        self.starterPercent = sanitizeFinite(starterPercent, fallback: 20, min: 5, max: 50)
        self.saltPercent = sanitizeFinite(saltPercent, fallback: 2, min: 0.5, max: 5)
        self.coldProofHours = sanitizeFinite(coldProofHours, fallback: 12, min: 1, max: 48)
    }

    public static let defaults: [RecipePreset] = [
        RecipePreset(
            name: "Classic Country Boule",
            style: .classicCountry,
            flourGrams: 500,
            hydrationPercent: 72,
            starterPercent: 20,
            saltPercent: 2,
            coldProofHours: 12
        ),
        RecipePreset(
            name: "Hearty 50% Whole Wheat",
            style: .wholeWheatBlend,
            flourGrams: 500,
            hydrationPercent: 78,
            starterPercent: 20,
            saltPercent: 2,
            coldProofHours: 12
        ),
        RecipePreset(
            name: "Gluten-Free Artisan Loaf",
            style: .glutenFree,
            flourGrams: 400,
            hydrationPercent: 95,
            starterPercent: 25,
            saltPercent: 2.2,
            coldProofHours: 10
        ),
    ]
}

public enum BakeStepKind: String, Codable, Sendable {
    case feedStarter = "Feed Starter"
    case autolyse = "Autolyse / Mix"
    case stretchAndFold = "Stretch & Fold"
    case bulkFermentRest = "Bulk Ferment"
    case shapeAndBasket = "Shape & Banneton"
    case coldProof = "Cold Proof (Fridge)"
    case preheatOven = "Preheat Dutch Oven"
    case bakeCovered = "Bake Covered"
    case bakeUncovered = "Bake Uncovered"
}

public enum BakeStepStatus: String, Sendable {
    case scheduled
    case active
    case overdue
    case completed
}

public struct BakeStep: Codable, Identifiable, Equatable, Sendable {
    public let id: UUID
    public var kind: BakeStepKind
    public var title: String
    public var detail: String
    public var scheduledStart: Date
    public var durationMinutes: Int
    public var completedAt: Date?

    public var scheduledEnd: Date {
        scheduledStart.addingTimeInterval(Double(max(1, durationMinutes)) * 60.0)
    }

    public var isCompleted: Bool { completedAt != nil }

    public func status(at now: Date) -> BakeStepStatus {
        if isCompleted { return .completed }
        if now < scheduledStart { return .scheduled }
        if now <= scheduledEnd { return .active }
        return .overdue
    }

    public init(
        id: UUID = UUID(),
        kind: BakeStepKind,
        title: String,
        detail: String,
        scheduledStart: Date,
        durationMinutes: Int,
        completedAt: Date? = nil
    ) {
        self.id = id
        self.kind = kind
        self.title = title
        self.detail = detail
        self.scheduledStart = scheduledStart
        self.durationMinutes = max(1, durationMinutes)
        self.completedAt = completedAt
    }
}

public struct BakeSession: Codable, Identifiable, Equatable, Sendable {
    public let id: UUID
    public var recipe: RecipePreset
    public var loafCount: Int
    public var ambientTempCelsius: Double
    public var targetBakeReady: Date
    public var steps: [BakeStep]
    public var totalShiftMinutes: Int
    public var createdAt: Date

    public init(
        id: UUID = UUID(),
        recipe: RecipePreset,
        loafCount: Int = 1,
        ambientTempCelsius: Double,
        targetBakeReady: Date,
        steps: [BakeStep],
        totalShiftMinutes: Int = 0,
        createdAt: Date = Date()
    ) {
        self.id = id
        self.recipe = recipe
        self.loafCount = max(1, min(10, loafCount))
        self.ambientTempCelsius = sanitizeFinite(ambientTempCelsius, fallback: 22.0, min: 10.0, max: 40.0)
        self.targetBakeReady = targetBakeReady
        self.steps = steps
        self.totalShiftMinutes = totalShiftMinutes
        self.createdAt = createdAt
    }

    private enum CodingKeys: String, CodingKey {
        case id, recipe, loafCount, ambientTempCelsius, targetBakeReady, steps, totalShiftMinutes, createdAt
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(UUID.self, forKey: .id)
        recipe = try c.decode(RecipePreset.self, forKey: .recipe)
        loafCount = max(1, min(10, (try? c.decode(Int.self, forKey: .loafCount)) ?? 1))
        let rawTemp = try c.decode(Double.self, forKey: .ambientTempCelsius)
        ambientTempCelsius = sanitizeFinite(rawTemp, fallback: 22.0, min: 10.0, max: 40.0)
        targetBakeReady = try c.decode(Date.self, forKey: .targetBakeReady)
        steps = try c.decode([BakeStep].self, forKey: .steps)
        totalShiftMinutes = try c.decode(Int.self, forKey: .totalShiftMinutes)
        createdAt = try c.decode(Date.self, forKey: .createdAt)
    }

    public var currentStepIndex: Int? {
        steps.firstIndex(where: { !$0.isCompleted })
    }

    public var currentStep: BakeStep? {
        guard let idx = currentStepIndex else { return nil }
        return steps[idx]
    }

    public var isFinished: Bool {
        !steps.isEmpty && steps.allSatisfy(\.isCompleted)
    }

    public var estimatedReadyTime: Date {
        if let last = steps.last {
            return last.completedAt ?? last.scheduledEnd
        }
        return targetBakeReady
    }

    /// 优先用实际完成时间戳计算一发（Mix 完成 -> Bulk Ferment 完成），若未记录则返回排程合计并标记 isEstimated
    public func resolvedBulkDuration() -> (minutes: Int, isEstimated: Bool) {
        let mixStep = steps.first(where: { $0.kind == .autolyse })
        let bulkStep = steps.first(where: { $0.kind == .bulkFermentRest })
        if let start = mixStep?.completedAt, let end = bulkStep?.completedAt, end > start {
            let mins = max(1, Int((end.timeIntervalSince(start) / 60.0).rounded()))
            return (mins, false)
        }
        let scheduledTotal = steps
            .filter { $0.kind == .stretchAndFold || $0.kind == .bulkFermentRest }
            .reduce(0) { $0 + $1.durationMinutes }
        return (max(60, scheduledTotal), true)
    }
}

public struct StarterDayLog: Codable, Identifiable, Equatable, Sendable {
    public let id: UUID
    public var dayNumber: Int
    public var date: Date
    public var riseMultiplier: Double
    public var smellTag: String
    public var note: String
    public var photoFilename: String?

    public init(
        id: UUID = UUID(),
        dayNumber: Int,
        date: Date = Date(),
        riseMultiplier: Double = 1.0,
        smellTag: String = "Mild / Floury",
        note: String = "",
        photoFilename: String? = nil
    ) {
        self.id = id
        self.dayNumber = max(1, min(365, dayNumber))
        self.date = date
        self.riseMultiplier = sanitizeFinite(riseMultiplier, fallback: 1.0, min: 0.5, max: 5.0)
        self.smellTag = smellTag
        self.note = note
        self.photoFilename = photoFilename
    }
}

public struct CrumbJournalEntry: Codable, Identifiable, Equatable, Sendable {
    public let id: UUID
    public var sourceSessionID: UUID?
    public var bakedAt: Date
    public var recipe: RecipePreset
    public var loafCount: Int
    public var ambientTempCelsius: Double
    public var actualBulkMinutes: Int
    public var isBulkEstimated: Bool
    public var crumbRating: Int
    public var crumbTag: String
    public var notes: String
    public var photoFilename: String?

    public init(
        id: UUID = UUID(),
        sourceSessionID: UUID? = nil,
        bakedAt: Date = Date(),
        recipe: RecipePreset,
        loafCount: Int = 1,
        ambientTempCelsius: Double,
        actualBulkMinutes: Int,
        isBulkEstimated: Bool = false,
        crumbRating: Int = 4,
        crumbTag: String = "Balanced",
        notes: String = "",
        photoFilename: String? = nil
    ) {
        self.id = id
        self.sourceSessionID = sourceSessionID
        self.bakedAt = bakedAt
        self.recipe = recipe
        self.loafCount = max(1, min(10, loafCount))
        self.ambientTempCelsius = sanitizeFinite(ambientTempCelsius, fallback: 22.0, min: 10.0, max: 40.0)
        self.actualBulkMinutes = max(1, actualBulkMinutes)
        self.isBulkEstimated = isBulkEstimated
        self.crumbRating = min(5, max(1, crumbRating))
        self.crumbTag = crumbTag
        self.notes = notes
        self.photoFilename = photoFilename
    }

    private enum CodingKeys: String, CodingKey {
        case id, sourceSessionID, bakedAt, recipe, loafCount, ambientTempCelsius, actualBulkMinutes, isBulkEstimated, crumbRating, crumbTag, notes, photoFilename
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(UUID.self, forKey: .id)
        sourceSessionID = try? c.decode(UUID.self, forKey: .sourceSessionID)
        bakedAt = try c.decode(Date.self, forKey: .bakedAt)
        recipe = try c.decode(RecipePreset.self, forKey: .recipe)
        loafCount = max(1, min(10, (try? c.decode(Int.self, forKey: .loafCount)) ?? 1))
        let rawTemp = try c.decode(Double.self, forKey: .ambientTempCelsius)
        ambientTempCelsius = sanitizeFinite(rawTemp, fallback: 22.0, min: 10.0, max: 40.0)
        actualBulkMinutes = max(1, try c.decode(Int.self, forKey: .actualBulkMinutes))
        isBulkEstimated = (try? c.decode(Bool.self, forKey: .isBulkEstimated)) ?? true
        crumbRating = min(5, max(1, try c.decode(Int.self, forKey: .crumbRating)))
        crumbTag = try c.decode(String.self, forKey: .crumbTag)
        notes = try c.decode(String.self, forKey: .notes)
        photoFilename = try? c.decode(String.self, forKey: .photoFilename)
    }
}

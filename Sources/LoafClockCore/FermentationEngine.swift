import Foundation

/// 酸面包室温发酵估算 + 出炉时间倒推 + 晚点一键顺延重算引擎（纯确定性本地算法，0 外部依赖）
public enum FermentationEngine {
    /// 基准参考：22°C (71.6°F) 下经典 20% 酵种白面团一发总时长约 300 分钟（5 小时）
    /// 与实际步骤拆分共用同一份下限，确保 Planner 展示值 === 实际排程中（折叠 + 静置一发）总时长
    public static func estimatedBulkMinutes(
        ambientTempCelsius: Double,
        style: FlourStyle,
        starterPercent: Double
    ) -> Int {
        let safeTemp = sanitizeFinite(ambientTempCelsius, fallback: 22.0, min: 16.0, max: 30.0)
        let safeStarter = sanitizeFinite(starterPercent, fallback: 20.0, min: 8.0, max: 50.0)
        let tempFactor = pow(0.915, safeTemp - 22.0)
        let starterFactor = max(0.70, min(1.35, 20.0 / safeStarter))
        let raw = 300.0 * tempFactor * style.fermentationSpeedFactor * starterFactor
        let rounded = Int((raw / 15.0).rounded()) * 15
        let minAllowed = minimumBulkMinutes(for: style)
        return max(minAllowed, min(540, rounded))
    }

    private static func foldIntervalMinutes(bulkTotal: Int, style: FlourStyle) -> Int {
        if style == .glutenFree { return 30 }
        return bulkTotal < 180 ? 20 : 30
    }

    private static func minimumBulkMinutes(for style: FlourStyle) -> Int {
        switch style {
        case .glutenFree: return 90  // 30m gentle fold + >=60m rest
        case .classicCountry, .wholeWheatBlend: return 120 // 4x20m folds + >=40m rest
        }
    }

    public static func fahrenheitToCelsius(_ f: Double) -> Double {
        (f - 32.0) * 5.0 / 9.0
    }

    public static func celsiusToFahrenheit(_ c: Double) -> Double {
        c * 9.0 / 5.0 + 32.0
    }

    public static func formatTemperature(_ celsius: Double, in unit: TemperatureUnit) -> String {
        switch unit {
        case .celsius:
            return String(format: "%.1f °C", celsius)
        case .fahrenheit:
            return String(format: "%.0f °F", celsiusToFahrenheit(celsius))
        }
    }

    /// 构造单一事实来源的有序步骤列表（时长确定），确保估算总时长与排程严格一致
    private static func buildStepSpecs(
        recipe: RecipePreset,
        ambientTempCelsius: Double
    ) -> [(BakeStepKind, String, String, Int)] {
        let bulkTotal = estimatedBulkMinutes(
            ambientTempCelsius: ambientTempCelsius,
            style: recipe.style,
            starterPercent: recipe.starterPercent
        )
        let foldCount = recipe.style.defaultFoldCount
        let foldInterval = foldIntervalMinutes(bulkTotal: bulkTotal, style: recipe.style)
        let foldPhaseTotal = foldCount * foldInterval
        let remainingBulk = max(40, bulkTotal - foldPhaseTotal)
        let coldProofMinutes = max(60, Int((recipe.coldProofHours * 60.0).rounded()))

        var specs: [(BakeStepKind, String, String, Int)] = [
            (.feedStarter, "Feed Starter (Peak Prep)", "Feed 1:2:2 and wait until doubled & dome-topped.", 240),
            (.autolyse, "Mix Dough & Salt", "Mix flour, water, active starter, and salt until no dry bits remain.", 30),
        ]

        if foldCount == 1 {
            specs.append((.stretchAndFold, "Gentle Fold & Smooth", "Gluten-free dough: one gentle turn only, do not tear.", foldInterval))
        } else {
            for i in 1...foldCount {
                specs.append((
                    .stretchAndFold,
                    "Stretch & Fold \(i)/\(foldCount)",
                    "Wet hands, pull 4 corners up and fold over center.",
                    foldInterval
                ))
            }
        }

        specs.append((
            .bulkFermentRest,
            "Bulk Fermentation",
            "Rest undisturbed at kitchen room temp until 50–75% risen & jiggly.",
            remainingBulk
        ))
        specs.append((
            .shapeAndBasket,
            "Shape & Banneton",
            "Pre-shape gently, tighten surface tension, transfer seam-up to basket.",
            25
        ))
        specs.append((
            .coldProof,
            "Cold Proof (Fridge)",
            "Cover tightly and refrigerate for flavor & crisp blistering.",
            coldProofMinutes
        ))
        specs.append((
            .preheatOven,
            "Preheat Dutch Oven",
            "Preheat oven & Dutch oven to 475°F (245°C).",
            45
        ))
        specs.append((
            .bakeCovered,
            "Score & Bake Covered",
            "Score top boldly, bake lid-on at 450°F (230°C) for oven spring.",
            20
        ))
        specs.append((
            .bakeUncovered,
            "Bake Uncovered to Crust",
            "Remove lid, bake until deep mahogany crust forms.",
            22
        ))
        return specs
    }

    public static func totalDurationMinutes(recipe: RecipePreset, ambientTempCelsius: Double) -> Int {
        buildStepSpecs(recipe: recipe, ambientTempCelsius: ambientTempCelsius).reduce(0) { $0 + $1.3 }
    }

    /// 给定当前时间 `now`，计算该配方最早可行的出炉时间（避免第一步落到过去）
    public static func earliestReadyTime(
        for recipe: RecipePreset,
        ambientTempCelsius: Double,
        from now: Date = Date()
    ) -> Date {
        let total = totalDurationMinutes(recipe: recipe, ambientTempCelsius: ambientTempCelsius)
        return now.addingTimeInterval(Double(total) * 60.0)
    }

    /// 给定目标出炉时间和室温倒推时间线；若 `clampStartToNow == true` 且目标过近，则锚定第一步从 `now` 开始并更新目标出炉时间
    public static func buildBackwardSchedule(
        recipe: RecipePreset,
        ambientTempCelsius: Double,
        targetBakeReady: Date,
        loafCount: Int = 1,
        now: Date = Date(),
        clampStartToNow: Bool = false
    ) -> BakeSession {
        let specs = buildStepSpecs(recipe: recipe, ambientTempCelsius: ambientTempCelsius)
        let totalMinutes = specs.reduce(0) { $0 + $1.3 }
        var effectiveTarget = targetBakeReady
        var cursor = targetBakeReady.addingTimeInterval(-Double(totalMinutes) * 60.0)

        if clampStartToNow && cursor < now {
            cursor = now
            effectiveTarget = now.addingTimeInterval(Double(totalMinutes) * 60.0)
        }

        var steps: [BakeStep] = []
        for (kind, title, detail, mins) in specs {
            steps.append(BakeStep(kind: kind, title: title, detail: detail, scheduledStart: cursor, durationMinutes: mins))
            cursor = cursor.addingTimeInterval(Double(mins) * 60.0)
        }

        return BakeSession(
            recipe: recipe,
            loafCount: loafCount,
            ambientTempCelsius: ambientTempCelsius,
            targetBakeReady: effectiveTarget,
            steps: steps,
            totalShiftMinutes: 0,
            createdAt: now
        )
    }

    /// 核心差异化能力 1：一键顺延 `deltaMinutes`
    /// - 若当前步尚未开始（now < scheduledStart）：平移当前及后续所有步骤的开始时间
    /// - 若当前步已开始或已超时（now >= scheduledStart）：保留已发生的开始时间，将结束时间延至 max(now, currentEnd) + deltaMinutes，并级联顺延后续步骤
    public static func shiftRemainingSteps(
        session: BakeSession,
        byMinutes deltaMinutes: Int,
        at now: Date = Date()
    ) -> BakeSession {
        guard deltaMinutes != 0, let idx = session.currentStepIndex else { return session }
        var updated = session
        let current = updated.steps[idx]

        if now < current.scheduledStart {
            let deltaSeconds = Double(deltaMinutes) * 60.0
            for i in idx..<updated.steps.count {
                updated.steps[i].scheduledStart = updated.steps[i].scheduledStart.addingTimeInterval(deltaSeconds)
            }
        } else {
            let baseEnd = max(now, current.scheduledEnd)
            let newEnd = baseEnd.addingTimeInterval(Double(deltaMinutes) * 60.0)
            let newDuration = max(1, Int((newEnd.timeIntervalSince(current.scheduledStart) / 60.0).rounded()))
            updated.steps[idx].durationMinutes = newDuration
            var cursor = updated.steps[idx].scheduledEnd
            if idx + 1 < updated.steps.count {
                for i in (idx + 1)..<updated.steps.count {
                    updated.steps[i].scheduledStart = cursor
                    cursor = cursor.addingTimeInterval(Double(updated.steps[i].durationMinutes) * 60.0)
                }
            }
        }

        updated.totalShiftMinutes = Int((updated.estimatedReadyTime.timeIntervalSince(updated.targetBakeReady) / 60.0).rounded())
        return updated
    }

    /// 核心差异化能力 2：幂等完成当前步（校验 expectedStepID 防连点跳过多步），后续步骤以 `now` 为锚点无缝重排
    public static func completeCurrentStep(
        session: BakeSession,
        expectedStepID: UUID? = nil,
        at now: Date = Date()
    ) -> BakeSession {
        guard let idx = session.currentStepIndex else { return session }
        if let expected = expectedStepID, session.steps[idx].id != expected {
            return session
        }
        var updated = session
        updated.steps[idx].completedAt = now

        if idx + 1 < updated.steps.count {
            var cursor = now
            for i in (idx + 1)..<updated.steps.count {
                updated.steps[i].scheduledStart = cursor
                cursor = cursor.addingTimeInterval(Double(updated.steps[i].durationMinutes) * 60.0)
            }
        }
        updated.totalShiftMinutes = Int((updated.estimatedReadyTime.timeIntervalSince(updated.targetBakeReady) / 60.0).rounded())
        return updated
    }
}

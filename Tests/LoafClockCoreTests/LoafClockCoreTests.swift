import XCTest
@testable import LoafClockCore

final class LoafClockCoreTests: XCTestCase {
    func testTemperatureFermentationSpeedMonotonic() {
        let cold = FermentationEngine.estimatedBulkMinutes(ambientTempCelsius: 18, style: .classicCountry, starterPercent: 20)
        let normal = FermentationEngine.estimatedBulkMinutes(ambientTempCelsius: 22, style: .classicCountry, starterPercent: 20)
        let warm = FermentationEngine.estimatedBulkMinutes(ambientTempCelsius: 27, style: .classicCountry, starterPercent: 20)
        XCTAssertGreaterThan(cold, normal)
        XCTAssertGreaterThan(normal, warm)
    }

    func testEstimatedBulkMatchesScheduledFoldsPlusRestAtExtremeTemps() {
        for preset in RecipePreset.defaults {
            for temp in [16.0, 22.0, 30.0] {
                let estimated = FermentationEngine.estimatedBulkMinutes(
                    ambientTempCelsius: temp,
                    style: preset.style,
                    starterPercent: preset.starterPercent
                )
                let session = FermentationEngine.buildBackwardSchedule(
                    recipe: preset,
                    ambientTempCelsius: temp,
                    targetBakeReady: Date(timeIntervalSince1970: 1_800_000_000)
                )
                let scheduledBulk = session.steps
                    .filter { $0.kind == .stretchAndFold || $0.kind == .bulkFermentRest }
                    .reduce(0) { $0 + $1.durationMinutes }
                XCTAssertEqual(estimated, scheduledBulk, "Mismatch for \(preset.name) at \(temp)°C")
            }
        }
    }

    func testBackwardScheduleClampPreventsPastStart() {
        let now = Date(timeIntervalSince1970: 1_800_000_000)
        let tooSoon = now.addingTimeInterval(3600) // 1 hour from now
        let session = FermentationEngine.buildBackwardSchedule(
            recipe: RecipePreset.defaults[0],
            ambientTempCelsius: 16.0,
            targetBakeReady: tooSoon,
            now: now,
            clampStartToNow: true
        )
        XCTAssertEqual(session.steps[0].scheduledStart.timeIntervalSince1970, now.timeIntervalSince1970, accuracy: 0.01)
        let earliest = FermentationEngine.earliestReadyTime(for: RecipePreset.defaults[0], ambientTempCelsius: 16.0, from: now)
        XCTAssertEqual(session.estimatedReadyTime.timeIntervalSince1970, earliest.timeIntervalSince1970, accuracy: 0.01)
    }

    func testGlutenFreeUsesSingleGentleFoldAndGFStarterLabel() {
        let gf = RecipePreset.defaults[2]
        let session = FermentationEngine.buildBackwardSchedule(
            recipe: gf,
            ambientTempCelsius: 22.0,
            targetBakeReady: Date(timeIntervalSince1970: 1_800_000_000)
        )
        let foldSteps = session.steps.filter { $0.kind == .stretchAndFold }
        XCTAssertEqual(foldSteps.count, 1)

        let ings = BakerMath.ingredients(for: gf, loafCount: 1)
        XCTAssertEqual(ings[2].name, "Active Gluten-Free Starter")
    }

    func testShiftInProgressDoesNotMoveStartAndOverdueShiftResetsFromNow() {
        let start = Date(timeIntervalSince1970: 1_800_000_000)
        let target = FermentationEngine.earliestReadyTime(for: RecipePreset.defaults[0], ambientTempCelsius: 22.0, from: start)
        var session = FermentationEngine.buildBackwardSchedule(
            recipe: RecipePreset.defaults[0],
            ambientTempCelsius: 22.0,
            targetBakeReady: target,
            now: start,
            clampStartToNow: true
        )

        // 进行中（开始后 10 分钟）点击 +15m：开始时间不得漂移到未来，结束时间延长 15 分钟
        let inProgressNow = start.addingTimeInterval(10 * 60)
        let originalStart = session.steps[0].scheduledStart
        let originalEnd = session.steps[0].scheduledEnd
        session = FermentationEngine.shiftRemainingSteps(session: session, byMinutes: 15, at: inProgressNow)
        XCTAssertEqual(session.steps[0].scheduledStart, originalStart)
        XCTAssertEqual(session.steps[0].scheduledEnd.timeIntervalSince(originalEnd), 15 * 60, accuracy: 0.01)
        XCTAssertEqual(session.totalShiftMinutes, 15)

        // 已超时 30 分钟后点击 +15m：新结束时间 = now + 15 分钟（立即恢复正倒计时）
        let overdueNow = session.steps[0].scheduledEnd.addingTimeInterval(30 * 60)
        session = FermentationEngine.shiftRemainingSteps(session: session, byMinutes: 15, at: overdueNow)
        XCTAssertEqual(session.steps[0].scheduledStart, originalStart)
        XCTAssertEqual(session.steps[0].scheduledEnd.timeIntervalSince(overdueNow), 15 * 60, accuracy: 0.01)
        XCTAssertEqual(session.totalShiftMinutes, 60)
    }

    func testDoneNowIdempotencyAndFinalStepShift() {
        let start = Date(timeIntervalSince1970: 1_800_000_000)
        let target = FermentationEngine.earliestReadyTime(for: RecipePreset.defaults[0], ambientTempCelsius: 22.0, from: start)
        var session = FermentationEngine.buildBackwardSchedule(
            recipe: RecipePreset.defaults[0],
            ambientTempCelsius: 22.0,
            targetBakeReady: target,
            now: start,
            clampStartToNow: true
        )

        let firstID = session.steps[0].id
        let doneTime = session.steps[0].scheduledEnd.addingTimeInterval(20 * 60)
        session = FermentationEngine.completeCurrentStep(session: session, expectedStepID: firstID, at: doneTime)
        XCTAssertTrue(session.steps[0].isCompleted)
        XCTAssertFalse(session.steps[1].isCompleted)

        // 重复传入旧 stepID（连点 Done Now）不得跳过下一步
        let afterDoubleTap = FermentationEngine.completeCurrentStep(session: session, expectedStepID: firstID, at: doneTime.addingTimeInterval(1))
        XCTAssertEqual(afterDoubleTap, session)

        // 跑完所有步骤，且最后一步晚点 10 分钟完成
        while let current = session.currentStep {
            let finishAt = (session.currentStepIndex == session.steps.count - 1)
                ? current.scheduledEnd.addingTimeInterval(10 * 60)
                : current.scheduledEnd
            session = FermentationEngine.completeCurrentStep(session: session, expectedStepID: current.id, at: finishAt)
        }
        XCTAssertTrue(session.isFinished)
        XCTAssertEqual(session.totalShiftMinutes, 30)
        let bulk = session.resolvedBulkDuration()
        XCTAssertFalse(bulk.isEstimated)
    }

    func testBakerMathGramsAndUSCupsConversionAndNonFiniteSafety() {
        let ings = BakerMath.ingredients(for: RecipePreset.defaults[0], loafCount: 1)
        XCTAssertEqual(ings[0].formatted(in: .grams), "500 g")
        XCTAssertEqual(ings[0].formatted(in: .usCups), "4 ¼ cups")
        XCTAssertEqual(ings[1].formatted(in: .grams), "360 g")
        XCTAssertEqual(ings[3].formatted(in: .grams), "10 g")
        XCTAssertEqual(ings[3].formatted(in: .usCups), "1 ¾ tsp")

        // 非有限浮点输入不崩溃
        let weird = RecipePreset(name: "Bad", style: .classicCountry, flourGrams: .nan, hydrationPercent: .infinity, coldProofHours: -.infinity)
        XCTAssertEqual(weird.flourGrams, 500)
        XCTAssertEqual(weird.hydrationPercent, 72)
        XCTAssertEqual(weird.coldProofHours, 12)
    }

    func testEntitlementPolicyAndLegalURLs() {
        XCTAssertTrue(EntitlementPolicy.canStartNewBake(tier: .free, usedBakesCount: 0))
        XCTAssertTrue(EntitlementPolicy.canStartNewBake(tier: .free, usedBakesCount: 1))
        XCTAssertFalse(EntitlementPolicy.canStartNewBake(tier: .free, usedBakesCount: 2))
        XCTAssertTrue(EntitlementPolicy.canStartNewBake(tier: .proAnnual, usedBakesCount: 99))
        XCTAssertEqual(EntitlementPolicy.allProductIDs.count, 2)
        XCTAssertEqual(EntitlementPolicy.standardEULAURL.scheme, "https")
        XCTAssertEqual(EntitlementPolicy.privacyPolicyURL.scheme, "https")
    }

    func testStarterGuideAndJSONRoundTrip() throws {
        XCTAssertEqual(StarterGuide.stage(forDay: 1).dayRange, "Day 1–2")
        XCTAssertEqual(StarterGuide.stage(forDay: 3).dayRange, "Day 3–4")
        XCTAssertEqual(StarterGuide.stage(forDay: 5).dayRange, "Day 5–9")
        XCTAssertEqual(StarterGuide.stage(forDay: 14).dayRange, "Day 10–14")

        let entry = CrumbJournalEntry(
            sourceSessionID: UUID(),
            recipe: RecipePreset.defaults[0],
            loafCount: 2,
            ambientTempCelsius: 22.5,
            actualBulkMinutes: 270,
            isBulkEstimated: false,
            crumbRating: 5,
            crumbTag: "Open",
            notes: "Great ear",
            photoFilename: "crumb_1.jpg"
        )
        let enc = JSONEncoder()
        enc.dateEncodingStrategy = .iso8601
        let dec = JSONDecoder()
        dec.dateDecodingStrategy = .iso8601
        let decoded = try dec.decode(CrumbJournalEntry.self, from: enc.encode(entry))
        XCTAssertEqual(decoded.loafCount, 2)
        XCTAssertFalse(decoded.isBulkEstimated)
        XCTAssertEqual(decoded.photoFilename, "crumb_1.jpg")
    }
}

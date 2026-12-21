import XCTest
@testable import LoafClockCore
@testable import LoafClockUI

@MainActor
final class BakeStoreTests: XCTestCase {
    private func makeTempDir() throws -> URL {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("LoafClockTest_\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }

    func testCorruptJSONIsQuarantinedAndNeverSilentlyOverwritten() throws {
        let dir = try makeTempDir()
        defer { try? FileManager.default.removeItem(at: dir) }

        let stateURL = dir.appendingPathComponent("loafclock_state.json")
        let corruptBytes = Data("{ invalid json !!!".utf8)
        try corruptBytes.write(to: stateURL)

        let store = BakeStore(storageURL: stateURL)
        XCTAssertTrue(store.isWriteBlockedByCorruptLoad)
        XCTAssertNotNil(store.quarantinedBackupFilename)
        XCTAssertNotNil(store.persistenceWarning)

        // 试图修改偏好不得覆盖原始损坏文件
        store.setTempUnit(.celsius)
        let stillOnDisk = try Data(contentsOf: stateURL)
        XCTAssertEqual(stillOnDisk, corruptBytes)

        // 隔离备份文件确实存在且内容完整
        let backupURL = dir.appendingPathComponent(store.quarantinedBackupFilename!)
        XCTAssertEqual(try Data(contentsOf: backupURL), corruptBytes)
    }

    func testFreeBakeLimitCountsOnStartAndRequiresReplaceConfirmation() async throws {
        let dir = try makeTempDir()
        defer { try? FileManager.default.removeItem(at: dir) }

        let stateURL = dir.appendingPathComponent("loafclock_state.json")
        let store = BakeStore(storageURL: stateURL)
        // 等待 StoreKit 离线初始权益检查完成
        await store.storeKit.refreshEntitlements()

        let recipe = RecipePreset.defaults[0]
        let now = Date()
        let earliest = FermentationEngine.earliestReadyTime(for: recipe, ambientTempCelsius: 22.0, from: now)

        // 1. 首次启动成功并计数为 1
        let r1 = store.startBake(recipe: recipe, ambientTempCelsius: 22.0, targetBakeReady: earliest, now: now)
        XCTAssertEqual(r1, .started)
        XCTAssertEqual(store.usedFreeBakesCount, 1)

        // 2. 进行中再次新建必须先要求替换确认
        let rConfirm = store.startBake(recipe: recipe, ambientTempCelsius: 22.0, targetBakeReady: earliest, allowReplaceActive: false, now: now)
        XCTAssertEqual(rConfirm, .requiresReplacementConfirmation)

        // 3. 取消后再新建，消耗第 2 次免费额度（杜绝第 11 步取消无限白嫖）
        store.cancelActiveBake()
        let r2 = store.startBake(recipe: recipe, ambientTempCelsius: 22.0, targetBakeReady: earliest, now: now)
        XCTAssertEqual(r2, .started)
        XCTAssertEqual(store.usedFreeBakesCount, 2)

        // 4. 取消后再尝试第 3 次：必须弹出付费墙拦截
        store.cancelActiveBake()
        let r3 = store.startBake(recipe: recipe, ambientTempCelsius: 22.0, targetBakeReady: earliest, now: now)
        XCTAssertEqual(r3, .requiresUpgrade)
        XCTAssertTrue(store.showPaywall)
    }

    func testPreferenceChangesPersistAcrossReload() throws {
        let dir = try makeTempDir()
        defer { try? FileManager.default.removeItem(at: dir) }

        let stateURL = dir.appendingPathComponent("loafclock_state.json")
        let store1 = BakeStore(storageURL: stateURL)
        store1.setUnitSystem(.usCups)
        store1.setTempUnit(.celsius)

        let store2 = BakeStore(storageURL: stateURL)
        XCTAssertEqual(store2.unitSystem, .usCups)
        XCTAssertEqual(store2.tempUnit, .celsius)
    }
}

import Foundation
import LoafClockCore
import LoafClockLiveActivity
import Observation
#if canImport(UserNotifications)
import UserNotifications
#endif
#if canImport(ActivityKit) && os(iOS)
import ActivityKit
#endif

public enum StartBakeResult: Equatable, Sendable {
    case started
    case requiresUpgrade
    case requiresReplacementConfirmation
    case invalidSchedule(earliestReady: Date)
}

public struct PersistedAppState: Codable, Sendable {
    public var schemaVersion: Int
    public var activeSession: BakeSession?
    public var starterLogs: [StarterDayLog]
    public var journalEntries: [CrumbJournalEntry]
    public var usedFreeBakesCount: Int
    public var unitSystem: UnitSystem
    public var tempUnit: TemperatureUnit

    public static let currentSchemaVersion = 2

    public static let empty = PersistedAppState(
        schemaVersion: currentSchemaVersion,
        activeSession: nil,
        starterLogs: [],
        journalEntries: [],
        usedFreeBakesCount: 0,
        unitSystem: .grams,
        tempUnit: .fahrenheit
    )

    public init(
        schemaVersion: Int = currentSchemaVersion,
        activeSession: BakeSession?,
        starterLogs: [StarterDayLog],
        journalEntries: [CrumbJournalEntry],
        usedFreeBakesCount: Int,
        unitSystem: UnitSystem,
        tempUnit: TemperatureUnit
    ) {
        self.schemaVersion = schemaVersion
        self.activeSession = activeSession
        self.starterLogs = starterLogs
        self.journalEntries = journalEntries
        self.usedFreeBakesCount = max(0, usedFreeBakesCount)
        self.unitSystem = unitSystem
        self.tempUnit = tempUnit
    }

    private enum CodingKeys: String, CodingKey {
        case schemaVersion, activeSession, starterLogs, journalEntries
        case usedFreeBakesCount, completedBakesCount // 兼容 v1 旧字段名
        case unitSystem, tempUnit
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        schemaVersion = (try? c.decode(Int.self, forKey: .schemaVersion)) ?? 1
        activeSession = try c.decodeIfPresent(BakeSession.self, forKey: .activeSession)
        starterLogs = try c.decode([StarterDayLog].self, forKey: .starterLogs)
        journalEntries = try c.decode([CrumbJournalEntry].self, forKey: .journalEntries)
        if let used = try? c.decode(Int.self, forKey: .usedFreeBakesCount) {
            usedFreeBakesCount = max(0, used)
        } else {
            usedFreeBakesCount = max(0, (try? c.decode(Int.self, forKey: .completedBakesCount)) ?? 0)
        }
        unitSystem = try c.decode(UnitSystem.self, forKey: .unitSystem)
        tempUnit = try c.decode(TemperatureUnit.self, forKey: .tempUnit)
    }

    public func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(schemaVersion, forKey: .schemaVersion)
        try c.encodeIfPresent(activeSession, forKey: .activeSession)
        try c.encode(starterLogs, forKey: .starterLogs)
        try c.encode(journalEntries, forKey: .journalEntries)
        try c.encode(usedFreeBakesCount, forKey: .usedFreeBakesCount)
        try c.encode(unitSystem, forKey: .unitSystem)
        try c.encode(tempUnit, forKey: .tempUnit)
    }
}

#if canImport(UserNotifications) && os(iOS)
/// 确保 App 处于前台时依然弹出本地通知横幅与声音，避免烘焙步骤静默错过
private final class ForegroundNotificationDelegate: NSObject, UNUserNotificationCenterDelegate, @unchecked Sendable {
    static let shared = ForegroundNotificationDelegate()

    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification
    ) async -> UNNotificationPresentationOptions {
        [.banner, .sound, .list]
    }
}
#endif

@MainActor
@Observable
public final class BakeStore {
    public var activeSession: BakeSession?
    public var starterLogs: [StarterDayLog] = []
    public var journalEntries: [CrumbJournalEntry] = []
    public var usedFreeBakesCount: Int = 0
    public var unitSystem: UnitSystem = .grams
    public var tempUnit: TemperatureUnit = .fahrenheit
    public var showPaywall: Bool = false

    public private(set) var notificationsAuthorized: Bool = false
    public private(set) var notificationsDenied: Bool = false
    public private(set) var liveActivitiesEnabled: Bool = false

    /// 持久化恢复与写入反馈：损坏文件时绝不静默覆盖，保护用户历史数据
    public private(set) var persistenceWarning: String?
    public private(set) var quarantinedBackupFilename: String?
    public private(set) var isWriteBlockedByCorruptLoad: Bool = false

    public let storeKit = StoreKitManager()
    private let storageURL: URL
    private var liveActivityRevision: UInt64 = 0
    private var inMemoryDemoMode: Bool = false

    private static let notificationPrefix = "loafclock."

    public var effectiveTier: SubscriptionTier {
        storeKit.currentTier
    }

    public init(storageURL: URL? = nil) {
        if let url = storageURL {
            self.storageURL = url
        } else {
            let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first
                ?? URL(fileURLWithPath: NSTemporaryDirectory())
            self.storageURL = docs.appendingPathComponent("loafclock_state.json")
        }
        #if canImport(UserNotifications) && os(iOS)
        UNUserNotificationCenter.current().delegate = ForegroundNotificationDelegate.shared
        #endif
        load()
        refreshSystemCapabilities()
        if activeSession != nil {
            syncNotificationsAndLiveActivity()
        }
    }

    public func setUnitSystem(_ newUnit: UnitSystem) {
        guard unitSystem != newUnit else { return }
        unitSystem = newUnit
        _ = save()
    }

    public func setTempUnit(_ newUnit: TemperatureUnit) {
        guard tempUnit != newUnit else { return }
        tempUnit = newUnit
        _ = save()
        if activeSession != nil {
            syncNotificationsAndLiveActivity()
        }
    }

    public func reconcileOnForeground() {
        refreshSystemCapabilities()
        Task {
            await storeKit.reconcileOnForeground()
        }
        if activeSession != nil {
            syncNotificationsAndLiveActivity()
        }
    }

    public func requestNotificationPermission() {
        #if canImport(UserNotifications) && os(iOS)
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge]) { granted, _ in
            Task { @MainActor in
                self.refreshSystemCapabilities()
                if granted {
                    self.syncNotificationsAndLiveActivity()
                }
            }
        }
        #endif
    }

    private func refreshSystemCapabilities() {
        #if canImport(UserNotifications) && os(iOS)
        UNUserNotificationCenter.current().getNotificationSettings { settings in
            Task { @MainActor in
                self.notificationsAuthorized = (settings.authorizationStatus == .authorized || settings.authorizationStatus == .provisional)
                self.notificationsDenied = (settings.authorizationStatus == .denied)
            }
        }
        #endif
        #if canImport(ActivityKit) && os(iOS)
        liveActivitiesEnabled = ActivityAuthorizationInfo().areActivitiesEnabled
        #else
        liveActivitiesEnabled = false
        #endif
    }

    /// 解除损坏文件保护锁并从干净状态开始（原文件已被备份至 quarantinedBackupFilename）
    public func resetAfterCorruptBackup() {
        isWriteBlockedByCorruptLoad = false
        persistenceWarning = nil
        _ = save()
    }

    #if DEBUG
    /// 仅供 DEBUG 模拟器截图验收使用的临时演示态，不写入磁盘
    public func loadInMemoryDemoStateForQA() {
        inMemoryDemoMode = true
        let recipe = RecipePreset.defaults[0]
        let now = Date()
        let target = FermentationEngine.earliestReadyTime(for: recipe, ambientTempCelsius: 22.5, from: now).addingTimeInterval(3600)
        var session = FermentationEngine.buildBackwardSchedule(
            recipe: recipe,
            ambientTempCelsius: 22.5,
            targetBakeReady: target,
            loafCount: 1,
            now: now,
            clampStartToNow: true
        )
        if session.steps.count >= 3 {
            session.steps[0].completedAt = now.addingTimeInterval(-600)
            session.steps[1].scheduledStart = now.addingTimeInterval(-300)
            session.steps[1].durationMinutes = 35
            for i in 2..<session.steps.count {
                session.steps[i].scheduledStart = session.steps[i - 1].scheduledEnd
            }
            session.totalShiftMinutes = 15
        }
        self.activeSession = session
        self.starterLogs = [
            StarterDayLog(dayNumber: 6, date: now.addingTimeInterval(-86400), riseMultiplier: 1.6, smellTag: "Tangy / Fruity", note: "Steady webbing bubbles"),
            StarterDayLog(dayNumber: 7, date: now, riseMultiplier: 2.3, smellTag: "Mild / Yogurt", note: "Peaked in 4.5 hours — ready to bake!"),
        ]
        self.journalEntries = [
            CrumbJournalEntry(
                bakedAt: now.addingTimeInterval(-2 * 86400),
                recipe: RecipePreset.defaults[0],
                loafCount: 1,
                ambientTempCelsius: 22.0,
                actualBulkMinutes: 285,
                isBulkEstimated: false,
                crumbRating: 5,
                crumbTag: "Open & Airy",
                notes: "Crisp blistered crust, +15m shift saved bulk ferment."
            ),
            CrumbJournalEntry(
                bakedAt: now.addingTimeInterval(-6 * 86400),
                recipe: RecipePreset.defaults[2],
                loafCount: 1,
                ambientTempCelsius: 23.0,
                actualBulkMinutes: 210,
                isBulkEstimated: false,
                crumbRating: 4,
                crumbTag: "Balanced",
                notes: "Gluten-free single gentle fold held structure well."
            ),
        ]
        self.usedFreeBakesCount = 2
        self.syncNotificationsAndLiveActivity()
    }
    #endif

    @discardableResult
    public func startBake(
        recipe: RecipePreset,
        loafCount: Int = 1,
        ambientTempCelsius: Double,
        targetBakeReady: Date,
        allowReplaceActive: Bool = false,
        clampToEarliestIfNeeded: Bool = false,
        now: Date = Date()
    ) -> StartBakeResult {
        if let existing = activeSession, !existing.isFinished, !allowReplaceActive {
            return .requiresReplacementConfirmation
        }

        // 仅在已完成权益初检后执行拦截，避免冷启动瞬间误锁已付费用户
        if storeKit.hasCheckedEntitlements && !EntitlementPolicy.canStartNewBake(tier: effectiveTier, usedBakesCount: usedFreeBakesCount) {
            showPaywall = true
            return .requiresUpgrade
        }

        let earliest = FermentationEngine.earliestReadyTime(for: recipe, ambientTempCelsius: ambientTempCelsius, from: now)
        if targetBakeReady < earliest.addingTimeInterval(-60) && !clampToEarliestIfNeeded {
            return .invalidSchedule(earliestReady: earliest)
        }

        let session = FermentationEngine.buildBackwardSchedule(
            recipe: recipe,
            ambientTempCelsius: ambientTempCelsius,
            targetBakeReady: max(targetBakeReady, earliest),
            loafCount: loafCount,
            now: now,
            clampStartToNow: true
        )
        activeSession = session
        if effectiveTier == .free {
            usedFreeBakesCount += 1
        }
        _ = save()
        syncNotificationsAndLiveActivity()
        return .started
    }

    public func shiftActiveBake(byMinutes minutes: Int, now: Date = Date()) {
        guard let session = activeSession else { return }
        activeSession = FermentationEngine.shiftRemainingSteps(session: session, byMinutes: minutes, at: now)
        _ = save()
        syncNotificationsAndLiveActivity()
    }

    public func completeCurrentStep(expectedStepID: UUID, now: Date = Date()) {
        guard let session = activeSession, !session.isFinished else { return }
        let updated = FermentationEngine.completeCurrentStep(session: session, expectedStepID: expectedStepID, at: now)
        guard updated != session else { return }
        activeSession = updated
        _ = save()
        syncNotificationsAndLiveActivity()
    }

    public func cancelActiveBake() {
        activeSession = nil
        _ = save()
        clearScheduledNotificationsAndLiveActivity()
    }

    public func hasLoggedJournal(for sessionID: UUID) -> Bool {
        journalEntries.contains { $0.sourceSessionID == sessionID }
    }

    public func logStarterDay(day: Int, riseMultiplier: Double, smellTag: String, note: String, photoData: Data? = nil) async -> Bool {
        var filename: String?
        if let data = photoData {
            filename = await PhotoStorage.savePhotoAsync(data: data)
            if filename == nil {
                persistenceWarning = "Could not process the selected photo. Please try another image."
                return false
            }
        }
        let log = StarterDayLog(dayNumber: day, riseMultiplier: riseMultiplier, smellTag: smellTag, note: note, photoFilename: filename)
        starterLogs.insert(log, at: 0)
        if !save() {
            starterLogs.removeFirst()
            PhotoStorage.deletePhoto(filename: filename)
            return false
        }
        return true
    }

    public func saveCrumbJournal(rating: Int, crumbTag: String, notes: String, photoData: Data? = nil) async -> Bool {
        guard let session = activeSession else { return false }
        if hasLoggedJournal(for: session.id) {
            return true
        }
        var filename: String?
        if let data = photoData {
            filename = await PhotoStorage.savePhotoAsync(data: data)
            if filename == nil {
                persistenceWarning = "Could not process the selected crumb photo. Please try another image."
                return false
            }
        }
        let bulk = session.resolvedBulkDuration()
        let entry = CrumbJournalEntry(
            sourceSessionID: session.id,
            recipe: session.recipe,
            loafCount: session.loafCount,
            ambientTempCelsius: session.ambientTempCelsius,
            actualBulkMinutes: bulk.minutes,
            isBulkEstimated: bulk.isEstimated,
            crumbRating: rating,
            crumbTag: crumbTag,
            notes: notes,
            photoFilename: filename
        )
        journalEntries.insert(entry, at: 0)
        if !save() {
            journalEntries.removeFirst()
            PhotoStorage.deletePhoto(filename: filename)
            return false
        }
        return true
    }

    /// 导出全部结构化记录（JSON 元数据，不含本地照片文件）；失败时返回 nil 以便界面提示
    public func exportAllJSON() -> String? {
        let state = PersistedAppState(
            activeSession: activeSession,
            starterLogs: starterLogs,
            journalEntries: journalEntries,
            usedFreeBakesCount: usedFreeBakesCount,
            unitSystem: unitSystem,
            tempUnit: tempUnit
        )
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        guard let data = try? encoder.encode(state), let json = String(data: data, encoding: .utf8) else {
            return nil
        }
        return json
    }

    @discardableResult
    private func save() -> Bool {
        if inMemoryDemoMode { return true }
        guard !isWriteBlockedByCorruptLoad else {
            persistenceWarning = "Saving paused to protect your backed-up data file. Reset in Settings to resume."
            return false
        }
        let state = PersistedAppState(
            activeSession: activeSession,
            starterLogs: starterLogs,
            journalEntries: journalEntries,
            usedFreeBakesCount: usedFreeBakesCount,
            unitSystem: unitSystem,
            tempUnit: tempUnit
        )
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        do {
            let data = try encoder.encode(state)
            try data.write(to: storageURL, options: .atomic)
            return true
        } catch {
            persistenceWarning = "Failed to save changes to device storage: \(error.localizedDescription)"
            return false
        }
    }

    private func load() {
        let fm = FileManager.default
        guard fm.fileExists(atPath: storageURL.path) else {
            return // 首次启动，无历史文件
        }
        do {
            let data = try Data(contentsOf: storageURL)
            let decoder = JSONDecoder()
            decoder.dateDecodingStrategy = .iso8601
            let state = try decoder.decode(PersistedAppState.self, from: data)
            activeSession = state.activeSession
            starterLogs = state.starterLogs
            journalEntries = state.journalEntries
            usedFreeBakesCount = state.usedFreeBakesCount
            unitSystem = state.unitSystem
            tempUnit = state.tempUnit
        } catch {
            // 绝不静默用空态覆盖损坏文件：先做隔离备份并开启写入保护
            let backupName = "loafclock_state.corrupt.\(Int(Date().timeIntervalSince1970)).json"
            let backupURL = storageURL.deletingLastPathComponent().appendingPathComponent(backupName)
            try? fm.copyItem(at: storageURL, to: backupURL)
            quarantinedBackupFilename = backupName
            isWriteBlockedByCorruptLoad = true
            persistenceWarning = "Existing bake history could not be read and was preserved as \(backupName). Auto-saving is paused so nothing is overwritten."
        }
    }

    private func clearScheduledNotificationsAndLiveActivity() {
        #if canImport(UserNotifications) && os(iOS)
        let center = UNUserNotificationCenter.current()
        center.getPendingNotificationRequests { requests in
            let ids = requests.map(\.identifier).filter { $0.hasPrefix(Self.notificationPrefix) }
            if !ids.isEmpty { center.removePendingNotificationRequests(withIdentifiers: ids) }
        }
        center.getDeliveredNotifications { notifications in
            let ids = notifications.map(\.request.identifier).filter { $0.hasPrefix(Self.notificationPrefix) }
            if !ids.isEmpty { center.removeDeliveredNotifications(withIdentifiers: ids) }
        }
        #endif
        #if canImport(ActivityKit) && os(iOS)
        liveActivityRevision &+= 1
        Task {
            for act in Activity<LoafBakeAttributes>.activities {
                await act.end(nil, dismissalPolicy: .immediate)
            }
        }
        #endif
    }

    private func syncNotificationsAndLiveActivity() {
        guard let session = activeSession else {
            clearScheduledNotificationsAndLiveActivity()
            return
        }
        let now = Date()

        #if canImport(UserNotifications) && os(iOS)
        let center = UNUserNotificationCenter.current()
        center.getPendingNotificationRequests { requests in
            let oldIds = requests.map(\.identifier).filter { $0.hasPrefix(Self.notificationPrefix) }
            if !oldIds.isEmpty { center.removePendingNotificationRequests(withIdentifiers: oldIds) }

            let remaining = session.steps.filter { !$0.isCompleted }
            for step in remaining where step.scheduledStart > now {
                let content = UNMutableNotificationContent()
                content.title = "LoafClock: \(step.title)"
                content.body = step.detail
                content.sound = .default
                let interval = max(1, step.scheduledStart.timeIntervalSince(now))
                let trigger = UNTimeIntervalNotificationTrigger(timeInterval: interval, repeats: false)
                let reqID = "\(Self.notificationPrefix)\(session.id.uuidString).\(step.id.uuidString).start"
                let req = UNNotificationRequest(identifier: reqID, content: content, trigger: trigger)
                center.add(req, withCompletionHandler: nil)
            }

            // 关键：为最后一步结束安排独立出炉提醒（避免烤焦/错过出炉）
            if let last = session.steps.last, !last.isCompleted, last.scheduledEnd > now {
                let content = UNMutableNotificationContent()
                content.title = "LoafClock: Bread is Ready!"
                content.body = "Remove your \(session.recipe.name) from the oven and let it cool on a wire rack."
                content.sound = .default
                let interval = max(1, last.scheduledEnd.timeIntervalSince(now))
                let trigger = UNTimeIntervalNotificationTrigger(timeInterval: interval, repeats: false)
                let reqID = "\(Self.notificationPrefix)\(session.id.uuidString).bake_ready"
                let req = UNNotificationRequest(identifier: reqID, content: content, trigger: trigger)
                center.add(req, withCompletionHandler: nil)
            }
        }
        #endif

        #if canImport(ActivityKit) && os(iOS)
        liveActivitiesEnabled = ActivityAuthorizationInfo().areActivitiesEnabled
        guard liveActivitiesEnabled else { return }

        liveActivityRevision &+= 1
        let targetRev = liveActivityRevision

        guard let idx = session.currentStepIndex else {
            Task {
                for act in Activity<LoafBakeAttributes>.activities {
                    await act.end(nil, dismissalPolicy: .immediate)
                }
            }
            return
        }

        let step = session.steps[idx]
        let tempStr = FermentationEngine.formatTemperature(session.ambientTempCelsius, in: tempUnit)
        let attrs = LoafBakeAttributes(sessionID: session.id, recipeName: session.recipe.name, ambientTempDisplay: tempStr)
        let state = LoafBakeAttributes.ContentState(
            stepTitle: step.title,
            stepDetail: step.detail,
            stepStartTime: step.scheduledStart,
            stepEndTime: step.scheduledEnd,
            stepIndex: idx + 1,
            totalSteps: session.steps.count,
            totalShiftMinutes: session.totalShiftMinutes
        )
        let content = ActivityContent(state: state, staleDate: step.scheduledEnd)

        Task {
            guard targetRev == self.liveActivityRevision else { return }
            let existing = Activity<LoafBakeAttributes>.activities
            var matched: Activity<LoafBakeAttributes>?
            for act in existing {
                if act.attributes.sessionID == session.id && matched == nil {
                    matched = act
                } else {
                    await act.end(nil, dismissalPolicy: .immediate)
                }
            }
            guard targetRev == self.liveActivityRevision else { return }
            if let matched {
                await matched.update(content)
            } else {
                _ = try? Activity<LoafBakeAttributes>.request(attributes: attrs, content: content, pushType: nil)
            }
        }
        #endif
    }
}

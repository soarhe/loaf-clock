import Foundation
#if canImport(ActivityKit) && os(iOS)
import ActivityKit

/// 锁屏与 iPhone 灵动岛共享的发酵步骤 ActivityAttributes（独立扩展安全模块）
public struct LoafBakeAttributes: ActivityAttributes {
    public struct ContentState: Codable, Hashable {
        public var stepTitle: String
        public var stepDetail: String
        public var stepStartTime: Date
        public var stepEndTime: Date
        public var stepIndex: Int
        public var totalSteps: Int
        public var totalShiftMinutes: Int

        public init(
            stepTitle: String,
            stepDetail: String,
            stepStartTime: Date,
            stepEndTime: Date,
            stepIndex: Int,
            totalSteps: Int,
            totalShiftMinutes: Int
        ) {
            self.stepTitle = stepTitle
            self.stepDetail = stepDetail
            self.stepStartTime = stepStartTime
            self.stepEndTime = stepEndTime
            self.stepIndex = stepIndex
            self.totalSteps = totalSteps
            self.totalShiftMinutes = totalShiftMinutes
        }
    }

    public var sessionID: UUID
    public var recipeName: String
    public var ambientTempDisplay: String

    public init(sessionID: UUID, recipeName: String, ambientTempDisplay: String) {
        self.sessionID = sessionID
        self.recipeName = recipeName
        self.ambientTempDisplay = ambientTempDisplay
    }
}
#endif

import SwiftUI
#if canImport(ActivityKit) && canImport(WidgetKit) && os(iOS)
import ActivityKit
import WidgetKit

/// iPhone 灵动岛 & 锁屏实时发酵倒计时 Widget（仅依赖 LoafClockLiveActivity，不引入主 App 代码）
public struct LoafBakeLiveActivityWidget: Widget {
    public init() {}

    public var body: some WidgetConfiguration {
        ActivityConfiguration(for: LoafBakeAttributes.self) { context in
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Label(context.attributes.recipeName, systemImage: "flame.fill")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.orange)
                    Spacer()
                    Text("Step \(context.state.stepIndex)/\(context.state.totalSteps)")
                        .font(.caption2.monospacedDigit())
                        .foregroundStyle(.secondary)
                }
                HStack(alignment: .firstTextBaseline) {
                    Text(context.state.stepTitle)
                        .font(.headline)
                        .lineLimit(1)
                    Spacer()
                    if context.isStale {
                        Text("Open App")
                            .font(.subheadline.bold())
                            .foregroundStyle(.orange)
                    } else if context.state.stepStartTime > Date() {
                        Text(timerInterval: Date()...context.state.stepStartTime, countsDown: true)
                            .font(.title3.bold().monospacedDigit())
                            .foregroundStyle(.secondary)
                    } else {
                        Text(timerInterval: Date()...max(Date(), context.state.stepEndTime), countsDown: true)
                            .font(.title3.bold().monospacedDigit())
                            .foregroundStyle(.orange)
                    }
                }
                HStack {
                    if context.state.totalShiftMinutes != 0 {
                        let sign = context.state.totalShiftMinutes > 0 ? "+" : ""
                        Text("Shifted \(sign)\(context.state.totalShiftMinutes)m")
                    } else {
                        Text("On schedule")
                    }
                    Text("· \(context.attributes.ambientTempDisplay)")
                    Spacer()
                    Text("Tap for +15m / Done")
                }
                .font(.caption2)
                .foregroundStyle(.secondary)
            }
            .padding()
            .activityBackgroundTint(Color(.systemBackground))
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    Label(context.attributes.recipeName, systemImage: "timer")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.orange)
                        .lineLimit(1)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    Text("\(context.state.stepIndex)/\(context.state.totalSteps)")
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(.secondary)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    HStack {
                        Text(context.state.stepTitle)
                            .font(.subheadline.weight(.semibold))
                            .lineLimit(1)
                        Spacer()
                        if context.isStale {
                            Text("Check App")
                                .font(.subheadline.bold())
                                .foregroundStyle(.orange)
                        } else {
                            let target = context.state.stepStartTime > Date() ? context.state.stepStartTime : context.state.stepEndTime
                            Text(timerInterval: Date()...max(Date(), target), countsDown: true)
                                .font(.headline.monospacedDigit())
                                .foregroundStyle(.orange)
                        }
                    }
                    .padding(.top, 4)
                }
            } compactLeading: {
                Image(systemName: "flame.fill")
                    .foregroundStyle(.orange)
            } compactTrailing: {
                let target = context.state.stepStartTime > Date() ? context.state.stepStartTime : context.state.stepEndTime
                Text(timerInterval: Date()...max(Date(), target), countsDown: true)
                    .font(.caption2.monospacedDigit())
                    .frame(maxWidth: 46)
            } minimal: {
                Image(systemName: "flame.fill")
                    .foregroundStyle(.orange)
            }
        }
    }
}
#endif

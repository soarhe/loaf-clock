import LoafClockLiveActivity
import SwiftUI
import WidgetKit

@main
struct LoafClockWidgetBundle: WidgetBundle {
    var body: some Widget {
        #if os(iOS)
        LoafBakeLiveActivityWidget()
        #endif
    }
}

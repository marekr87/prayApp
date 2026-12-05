import SwiftUI
import WidgetKit

@main
struct PrayWidgetBundle: WidgetBundle {
    var body: some Widget {
        TodayWidget()
        PrayerLiveActivityWidget()
    }
}

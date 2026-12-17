import CoolRunCore
import SwiftUI

struct WatchRootView: View {
    var body: some View {
        TabView {
            WatchTodayView()
            WatchGoldView()
            WatchCalendarView()
            WatchEnglishView()
            WatchNotesView()
        }
        .tabViewStyle(.verticalPage)
    }
}

import CoolRunCore
import SwiftUI

struct WatchRootView: View {
    var body: some View {
        // watchOS 的 .verticalPage TabView 不能在每个子页再嵌 NavigationStack，
        // 否则 PUICStackedNavigationBar 会在启动布局时抛 NSInternalInconsistencyException。
        NavigationStack {
            TabView {
                WatchTodayView().tag(0)
                WatchGoldView().tag(1)
                WatchCalendarView().tag(2)
                WatchEnglishView().tag(3)
                WatchNotesView().tag(4)
            }
            .tabViewStyle(.verticalPage)
        }
    }
}

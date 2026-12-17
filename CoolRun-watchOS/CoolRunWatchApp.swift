import CoolRunCore
import SwiftUI

@main
struct CoolRunWatchApp: App {
    @StateObject private var settings = WatchSettings.shared

    var body: some Scene {
        WindowGroup {
            WatchRootView()
                .environmentObject(settings)
        }
    }
}

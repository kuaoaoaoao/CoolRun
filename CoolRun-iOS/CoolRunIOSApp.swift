import CoolRunCore
import SwiftUI

@main
struct CoolRunIOSApp: App {
    @StateObject private var settings = IOSSettings.shared

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(settings)
        }
    }
}

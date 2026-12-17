import CoolRunCore
//
//  CoolRunApp.swift
//  CoolRun
//
//  Created by kuao on 2026/5/21.
//

import SwiftUI

private enum RuntimeConfiguration {
    static let defaultPostHogHost = "https://us.i.posthog.com"

    static var postHogProjectToken: String {
        if ProcessInfo.processInfo.environment["POSTHOG_DISABLED"] == "1" {
            return ""
        }
        return value(environmentKey: "POSTHOG_API_KEY", infoKey: "POSTHOG_API_KEY") ?? ""
    }

    static var postHogHost: String {
        value(environmentKey: "POSTHOG_HOST", infoKey: "POSTHOG_HOST") ?? defaultPostHogHost
    }

    private static func value(environmentKey: String, infoKey: String) -> String? {
        let environmentValue = ProcessInfo.processInfo.environment[environmentKey]?
            .trimmingCharacters(in: .whitespacesAndNewlines)
        if let environmentValue, !environmentValue.isEmpty {
            return environmentValue
        }

        let bundleValue = (Bundle.main.object(forInfoDictionaryKey: infoKey) as? String)?
            .trimmingCharacters(in: .whitespacesAndNewlines)
        return bundleValue?.isEmpty == false ? bundleValue : nil
    }
}

@main
struct CoolRunApp: App {
    #if os(macOS)
    @NSApplicationDelegateAdaptor(MacAppDelegate.self) private var appDelegate
    #endif

    init() {
        CloudSyncStore.shared.start()
        CloudSyncStore.shared.pushBirthdaysFromLocalDefaults()
        // 记下当前是轻量版还是完整版。设置页是直接查 bundle 的，这里写进
        // UserDefaults 是给诊断上报用的 —— 之前这个方法写了却没人调用。
        CoolRunEdition.recordCurrent()
        LocalReminderCenter.shared.start()
        AgentTools.registerAll()
        PluginManager.shared.loadAll()
        AgentActionTools.registerAll()
        MorningBriefStore.shared.scheduleDaily()
        DiagnosticsPatrol.shared.start()
        AgentCoordinator.shared.prewarm()
        Analytics.configure(
            projectToken: RuntimeConfiguration.postHogProjectToken,
            host: RuntimeConfiguration.postHogHost,
            enabled: AppSettings.shared.analyticsEnabled
        )
    }

    var body: some Scene {
        #if os(macOS)
        Settings {
            SettingsView()
        }
        #else
        WindowGroup {
            ContentView()
        }
        #endif
    }
}

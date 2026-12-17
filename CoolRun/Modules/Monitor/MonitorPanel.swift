import CoolRunCore
import SwiftUI
import Combine
import AppKit
import Observation

// MARK: - 监控区域展开状态

/// 监控面板中所有可折叠区域的标识。
enum MonitorSectionKey: String {
    case cpu
    case memory
    case history
    case temperature
    case processes
    case storage
    case battery
    case network
    case uptime
}

/// 统一管理监控面板的展开/收起状态：逐区记忆并支持一键全展开/全收起。
@Observable
final class MonitorSectionDisclosure {
    static let shared = MonitorSectionDisclosure()

    private static let defaultsKey = "monitor.section.expanded.v3"

    private var states: [String: Bool]

    private init() {
        states = UserDefaults.standard.dictionary(forKey: Self.defaultsKey) as? [String: Bool] ?? [:]
    }

    func isExpanded(_ key: MonitorSectionKey) -> Bool {
        states[key.rawValue] ?? false
    }

    func setExpanded(_ expanded: Bool, for key: MonitorSectionKey) {
        guard states[key.rawValue] != expanded else { return }
        states[key.rawValue] = expanded
        persist()
    }

    func toggle(_ key: MonitorSectionKey) {
        setExpanded(!isExpanded(key), for: key)
    }

    func setAll(_ expanded: Bool, for sections: [MonitorSectionKey]) {
        for key in sections {
            states[key.rawValue] = expanded
        }
        persist()
    }

    private func persist() {
        UserDefaults.standard.set(states, forKey: Self.defaultsKey)
    }
}

struct MonitorPanel: View {
    let snapshot: SystemSnapshot
    var cpuHistory: MetricHistory = MetricHistory()
    var memoryHistory: MetricHistory = MetricHistory()
    var downloadHistory: MetricHistory = MetricHistory()
    var uploadHistory: MetricHistory = MetricHistory()
    var cpuTempHistory: MetricHistory = MetricHistory()
    var gpuTempHistory: MetricHistory = MetricHistory()
    var onClassicHeightChange: ((CGFloat) -> Void)? = nil
    @ObservedObject private var settings = AppSettings.shared
    @ObservedObject private var router = AppNavigationRouter.shared
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private let disclosure = MonitorSectionDisclosure.shared

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView(.vertical) {
                LazyVStack(spacing: 9) {
                    if settings.monitorLayout == .classic {
                        VStack(spacing: 0) {
                            if settings.showCPU || settings.showMemory {
                                loadOverview
                                Separator()
                            }
                            detailRows(visibleSections)
                        }
                        .padding(.vertical, 4)
                        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 11))
                        .clipShape(RoundedRectangle(cornerRadius: 11))
                        .overlay {
                            RoundedRectangle(cornerRadius: 11)
                                .strokeBorder(AppTheme.stroke(colorScheme), lineWidth: 1)
                                .allowsHitTesting(false)
                        }
                    } else {
                        loadOverview

                        if settings.monitorLayout == .cards {
                            let keys = tileSections
                            if !keys.isEmpty {
                                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: min(2, keys.count)), spacing: 8) {
                                    ForEach(keys, id: \.self) { key in
                                        metricTile(key, proxy: proxy)
                                    }
                                }
                            }
                        }

                        MonitorDetailsHeader(sections: visibleSections)
                        detailRows(visibleSections.filter { !tileSections.contains($0) || disclosure.isExpanded($0) })
                            .appCardSurface(cornerRadius: 12, showsShadow: false)
                    }

                    if visibleSections == [.history] && !settings.showCPU && !settings.showMemory {
                        ContentUnavailableView(
                            LocalizedString.monitor("no_modules", lang: settings.language),
                            systemImage: "gauge.with.dots.needle.0percent",
                            description: Text(LocalizedString.monitor("no_modules_hint", lang: settings.language))
                        )
                        .padding(.vertical, 24)
                        .frame(maxWidth: .infinity)
                        .appCardSurface(cornerRadius: 12, showsShadow: false)
                    }
                }
                .padding(1)
                .onGeometryChange(for: CGFloat.self) { geometry in
                    ceil(geometry.size.height)
                } action: { height in
                    if settings.monitorLayout == .classic && height > 0 {
                        onClassicHeightChange?(height)
                    }
                }
            }
            .scrollIndicators(.hidden)
            .frame(maxHeight: .infinity)
            .onReceive(router.$request.compactMap { $0 }) { request in
                guard request.mode == .monitor, request.quickAction == .showSystemHistory else { return }
                disclosure.setExpanded(true, for: .history)
                router.consumeQuickAction(request.id)
                scrollToDetails(.history, proxy: proxy)
            }
        }
    }

    private var loadOverview: some View {
        MonitorLoadOverview(
            snapshot: snapshot,
            status: overallStatus,
            cpuHistory: cpuHistory.values,
            memoryHistory: memoryHistory.values
        )
    }

    private var visibleSections: [MonitorSectionKey] {
        var sections: [MonitorSectionKey] = []
        if settings.monitorLayout != .classic {
            if settings.showProcesses { sections.append(.processes) }
            if settings.showTemperature { sections.append(.temperature) }
        }
        if settings.showStorage { sections.append(.storage) }
        if settings.showBattery { sections.append(.battery) }
        if settings.showNetwork { sections.append(.network) }
        if settings.monitorLayout == .classic {
            if settings.showTemperature { sections.append(.temperature) }
            if settings.showProcesses { sections.append(.processes) }
        }
        if settings.showUptime { sections.append(.uptime) }
        sections.append(.history)
        return sections
    }

    private var tileSections: [MonitorSectionKey] {
        guard settings.monitorLayout == .cards else { return [] }
        let visible = visibleSections
        return [.temperature, .battery, .storage, .network].filter { visible.contains($0) }
    }

    private func detailRows(_ sections: [MonitorSectionKey]) -> some View {
        VStack(spacing: 0) {
            ForEach(sections, id: \.self) { key in
                if key != sections.first {
                    Separator()
                }
                detailRow(key).id(key)
            }
        }
    }

    @ViewBuilder private func detailRow(_ key: MonitorSectionKey) -> some View {
        switch key {
        case .processes:
            ProcessSection(metrics: snapshot.processes)
        case .temperature:
            TemperatureSection(
                metrics: snapshot.temperature,
                cpuHistory: cpuTempHistory,
                gpuHistory: gpuTempHistory
            )
        case .storage:
            StorageSection(metrics: snapshot.storage)
        case .battery:
            BatterySection(metrics: snapshot.battery)
        case .network:
            NetworkSection(metrics: snapshot.network, downloadHistory: downloadHistory, uploadHistory: uploadHistory)
        case .uptime:
            UptimeSection(metrics: snapshot.uptime)
        case .history:
            SystemHistoryRow()
        case .cpu, .memory:
            EmptyView()
        }
    }

    @ViewBuilder private func metricTile(_ key: MonitorSectionKey, proxy: ScrollViewProxy) -> some View {
        switch key {
        case .temperature:
            tile(key, icon: "thermometer.medium", value: snapshot.temperature.primaryTemperatureText, proxy: proxy)
        case .storage:
            tile(key, icon: "externaldrive", value: snapshot.storage.total > 0 ? snapshot.storage.usage.percentText : "--", proxy: proxy)
        case .battery:
            tile(key, icon: "battery.75percent", value: snapshot.battery.level?.percentText ?? "--", proxy: proxy)
        case .network:
            let network = snapshot.network
            let value = network.activeInterfaceCount > 0 ? "↓\(network.downloadSpeed.networkSpeedText)" : "--"
            tile(key, icon: "network", value: value, proxy: proxy)
        case .cpu, .memory, .history, .processes, .uptime:
            EmptyView()
        }
    }

    private func tile(_ key: MonitorSectionKey, icon: String, value: String, proxy: ScrollViewProxy) -> some View {
        MonitorDetailTile(
            title: LocalizedString.monitor(key.rawValue, lang: settings.language),
            icon: icon,
            value: value,
            isExpanded: disclosure.isExpanded(key)
        ) {
            disclosure.toggle(key)
            if disclosure.isExpanded(key) {
                scrollToDetails(key, proxy: proxy)
            }
        }
    }

    private func scrollToDetails(_ key: MonitorSectionKey, proxy: ScrollViewProxy) {
        DispatchQueue.main.async {
            withAnimation(reduceMotion ? nil : .easeOut(duration: 0.2)) {
                proxy.scrollTo(key, anchor: .bottom)
            }
        }
    }

    private var overallStatus: MonitorHealthStatus {
        let hottestTemperature: Double? = if settings.showTemperature {
            [
                snapshot.temperature.cpuTemperature,
                snapshot.temperature.gpuTemperature,
                snapshot.temperature.sensors.map(\.temperature).max()
            ]
            .compactMap { $0 }
            .max()
        } else {
            nil
        }

        if (settings.showCPU && snapshot.cpu.usage >= 0.9)
            || (settings.showMemory && snapshot.memory.usage >= 0.9)
            || (settings.showStorage && snapshot.storage.usage >= 0.95)
            || (hottestTemperature ?? 0) >= 95 {
            return .critical
        }

        if (settings.showCPU && snapshot.cpu.usage >= 0.75)
            || (settings.showMemory && snapshot.memory.usage >= 0.75)
            || (settings.showStorage && snapshot.storage.usage >= 0.85)
            || (hottestTemperature ?? 0) >= 80 {
            return .warning
        }

        return .healthy
    }
}


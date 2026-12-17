import CoolRunCore
import SwiftUI

struct MonitorLoadOverview: View {
    let snapshot: SystemSnapshot
    let status: MonitorHealthStatus
    let cpuHistory: [Double]
    let memoryHistory: [Double]

    @Environment(\.colorScheme) private var colorScheme
    @ObservedObject private var settings = AppSettings.shared

    private var cpuColor: Color {
        colorScheme == .dark ? Color(red: 0.63, green: 0.67, blue: 1) : Color(red: 0.32, green: 0.34, blue: 0.77)
    }

    private var memoryColor: Color {
        colorScheme == .dark ? Color(red: 0.37, green: 0.81, blue: 0.76) : Color(red: 0.04, green: 0.47, blue: 0.45)
    }

    private struct Reading: Identifiable {
        let id: String
        let title: String
        let value: Double
        let detail: String
        let history: [Double]
        let color: Color
    }

    private var readings: [Reading] {
        var readings: [Reading] = []
        if settings.showCPU {
            readings.append(Reading(
                id: "cpu",
                title: LocalizedString.monitor("cpu", lang: settings.language),
                value: snapshot.cpu.usage,
                detail: "\(snapshot.cpu.coreCount) \(LocalizedString.monitor("cores_unit", lang: settings.language))",
                history: cpuHistory,
                color: cpuColor
            ))
        }
        if settings.showMemory {
            readings.append(Reading(
                id: "memorychip",
                title: LocalizedString.monitor("memory", lang: settings.language),
                value: snapshot.memory.usage,
                detail: "\(snapshot.memory.used.memoryText) / \(snapshot.memory.total.memoryText)",
                history: memoryHistory,
                color: memoryColor
            ))
        }
        return readings
    }

    var body: some View {
        let readings = readings
        switch settings.monitorLayout {
        case .trends:
            VStack(alignment: .leading, spacing: 12) {
                statusHeader

                if !readings.isEmpty {
                    HStack(spacing: 12) {
                        ForEach(readings) { reading in
                            if reading.id != readings.first?.id {
                                Divider().frame(height: 47)
                            }
                            trendMetric(reading)
                        }
                    }
                    historyChart
                }
            }
            .padding(13)
            .appCardSurface(cornerRadius: 12, showsShadow: false)
        case .classic:
            ForEach(readings) { reading in
                if reading.id != readings.first?.id {
                    Separator()
                }
                classicReading(reading)
            }
        case .cards:
            VStack(spacing: 8) {
                statusHeader.padding(.horizontal, 4)

                if !readings.isEmpty {
                    HStack(spacing: 8) {
                        ForEach(readings) { reading in
                            gauge(reading)
                        }
                    }
                }
            }
        }
    }

    private var statusHeader: some View {
        HStack(spacing: 6) {
            Text(LocalizedString.monitor("device_status", lang: settings.language))
                .font(.system(size: 15, weight: .semibold))
                .accessibilityAddTraits(.isHeader)

            Spacer(minLength: 4)

            Label {
                Text(status.title(language: settings.language))
            } icon: {
                Image(systemName: status.icon)
                    .foregroundStyle(status.color)
            }
            .font(.system(size: 11, weight: .medium))
            .padding(.horizontal, 7)
            .padding(.vertical, 4)
            .background(status.color.opacity(0.12), in: Capsule())
            .help(snapshot.updatedAt.formatted(date: .omitted, time: .standard))

            viewOptionsMenu
        }
    }

    private var viewOptionsMenu: some View {
        let lang = settings.language
        let layoutTitle = LocalizedString.l(lang, en: "Monitor layout", zh: "监控风格", ja: "監視レイアウト", ko: "모니터 레이아웃")
        let themeTitle = LocalizedString.l(lang, en: "Theme", zh: "主题", ja: "テーマ", ko: "테마")
        let optionsTitle = LocalizedString.l(lang, en: "View options", zh: "显示选项", ja: "表示オプション", ko: "표시 옵션")
        return Menu {
            Picker(layoutTitle, selection: $settings.monitorLayout) {
                ForEach(MonitorLayout.allCases) { layout in
                    Label(layout.displayName(lang: lang), systemImage: layout.icon).tag(layout)
                }
            }

            Picker(themeTitle, selection: $settings.appearance) {
                ForEach(AppAppearance.allCases) { appearance in
                    Text(appearance.displayName(lang: lang)).tag(appearance)
                }
            }
        } label: {
            Image(systemName: settings.monitorLayout.icon)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(AppTheme.textSecondary(colorScheme))
                .hitTarget(width: 27, height: 25)
                .background(AppTheme.elevatedSurface(colorScheme), in: RoundedRectangle(cornerRadius: 6))
        }
        .menuStyle(.borderlessButton)
        .menuIndicator(.hidden)
        .fixedSize()
        .help(optionsTitle)
        .accessibilityLabel(optionsTitle)
        .accessibilityValue(settings.monitorLayout.displayName(lang: lang))
    }

    private func classicReading(_ reading: Reading) -> some View {
        let key: MonitorSectionKey = reading.id == "cpu" ? .cpu : .memory
        let color = classicUsageColor(reading.value)
        return CollapsibleSection(
            sectionKey: key,
            icon: reading.id,
            title: reading.title,
            value: reading.value.percentText,
            healthColor: color
        ) {
            HStack(spacing: 8) {
                if !reading.history.isEmpty {
                    MetricHistoryBars(values: reading.history, tint: color)
                        .frame(width: 57, height: 13)
                        .accessibilityHidden(true)
                }

                Text(reading.value.percentText)
                    .font(.system(size: 13, weight: .semibold, design: .monospaced))
                    .foregroundStyle(color)
                    .lineLimit(1)
            }
        } content: {
            Text(reading.detail)
                .font(.system(size: 11))
                .foregroundStyle(AppTheme.textSecondary(colorScheme))
                .frame(maxWidth: .infinity, alignment: .leading)

            if reading.history.count > 1 {
                SparklineChart(values: reading.history, color: color, showGradient: false, valueRange: 0...1)
                    .frame(height: 28)
                    .accessibilityHidden(true)
            }
        }
    }

    private func classicUsageColor(_ usage: Double) -> Color {
        guard colorScheme == .light else { return AppTheme.healthColor(for: usage) }
        return switch usage {
        case ..<0.6: Color(red: 0.10, green: 0.48, blue: 0.28)
        case ..<0.85: Color(red: 0.61, green: 0.35, blue: 0.04)
        default: Color(red: 0.73, green: 0.20, blue: 0.25)
        }
    }

    private func gauge(_ reading: Reading) -> some View {
        VStack(spacing: 6) {
            Text(reading.title)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(AppTheme.textSecondary(colorScheme))
                .lineLimit(1)

            ZStack {
                Circle().strokeBorder(reading.color.opacity(0.18), lineWidth: 5)
                    .accessibilityHidden(true)
                if reading.value > 0 {
                    Circle()
                        .trim(from: 0, to: min(reading.value, 1))
                        .stroke(reading.color, style: StrokeStyle(lineWidth: 5, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                        .padding(2.5)
                        .accessibilityHidden(true)
                }
                Text(reading.value.percentText)
                    .font(.system(size: 17, weight: .semibold, design: .rounded))
                    .monospacedDigit()
                    .lineLimit(1)
            }
            .frame(width: 78, height: 78)

            Text(reading.detail)
                .font(.system(size: 10, weight: .medium))
                .foregroundStyle(AppTheme.textSecondary(colorScheme))
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .padding(12)
        .frame(maxWidth: .infinity)
        .background(reading.color.opacity(0.06))
        .appCardSurface(cornerRadius: 12, showsShadow: false)
        .accessibilityElement(children: .combine)
    }

    private func trendMetric(_ reading: Reading) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 5) {
                Circle().fill(reading.color).frame(width: 6, height: 6)
                    .accessibilityHidden(true)
                Text(reading.title)
                    .font(.system(size: 11, weight: .medium))
            }
            .foregroundStyle(AppTheme.textSecondary(colorScheme))

            Text(reading.value.percentText)
                .font(.system(size: 27, weight: .semibold, design: .rounded))
                .monospacedDigit()
                .lineLimit(1)

            Text(reading.detail)
                .font(.system(size: 11))
                .foregroundStyle(AppTheme.textSecondary(colorScheme))
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    private var historyChart: some View {
        HStack(spacing: 8) {
            VStack(alignment: .trailing, spacing: 0) {
                Text(1.0.formatted(.percent))
                Spacer(minLength: 0)
                Text(0.5.formatted(.percent))
                Spacer(minLength: 0)
                Text(0.0.formatted(.percent))
            }
            .font(.system(size: 9, weight: .medium, design: .monospaced))
            .foregroundStyle(AppTheme.textSecondary(colorScheme))
            .accessibilityHidden(true)

            ZStack {
                VStack(spacing: 0) {
                    ForEach(0..<3) { index in
                        Rectangle()
                            .fill(AppTheme.stroke(colorScheme))
                            .frame(height: 1)
                        if index < 2 {
                            Spacer(minLength: 0)
                        }
                    }
                }
                .accessibilityHidden(true)

                if settings.showCPU && cpuHistory.count > 1 {
                    SparklineChart(values: cpuHistory, color: cpuColor, showGradient: false, valueRange: 0...1)
                        .accessibilityHidden(true)
                }
                if settings.showMemory && memoryHistory.count > 1 {
                    SparklineChart(values: memoryHistory, color: memoryColor, showGradient: false, valueRange: 0...1)
                        .accessibilityHidden(true)
                }

                if (!settings.showCPU || cpuHistory.count < 2) && (!settings.showMemory || memoryHistory.count < 2) {
                    Text(LocalizedString.l(settings.language, en: "Collecting samples…", zh: "正在采集数据…", ja: "データを収集中…", ko: "데이터 수집 중…"))
                        .font(.system(size: 10, weight: .medium))
                        .foregroundStyle(AppTheme.textSecondary(colorScheme))
                        .padding(5)
                        .background(AppTheme.surface(colorScheme), in: RoundedRectangle(cornerRadius: 5))
                }
            }
            .padding(.vertical, 5)
        }
        .frame(height: 79)
    }
}

struct MonitorDetailsHeader: View {
    let sections: [MonitorSectionKey]

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ObservedObject private var settings = AppSettings.shared
    private let disclosure = MonitorSectionDisclosure.shared

    var body: some View {
        let hasExpandedSection = sections.contains { disclosure.isExpanded($0) }
        HStack(spacing: 6) {
            Text(LocalizedString.l(settings.language, en: "Device details", zh: "设备明细", ja: "デバイスの詳細", ko: "기기 상세 정보"))
                .font(.system(size: 12, weight: .semibold))
                .accessibilityAddTraits(.isHeader)

            Spacer(minLength: 4)

            Button {
                withAnimation(reduceMotion ? nil : .easeOut(duration: 0.2)) {
                    disclosure.setAll(!hasExpandedSection, for: sections)
                }
            } label: {
                Label(
                    LocalizedString.monitor(hasExpandedSection ? "collapse_all" : "expand_all", lang: settings.language),
                    systemImage: hasExpandedSection ? "chevron.up" : "chevron.down"
                )
                .font(.system(size: 10, weight: .medium))
                .foregroundStyle(AppTheme.textSecondary(colorScheme))
                .padding(.horizontal, 4)
                .frame(minHeight: 24)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 3)
    }
}

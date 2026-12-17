import CoolRunCore
import SwiftUI

struct SystemHistoryRow: View {
    @State private var store = SystemHistoryStore.shared
    @ObservedObject private var settings = AppSettings.shared
    @Environment(\.colorScheme) private var colorScheme

    private var recent: [SystemHistorySample] { store.recentSamples(hours: 24) }

    var body: some View {
        CollapsibleSection(
            sectionKey: .history,
            icon: "clock.arrow.circlepath",
            title: LocalizedString.l(settings.language, en: "Recent system history", zh: "最近系统记录", ja: "最近のシステム履歴", ko: "최근 시스템 기록"),
            value: anomalyCount
        ) {
            if !store.anomalies.isEmpty {
                Text(anomalyCount)
                    .font(.system(size: 10, weight: .medium).monospacedDigit())
                    .foregroundStyle(AppTheme.textSecondary(colorScheme))
                    .lineLimit(1)
            }
        } content: {
            VStack(alignment: .leading, spacing: 7) {
                Text(LocalizedString.l(settings.language, en: "History is recorded while the panel is open.", zh: "历史记录在面板打开时采集。", ja: "履歴はパネルを開いている間に記録されます。", ko: "패널이 열려 있는 동안 기록을 수집합니다."))
                    .font(.caption2)
                    .foregroundStyle(AppTheme.textSecondary(colorScheme))

                if !recent.isEmpty {
                    historyTrends
                }

                Divider()

                if store.anomalies.isEmpty {
                    Label(
                        LocalizedString.l(settings.language, en: "No recent anomalies", zh: "最近没有记录到异常", ja: "最近の異常はありません", ko: "최근 이상 없음"),
                        systemImage: "checkmark.circle.fill"
                    )
                    .font(.caption2)
                    .foregroundStyle(AppTheme.healthy)
                } else {
                    ForEach(store.anomalies.prefix(3)) { anomaly in
                        anomalyRow(anomaly)
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }

    }

    private var anomalyCount: String {
        guard !store.anomalies.isEmpty else { return "" }
        let count = store.anomalies.count
        return LocalizedString.l(settings.language, en: "Alerts: \(count)", zh: "\(count) 条异常", ja: "異常 \(count) 件", ko: "이상 \(count)건")
    }

    private var historyTrends: some View {
        VStack(spacing: 7) {
            historyLine(
                title: "CPU",
                value: recent.map(\.cpuUsage).max() ?? 0,
                values: recent.map(\.cpuUsage),
                tint: AppTheme.accent
            )
            historyLine(
                title: LocalizedString.l(settings.language, en: "Memory", zh: "内存", ja: "メモリ", ko: "메모리"),
                value: recent.map(\.memoryUsage).max() ?? 0,
                values: recent.map(\.memoryUsage),
                tint: AppTheme.warning
            )
        }
    }

    private func historyLine(title: String, value: Double, values: [Double], tint: Color) -> some View {
        HStack(spacing: 8) {
            Text(title)
                .font(.caption2.weight(.medium))
                .frame(width: 42, alignment: .leading)
            SparklineChart(values: values, color: tint, showGradient: false, valueRange: 0...1)
                .frame(height: 18)
            Text(String(format: "max %.0f%%", value * 100))
                .font(.system(size: 9, design: .monospaced))
                .foregroundStyle(AppTheme.textSecondary(colorScheme))
                .frame(width: 58, alignment: .trailing)
        }
    }

    private func anomalyRow(_ anomaly: SystemAnomalyEvent) -> some View {
        HStack(spacing: 7) {
            Image(systemName: anomaly.kind.icon)
                .foregroundStyle(anomaly.severity.color)
                .frame(width: 18)
            VStack(alignment: .leading, spacing: 1) {
                Text(anomalyTitle(anomaly))
                    .font(.caption2.weight(.semibold))
                Text(anomaly.timestamp.formatted(.relative(presentation: .named)))
                    .font(.system(size: 9))
                    .foregroundStyle(AppTheme.textSecondary(colorScheme))
            }
            Spacer()
            if let topProcessName = anomaly.topProcessName {
                Text(topProcessName)
                    .font(.system(size: 9))
                    .foregroundStyle(AppTheme.textSecondary(colorScheme))
                    .lineLimit(1)
                    .frame(maxWidth: 80, alignment: .trailing)
            }
        }
    }

    private func anomalyTitle(_ anomaly: SystemAnomalyEvent) -> String {
        switch anomaly.kind {
        case .cpu: "CPU \(Int(anomaly.value * 100))%"
        case .memory: LocalizedString.l(settings.language, en: "Memory \(Int(anomaly.value * 100))%", zh: "内存 \(Int(anomaly.value * 100))%", ja: "メモリ \(Int(anomaly.value * 100))%", ko: "메모리 \(Int(anomaly.value * 100))%")
        case .storage: LocalizedString.l(settings.language, en: "Storage \(Int(anomaly.value * 100))%", zh: "储存 \(Int(anomaly.value * 100))%", ja: "ストレージ \(Int(anomaly.value * 100))%", ko: "저장 공간 \(Int(anomaly.value * 100))%")
        case .temperature: String(format: "%.0f°C", anomaly.value)
        }
    }
}

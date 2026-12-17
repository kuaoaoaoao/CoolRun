import CoolRunCore
import AVFoundation
import SwiftUI
import UserNotifications

// MARK: - 监控设置

extension SettingsView {
    var monitorsContent: some View {
        VStack(spacing: 16) {
            SettingsCard(
                icon: settings.monitorLayout.icon,
                title: LocalizedString.l(settings.language, en: "Monitor layout", zh: "监控风格", ja: "監視レイアウト", ko: "모니터 레이아웃"),
                description: LocalizedString.l(settings.language, en: "Choose how the monitor panel displays its metrics.", zh: "选择监控面板呈现指标的方式。", ja: "監視パネルの指標の表示方法を選びます。", ko: "모니터 패널에 지표를 표시하는 방식을 선택합니다.")
            ) {
                Picker(selection: $settings.monitorLayout) {
                    ForEach(MonitorLayout.allCases) { layout in
                        Text(layout.displayName(lang: settings.language)).tag(layout)
                    }
                } label: {
                    Text(LocalizedString.l(settings.language, en: "Layout", zh: "布局", ja: "レイアウト", ko: "레이아웃"))
                }
                .pickerStyle(.segmented)
                .padding(12)
            }

            SettingsCard(
                icon: "chart.bar.fill",
                title: LocalizedString.settings("monitor_modules"),
                description: LocalizedString.settings("monitor_modules_desc")
            ) {
                VStack(spacing: 0) {
                    MonitorToggleRow(
                        icon: "cpu",
                        title: LocalizedString.monitor("cpu"),
                        isOn: $settings.showCPU
                    )
                    Divider().padding(.horizontal, 14)

                    MonitorToggleRow(
                        icon: "memorychip",
                        title: LocalizedString.monitor("memory"),
                        isOn: $settings.showMemory
                    )
                    Divider().padding(.horizontal, 14)

                    MonitorToggleRow(
                        icon: "externaldrive",
                        title: LocalizedString.monitor("storage"),
                        isOn: $settings.showStorage
                    )
                    Divider().padding(.horizontal, 14)

                    MonitorToggleRow(
                        icon: "battery.100",
                        title: LocalizedString.monitor("battery"),
                        isOn: $settings.showBattery
                    )
                    Divider().padding(.horizontal, 14)

                    MonitorToggleRow(
                        icon: "network",
                        title: LocalizedString.monitor("network"),
                        isOn: $settings.showNetwork
                    )
                    Divider().padding(.horizontal, 14)

                    MonitorToggleRow(
                        icon: "clock",
                        title: LocalizedString.monitor("uptime"),
                        isOn: $settings.showUptime
                    )
                    Divider().padding(.horizontal, 14)

                    MonitorToggleRow(
                        icon: "thermometer",
                        title: LocalizedString.monitor("temperature"),
                        isOn: $settings.showTemperature
                    )
                    Divider().padding(.horizontal, 14)

                    MonitorToggleRow(
                        icon: "list.bullet.rectangle",
                        title: LocalizedString.monitor("processes"),
                        isOn: $settings.showProcesses
                    )

                    if settings.showProcesses {
                        Divider().padding(.horizontal, 14)

                        MonitorToggleRow(
                            icon: "square.3.layers.3d",
                            title: LocalizedString.monitor("merge_processes"),
                            isOn: $settings.mergeProcesses
                        )
                    }
                }
            }

            SettingsCard(
                icon: "gauge.with.dots.needle.50percent",
                title: LocalizedString.settings("refresh_rate"),
                description: LocalizedString.settings("refresh_rate_desc")
            ) {
                HStack(spacing: 10) {
                    Image(systemName: "timer")
                        .foregroundStyle(.secondary)
                        .frame(width: 20)
                    Text(LocalizedString.settings("system_sampling"))
                        .font(.system(size: 13))
                    Spacer()
                    Picker("", selection: $settings.systemRefreshRate) {
                        ForEach(SystemRefreshRate.allCases) { rate in
                            Text(rate.displayName(lang: settings.language)).tag(rate)
                        }
                    }
                    .labelsHidden()
                    .frame(width: 150)
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
            }

        }
    }
}

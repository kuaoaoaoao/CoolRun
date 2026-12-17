import CoolRunCore
import XCTest
import SwiftUI
import AppKit
@testable import CoolRun

/// 生成 `video/promo/public` 里的宣传片截图。
///
/// 默认跳过，避免 CI 覆盖素材。需要时执行：
/// `COOLRUN_CAPTURE_PROMO=1 xcodebuild ... -only-testing:CoolRunTests/PromoCaptureTests test`
/// 或直接在 Xcode 里设置同名环境变量后运行该用例。
@MainActor
final class PromoCaptureTests: XCTestCase {
    private let scale: CGFloat = 3

    func testCapturePromoAssets() throws {
        let sentinel = "/tmp/coolrun-capture-promo"
        guard ProcessInfo.processInfo.environment["COOLRUN_CAPTURE_PROMO"] == "1"
            || FileManager.default.fileExists(atPath: sentinel) else {
            throw XCTSkip("设置 COOLRUN_CAPTURE_PROMO=1 或创建 \(sentinel) 才会重新生成宣传片截图")
        }

        UserDefaults.standard.setVolatileDomain([
            "app_language": "zh", "monitor_layout": "table", "visible_tabs_schema": 2,
            "visible_tabs": ["monitor", "gold", "notes", "clipboard"],
            "monitor_cpu": true, "monitor_memory": true, "monitor_storage": true,
            "monitor_battery": true, "monitor_network": true, "monitor_temperature": true,
            "monitor_uptime": true, "monitor_processes": true,
            "monitor.section.expanded.v3": [:],
        ], forName: UserDefaults.argumentDomain)

        let gigabyte: UInt64 = 1_073_741_824
        var system = SystemSnapshot()
        system.cpu = CPUMetrics(usage: 0.24, coreCount: 12)
        system.memory = MemoryMetrics(used: 27 * gigabyte, total: 48 * gigabyte)
        system.storage = StorageMetrics(used: 342 * gigabyte, total: 494 * gigabyte)
        system.battery = BatteryMetrics(level: 0.88, state: .unplugged, isLowPowerModeEnabled: false)
        system.network = NetworkMetrics(activeInterfaceCount: 1, downloadSpeed: 726_350, uploadSpeed: 126_752)
        system.uptime = UptimeMetrics(uptime: 1.5 * 86_400)
        system.temperature = TemperatureMetrics(cpuTemperature: 52.3)
        system.processes = ProcessListMetrics(processes: [
            ProcessMetrics(pid: 10, name: "Safari", cpuUsage: 0.06),
            ProcessMetrics(pid: 11, name: "Finder", cpuUsage: 0.02)
        ], totalCount: 46)
        let cpu = (0..<23).map { index -> Double in
            let phase = Double(index)
            let shortVariation = sin(phase * 1.4) * 0.068
            let longVariation = cos(phase * 0.5) * 0.046
            return 0.2 + shortVariation + longVariation
        }
        let memory = (0..<23).map { 0.55 + sin(Double($0) * 0.78) * 0.018 }

        let monitor = MonitorPanel(snapshot: system, cpuHistory: history(cpu), memoryHistory: history(memory))
        try draw("monitor", mode: .monitor, height: 347, content: monitor)
        MonitorSectionDisclosure.shared.setExpanded(true, for: .memory)
        try draw("monitor-detail", mode: .monitor, height: 407, content: monitor)

        let start = Date().addingTimeInterval(-48 * 60)
        let prices = (0..<49).map { index -> GoldPriceRecord in
            let step = Double(index)
            let price = 909.0 + step * 0.075 + sin(step * 0.44) * 0.72 + cos(step * 1.2) * 0.18
            return GoldPriceRecord(price: price, timestamp: start.addingTimeInterval(step * 60), source: "CZB-JCJ")
        }
        let latest = prices[48]
        let value = latest.price
        let quote = GoldPriceQuote(cnyPerGram: value, updatedAt: latest.timestamp, yesterdayPrice: 906.0, changeAmount: value - 906.0, changeRatePercent: (value / 906 - 1) * 100)
        let stats = PriceStatistics(
            currentPrice: value, periodHigh: prices.map(\.price).max()!,
            periodLow: prices.map(\.price).min()!, periodAverage: prices.map(\.price).reduce(0, +) / Double(prices.count),
            change: value - 906, changePercent: (value / 906 - 1) * 100,
            maxDrawdown: -0.002, recordCount: prices.count, firstRecordDate: start, lastUpdateDate: latest.timestamp
        )
        try draw("gold", mode: .gold, height: 355, content:
            VStack(spacing: 9) {
                GoldPriceSummaryCard(statistics: stats, quote: quote, health: .healthy,
                    lastUpdateDate: latest.timestamp, updateInterval: 60, language: .chinese)
                PriceLineChart(records: prices)
                    .frame(height: 105)
                    .padding(13)
                    .appCardSurface(cornerRadius: 10, showsShadow: false)
                Spacer(minLength: 0)
            }
        )

        let clipboard = ClipboardHistoryStore(
            fileURL: nil, userDefaults: UserDefaults(suiteName: "kuao.CoolRunPromoSnapshot.clipboard")!,
            pasteboard: NSPasteboard(name: .init("kuao.CoolRunPromoSnapshot"))
        )
        clipboard.setMonitoringEnabled(true)
        let now = Date()
        clipboard.ingest("测试构建 · 截图检查 · 发布说明", at: now.addingTimeInterval(-480))
        clipboard.ingest("README 更新清单", at: now.addingTimeInterval(-320))
        clipboard.ingest("https://github.com/kuaoaoaoao/CoolRun", at: now.addingTimeInterval(-180))
        if let first = clipboard.entries.first { clipboard.togglePin(id: first.id) }
        clipboard.ingest("下一版先验证菜单栏的常用操作。", at: now.addingTimeInterval(-60))
        try draw("clipboard", mode: .clipboard, height: 418, content: ClipboardHistoryView(store: clipboard))

        let notes = NotesStore(fileURL: nil)
        let group = notes.addGroup(name: "工作")
        let note = notes.saveNote(title: "发布前检查", body: "试用金价、监控和剪切板，更新下载说明。", groupID: group?.id, now: now.addingTimeInterval(-720))
        if let note { notes.togglePin(id: note.id, now: now.addingTimeInterval(-680)) }
        _ = notes.saveNote(title: "明天先做这件事", body: "把常用设置放在一眼就能找到的地方。", groupID: nil, now: now.addingTimeInterval(-300))
        try draw("notes", mode: .notes, height: 376, content: NotesView(store: notes))
        _ = notes.saveNote(title: "临时灵感", body: "每次只改一个小地方，顺手记录下来。", groupID: nil, now: now.addingTimeInterval(-60))
        try draw("notes-added", mode: .notes, height: 376, content: NotesView(store: notes))
    }

    private func history(_ values: [Double]) -> MetricHistory {
        var history = MetricHistory()
        for value in values { history.append(value) }
        return history
    }

    private func draw<V: View>(_ name: String, mode: ViewMode, height: CGFloat, content: V) throws {
        let bounds = CGRect(x: 0, y: 0, width: 360, height: height)
        let layout = VStack(spacing: 6) {
            ModuleNavigationRail(selection: .constant(mode)) {
                HStack(spacing: 2) {
                    ForEach(["pin", "gearshape"], id: \.self) { icon in
                        Image(systemName: icon)
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(.secondary)
                            .frame(width: 26, height: 30)
                    }
                }
            }
            content
        }
        .padding(8)
        .frame(width: bounds.width, height: height, alignment: .top)
        .background(Color(nsColor: .windowBackgroundColor))
        .environment(\.colorScheme, .light)

        let view = NSHostingView(rootView: layout)
        let window = NSWindow(contentRect: bounds, styleMask: [.borderless], backing: .buffered, defer: false)
        window.appearance = NSAppearance(named: .aqua)
        window.contentView = view
        view.frame = bounds
        RunLoop.main.run(until: Date().addingTimeInterval(0.22))
        view.layoutSubtreeIfNeeded()

        let pixelsWide = Int(bounds.width * scale)
        let pixelsHigh = Int(bounds.height * scale)
        let bitmap = try XCTUnwrap(NSBitmapImageRep(
            bitmapDataPlanes: nil,
            pixelsWide: pixelsWide,
            pixelsHigh: pixelsHigh,
            bitsPerSample: 8,
            samplesPerPixel: 4,
            hasAlpha: true,
            isPlanar: false,
            colorSpaceName: .deviceRGB,
            bytesPerRow: 0,
            bitsPerPixel: 0
        ))
        bitmap.size = bounds.size
        view.cacheDisplay(in: bounds, to: bitmap)
        let data = try XCTUnwrap(bitmap.representation(using: .png, properties: [:]))
        let output = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .appendingPathComponent("video/promo/public/\(name).png")
        try data.write(to: output)
        print("Captured \(name) at \(pixelsWide)×\(pixelsHigh)")
    }
}

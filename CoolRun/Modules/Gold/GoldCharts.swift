import CoolRunCore
import SwiftUI
import AppKit

struct PriceLineChart: View {
    let records: [GoldPriceRecord]
    @Environment(\.colorScheme) private var colorScheme
    @State private var hoveredIndex: Int?

    private static let timeFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateFormat = "HH:mm"
        return formatter
    }()

    var body: some View {
        GeometryReader { proxy in
            let width = max(proxy.size.width, 1)
            Canvas { context, size in
                guard records.count >= 2 else { return }

                let prices = records.map(\.price)
                guard let minPrice = prices.min(), let maxPrice = prices.max() else { return }
                let range = max(maxPrice - minPrice, 0.01)

                // 水平网格参考线
                let gridColor = Color.primary.opacity(colorScheme == .dark ? 0.08 : 0.06)
                for fraction in [0.25, 0.5, 0.75] {
                    var gridPath = Path()
                    let y = size.height * CGFloat(fraction)
                    gridPath.move(to: CGPoint(x: 0, y: y))
                    gridPath.addLine(to: CGPoint(x: size.width, y: y))
                    context.stroke(gridPath, with: .color(gridColor), style: StrokeStyle(lineWidth: 0.5, dash: [2, 3]))
                }

                var path = Path()
                var points: [CGPoint] = []
                points.reserveCapacity(prices.count)
                for (index, price) in prices.enumerated() {
                    let x = size.width * CGFloat(index) / CGFloat(max(prices.count - 1, 1))
                    let y = size.height - (CGFloat((price - minPrice) / range) * size.height)
                    let pt = CGPoint(x: x, y: y)
                    points.append(pt)
                    if index == 0 {
                        path.move(to: pt)
                    } else {
                        path.addLine(to: pt)
                    }
                }

                // 中国市场惯例：涨红跌绿，与 AppTheme.marketUp/marketDown 保持一致。
                let lineColor = NSColor(
                    (prices.last ?? 0) >= (prices.first ?? 0) ? AppTheme.marketUp : AppTheme.marketDown
                )
                let tint = Color(nsColor: lineColor)

                // 渐变填充：线色向下淡出
                var fillPath = path
                fillPath.addLine(to: CGPoint(x: size.width, y: size.height))
                fillPath.addLine(to: CGPoint(x: 0, y: size.height))
                fillPath.closeSubpath()
                context.fill(
                    fillPath,
                    with: .linearGradient(
                        Gradient(colors: [
                            tint.opacity(colorScheme == .dark ? 0.28 : 0.20),
                            tint.opacity(0.02)
                        ]),
                        startPoint: .zero,
                        endPoint: CGPoint(x: 0, y: size.height)
                    )
                )

                context.stroke(path, with: .color(tint), style: StrokeStyle(lineWidth: 1.6, lineJoin: .round))

                // 悬停十字准星或默认最新价端点
                if let hoveredIndex, points.indices.contains(hoveredIndex) {
                    let focus = points[hoveredIndex]
                    var guide = Path()
                    guide.move(to: CGPoint(x: focus.x, y: 0))
                    guide.addLine(to: CGPoint(x: focus.x, y: size.height))
                    context.stroke(
                        guide,
                        with: .color(tint.opacity(0.55)),
                        style: StrokeStyle(lineWidth: 1, dash: [3, 2])
                    )

                    let haloRadius: CGFloat = 5
                    context.fill(
                        Path(ellipseIn: CGRect(
                            x: focus.x - haloRadius,
                            y: focus.y - haloRadius,
                            width: haloRadius * 2,
                            height: haloRadius * 2
                        )),
                        with: .color(tint.opacity(0.22))
                    )
                    let coreRadius: CGFloat = 2.8
                    context.fill(
                        Path(ellipseIn: CGRect(
                            x: focus.x - coreRadius,
                            y: focus.y - coreRadius,
                            width: coreRadius * 2,
                            height: coreRadius * 2
                        )),
                        with: .color(tint)
                    )
                } else if let lastPoint = points.last {
                    let dotRadius: CGFloat = 2.4
                    context.fill(
                        Path(ellipseIn: CGRect(
                            x: lastPoint.x - dotRadius,
                            y: lastPoint.y - dotRadius,
                            width: dotRadius * 2,
                            height: dotRadius * 2
                        )),
                        with: .color(tint)
                    )
                }
            }
            .contentShape(Rectangle())
            .onContinuousHover { phase in
                switch phase {
                case .active(let location):
                    guard records.count >= 2 else {
                        hoveredIndex = nil
                        return
                    }
                    let ratio = min(max(location.x / width, 0), 1)
                    let idx = Int((ratio * CGFloat(records.count - 1)).rounded())
                    hoveredIndex = min(max(idx, 0), records.count - 1)
                case .ended:
                    hoveredIndex = nil
                }
            }
            .overlay(alignment: .topLeading) {
                if let hoveredIndex, records.indices.contains(hoveredIndex) {
                    let record = records[hoveredIndex]
                    HStack(spacing: 4) {
                        Text(String(format: "¥%.2f", record.price))
                            .font(.system(size: 10, weight: .semibold, design: .rounded))
                            .monospacedDigit()
                            .foregroundStyle(AppTheme.textPrimary(colorScheme))
                        Text(Self.timeFormatter.string(from: record.timestamp))
                            .font(.system(size: 10))
                            .monospacedDigit()
                            .foregroundStyle(AppTheme.textSecondary(colorScheme))
                    }
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(.regularMaterial, in: Capsule())
                    .overlay(Capsule().stroke(AppTheme.stroke(colorScheme), lineWidth: 0.5))
                    .allowsHitTesting(false)
                }
            }
        }
    }
}

// MARK: - 持仓卡片


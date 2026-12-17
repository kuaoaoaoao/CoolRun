import CoolRunCore
import SwiftUI

struct WatchGoldView: View {
    @EnvironmentObject private var settings: WatchSettings
    @StateObject private var session = WatchSessionManager.shared
    private var lang: AppLanguage { settings.language }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 8) {
                    if let quote = session.snapshot.goldQuote {
                        Text(quote.cnyPerGram, format: .number.precision(.fractionLength(2)))
                            .font(.system(size: 32, weight: .bold, design: .rounded))
                            .monospacedDigit()
                        if let change = quote.changeAmount {
                            Text("\(change >= 0 ? "+" : "")\(change.formatted(.number.precision(.fractionLength(2)))) (\(quote.changeRatePercent ?? 0, specifier: "%.2f")%)")
                                .font(.headline)
                                .foregroundStyle(change >= 0 ? Color.red : Color.green)
                        }
                        Text("\(quote.source) · \(quote.updatedAt.formatted(date: .omitted, time: .shortened))")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    } else {
                        Text(lang.t("No price yet", "暂无金价", "価格なし", "시세 없음"))
                            .foregroundStyle(.secondary)
                    }
                    sparkline
                    Button {
                        Task { await session.refreshGold() }
                    } label: {
                        Label(lang.t("Refresh", "刷新", "更新", "새로고침"), systemImage: "arrow.clockwise")
                    }
                    .buttonStyle(.bordered)
                }
            }
            .navigationTitle(lang.t("Gold", "金价", "金価格", "금 시세"))
        }
    }

    private var sparkline: some View {
        let values = session.snapshot.goldRecords.suffix(30).map(\.price)
        return Group {
            if values.count >= 2, let low = values.min(), let high = values.max(), high > low {
                Canvas { context, size in
                    var path = Path()
                    let stepX = size.width / CGFloat(values.count - 1)
                    for (index, value) in values.enumerated() {
                        let x = CGFloat(index) * stepX
                        let y = size.height - CGFloat((value - low) / (high - low)) * size.height
                        if index == 0 {
                            path.move(to: CGPoint(x: x, y: y))
                        } else {
                            path.addLine(to: CGPoint(x: x, y: y))
                        }
                    }
                    context.stroke(path, with: .color(.orange), lineWidth: 2)
                }
                .frame(height: 70)
            } else {
                Text(lang.t("Not enough history", "历史数据不足", "履歴が足りません", "기록 부족"))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }
}

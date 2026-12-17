import CoolRunCore
import SwiftUI

struct GoldView: View {
    @EnvironmentObject private var settings: IOSSettings
    @State private var store = IOSGoldStore.shared
    @Environment(\.colorScheme) private var colorScheme

    private var lang: AppLanguage { settings.language }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 12) {
                    quoteCard
                    if let signal = store.signal(lang: lang) {
                        signalCard(signal)
                    }
                    if let stats = store.statistics {
                        statsCard(stats)
                    }
                    historyCard
                }
                .padding()
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle(lang.t("Gold", "金价", "金価格", "금 시세"))
            .refreshable { await store.refresh() }
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        Task { await store.refresh() }
                    } label: {
                        if store.isLoading { ProgressView() } else { Image(systemName: "arrow.clockwise") }
                    }
                    .disabled(store.isLoading)
                }
            }
            .task {
                if store.quote == nil { await store.refresh() }
            }
        }
    }

    private var quoteCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            if let quote = store.quote {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text(quote.cnyPerGram, format: .number.precision(.fractionLength(2)))
                        .font(.system(size: 36, weight: .bold, design: .rounded))
                        .monospacedDigit()
                    Text(lang.t("CNY/g", "元/克", "元/g", "위안/g"))
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                HStack(spacing: 10) {
                    if let change = quote.changeAmount {
                        let pct = quote.changeRatePercent ?? 0
                        Text("\(change >= 0 ? "+" : "")\(change.formatted(.number.precision(.fractionLength(2))))")
                            .font(.headline)
                        Text("\(pct >= 0 ? "+" : "")\(pct.formatted(.number.precision(.fractionLength(2))))%")
                            .font(.subheadline.weight(.semibold))
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(IOSTheme.marketColor(for: change).opacity(0.15), in: Capsule())
                    }
                    if quote.isMarketClosed {
                        Text(lang.t("Market closed", "休市", "休場", "장 마감"))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                .foregroundStyle(IOSTheme.marketColor(for: quote.changeAmount ?? 0))
                Text("\(quote.source) · \(quote.updatedAt.formatted(date: .abbreviated, time: .shortened))")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            } else if let error = store.errorMessage {
                Label(error, systemImage: "exclamationmark.triangle")
                    .font(.subheadline)
                    .foregroundStyle(.red)
            } else {
                HStack {
                    ProgressView()
                    Text(lang.t("Loading gold price…", "正在获取金价…", "金価格を取得中…", "금 시세 불러오는 중…"))
                        .foregroundStyle(.secondary)
                }
            }
        }
        .iosCard(colorScheme)
    }

    private func signalCard(_ signal: TradingSignal) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(lang.t("Technical signal", "技术信号", "テクニカルシグナル", "기술적 신호"))
                    .font(.headline)
                Spacer()
                Text(signal.direction.label)
                    .font(.subheadline.bold())
                    .foregroundStyle(directionColor(signal.direction))
                Text("· \(signal.strength.displayName)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            ForEach(Array(signal.reasons.prefix(4).enumerated()), id: \.offset) { _, reason in
                Text("• \(reason)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            if let entry = signal.suggestedEntry, let stop = signal.suggestedStopLoss, let target = signal.suggestedTakeProfit {
                Divider()
                HStack(spacing: 16) {
                    level(lang.t("Entry", "参考买入", "目安買い", "진입"), entry)
                    level(lang.t("Stop", "止损", "損切り", "손절"), stop)
                    level(lang.t("Target", "止盈", "利確", "목표"), target)
                }
            }
        }
        .iosCard(colorScheme)
    }

    private func level(_ title: String, _ value: Double) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title).font(.caption2).foregroundStyle(.secondary)
            Text(value, format: .number.precision(.fractionLength(2)))
                .font(.subheadline.bold())
                .monospacedDigit()
        }
    }

    private func directionColor(_ direction: SignalDirection) -> Color {
        switch direction {
        case .buy: IOSTheme.marketUp
        case .sell: IOSTheme.marketDown
        case .hold: IOSTheme.marketFlat
        }
    }

    private func statsCard(_ stats: PriceStatistics) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(lang.t("Price statistics", "价格统计", "価格統計", "가격 통계"))
                .font(.headline)
            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], alignment: .leading, spacing: 10) {
                stat(lang.t("Period high", "区间最高", "期間高値", "기간 최고"), stats.periodHigh)
                stat(lang.t("Period low", "区间最低", "期間安値", "기간 최저"), stats.periodLow)
                stat(lang.t("Average", "区间均价", "期間平均", "기간 평균"), stats.periodAverage)
                stat(lang.t("Max drawdown", "最大回撤", "最大ドローダウン", "최대 낙폭"), stats.maxDrawdown * 100, suffix: "%")
            }
            Text(stats.trendDescription)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .iosCard(colorScheme)
    }

    private func stat(_ title: String, _ value: Double, suffix: String = "") -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title).font(.caption2).foregroundStyle(.secondary)
            Text("\(value.formatted(.number.precision(.fractionLength(2))))\(suffix)")
                .font(.subheadline.weight(.semibold))
                .monospacedDigit()
        }
    }

    private var historyCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(lang.t("Recent prices", "最近记录", "最近の記録", "최근 기록"))
                    .font(.headline)
                Spacer()
                Text("\(store.records.count)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            if store.records.isEmpty {
                Text(lang.t("History accumulates as you refresh", "刷新后会自动积累历史记录", "更新するたびに履歴が蓄積されます", "새로고침할수록 기록이 쌓입니다"))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            } else {
                ForEach(store.records.suffix(20).reversed()) { record in
                    HStack {
                        Text(record.timestamp.formatted(date: .abbreviated, time: .shortened))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Spacer()
                        Text(record.price, format: .number.precision(.fractionLength(2)))
                            .font(.subheadline.monospacedDigit())
                    }
                }
            }
        }
        .iosCard(colorScheme)
    }
}

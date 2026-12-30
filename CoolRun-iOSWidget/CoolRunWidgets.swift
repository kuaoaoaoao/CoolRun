import CoolRunCore
import SwiftUI
import WidgetKit

struct CoolRunWidgetEntry: TimelineEntry {
    let date: Date
    let snapshot: WidgetSnapshot?
}

struct CoolRunWidgetProvider: TimelineProvider {
    func placeholder(in context: Context) -> CoolRunWidgetEntry {
        CoolRunWidgetEntry(
            date: Date(),
            snapshot: WidgetSnapshot(
                goldPrice: 612.30,
                goldChange: 1.25,
                goldRate: 0.20,
                goldUpdatedAt: Date(),
                countdownName: "Launch",
                countdownDays: 7,
                englishLearned: 6,
                englishTarget: 10,
                notesCount: 4
            )
        )
    }

    func getSnapshot(in context: Context, completion: @escaping (CoolRunWidgetEntry) -> Void) {
        completion(CoolRunWidgetEntry(date: Date(), snapshot: WidgetSharedStore.load()))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<CoolRunWidgetEntry>) -> Void) {
        let entry = CoolRunWidgetEntry(date: Date(), snapshot: WidgetSharedStore.load())
        let next = Calendar.current.date(byAdding: .minute, value: 15, to: Date()) ?? Date().addingTimeInterval(900)
        completion(Timeline(entries: [entry], policy: .after(next)))
    }
}

struct CoolRunTodayWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "CoolRunTodayWidget", provider: CoolRunWidgetProvider()) { entry in
            CoolRunWidgetEntryView(entry: entry)
                .containerBackground(.fill.tertiary, for: .widget)
        }
        .configurationDisplayName("CoolRun Today")
        .description("Gold price, next countdown and daily English progress.")
        .supportedFamilies([.systemSmall, .systemMedium, .accessoryRectangular, .accessoryInline])
    }
}

struct CoolRunWidgetEntryView: View {
    @Environment(\.widgetFamily) private var family
    let entry: CoolRunWidgetEntry

    private var snapshot: WidgetSnapshot? { entry.snapshot }

    var body: some View {
        switch family {
        case .accessoryInline:
            if let snapshot, let price = snapshot.goldPrice {
                if let days = snapshot.countdownDays {
                    Text("Gold \(price, specifier: "%.2f") · \(days)d")
                } else {
                    Text("Gold \(price, specifier: "%.2f")")
                }
            } else {
                Text("CoolRun")
            }
        case .accessoryRectangular:
            VStack(alignment: .leading, spacing: 2) {
                if let price = snapshot?.goldPrice {
                    Text("Gold \(price, specifier: "%.2f")")
                        .font(.headline)
                } else {
                    Text("CoolRun").font(.headline)
                }
                if let name = snapshot?.countdownName, let days = snapshot?.countdownDays {
                    Text("\(name) · \(days)d").font(.caption)
                }
                if let snapshot {
                    Text("English \(snapshot.englishLearned)/\(snapshot.englishTarget)").font(.caption2)
                }
            }
        case .systemMedium:
            HStack(spacing: 12) {
                goldBlock
                Divider()
                VStack(alignment: .leading, spacing: 6) {
                    countdownBlock
                    englishBlock
                }
            }
        default:
            VStack(alignment: .leading, spacing: 6) {
                goldBlock
                Spacer(minLength: 0)
                countdownBlock
                englishBlock
            }
        }
    }

    private var goldBlock: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text("Gold")
                .font(.caption2)
                .foregroundStyle(.secondary)
            if let price = snapshot?.goldPrice {
                Text(price, format: .number.precision(.fractionLength(2)))
                    .font(.system(size: family == .systemSmall ? 22 : 26, weight: .bold, design: .rounded))
                    .minimumScaleFactor(0.7)
                if let change = snapshot?.goldChange {
                    if let rate = snapshot?.goldRate {
                        Text("\(change >= 0 ? "+" : "")\(change, specifier: "%.2f") (\(rate, specifier: "%+.2f")%)")
                            .font(.caption2)
                            .foregroundStyle(change >= 0 ? Color.red : Color.green)
                    } else {
                        Text("\(change >= 0 ? "+" : "")\(change, specifier: "%.2f")")
                            .font(.caption2)
                            .foregroundStyle(change >= 0 ? Color.red : Color.green)
                    }
                }
            } else {
                Text("--")
                    .font(.title2.bold())
                Text("Open CoolRun to refresh")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
        }
    }

    private var countdownBlock: some View {
        Group {
            if let name = snapshot?.countdownName, let days = snapshot?.countdownDays {
                VStack(alignment: .leading, spacing: 1) {
                    Text(name).font(.caption).lineLimit(1)
                    Text(days == 0 ? "Today" : "\(days) days left")
                        .font(.caption2)
                        .foregroundStyle(.orange)
                }
            } else {
                Text("No countdown")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
        }
    }

    private var englishBlock: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text("English \(snapshot?.englishLearned ?? 0)/\(snapshot?.englishTarget ?? 10)")
                .font(.caption2)
                .foregroundStyle(.secondary)
            ProgressView(value: Double(snapshot?.englishLearned ?? 0), total: Double(max(snapshot?.englishTarget ?? 10, 1)))
                .tint(.accentColor)
        }
    }
}

@main
struct CoolRunWidgets: WidgetBundle {
    var body: some Widget {
        CoolRunTodayWidget()
    }
}

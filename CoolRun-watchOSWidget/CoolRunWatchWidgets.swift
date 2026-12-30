import CoolRunCore
import SwiftUI
import WidgetKit

struct CoolRunWatchEntry: TimelineEntry {
    let date: Date
    let snapshot: WidgetSnapshot?
}

struct CoolRunWatchProvider: TimelineProvider {
    func placeholder(in context: Context) -> CoolRunWatchEntry {
        CoolRunWatchEntry(
            date: Date(),
            snapshot: WidgetSnapshot(
                goldPrice: 612.30,
                goldChange: 1.25,
                goldRate: 0.20,
                countdownName: "Launch",
                countdownDays: 7,
                englishLearned: 6,
                englishTarget: 10,
                notesCount: 4
            )
        )
    }

    func getSnapshot(in context: Context, completion: @escaping (CoolRunWatchEntry) -> Void) {
        completion(CoolRunWatchEntry(date: Date(), snapshot: WidgetSharedStore.load()))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<CoolRunWatchEntry>) -> Void) {
        let entry = CoolRunWatchEntry(date: Date(), snapshot: WidgetSharedStore.load())
        let next = Calendar.current.date(byAdding: .minute, value: 15, to: Date()) ?? Date().addingTimeInterval(900)
        completion(Timeline(entries: [entry], policy: .after(next)))
    }
}

struct CoolRunGoldComplication: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "CoolRunGoldComplication", provider: CoolRunWatchProvider()) { entry in
            CoolRunWatchComplicationView(entry: entry)
                .containerBackground(.fill.tertiary, for: .widget)
        }
        .configurationDisplayName("CoolRun Gold")
        .description("Gold price, countdown and English progress.")
        .supportedFamilies([.accessoryCircular, .accessoryRectangular, .accessoryInline, .accessoryCorner])
    }
}

struct CoolRunWatchComplicationView: View {
    @Environment(\.widgetFamily) private var family
    let entry: CoolRunWatchEntry

    var body: some View {
        switch family {
        case .accessoryCircular:
            ZStack {
                AccessoryWidgetBackground()
                VStack(spacing: 0) {
                    Text("Au").font(.caption2)
                    if let price = entry.snapshot?.goldPrice {
                        Text(price, format: .number.precision(.fractionLength(0)))
                            .font(.headline)
                            .minimumScaleFactor(0.6)
                    } else {
                        Text("--").font(.headline)
                    }
                }
            }
        case .accessoryRectangular:
            VStack(alignment: .leading, spacing: 1) {
                if let price = entry.snapshot?.goldPrice {
                    Text("Gold \(price, specifier: "%.2f")")
                        .font(.headline)
                    if let change = entry.snapshot?.goldChange {
                        if let rate = entry.snapshot?.goldRate {
                            Text("\(change >= 0 ? "+" : "")\(change, specifier: "%.2f") (\(rate, specifier: "%+.2f")%)")
                                .font(.caption2)
                        } else {
                            Text("\(change >= 0 ? "+" : "")\(change, specifier: "%.2f")")
                                .font(.caption2)
                        }
                    }
                } else {
                    Text("CoolRun").font(.headline)
                }
                if let name = entry.snapshot?.countdownName, let days = entry.snapshot?.countdownDays {
                    Text("\(name) · \(days)d").font(.caption2)
                }
            }
        case .accessoryInline:
            if let price = entry.snapshot?.goldPrice {
                if let days = entry.snapshot?.countdownDays {
                    Text("Gold \(price, specifier: "%.2f") · \(days)d")
                } else {
                    Text("Gold \(price, specifier: "%.2f")")
                }
            } else {
                Text("CoolRun")
            }
        default:
            VStack(spacing: 1) {
                if let price = entry.snapshot?.goldPrice {
                    Text(price, format: .number.precision(.fractionLength(1)))
                        .font(.headline)
                    Text("Gold").font(.caption2)
                } else {
                    Text("--").font(.headline)
                }
            }
        }
    }
}

@main
struct CoolRunWatchWidgets: WidgetBundle {
    var body: some Widget {
        CoolRunGoldComplication()
    }
}

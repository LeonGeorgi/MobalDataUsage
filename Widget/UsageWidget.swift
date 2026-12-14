import SwiftUI
import WidgetKit
import UsageKit

private struct Entry: TimelineEntry {
    let date: Date
    let snapshot: Snapshot

    static var sample: Entry {
        let date = Date()
        return Entry(date: date, snapshot: Snapshot(usage: .example(at: date)))
    }
}

private struct Provider: TimelineProvider {
    func placeholder(in context: Context) -> Entry { .sample }

    func getSnapshot(in context: Context, completion: @escaping (Entry) -> Void) {
        if context.isPreview { completion(.sample); return }
        Task { completion(Entry(date: Date(), snapshot: await UsageStore.shared.snapshot())) }
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<Entry>) -> Void) {
        Task {
            let snapshot = await UsageStore.shared.refresh(force: false)
            let now = Date()
            let entry = Entry(date: now, snapshot: snapshot)
            let interval: TimeInterval = snapshot.issue == nil ? 1800 : 900
            if snapshot.needsLogin {
                completion(Timeline(entries: [entry], policy: .never))
            } else {
                completion(Timeline(entries: [entry], policy: .after(now.addingTimeInterval(interval))))
            }
        }
    }
}

private struct WidgetView: View {
    @Environment(\.widgetFamily) private var family
    @Environment(\.widgetRenderingMode) private var mode
    let entry: Entry

    var body: some View {
        Group {
            if let data = entry.snapshot.usage {
                if family == .accessoryCircular {
                    Gauge(value: data.fraction) {
                        Image(systemName: "antenna.radiowaves.left.and.right")
                    } currentValueLabel: {
                        if entry.snapshot.issue != nil || data.isStale(at: entry.date) {
                            Image(systemName: "exclamationmark")
                        } else {
                            Text(data.percentage).minimumScaleFactor(0.55)
                        }
                    }.gaugeStyle(.accessoryCircularCapacity)
                } else if family == .accessoryRectangular {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(Amount(data.remainingGB).text).font(.headline).bold()
                        ProgressView(value: data.fraction)
                        freshness(data).font(.caption2)
                    }
                } else {
                    home(data)
                        .foregroundStyle(mode == .fullColor ? Color.white : Color.primary)
                }
            } else {
                VStack(spacing: 6) {
                    Image(systemName: "simcard").font(.title2)
                    if family != .accessoryCircular {
                        Text("Open the app").font(.caption.bold()).multilineTextAlignment(.center)
                    }
                }
                .foregroundStyle(mode == .fullColor ? Color.white : Color.primary)
            }
        }
        .privacySensitive()
        .containerBackground(for: .widget) { Palette.ink }
    }

    @ViewBuilder private func freshness(_ data: Usage) -> some View {
        if entry.snapshot.needsLogin {
            Label("Sign in again", systemImage: "lock.fill")
        } else {
            HStack(spacing: 3) {
                Image(systemName: entry.snapshot.issue != nil || data.isStale(at: entry.date)
                      ? "exclamationmark.circle" : "clock")
                if Calendar.current.isDate(data.asOf, inSameDayAs: entry.date) {
                    Text(data.asOf, style: .time)
                } else {
                    Text(data.asOf, style: .date)
                }
            }
        }
    }

    private func home(_ data: Usage) -> some View {
        let small = family == .systemSmall
        return VStack(spacing: 4) {
            HStack(spacing: 4) {
                Text("Mobal").font(.caption.weight(.semibold)).widgetAccentable()
                Spacer(minLength: 1)
                if !entry.snapshot.needsLogin {
                    Button(intent: RefreshUsage()) {
                        Image(systemName: "arrow.clockwise")
                            .font(.system(size: 13, weight: .semibold))
                            .frame(width: 29, height: 29)
                            .background(.white.opacity(0.14), in: Circle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Refresh")
                }
            }
            HStack(spacing: 14) {
                ZStack {
                    BalanceRing(fraction: data.fraction, compact: true)
                    Text(data.percentage).font(.system(size: 18, weight: .bold, design: .rounded))
                        .minimumScaleFactor(0.55).lineLimit(1)
                }
                .aspectRatio(1, contentMode: .fit)
                if !small {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(Amount(data.remainingGB).text)
                            .font(.system(.title, design: .rounded).weight(.bold))
                        Text("Remaining").font(.caption)
                        Spacer(minLength: 0)
                        HStack(spacing: 4) {
                            Text("Renews")
                            Text(data.renewalLabel)
                        }.font(.caption)
                        freshness(data).font(.caption2).opacity(0.8)
                    }.frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            if small {
                Text(Amount(data.remainingGB).text).font(.system(.headline, design: .rounded))
                freshness(data).font(.caption2).opacity(0.85)
            }
        }
        .lineLimit(1)
        .minimumScaleFactor(0.65)
    }
}

struct UsageWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "MobalBalance", provider: Provider()) { entry in
            WidgetView(entry: entry)
        }
        .configurationDisplayName("Data balance")
        .description("Your remaining high-speed data and the time Mobal last checked it.")
        .supportedFamilies([.systemSmall, .systemMedium, .accessoryCircular, .accessoryRectangular])
    }
}

/// Keep the original kind and families so previously placed widgets survive upgrades.
@main
struct MobalWidgets: WidgetBundle {
    var body: some Widget {
        UsageWidget()
        GaugeWidget()
        FujiWidget()
    }
}

private struct GaugeWidget: Widget {
    var body: some WidgetConfiguration {
        balanceConfiguration(.gauge)
            .configurationDisplayName("Gauge")
            .description("See your remaining data on a dial that turns amber at 25%.")
    }
}

private struct FujiWidget: Widget {
    var body: some WidgetConfiguration {
        balanceConfiguration(.fuji)
            .configurationDisplayName("Fuji")
            .description("The sun sets over Mount Fuji as you use your data.")
    }
}

@MainActor
private func balanceConfiguration(_ design: BalanceDesign) -> some WidgetConfiguration {
    StaticConfiguration(kind: "MobalBalance." + design.rawValue, provider: Provider()) { entry in
        DesignEntryView(entry: entry, design: design)
    }
    .supportedFamilies([.systemSmall, .systemMedium])
    .contentMarginsDisabled()
}

private struct DesignEntryView: View {
    @Environment(\.widgetFamily) private var family
    @Environment(\.widgetRenderingMode) private var mode
    @Environment(\.showsWidgetContainerBackground) private var showsBackground
    let entry: Entry
    let design: BalanceDesign

    var body: some View {
        let wide = family == .systemMedium
        let fullColor = mode == .fullColor && showsBackground
        Group {
            if let usage = entry.snapshot.usage {
                BalanceFace(design: design, data: usage, now: entry.date,
                            issue: entry.snapshot.issue, wide: wide, fullColor: fullColor)
            } else {
                Label("Open the app", systemImage: "simcard")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(fullColor ? Color.white : Color.primary)
                    .padding()
            }
        }
        .privacySensitive()
        .containerBackground(for: .widget) {
            WidgetArtwork(design: design, fraction: entry.snapshot.usage?.fraction ?? 0, wide: wide)
        }
    }
}

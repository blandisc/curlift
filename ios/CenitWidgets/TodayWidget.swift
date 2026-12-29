import CenitActivity
import CenitActivityUI
import SwiftUI
import WidgetKit

/// WG · «Hoy»: lo que toca, tu semana y empezar de un toque. En la pantalla de inicio (chico y mediano) y en la bloqueada.
struct TodayWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: TodayGlanceStore.widgetKind, provider: TodayProvider()) { entry in
            TodayEntryView(entry: entry)
                .containerBackground(for: .widget) { TodayWidgetBackground() }
        }
        .configurationDisplayName("Hoy")
        .description("Lo que toca hoy y cómo va tu semana.")
        .supportedFamilies([.systemSmall, .systemMedium, .accessoryRectangular, .accessoryCircular, .accessoryInline])
    }
}

struct TodayEntry: TimelineEntry {
    let date: Date
    let content: TodayGlance.Content
}

struct TodayProvider: TimelineProvider {
    func placeholder(in context: Context) -> TodayEntry { sample() }

    private func sample() -> TodayEntry { TodayEntry(date: .now, content: TodayGlance.sample(now: .now).content(at: .now)) }

    func getSnapshot(in context: Context, completion: @escaping (TodayEntry) -> Void) {
        guard let glance = TodayGlanceStore.load() else {
            completion(context.isPreview ? sample() : TodayEntry(date: .now, content: TodayGlance(days: [], goal: 0).content(at: .now)))
            return
        }
        completion(TodayEntry(date: .now, content: glance.content(at: .now)))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<TodayEntry>) -> Void) {
        let glance = TodayGlanceStore.load() ?? TodayGlance(days: [], goal: 0)
        // La app vuelve a dibujarlo cuando algo cambia; mientras, cambia solo a medianoche.
        completion(Timeline(entries: glance.dates(from: .now).map { TodayEntry(date: $0, content: glance.content(at: $0)) }, policy: .atEnd))
    }
}

private struct TodayEntryView: View {
    let entry: TodayEntry
    @Environment(\.widgetFamily) private var family

    var body: some View {
        switch family {
        case .systemMedium: TodayWidgetView(entry.content, size: .medium)
        case .accessoryRectangular: TodayWidgetView(entry.content, size: .rectangular)
        case .accessoryCircular: TodayWidgetView(entry.content, size: .circular)
        case .accessoryInline: TodayWidgetView(entry.content, size: .inline)
        default: TodayWidgetView(entry.content, size: .small)
        }
    }
}

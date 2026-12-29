import CenitDesign
import CenitMotion
import SwiftUI
import WidgetKit

/// Cénit en la carátula del Apple Watch: la tarjeta del Smart Stack y las complicaciones (redonda, rectangular, de una línea
/// y de esquina).
///
/// Lee lo que la app del reloj deja en el llavero que comparten (`WatchGlanceStore`, lo escribe `WatchGlanceWriter`). Sin red. Fuera
/// del entrenamiento dice qué toca hoy y abre la app al tocarla; entrenando, la serie o el descanso con su cuenta en vivo
/// (`Text(timerInterval:)`: no hace falta recargar cada segundo). Sube sola en el Smart Stack entrenando sin iPhone y a la
/// hora en que sueles entrenar; con el iPhone al mando no pide subir, porque ahí ya está su Live Activity
/// (`SessionLiveActivity`, que en el reloj se dibuja con estas mismas piezas).
@main
struct CenitWatchWidgets: WidgetBundle {
    var body: some Widget {
        CenitTodayWidget()
    }
}

struct CenitTodayWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: WatchGlanceStore.widgetKind, provider: GlanceProvider()) { entry in
            GlanceEntryView(entry: entry)
                .containerBackground(for: .widget) { WatchGlanceBackground(entry.content.trainingType) }
        }
        .configurationDisplayName(Text(verbatim: "Curlift"))
        .description(Text("Lo que toca hoy y, entrenando, tu serie o tu descanso."))
        .supportedFamilies([.accessoryRectangular, .accessoryCircular, .accessoryInline, .accessoryCorner])
    }
}

struct GlanceEntry: TimelineEntry {
    let date: Date
    let content: WatchGlanceContent
    let relevance: TimelineEntryRelevance?
}

struct GlanceProvider: TimelineProvider {
    func placeholder(in context: Context) -> GlanceEntry {
        GlanceEntry(date: .now, content: WatchGlanceSamples.today, relevance: nil)
    }

    func getSnapshot(in context: Context, completion: @escaping (GlanceEntry) -> Void) {
        // En la galería de la carátula, una muestra si el reloj todavía no tiene rutina.
        let entries = Self.entries(from: .now)
        let first = entries[0]
        if context.isPreview, case .noRoutine = first.content.moment {
            completion(placeholder(in: context))
        } else {
            completion(first)
        }
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<GlanceEntry>) -> Void) {
        let glance = WatchGlanceStore.load() ?? WatchGlance(updatedAt: .distantPast)
        completion(Timeline(entries: Self.entries(from: .now), policy: .after(glance.refresh(after: .now))))
    }

    static func entries(from now: Date) -> [GlanceEntry] {
        let glance = WatchGlanceStore.load() ?? WatchGlance(updatedAt: .distantPast)
        return glance.moments(from: now).map { moment in
            GlanceEntry(date: moment.date, content: GlanceMapping.content(moment, in: glance),
                        relevance: moment.relevance > 0
                            ? TimelineEntryRelevance(score: moment.relevance, duration: moment.relevanceDuration) : nil)
        }
    }
}

struct GlanceEntryView: View {
    let entry: GlanceEntry
    @Environment(\.widgetFamily) private var family

    var body: some View {
        switch family {
        case .accessoryCircular:
            WatchGlanceCircular(entry.content)
        case .accessoryInline:
            WatchGlanceInline(entry.content)
        case .accessoryCorner:
            WatchGlanceCorner(entry.content)
                .widgetLabel { WatchGlanceLine(content: entry.content) }
        default:
            WatchGlanceRectangular(entry.content)
        }
    }
}

// MARK: - Vistas previas

#Preview("Tarjeta", as: .accessoryRectangular) {
    CenitTodayWidget()
} timeline: {
    for (_, content) in WatchGlanceSamples.all(now: .now) {
        GlanceEntry(date: .now, content: content, relevance: nil)
    }
}

#Preview("Redonda", as: .accessoryCircular) {
    CenitTodayWidget()
} timeline: {
    for (_, content) in WatchGlanceSamples.all(now: .now) {
        GlanceEntry(date: .now, content: content, relevance: nil)
    }
}

#Preview("Esquina", as: .accessoryCorner) {
    CenitTodayWidget()
} timeline: {
    for (_, content) in WatchGlanceSamples.all(now: .now) {
        GlanceEntry(date: .now, content: content, relevance: nil)
    }
}

#Preview("Una línea", as: .accessoryInline) {
    CenitTodayWidget()
} timeline: {
    for (_, content) in WatchGlanceSamples.all(now: .now) {
        GlanceEntry(date: .now, content: content, relevance: nil)
    }
}

#if os(watchOS) || os(iOS)
import SwiftUI
import WidgetKit

/// Cénit en la carátula del reloj: lo que muestran la tarjeta del Smart Stack y las complicaciones.
///
/// Lo arman dos fuentes con las mismas vistas: el widget del reloj (con lo que el reloj dejó en `WatchGlanceStore`) y la Live
/// Activity del iPhone en el Smart Stack del reloj (`ActivityFamily.small`). Así la carátula se ve igual la lleve quien la
/// lleve. Los textos ya vienen armados donde hace falta formato (el peso), el resto se localiza aquí (tabla
/// `WatchGlance`).
public struct WatchGlanceContent: Hashable, Sendable {
    public enum Moment: Hashable, Sendable {
        /// Fuera del entrenamiento: lo que toca hoy.
        case today(exercises: Int)
        /// Hoy no toca nada: la que sigue y su día («jueves»).
        case upcoming(day: String, exercises: Int)
        /// A media sesión, en pausa.
        case paused(exercise: String)
        /// Ya se entrenó hoy.
        case doneToday(sets: Int)
        /// No hay rutina en el reloj.
        case noRoutine
        /// En serie: el ejercicio de ahora, la serie y lo que toca levantar («34 kg × 10»).
        case working(exercise: String, set: Int, of: Int, load: String?)
        /// Descansando: lo que sigue y la cuenta (con fin) o lo que va (sin fin: descanso por pulso o manual).
        case resting(next: String, set: Int, of: Int, since: Date, until: Date?, heartRate: Int? = nil, goal: Int? = nil)
        /// Ya no queda nada: falta guardar.
        case finished
    }

    public var routine: String?
    public var trainingType: TrainingType?
    public var moment: Moment
    /// Lo que va de la sesión (series hechas de todas), de 0 a 1. Fuera: 0, o 1 si ya se entrenó hoy.
    public var progress: Double?

    public init(routine: String?, trainingType: TrainingType?, moment: Moment, progress: Double? = nil) {
        self.routine = routine
        self.trainingType = trainingType
        self.moment = moment
        self.progress = progress
    }

    /// El rango del descanso con fin (la cuenta atrás en vivo).
    var restRange: ClosedRange<Date>? {
        guard case .resting(_, _, _, let since, let until?, _, _) = moment, until > since else { return nil }
        return since...until
    }

    /// Lo que va de un descanso sin fin (cuenta hacia arriba; el sistema la actualiza sola).
    var restElapsed: ClosedRange<Date>? {
        guard case .resting(_, _, _, let since, nil, _, _) = moment else { return nil }
        return since...since.addingTimeInterval(WatchGlanceText.openRestSpan)
    }

    /// «EB» de «Empuje B»: la complicación redonda cuando no se entrena («con la inicial de la rutina»).
    var initials: String {
        let words = (routine ?? "").split(separator: " ").prefix(2)
        return words.compactMap(\.first).map { String($0).uppercased() }.joined()
    }
}

/// Los textos de la carátula (tabla `WatchGlance`, es y en).
public enum WatchGlanceText {
    public static let table = "WatchGlance"
    /// Hasta dónde cuenta un descanso sin fin (no hay descanso de más).
    static let openRestSpan: TimeInterval = 3 * 3600

    static var todayTop: Text { Text("Hoy toca", tableName: table, bundle: .module) }
    static func upcoming(_ what: String) -> Text { Text("Sigue: \(what)", tableName: table, bundle: .module) }
    static var pausedTop: Text { Text("En pausa", tableName: table, bundle: .module) }
    static var doneTop: Text { Text("Hecha hoy", tableName: table, bundle: .module) }
    static var restTop: Text { Text("Descanso", tableName: table, bundle: .module) }
    static var finishedTop: Text { Text("Terminaste", tableName: table, bundle: .module) }
    static var start: Text { Text("Empezar", tableName: table, bundle: .module) }
    static var noRoutine: Text { Text("Sin rutina para hoy", tableName: table, bundle: .module) }
    static var pickOnPhone: Text { Text("Elige una en tu iPhone", tableName: table, bundle: .module) }
    static var saveOnWatch: Text { Text("Guárdalo en tu reloj", tableName: table, bundle: .module) }
    static func exercises(_ count: Int) -> Text { Text("\(count) ejercicios", tableName: table, bundle: .module) }
    static func sets(_ count: Int) -> Text { Text("\(count) series", tableName: table, bundle: .module) }
    static func set(_ number: Int, of count: Int) -> Text { Text("Serie \(number) de \(count)", tableName: table, bundle: .module) }
    static func next(_ name: String, _ number: Int, of count: Int) -> Text {
        Text("Sigue · \(name) · \(number) de \(count)", tableName: table, bundle: .module)
    }
    static func downTo(_ goal: Int) -> Text { Text("baja a \(goal)", tableName: table, bundle: .module) }
    static func today(_ routine: String) -> Text { Text("Hoy: \(routine)", tableName: table, bundle: .module) }
    static func done(_ routine: String) -> Text { Text("\(routine) · hecha", tableName: table, bundle: .module) }
    static func rest(_ count: Text) -> Text { Text("Descanso \(count)", tableName: table, bundle: .module) }
    /// Lo de arriba con la rutina: «Serie 3 de 4 · Empuje B».
    static func withRoutine(_ top: Text, _ routine: String?) -> Text {
        guard let routine, !routine.isEmpty else { return top }
        return Text("\(top) · \(routine)", tableName: table, bundle: .module)
    }
}

// MARK: - Las piezas

/// El color del tipo de la carátula (negro y un solo acento). Sin tipo, el blanco de apoyo.
private struct GlanceAccent: ViewModifier {
    let type: TrainingType?
    func body(content: Content) -> some View {
        content.foregroundStyle(type.map { Color(watch: $0.hex.dark) } ?? Color(watch: WatchMetrics.secondary))
    }
}

extension View {
    fileprivate func glanceAccent(_ type: TrainingType?) -> some View { modifier(GlanceAccent(type: type)) }
}

/// La cuenta del descanso: atrás con fin, hacia arriba sin él.
private struct RestCount: View {
    let content: WatchGlanceContent
    var body: some View {
        if let range = content.restRange {
            Text(timerInterval: range, countsDown: true)
        } else if let range = content.restElapsed {
            Text(timerInterval: range, countsDown: false)
        }
    }
}

// MARK: - La tarjeta (Smart Stack y complicación rectangular)

/// La tarjeta: arriba qué es (en el color del tipo), al centro la rutina, el ejercicio o la cuenta, abajo lo que sigue.
public struct WatchGlanceRectangular: View {
    let content: WatchGlanceContent
    @Environment(\.widgetRenderingMode) private var renderingMode
    @Environment(\.isLuminanceReduced) private var isLuminanceReduced

    public init(_ content: WatchGlanceContent) { self.content = content }

    public var body: some View {
        // Si el nombre ocupa dos renglones (letra grande, un ejercicio largo), se va el de abajo: nunca se corta el nombre.
        // En el descanso, «lo que sigue» pesa más que la barra: primero se va la barra y después el renglón de abajo.
        ViewThatFits(in: .vertical) {
            rows(withLine: true, withBar: true)
            rows(withLine: true, withBar: false)
            rows(withLine: false, withBar: false)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .opacity(isLuminanceReduced ? WatchMetrics.reducedOpacity : 1)
        .accessibilityElement(children: .combine)
    }

    private func rows(withLine: Bool, withBar: Bool) -> some View {
        VStack(alignment: .leading, spacing: WatchMetrics.Glance.rowSpacing) {
            top
                .font(WatchMetrics.Glance.top)
                .glanceAccent(content.trainingType)
                .widgetAccentable()
                .lineLimit(1)
            middle(withBar: withBar)
            if withLine { bottom }
        }
    }

    @ViewBuilder private var top: some View {
        switch content.moment {
        case .today: WatchGlanceText.todayTop
        case .upcoming(let day, _): WatchGlanceText.upcoming(day)
        case .paused: WatchGlanceText.withRoutine(WatchGlanceText.pausedTop, content.routine)
        case .doneToday: WatchGlanceText.doneTop
        case .noRoutine: Text(verbatim: "Curlift")
        case .working(_, let set, let count, _): WatchGlanceText.withRoutine(WatchGlanceText.set(set, of: count), content.routine)
        case .resting: WatchGlanceText.withRoutine(WatchGlanceText.restTop, content.routine)
        case .finished: WatchGlanceText.withRoutine(WatchGlanceText.finishedTop, content.routine)
        }
    }

    @ViewBuilder private func middle(withBar: Bool) -> some View {
        switch content.moment {
        case .today, .upcoming, .doneToday:
            Text(content.routine ?? "").font(WatchMetrics.Glance.title).lineLimit(2)
        case .noRoutine:
            WatchGlanceText.noRoutine.font(WatchMetrics.Glance.title).lineLimit(2)
        case .working(let exercise, _, _, _), .paused(let exercise):
            Text(exercise).font(WatchMetrics.Glance.title).lineLimit(2)
        case .resting(_, _, _, _, _, let heartRate, let goal):
            VStack(alignment: .leading, spacing: WatchMetrics.Glance.barSpacing) {
                // El pulso junto a la cuenta; si no cabe la meta («baja a 110»), se va la meta, nunca el pulso.
                ViewThatFits(in: .horizontal) {
                    restRow(heartRate: heartRate, goal: goal)
                    restRow(heartRate: heartRate, goal: nil)
                }
                if withBar, let range = content.restRange, !isLuminanceReduced {
                    ProgressView(timerInterval: range, countsDown: true) { EmptyView() } currentValueLabel: { EmptyView() }
                        .progressViewStyle(.linear)
                        .tint(content.trainingType.map { Color(watch: $0.hex.dark) })
                        .widgetAccentable()
                }
            }
        case .finished:
            WatchGlanceText.saveOnWatch.font(WatchMetrics.Glance.title).lineLimit(2)
        }
    }

    private func restRow(heartRate: Int?, goal: Int?) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: WatchMetrics.gapS) {
            RestCount(content: content).font(WatchMetrics.Glance.count)
            if let heartRate {
                Text(verbatim: "♥ \(heartRate)")
                    .font(WatchMetrics.Glance.line)
                    .foregroundStyle(Color(watch: WatchMetrics.pulse))
                    .fixedSize()
                if let goal { WatchGlanceText.downTo(goal).font(WatchMetrics.Glance.line).foregroundStyle(.secondary).fixedSize() }
            }
        }
    }

    @ViewBuilder private var bottom: some View {
        switch content.moment {
        case .today(let exercises):
            HStack(spacing: WatchMetrics.gapS) {
                WatchGlanceText.exercises(exercises).font(WatchMetrics.Glance.line).foregroundStyle(.secondary)
                Spacer(minLength: 0)
                startCapsule
            }
        case .upcoming(_, let exercises):
            WatchGlanceText.exercises(exercises).font(WatchMetrics.Glance.line).foregroundStyle(.secondary)
        case .paused:
            EmptyView()
        case .doneToday(let sets):
            WatchGlanceText.sets(sets).font(WatchMetrics.Glance.line).foregroundStyle(.secondary)
        case .noRoutine:
            WatchGlanceText.pickOnPhone.font(WatchMetrics.Glance.line).foregroundStyle(.secondary)
        case .working(_, _, _, let load):
            if let load { Text(load).font(WatchMetrics.Glance.line).foregroundStyle(.secondary) }
        case .resting(let next, let set, let count, _, _, _, _):
            WatchGlanceText.next(next, set, of: count).font(WatchMetrics.Glance.line).foregroundStyle(.secondary).lineLimit(1)
        case .finished:
            EmptyView()
        }
    }

    /// «Empezar»: en el color del tipo con letra casi negra; si el reloj tiñe la carátula o la muñeca está abajo, solo el
    /// contorno (un relleno teñido se comería la letra).
    @ViewBuilder private var startCapsule: some View {
        let filled = renderingMode == .fullColor && !isLuminanceReduced
        let accent = content.trainingType.map { Color(watch: $0.hex.dark) } ?? Color(watch: WatchMetrics.label)
        WatchGlanceText.start
            .font(WatchMetrics.Glance.action)
            .foregroundStyle(filled ? Color(watch: WatchMetrics.primaryButtonLabel) : accent)
            .padding(WatchMetrics.Glance.actionPadding)
            .background {
                if filled {
                    Capsule().fill(accent)
                } else {
                    Capsule().strokeBorder(accent, lineWidth: WatchMetrics.Glance.actionStroke)
                }
            }
            .widgetAccentable()
    }
}

/// El fondo de la tarjeta en el Smart Stack: negro con un brillo suave del color del tipo arriba. Con la muñeca abajo, solo
/// negro.
public struct WatchGlanceBackground: View {
    let type: TrainingType?
    @Environment(\.isLuminanceReduced) private var isLuminanceReduced

    public init(_ type: TrainingType?) { self.type = type }

    public var body: some View {
        ZStack {
            Color(watch: WatchMetrics.background)
            if let type, !isLuminanceReduced {
                LinearGradient(colors: [Color(watch: type.hex.dark.opacity(WatchMetrics.Glance.glowOpacity)),
                                        Color(watch: WatchMetrics.background.opacity(0))],
                               startPoint: .top, endPoint: UnitPoint(x: 0.5, y: WatchMetrics.Glance.glowEnd))
            }
        }
    }
}

// MARK: - La redonda

/// El aro de la sesión (o del día) con lo de ahora al centro: la serie («3/4»), la cuenta del descanso o las iniciales de
/// la rutina.
public struct WatchGlanceCircular: View {
    let content: WatchGlanceContent
    @Environment(\.isLuminanceReduced) private var isLuminanceReduced

    public init(_ content: WatchGlanceContent) { self.content = content }

    private var tint: Color { content.trainingType.map { Color(watch: $0.hex.dark) } ?? Color(watch: WatchMetrics.label) }

    public var body: some View {
        Group {
            if let range = content.restRange {
                // El aro del descanso se vacía solo, en vivo.
                ProgressView(timerInterval: range, countsDown: true) { EmptyView() } currentValueLabel: {
                    Text(timerInterval: range, countsDown: true).font(WatchMetrics.Glance.center)
                }
                .progressViewStyle(.circular)
            } else {
                Gauge(value: content.progress ?? 0) { EmptyView() } currentValueLabel: { center }
                    .gaugeStyle(.accessoryCircularCapacity)
            }
        }
        .tint(tint)
        .widgetAccentable()
        .opacity(isLuminanceReduced ? WatchMetrics.reducedOpacity : 1)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(WatchGlanceAccessibility.label(content))
    }

    @ViewBuilder private var center: some View {
        switch content.moment {
        case .working(_, let set, let count, _):
            Text(verbatim: "\(set)/\(count)").font(WatchMetrics.Glance.center)
        case .resting:
            RestCount(content: content).font(WatchMetrics.Glance.center)
        case .finished, .doneToday:
            Image(systemName: "checkmark").font(WatchMetrics.Glance.center)
        case .noRoutine:
            Image(systemName: "dumbbell.fill").font(WatchMetrics.Glance.center)
        case .paused:
            Image(systemName: "pause.fill").font(WatchMetrics.Glance.center)
        case .today, .upcoming:
            Text(verbatim: content.initials).font(WatchMetrics.Glance.center)
        }
    }
}

// MARK: - La de una línea (inline) y la esquina

/// Una línea: «Hoy: Empuje B», «Serie 3 de 4 · Press banca», «Descanso 1:12».
public struct WatchGlanceInline: View {
    let content: WatchGlanceContent
    public init(_ content: WatchGlanceContent) { self.content = content }

    public var body: some View {
        WatchGlanceLine(content: content).font(WatchMetrics.Glance.label)
    }
}

/// El texto de una línea, para la complicación inline y la curva de la esquina.
public struct WatchGlanceLine: View {
    let content: WatchGlanceContent
    public init(content: WatchGlanceContent) { self.content = content }

    public var body: some View {
        switch content.moment {
        case .today: WatchGlanceText.today(content.routine ?? "")
        case .upcoming: WatchGlanceText.upcoming(content.routine ?? "")
        case .paused: WatchGlanceText.pausedTop
        case .doneToday: WatchGlanceText.done(content.routine ?? "")
        case .noRoutine: Text(verbatim: "Curlift")
        case .working(_, let set, let count, _): WatchGlanceText.set(set, of: count)
        case .resting:
            if let range = content.restRange {
                WatchGlanceText.rest(Text(timerInterval: range, countsDown: true))
            } else if let range = content.restElapsed {
                WatchGlanceText.rest(Text(timerInterval: range, countsDown: false))
            }
        case .finished: WatchGlanceText.finishedTop
        }
    }
}

/// El centro de la esquina: la pesa (o el reloj del descanso), en el color del tipo. Lo curvo es `WatchGlanceLine`.
public struct WatchGlanceCorner: View {
    let content: WatchGlanceContent
    @Environment(\.isLuminanceReduced) private var isLuminanceReduced

    public init(_ content: WatchGlanceContent) { self.content = content }

    public var body: some View {
        Image(systemName: content.restRange != nil || content.restElapsed != nil ? "timer" : "dumbbell.fill")
            .font(WatchMetrics.Glance.center)
            .glanceAccent(content.trainingType)
            .widgetAccentable()
            .opacity(isLuminanceReduced ? WatchMetrics.reducedOpacity : 1)
            .accessibilityLabel(WatchGlanceAccessibility.label(content))
    }
}

/// Lo que lee VoiceOver en las piezas sin texto completo (la redonda y la esquina).
enum WatchGlanceAccessibility {
    static func label(_ content: WatchGlanceContent) -> Text {
        let table = WatchGlanceText.table
        switch content.moment {
        case .today: return WatchGlanceText.today(content.routine ?? "")
        case .upcoming: return WatchGlanceText.upcoming(content.routine ?? "")
        case .paused: return WatchGlanceText.pausedTop
        case .doneToday: return WatchGlanceText.done(content.routine ?? "")
        case .noRoutine: return WatchGlanceText.noRoutine
        case .working(let exercise, let set, let count, _):
            return Text("\(exercise), serie \(set) de \(count)", tableName: table, bundle: .module)
        case .resting(let next, let set, let count, _, _, _, _):
            return Text("Descanso. Sigue \(next), serie \(set) de \(count)", tableName: table, bundle: .module)
        case .finished: return WatchGlanceText.finishedTop
        }
    }
}

// MARK: - Muestras (galería, snapshots y vistas previas)

public enum WatchGlanceSamples {
    public static let start = Date(timeIntervalSinceReferenceDate: 816_000_000)

    public static let today = WatchGlanceContent(routine: "Empuje B", trainingType: .empuje, moment: .today(exercises: 5), progress: 0)
    public static let doneToday = WatchGlanceContent(routine: "Empuje B", trainingType: .empuje, moment: .doneToday(sets: 16),
                                                     progress: 1)
    public static let upcoming = WatchGlanceContent(routine: "Pierna A", trainingType: .pierna,
                                                    moment: .upcoming(day: "jueves", exercises: 6), progress: 0)
    public static let paused = WatchGlanceContent(routine: "Empuje B", trainingType: .empuje, moment: .paused(exercise: "Press banca"),
                                                  progress: 6.0 / 16)
    public static let noRoutine = WatchGlanceContent(routine: nil, trainingType: nil, moment: .noRoutine)
    public static let working = WatchGlanceContent(routine: "Empuje B", trainingType: .empuje,
                                                   moment: .working(exercise: "Press banca", set: 3, of: 4, load: "34 kg × 10"),
                                                   progress: 6.0 / 16)
    public static func resting(now: Date = start) -> WatchGlanceContent {
        WatchGlanceContent(routine: "Empuje B", trainingType: .empuje,
                           moment: .resting(next: "Press banca", set: 3, of: 4, since: now.addingTimeInterval(-48),
                                            until: now.addingTimeInterval(72)),
                           progress: 6.0 / 16)
    }
    public static func pulseRest(now: Date = start) -> WatchGlanceContent {
        WatchGlanceContent(routine: "Pierna A", trainingType: .pierna,
                           moment: .resting(next: "Sentadilla", set: 2, of: 5, since: now.addingTimeInterval(-94), until: nil,
                                            heartRate: 124, goal: 110),
                           progress: 3.0 / 18)
    }
    public static let finished = WatchGlanceContent(routine: "Tirón A", trainingType: .tiron, moment: .finished, progress: 1)

    public static func all(now: Date = start) -> [(String, WatchGlanceContent)] {
        [("hoy", today), ("hechaHoy", doneToday), ("sinRutina", noRoutine), ("enSerie", working),
         ("descanso", resting(now: now)), ("descansoPorPulso", pulseRest(now: now)), ("terminaste", finished),
         ("sigue", upcoming), ("enPausa", paused)]
    }
}

#Preview("Carátula · tarjeta") {
    ScrollView {
        VStack(spacing: WatchMetrics.gapM) {
            ForEach(WatchGlanceSamples.all(now: .now), id: \.0) { _, content in
                WatchGlanceRectangular(content)
                    .padding(WatchMetrics.gapM)
                    .frame(width: WatchMetrics.Glance.rectangular.width, height: WatchMetrics.Glance.rectangular.height)
                    .background(WatchGlanceBackground(content.trainingType))
            }
        }
    }
    .background(Color(watch: WatchMetrics.background))
}

#Preview("Carátula · redonda, esquina y línea") {
    VStack(spacing: WatchMetrics.gapM) {
        ForEach(WatchGlanceSamples.all(now: .now), id: \.0) { _, content in
            HStack(spacing: WatchMetrics.gapM) {
                WatchGlanceCircular(content)
                    .frame(width: WatchMetrics.Glance.circular.width, height: WatchMetrics.Glance.circular.height)
                WatchGlanceCorner(content)
                WatchGlanceInline(content)
            }
        }
    }
    .foregroundStyle(Color(watch: WatchMetrics.label))
    .background(Color(watch: WatchMetrics.background))
}
#endif

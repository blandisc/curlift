import SwiftUI
import SwiftData
import CenitCore
import CenitDesign

// Ajustes abre con tu próxima serie, armada con tus ajustes de verdad («Señálalo»): tocas la parte que te estorbó y su
// control se abre debajo.

/// Las partes de la serie que se cambian.
enum SettingsPart: String, CaseIterable, Hashable {
    case screen, alert, warmup, weight, rest

    /// `-cenitParte pantalla | aviso | calentamiento | peso` (capturas): la parte elegida al abrir.
    static var initial: SettingsPart {
        switch LaunchFlags.string("cenitParte") {
        case "pantalla": .screen
        case "aviso": .alert
        case "calentamiento": .warmup
        case "peso": .weight
        default: .rest
        }
    }
}

/// La próxima serie que te toca: la primera con peso de tu siguiente rutina, planeada como en la sesión.
struct NextSet: Equatable {
    var exercise: String
    var number: Int
    var total: Int
    /// En kilos.
    var weight: Double
    var reps: Int?
    var isBodyweight = false
    var sample: RestSample
    /// El nombre de la rutina; nil sin rutinas (se ve un ejemplo).
    var routine: String?

    /// Sin rutinas todavía: una serie de ejemplo, y se dice que lo es.
    static var example: NextSet {
        NextSet(exercise: String(localized: "Press banca"), number: 1, total: 3, weight: 60, reps: 8, sample: .work, routine: nil)
    }

    @MainActor
    static func load(in context: ModelContext, now: Date) -> NextSet {
        guard let routine = nextRoutine(in: context, now: now) else { return .example }
        let plan = Planner.plan(for: routine, history: TrainingHistory(context: context, before: now), now: now)
        return of(plan.exercises, info: plan.info, routine: routine.localizedName) ?? .example
    }

    /// La primera serie de trabajo con peso; si ninguna lo lleva, la primera de reps.
    static func of(_ exercises: [SessionExercise], info: [String: ExerciseInfo], routine: String?) -> NextSet? {
        func first(_ fits: (SetSpec) -> Bool) -> NextSet? {
            for exercise in exercises {
                let working = exercise.sets.filter { $0.kind.isWorking }
                guard let index = working.firstIndex(where: fits) else { continue }
                let spec = working[index]
                return NextSet(exercise: exercise.name, number: index + 1, total: working.count, weight: spec.weight, reps: spec.reps,
                               isBodyweight: info[exercise.exerciseID]?.isBodyweight ?? false, sample: .of(spec), routine: routine)
            }
            return nil
        }
        return first { !$0.kind.isTimed && $0.weight > 0 } ?? first { !$0.kind.isTimed }
    }

    /// La rutina de hoy o la del siguiente día que toca; sin días asignados, la primera que tengas.
    @MainActor
    private static func nextRoutine(in context: ModelContext, now: Date) -> Routine? {
        let routines = ((try? context.fetch(FetchDescriptor<Routine>(sortBy: [SortDescriptor(\.sortOrder)]))) ?? [])
            .filter { !($0.items ?? []).isEmpty }
        guard !routines.isEmpty else { return nil }
        let today = WeekPlan.calendar.startOfDay(for: now)
        for offset in 0...1 {
            let week = HoyData.load(in: context, now: now, weekOffset: offset, countsRecords: false)
            let day = week.days.first { $0.date >= today && ($0.kind == .today || $0.kind == .planned) && $0.routineKey != nil }
            if let key = day?.routineKey, let routine = routines.first(where: { $0.key == key }) { return routine }
        }
        return routines.first
    }
}

/// La tarjeta de la serie. Un solo marco señala la parte elegida y viaja a la que tocas.
struct SettingsNextSetCard: View {
    let next: NextSet
    let part: SettingsPart
    let example: RestExample
    let screenOn: Bool
    let alertText: String
    let warmupOn: Bool
    let unit: MassUnit
    let select: (SettingsPart) -> Void

    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(alignment: .leading, spacing: CenitSpacing.item) {
            pair {
                zone(.screen, Text("Pantalla")) { word(screenOn ? Text("Encendida") : Text("Se bloquea")).cenitSwap(screenOn, reduceMotion: reduceMotion) }
                zone(.alert, Text("Al terminar", comment: "Ajustes: qué te avisa al terminar el descanso")) { word(Text(alertText)).cenitSwap(alertText, reduceMotion: reduceMotion) }
            }
            CenitAdaptiveRow(alignment: .firstTextBaseline, spacing: CenitSpacing.item, stackedSpacing: CenitSpacing.line) {
                Text(next.exercise).cenitFont(.sectionTitle)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                Group {
                    if next.routine == nil { Text("Ejemplo") } else { Text("Serie \(next.number) de \(next.total)") }
                }
                .cenitText(.meta, numeric: true)
            }
            .padding(.horizontal, CenitSpacing.inline)
            .padding(.vertical, CenitSpacing.inline)
            pair {
                zone(.warmup, Text("Calentamiento")) { WarmupBars(isOn: warmupOn) }
                zone(.weight, Text("Peso")) { load }
            }
            zone(.rest, Text("Descanso")) { LiveRestDial(example: example) }
        }
        .padding(CenitSpacing.cardGap)
        .overlayPreferenceValue(PartFrames.self) { anchors in
            GeometryReader { proxy in
                if let anchor = anchors[part] {
                    let frame = proxy[anchor]
                    RoundedRectangle(cornerRadius: Self.zoneRadius + CenitStroke.now, style: .continuous)
                        .strokeBorder(CenitColor.label, lineWidth: CenitStroke.now)
                        .frame(width: frame.width + CenitStroke.now * 2, height: frame.height + CenitStroke.now * 2)
                        .offset(x: frame.minX - CenitStroke.now, y: frame.minY - CenitStroke.now)
                }
            }
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        }
        .cenitRaisedCard()
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text("Tu próxima serie"))
    }

    /// Concéntrico con la tarjeta: su radio menos el relleno.
    static let zoneRadius: CGFloat = 12

    /// Dos partes lado a lado; con letra de accesibilidad, una debajo de la otra.
    private func pair<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: CenitSpacing.item))
            : AnyLayout(EqualRow(spacing: CenitSpacing.item))
        return layout { content() }
    }

    private func zone<Content: View>(_ zone: SettingsPart, _ title: Text, @ViewBuilder _ content: () -> Content) -> some View {
        Button { select(zone) } label: {
            VStack(alignment: .leading, spacing: CenitSpacing.line) {
                title.cenitText(.meta)
                content()
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .padding(CenitSpacing.group)
            .background(CenitFill(), in: RoundedRectangle(cornerRadius: Self.zoneRadius, style: .continuous))
            .contentShape(Rectangle())
        }
        .buttonStyle(.cenitPress)
        .anchorPreference(key: PartFrames.self, value: .bounds) { [zone: $0] }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(title)
        .accessibilityValue(Text(value(of: zone)))
        .accessibilityAddTraits(part == zone ? [.isButton, .isSelected] : .isButton)
        .accessibilityHint(Text("Su control se abre debajo"))
        .accessibilityIdentifier("ajustes.parte.\(zone.rawValue)")
    }

    private func value(of zone: SettingsPart) -> String {
        switch zone {
        case .screen: screenOn ? String(localized: "Encendida") : String(localized: "Se bloquea")
        case .alert: alertText
        case .warmup: SettingsText.yesNo(warmupOn)
        case .weight: loadText
        case .rest: SettingsText.rest(example.setting)
        }
    }

    private func word(_ text: Text) -> some View {
        text.cenitFont(.chip).foregroundStyle(CenitColor.label)
            .fixedSize(horizontal: false, vertical: true)
    }

    private var loadText: String {
        let mass = MassText.load(next.weight, bodyweight: next.isBodyweight, unit: unit)
        guard let reps = next.reps else { return mass ?? unitName }
        return mass.map { "\($0) × \(reps)" } ?? String(localized: "\(reps) reps")
    }

    private var unitName: String { unit == .kilograms ? String(localized: "Kilos") : String(localized: "Libras") }

    /// "100 kg × 5": el número grande y la unidad con las reps chicas.
    @ViewBuilder
    private var load: some View {
        if next.weight > 0 {
            let number = MassText.number(next.weight, unit: unit, sign: next.isBodyweight)
            let tail = " \(MassText.symbol(unit))\(next.reps.map { " × \($0)" } ?? "")"
            (Text(verbatim: number).font(CenitTextStyle.dataNumber.font)
                + Text(verbatim: tail).font(CenitTextStyle.rowNumber.font).foregroundStyle(CenitColor.secondaryLabel))
                .lineLimit(1).minimumScaleFactor(CenitShrink.number)
                .cenitSwap(unit, reduceMotion: reduceMotion)
        } else {
            word(Text(loadText))
        }
    }
}

/// Dónde está cada parte, para el marco.
private struct PartFrames: PreferenceKey {
    static let defaultValue: [SettingsPart: Anchor<CGRect>] = [:]
    static func reduce(value: inout [SettingsPart: Anchor<CGRect>], nextValue: () -> [SettingsPart: Anchor<CGRect>]) {
        value.merge(nextValue()) { $1 }
    }
}

/// Dos columnas iguales, también de alto.
struct EqualRow: Layout {
    var spacing: CGFloat

    private func width(_ proposal: ProposedViewSize, count: Int) -> CGFloat? {
        guard count > 0, let width = proposal.width, width.isFinite else { return nil }
        return max((width - spacing * CGFloat(count - 1)) / CGFloat(count), 0)
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let column = width(proposal, count: subviews.count)
        let sizes = subviews.map { $0.sizeThatFits(ProposedViewSize(width: column, height: nil)) }
        let full = proposal.width.flatMap { $0.isFinite ? $0 : nil } ?? sizes.map(\.width).reduce(0, +) + spacing * CGFloat(max(subviews.count - 1, 0))
        return CGSize(width: full, height: sizes.map(\.height).max() ?? 0)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let column = width(ProposedViewSize(bounds.size), count: subviews.count) ?? 0
        for (i, view) in subviews.enumerated() {
            view.place(at: CGPoint(x: bounds.minX + (column + spacing) * CGFloat(i), y: bounds.minY),
                       proposal: ProposedViewSize(width: column, height: bounds.height))
        }
    }
}

/// Las tres series de calentamiento (40, 60 y 80 %): apagadas, se aplastan en su lugar.
struct WarmupBars: View {
    let isOn: Bool
    static let steps = [40, 60, 80]
    private static let height: CGFloat = 28
    private static let rowHeight: CGFloat = 34
    private static let width: CGFloat = 22
    private static let radius: CGFloat = 4
    private static let flat: CGFloat = 0.12
    /// La fila mide lo que el número de al lado aunque crezca la letra.
    @ScaledMetric(relativeTo: .title) private var scale: CGFloat = 1

    var body: some View {
        HStack(alignment: .bottom, spacing: CenitSpacing.inline) {
            ForEach(Self.steps, id: \.self) { step in
                RoundedRectangle(cornerRadius: Self.radius, style: .continuous)
                    .fill(CenitColor.Intensity.color(3))
                    .frame(width: Self.width * scale, height: Self.height * scale * CGFloat(step) / 80)
                    .scaleEffect(y: isOn ? 1 : Self.flat, anchor: .bottom)
                    .opacity(isOn ? 1 : CenitAlpha.half)
            }
        }
        .frame(height: Self.rowHeight * scale, alignment: .bottom)
        .accessibilityHidden(true)
    }
}

/// El dibujo del descanso: solo él (y las condiciones) se rehacen en cada cuadro del ejemplo.
struct LiveRestDial: View {
    let example: RestExample
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let reading = example.reading
        RestDial(figure: example.mode.figure, progress: reading.progress, number: reading.number, caption: reading.caption,
                 isReady: example.isReady, marks: marks)
        .cenitShake(trigger: example.shakes, reduceMotion: reduceMotion)
    }

    private var marks: RestDial.Marks? {
        guard example.mode == .pulse else { return nil }
        let goal = RestReading.goal(of: example.setting)
        let minimum = SettingsText.clock(RestReading.minimum)
        let text = if case .heartRateZone(let zone) = example.setting { "Z\(zone)" } else { goal.formatted() }
        return .init(goal: Double(goal), goalText: text, minimumSeconds: Double(RestReading.minimum),
                     minimumText: String(localized: "mín. \(minimum)", comment: "Ajustes, descanso por pulso: el tiempo mínimo"))
    }
}

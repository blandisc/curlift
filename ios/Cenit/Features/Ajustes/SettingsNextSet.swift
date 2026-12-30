import SwiftUI
import SwiftData
import CenitCore
import CenitDesign

/// La próxima serie que te toca: la primera con peso de tu siguiente rutina, planeada como en la sesión.
struct NextSet: Equatable {
    var exercise: String
    var number: Int
    var total: Int
    /// En kilos.
    var weight: Double
    var reps: Int?
    var seconds: Int? = nil
    var isWarmup = false
    var isBodyweight = false
    var sample: RestSample
    /// El nombre de la rutina; nil sin rutinas (se ve un ejemplo).
    var routine: String?

    struct Key: Equatable {
        let day: Date
        let revision: Int
    }

    struct Cache {
        private var stored: (key: Key, value: NextSet)?

        mutating func value(for key: Key?, load: () -> NextSet) -> NextSet? {
            guard let key else { return nil }
            if let stored, stored.key == key { return stored.value }
            let value = load()
            stored = (key, value)
            return value
        }
    }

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

    /// La ficha solo promete una serie cuando hay una pendiente en la sesión abierta.
    @MainActor
    static func live(_ model: SessionModel?) -> NextSet? {
        guard let model, !model.isFinished, let ref = model.current,
              let exercise = model.currentExercise, let spec = model.currentSpec,
              let position = model.session.number(of: ref) else { return nil }
        let entry = model.pendingEntry(spec)
        return NextSet(exercise: exercise.name, number: position.number, total: position.count,
                       weight: entry.weight, reps: entry.seconds == nil ? entry.reps : nil,
                       seconds: entry.seconds, isWarmup: position.isWarmup,
                       isBodyweight: model.info[exercise.exerciseID]?.isBodyweight ?? false,
                       sample: .of(spec), routine: model.session.routineName)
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

/// La misma serie que alimenta el ejemplo, con su carga en la unidad elegida.
struct NextSetSummary: View {
    let next: NextSet
    let unit: MassUnit
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        CenitAdaptiveRow(spacing: CenitSpacing.item) {
            VStack(alignment: .leading, spacing: CenitSpacing.inline) {
                Group {
                    if next.isWarmup { Text("Calentamiento \(next.number) de \(next.total)") }
                    else { Text("Serie \(next.number) de \(next.total)") }
                }.cenitText(.meta)
                Text(next.exercise).cenitFont(.supporting).fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            load
        }
    }

    private var loadText: String {
        if let seconds = next.seconds { return SessionText.seconds(seconds) }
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
            let duration = next.seconds.map { " · " + SessionText.seconds($0) }
            let tail = " \(MassText.symbol(unit))" + (duration ?? next.reps.map { " × \($0)" } ?? "")
            let amount = Text(verbatim: number).font(CenitTextStyle.dataNumber.font)
            let details = Text(verbatim: tail).font(CenitTextStyle.rowNumber.font).foregroundStyle(CenitColor.secondaryLabel)
            ViewThatFits(in: .horizontal) {
                Text("\(amount)\(details)").fixedSize()
                VStack(alignment: .leading, spacing: CenitSpacing.line) {
                    amount.lineLimit(1).minimumScaleFactor(CenitShrink.number)
                    Text(verbatim: String(tail.dropFirst())).cenitText(.rowNumber)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .cenitSwap(unit, reduceMotion: reduceMotion)
        } else {
            Text(loadText).cenitFont(.chip)
        }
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
    private static let width: CGFloat = 16
    private static let radius: CGFloat = 4
    private static let flat: CGFloat = 0.12
    var body: some View {
        HStack(alignment: .bottom, spacing: CenitSpacing.inline) {
            ForEach(Self.steps, id: \.self) { step in
                RoundedRectangle(cornerRadius: Self.radius, style: .continuous)
                    .fill(CenitColor.Intensity.color(3))
                    .frame(height: MosaicMetrics.art * CGFloat(step) / 80)
                    .frame(maxWidth: Self.width)
                    .scaleEffect(y: isOn ? 1 : Self.flat, anchor: .bottom)
                    .opacity(isOn ? 1 : CenitAlpha.half)
            }
        }
        .accessibilityHidden(true)
    }
}

/// El dibujo del descanso: solo él (y las condiciones) se rehacen en cada cuadro del ejemplo.
struct LiveRestDial: View {
    let example: RestExample
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let reading = example.reading
        var dial = RestDial(figure: example.mode.figure, progress: reading.progress, number: reading.number, caption: reading.caption,
                 isReady: example.isReady, marks: marks)
        dial.compact = true
        return dial.cenitShake(trigger: example.shakes, reduceMotion: reduceMotion)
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

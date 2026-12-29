import SwiftUI
import SwiftData
import CenitCore
import CenitDesign

/// La única tarjeta con un consejo en Hoy. Nunca hay dos: domingo y lunes, «Tu semana» (RS); los demás días, la semana
/// ligera que corre o la que conviene (SL).
@MainActor
enum HoyNudge {
    case week(HoyWeekReview)
    case light(LightSuggestion)
    case lightActive(LightActive)

    struct LightActive: Equatable {
        var key: String
        var name: String
        var lastDay: Date
        /// Ya entrenaste ese ejercicio en su semana ligera.
        var trained: Bool
    }

    static func current(now: Date, routines: [Routine], workouts: [Workout], goals: TrainingWeekData.GoalValues, hasProgram: Bool,
                        plannedToday: Bool = false, reachable: String? = nil, dismissed: Set<String>, lightWeeks: [LightWeek] = LightWeek.stored()) -> HoyNudge? {
        #if DEBUG
        // `-cenitConsejo ligera` (capturas): la semana de demostración no tiene nada estancado.
        if UserDefaults.standard.string(forKey: "cenitConsejo") == "ligera", lightWeeks.isEmpty {
            return .light(LightSuggestion(key: "bench-press", name: String(localized: "Press banca"), sessions: 4, lastImprovement: now, from: 80, to: 72.5, sets: 3,
                                          isPair: false, isBodyweight: false))
        }
        #endif
        let finished = workouts.filter { $0.endedAt != nil && $0.startedAt <= now }
        guard !finished.isEmpty else { return nil }
        let suggestion = hasProgram ? nil : LightSuggestion.pick(now: now, routines: routines, finished: finished, lightWeeks: lightWeeks, reachable: reachable)
        var active: LightActive?
        if !hasProgram, let running = lightWeeks.last(where: { $0.contains(now) }),
           let exercise = routines.lazy.flatMap(\.sortedItems).compactMap(\.exercise).first(where: { $0.key == running.exerciseKey }) {
            let trained = finished.contains { $0.startedAt >= running.start && $0.sortedSets.contains { $0.exercise?.key == running.exerciseKey } }
            active = LightActive(key: running.exerciseKey, name: exercise.localizedName, lastDay: running.end.addingTimeInterval(-1), trained: trained)
        }
        if let review = HoyWeekReview(now: now, routines: routines, finished: finished, goals: goals, light: suggestion, active: active,
                                     plannedToday: plannedToday),
           !dismissed.contains(review.id) {
            return .week(review)
        }
        if let active { return .lightActive(active) }
        guard let suggestion, !dismissed.contains(suggestion.id) else { return nil }
        return .light(suggestion)
    }
}

/// SL: el ejercicio de tus rutinas que más lleva sin subir, y en qué queda su semana ligera.
struct LightSuggestion: Equatable, Identifiable {
    var key: String
    var name: String
    var sessions: Int
    var lastImprovement: Date
    var from: Double
    var to: Double
    /// Series de trabajo de tu rutina.
    var sets: Int
    var isPair: Bool
    var isBodyweight: Bool

    /// Descartada una vez, no regresa por el mismo estancamiento.
    var id: String { "ligera|\(key)|\(Int(lastImprovement.timeIntervalSince1970))" }

    @MainActor
    static func pick(now: Date, routines: [Routine], finished: [Workout], lightWeeks: [LightWeek],
                     reachable: String? = nil) -> LightSuggestion? {
        guard !lightWeeks.contains(where: { $0.contains(now) }) else { return nil }
        let index = ExerciseHistoryIndex(workouts: finished)
        let history = TrainingHistory(workouts: finished)
        var seen: Set<String> = []
        var best: LightSuggestion?
        for item in routines.flatMap(\.sortedItems) {
            // El que hoy puede romper récord no se aligera: serían dos consejos contrarios en la misma pantalla.
            // Con porcentaje del Training Max la descarga ya viene en su tabla; con «Tú decides», decides tú.
            guard let exercise = item.exercise, exercise.key != reachable, !item.isManualProgression, seen.insert(exercise.key).inserted, exercise.measure == .weightAndReps else { continue }
            if case .percentOfTrainingMax = item.progression ?? exercise.progression { continue }
            guard let stalled = StagnationRule.current(index.logs(exercise.key), of: exercise.key, now: now, lightWeeks: lightWeeks),
                  let last = history.outcomes(of: exercise.key).last, last.targetWeight > 0 else { continue }
            let to = LightWeek.weight(from: last.targetWeight, equipment: exercise.loadKind.equipment)
            let sets = item.specs.count { $0.kind.isWorking }
            // Con una sola serie y sin peso que bajar no cambiaría nada: no hay consejo que dar.
            guard to < last.targetWeight || sets > 1 else { continue }
            let one = LightSuggestion(key: exercise.key, name: exercise.localizedName, sessions: stalled.sessions,
                                      lastImprovement: stalled.lastImprovement, from: last.targetWeight, to: to, sets: sets,
                                      isPair: PairedDumbbells.isPair(exercise),
                                      isBodyweight: exercise.isBodyweight)
            if best.map({ one.sessions > $0.sessions }) ?? true { best = one }
        }
        return best
    }

    @MainActor
    func mass(_ weight: Double) -> String {
        // El número y su unidad no se parten en dos renglones.
        (isPair ? SessionText.pairMass(weight) : SessionText.mass(weight, bodyweight: isBodyweight)).replacing(" ", with: "\u{00A0}")
    }

    /// Hasta aquí se cuentan sesiones; más allá, el mes desde el que no sube: «79 sesiones» no dice nada.
    static let countedSessions = 12

    func since(now: Date) -> String {
        guard sessions > Self.countedSessions else { return String(localized: "\(sessions) sesiones sin subir") }
        let sameYear = Calendar.current.isDate(lastImprovement, equalTo: now, toGranularity: .year)
        let month = lastImprovement.formatted(sameYear ? .dateTime.month(.wide) : .dateTime.month(.wide).year())
        return String(localized: "Sin subir desde \(month)", comment: "Consejo de semana ligera: el mes de la última mejora")
    }

    /// Un paso del plan: hoy, la semana ligera y al volver.
    struct Step: Hashable {
        var when: String
        /// El peso; si no baja (con tu peso), las series.
        var value: String
        var sets: String?
        var light = false
    }

    @MainActor
    var steps: [Step] {
        let fewer = max(1, sets - 1)
        func step(_ when: String, _ weight: Double, _ count: Int, light: Bool = false) -> Step {
            let series = count == 1 ? String(localized: "1 serie") : String(localized: "\(count) series")
            return to < from ? Step(when: when, value: mass(weight), sets: series, light: light) : Step(when: when, value: series, light: light)
        }
        return [step(String(localized: "Ahora"), from, sets),
                step(String(localized: "7 días"), to, fewer, light: true),
                step(String(localized: "Después"), from, sets)]
    }
}

extension StagnationRule {
    /// Como `current`, sin lo de una semana ligera ni lo de antes de ella: después se empieza a contar otra vez.
    static func current(_ logs: [ExerciseSessionLog], of key: String, now: Date, lightWeeks: [LightWeek] = LightWeek.stored()) -> Stagnation? {
        let mine = lightWeeks.filter { $0.exerciseKey == key }
        guard !mine.contains(where: { $0.contains(now) }) else { return nil }
        let since = mine.map(\.end).max()
        return current(logs.filter { log in since.map { log.date >= $0 } ?? true }, now: now)
    }
}

/// RS: la semana que acaba (domingo) o la que acabó (lunes): qué hiciste, qué subió y una sola sugerencia.
struct HoyWeekReview: Identifiable {
    struct Rise: Hashable {
        var name: String
        var value: String
    }

    struct Short: Hashable {
        var region: MuscleRegion
        var done: Double
        var goal: Int
    }

    /// Los siete días: el tipo de lo que hiciste, o nada.
    struct Day: Hashable {
        var initial: String
        var type: TrainingType?
    }

    let id: String
    let range: String
    let days: [Day]
    let workouts: Int
    let records: Int
    let rises: [Rise]
    let light: LightSuggestion?
    /// La semana ligera ya aceptada: ocupa el lugar de la sugerencia.
    let active: HoyNudge.LightActive?
    let short: Short?

    static let maxRises = 2

    @MainActor
    init?(now: Date, routines: [Routine], finished: [Workout], goals: TrainingWeekData.GoalValues, light: LightSuggestion?, active: HoyNudge.LightActive? = nil,
          plannedToday: Bool = false) {
        let calendar = WeekPlan.calendar
        let weekday = WeekPlan.mondayBasedWeekday(now)
        let reference: Date
        switch weekday {
        case 7: reference = now
        case 1: reference = calendar.startOfDay(for: now).addingTimeInterval(-1)
        default: return nil
        }
        let week = WeekPlan.week(containing: reference)
        guard let start = week.first.map({ calendar.startOfDay(for: $0) }), let end = week.last else { return nil }
        let mine = finished.filter { $0.startedAt >= start && $0.startedAt <= reference }
        guard !mine.isEmpty else { return nil }
        // El domingo con algo por hacer hoy: la semana todavía no acaba.
        let doneToday = mine.contains { calendar.isDate($0.startedAt, inSameDayAs: now) }
        if weekday == 7, !doneToday, plannedToday { return nil }

        id = "semana|\(Int(start.timeIntervalSince1970))"
        range = (start..<end).formatted(.interval.day().month(.abbreviated))
        days = week.map { date in
            Day(initial: HoyData.dayInitial(date), type: mine.last { calendar.isDate($0.startedAt, inSameDayAs: date) }?.trainingType)
        }
        workouts = mine.count
        let timeline = WorkoutDigest.timeline(of: finished.filter { $0.startedAt <= reference })
        let highlights = timeline.highlights(since: start)
        records = highlights.count
        let exercises = Dictionary(mine.flatMap(\.sortedSets).compactMap(\.exercise).map { ($0.key, $0) }, uniquingKeysWith: { a, _ in a })
        var names: Set<String> = []
        rises = highlights.filter { names.insert($0.exerciseID).inserted }.prefix(Self.maxRises).compactMap { highlight in
            guard let exercise = exercises[highlight.exerciseID] else { return nil }
            let pair = PairedDumbbells.isPair(exercise), weight = highlight.performance.weight
            return Rise(name: exercise.localizedName,
                        value: SessionText.load(weight: weight, reps: highlight.performance.reps, pair: pair, bodyweight: exercise.isBodyweight))
        }
        self.light = light
        self.active = active
        // Solo lo que tus rutinas entrenan: no se reclama un músculo que decidiste no incluir.
        let trained = Set(routines.flatMap(\.sortedItems).compactMap { $0.exercise?.muscle.region })
        // Lo hecho, con la misma cuenta de la ficha Series.
        let series = TrainingWeekData(now: reference, routines: routines, workouts: finished, goals: goals).series(light: [])
        short = series.rows.filter { trained.contains($0.region) && $0.done < Double(series.goal) }
            .min { $0.done < $1.done }
            .map { Short(region: $0.region, done: $0.done, goal: series.goal) }
    }

    var headline: String {
        let sessions = String(localized: "\(workouts) entrenamientos", comment: "Tu semana: 4 entrenamientos")
        guard records > 0 else { return sessions }
        return sessions + " · " + (records == 1 ? String(localized: "1 récord") : String(localized: "\(records) récords"))
    }
}

/// La tarjeta. Descartarla es para siempre (esa semana o ese estancamiento).
struct HoyNudgeCard: View {
    let nudge: HoyNudge
    let now: Date
    var onLight: (String) -> Void
    var onCancelLight: (HoyNudge.LightActive) -> Void
    var onDismiss: (String) -> Void
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        VStack(alignment: .leading, spacing: CenitSpacing.group) {
            switch nudge {
            case .week(let review): week(review)
            case .light(let suggestion):
                light(suggestion) { onDismiss(suggestion.id) }
            case .lightActive(let active): running(active)
            }
        }
        .padding(CenitSpacing.cardPadding)
        .frame(maxWidth: .infinity, alignment: .leading)
        .cenitRaisedCard()
        .accessibilityElement(children: .contain)
    }

    private func header(_ title: String, detail: String? = nil, id: String) -> some View {
        HStack(alignment: .top, spacing: CenitSpacing.item) {
            VStack(alignment: .leading, spacing: CenitSpacing.inline) {
                Text(verbatim: title).cenitText(.cardTitle).accessibilityAddTraits(.isHeader)
                if let detail { Text(verbatim: detail).cenitText(.meta) }
            }
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            RoundIconButton(Text("Descartar sugerencia"), systemImage: CenitSymbol.close) { onDismiss(id) }
        }
    }

    // MARK: Semana ligera

    @ViewBuilder
    private func light(_ suggestion: LightSuggestion, dismiss: (() -> Void)? = nil) -> some View {
        HStack(alignment: .center, spacing: CenitSpacing.group) {
            if !typeSize.isAccessibilitySize { ExerciseFigureBadge(key: suggestion.key) }
            VStack(alignment: .leading, spacing: CenitSpacing.inline) {
                Text(verbatim: suggestion.name).cenitText(.cardTitle).accessibilityAddTraits(.isHeader)
                Text(verbatim: suggestion.since(now: now)).cenitText(.meta)
            }
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            if let dismiss {
                RoundIconButton(Text("Descartar sugerencia"), systemImage: CenitSymbol.close, action: dismiss)
            }
        }
        LightWeekPath(steps: suggestion.steps)
        Text("Baja una semana para volver a subir.").cenitText(.supporting)
            .fixedSize(horizontal: false, vertical: true)
        CapsuleButton(.secondary, fullWidth: true) { onLight(suggestion.key) } label: { Text("Empezar semana ligera") }
            .accessibilityLabel(Text("Empezar la semana ligera de \(suggestion.name)"))
    }

    private func running(_ active: HoyNudge.LightActive) -> some View {
        let row = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: CenitSpacing.item))
            : AnyLayout(HStackLayout(spacing: CenitSpacing.group))
        return row {
            if !typeSize.isAccessibilitySize { ExerciseFigureBadge(key: active.key) }
            VStack(alignment: .leading, spacing: CenitSpacing.inline) {
                Text(verbatim: active.name).cenitText(.cardTitle)
                Text("Semana ligera hasta el \(active.lastDay.formatted(.dateTime.weekday(.wide).day()))").cenitText(.meta)
            }
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .combine)
            runningButton(active)
        }
    }

    private func runningButton(_ active: HoyNudge.LightActive) -> some View {
        CapsuleButton(.secondary, size: .compact) { onCancelLight(active) } label: { Text("Quitar") }
            .accessibilityLabel(Text("Quitar la semana ligera de \(active.name)"))
    }

    // MARK: Tu semana

    /// Alto de cada tramo de la meta del músculo.
    private static let segmentHeight: CGFloat = 4
    @ScaledMetric(relativeTo: .caption) private var dot: CGFloat = 10

    @ViewBuilder
    private func week(_ review: HoyWeekReview) -> some View {
        header(String(localized: "Tu semana"), detail: review.range, id: review.id)
        HStack(spacing: 0) {
            ForEach(Array(review.days.enumerated()), id: \.offset) { _, day in
                VStack(spacing: CenitSpacing.line) {
                    if let type = day.type { TypeDot(type, filled: true, diameter: dot) } else {
                        Circle().fill(CenitColor.fill).frame(width: dot, height: dot)
                    }
                    Text(verbatim: day.initial).cenitText(.chartLabel)
                }
                .frame(maxWidth: .infinity)
            }
        }
        .accessibilityHidden(true)
        VStack(alignment: .leading, spacing: CenitSpacing.line) {
            Text(verbatim: review.headline).cenitFont(.rowTitle, numeric: true)
            ForEach(review.rises, id: \.self) { rise in
                HStack(alignment: .firstTextBaseline, spacing: CenitSpacing.item) {
                    Text(verbatim: rise.name).cenitText(.supporting)
                    Spacer(minLength: 0)
                    Text(verbatim: rise.value).cenitFont(.supporting, weight: .semibold, numeric: true)
                        .foregroundStyle(CenitColor.Progress.strong.color)
                }
                .accessibilityElement(children: .combine)
            }
        }
        Divider()
        // Una sola sugerencia: primero lo estancado, luego el músculo que más faltó.
        if let active = review.active {
            running(active)
        } else if let suggestion = review.light {
            light(suggestion)
        } else if let short = review.short {
            VStack(alignment: .leading, spacing: CenitSpacing.item) {
                Text("\(short.region.localizedName): \(HoySeries.exact(short.done)) de \(short.goal) series").cenitFont(.rowTitle, numeric: true)
                HStack(spacing: CenitSpacing.inline) {
                    ForEach(0..<short.goal, id: \.self) { index in
                        // La que ayudó llena la mitad de su tramo.
                        CenitColor.Chart.track.color
                            .overlay { CenitColor.Progress.due.color.scaleEffect(x: min(1, max(0, short.done - Double(index))), anchor: .leading) }
                            .frame(height: Self.segmentHeight)
                            .cenitClip(Capsule())
                    }
                }
                .accessibilityHidden(true)
            }
        } else {
            Text("Todos tus músculos llegaron a su meta.").cenitText(.supporting)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

/// La semana ligera dibujada: bajas, y vuelves a donde estabas. Tres puntos sobre una línea que se hunde en medio, cada
/// uno con su peso y sus series.
struct LightWeekPath: View {
    let steps: [LightSuggestion.Step]
    @Environment(\.dynamicTypeSize) private var typeSize
    @ScaledMetric(relativeTo: .caption) private var dot: CGFloat = 10
    /// Cuánto se hunde la línea en la semana ligera.
    private static let dip: CGFloat = 18

    var body: some View {
        Group {
            if typeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: CenitSpacing.item) {
                    ForEach(steps, id: \.when) { label($0, alignment: .leading) }
                }
            } else {
                VStack(spacing: CenitSpacing.item) {
                    line
                    HStack(alignment: .top, spacing: CenitSpacing.item) {
                        ForEach(Array(steps.enumerated()), id: \.offset) { index, step in
                            let edge: HorizontalAlignment = index == 0 ? .leading : index == steps.count - 1 ? .trailing : .center
                            label(step, alignment: edge)
                                .frame(maxWidth: .infinity, alignment: Alignment(horizontal: edge, vertical: .top))
                        }
                    }
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: steps.map { [$0.when, $0.value, $0.sets].compactMap(\.self).joined(separator: ", ") }.joined(separator: ". ")))
    }

    private func label(_ step: LightSuggestion.Step, alignment: HorizontalAlignment) -> some View {
        VStack(alignment: alignment, spacing: CenitSpacing.inline) {
            Text(verbatim: step.when).cenitText(.meta)
            Text(verbatim: step.value).cenitFont(.rowNumber, numeric: true)
                .foregroundStyle(step.light ? CenitColor.Progress.strong.color : CenitColor.label)
            if let sets = step.sets { Text(verbatim: sets).cenitText(.meta) }
        }
    }

    private var line: some View {
        GeometryReader { proxy in
            let points = [CGPoint(x: dot / 2, y: dot / 2), CGPoint(x: proxy.size.width / 2, y: dot / 2 + Self.dip),
                          CGPoint(x: proxy.size.width - dot / 2, y: dot / 2)]
            Path { path in
                // De orilla a orilla de los puntos: son translúcidos y la línea se vería dentro.
                let ends = [CGPoint(x: dot, y: dot / 2), points[1], CGPoint(x: proxy.size.width - dot, y: dot / 2)]
                path.move(to: ends[0])
                for (from, to) in zip(ends, ends.dropFirst()) {
                    let middle = (from.x + to.x) / 2
                    path.addCurve(to: to, control1: CGPoint(x: middle, y: from.y), control2: CGPoint(x: middle, y: to.y))
                }
            }
            .stroke(LinearGradient(colors: [CenitColor.tertiaryLabel, CenitColor.Progress.strong.color, CenitColor.tertiaryLabel],
                                   startPoint: .leading, endPoint: .trailing),
                    style: StrokeStyle(lineWidth: CenitStroke.now))
            ForEach(Array(zip(steps, points).enumerated()), id: \.offset) { _, pair in
                Circle().fill(pair.0.light ? CenitColor.Progress.strong.color : CenitColor.secondaryLabel)
                    .frame(width: dot, height: dot)
                    .position(pair.1)
            }
        }
        .frame(height: dot + Self.dip)
    }
}

// MARK: - Lo que se lee en su hoja

extension LightSuggestion {
    @MainActor
    func plan(now: Date, weeks: [HoyData]) -> HoyLightPlan {
        HoyLightPlan(name: name, key: key, sets: sets, from: to < from ? mass(from) : nil, to: to < from ? mass(to) : nil,
                     start: now, now: now, weeks: weeks)
    }
}

extension HoyNudge.LightActive {
    @MainActor
    func plan(now: Date, weeks: [HoyData], routines: [Routine]) -> HoyLightPlan {
        let item = routines.lazy.flatMap(\.sortedItems).first { $0.exercise?.key == key }
        let start = WeekPlan.calendar.date(byAdding: .day, value: 1 - LightWeek.days, to: lastDay) ?? now
        return HoyLightPlan(name: name, key: key, sets: item?.specs.count { $0.kind.isWorking } ?? 1, start: start, now: now, weeks: weeks)
    }
}

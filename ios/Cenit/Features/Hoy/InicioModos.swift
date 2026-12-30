import SwiftUI
import SwiftData
import CenitCore
import CenitDesign

// Los dos modos del Inicio. Aquí está lo que dicen y dónde va cada tarjeta. Solo hechos: nada juzga cómo vas.

// MARK: - Un día

/// Un día del Inicio: lo que hiciste, lo que toca o el entrenamiento que llevas abierto.
struct HoyPatchDay: Identifiable, Equatable {
    enum State: Equatable {
        case none, done, planned
        /// Abierto, con lo que llevas hecho de 0 a 1.
        case open(CGFloat)
    }

    var id: Date { date }
    var date: Date
    var state: State = .none
    var type: TrainingType?
    var cover: String?
    var name = ""
    var isToday = false
    var hasRecord = false

    var isEmpty: Bool { state == .none }
    /// Todavía no está completo.
    var isAhead: Bool { if case .done = state { false } else { !isEmpty } }

    /// Lo hecho del día: todo, nada o la parte que llevas.
    var share: CGFloat {
        switch state {
        case .done: 1
        case .open(let share): share
        case .none, .planned: 0
        }
    }

    /// «Lunes 7 de dic: Pierna, con récord».
    @MainActor
    var spoken: String {
        let day = isToday ? String(localized: "Hoy") : HoyDaySheet.title(date)
        switch state {
        case .none: return String(localized: "\(day), descanso", comment: "Historial en VoiceOver: un día sin entrenar")
        case .done where hasRecord: return String(localized: "\(day): \(name), con récord", comment: "Inicio: un día del historial en que rompiste un récord")
        case .done: return "\(day): \(name)"
        case .planned: return String(localized: "\(day): toca \(name)", comment: "Inicio: un día de la semana que falta por hacer, Jueves 24 dic: toca Empuje B")
        case .open: return String(localized: "\(day): \(name), a medias", comment: "Inicio: el entrenamiento que dejaste abierto")
        }
    }
}

// MARK: - Tus marcas

/// Un ejercicio y tu serie más pesada de cada vez que lo hiciste, con los récords que rompiste.
struct HoyLiftMark: Identifiable, Equatable {
    struct Point: Equatable {
        var date: Date
        var value: Double
        /// «100 kg · 6 reps».
        var said: String
        var workoutID: PersistentIdentifier?
        /// Lo que subió ese récord, «+2.5» o «+1 rep». Vacío si no se dice en kilos ni en repeticiones; nil si no hubo récord.
        var leap: String?
        var isRecord: Bool { leap != nil }
    }

    var id: String
    var name: String
    var short: String
    var type: TrainingType
    /// De la más vieja a la más nueva; siempre hay al menos una.
    var points: [Point]
    /// Con tu peso y sin lastre se cuentan las repeticiones.
    var countsReps = false
    /// Dominadas y fondos: el número es el lastre.
    var isAdded = false
    /// El récord a tu alcance hoy.
    var possible: Double?
    /// También lo hiciste antes de estos tres meses.
    var hasOlder = false

    /// Con un solo día no hay contra qué comparar: ni línea ni «Igual».
    var isSingle: Bool { points.count < 2 }
    var first: Double { points.first?.value ?? 0 }
    var last: Double { points.last?.value ?? 0 }
    var change: Double { last - first }
    var low: Double { points.map(\.value).min() ?? 0 }
    var high: Double { max(points.map(\.value).max() ?? 0, possible ?? -.infinity) }
    /// Cuánto subió contra lo que cargaba, para ordenar.
    var rise: Double { change / max(1, abs(first)) }

    func number(_ value: Double) -> String { countsReps ? Int(value).formatted() : MassText.number(value, sign: isAdded) }
    var symbol: String { countsReps ? String(localized: "reps") : MassText.symbol() }
    func amount(_ value: Double) -> String { "\(number(value)) \(symbol)" }

    /// «+7.5», «−2.5»; nada si sigue igual.
    func changed(to value: Double) -> String? {
        let difference = value - first
        guard abs(difference) > 0.001 else { return nil }
        return countsReps ? CenitFormat.minus(Int(difference).formatted(.number.sign(strategy: .always()))) : MassText.number(difference, sign: true)
    }

    /// Rompiste un récord hoy en este ejercicio.
    func isRecordToday(_ now: Date) -> Bool {
        points.last.map { $0.isRecord && WeekPlan.calendar.isDate($0.date, inSameDayAs: now) } ?? false
    }
}

// MARK: - Lo que dice el Inicio

/// Todo lo de abajo de las tarjetas, ya calculado: las marcas, el historial y la semana.
@MainActor
struct HoyPanorama {
    /// Cuántos ejercicios van en Tus marcas y cuántas semanas en el historial, contando esta.
    static let maxMarks = 4
    let weeklyProgress: ProgresoData
    static let weeksShown = 5

    let now: Date
    /// El de hoy primero; los demás, juntos por rutina.
    let marks: [HoyLiftMark]
    /// Desde cuándo se cuenta: tres meses o tu primer entrenamiento.
    let since: Date
    /// Llevas menos de tres meses: se dice el día en que empezaste.
    let isNew: Bool
    let recordCount: Int
    let hasRecordToday: Bool
    /// De la más vieja a esta, de lunes a domingo.
    let weeks: [[HoyPatchDay]]
    /// Los días en que rompiste un récord.
    let recordDays: Set<Date>
    let workoutCount: Int
    let streak: Int
    let goal: Int
    let doneThisWeek: Int
    /// Todos los récords de los tres meses, del más nuevo al más viejo.
    let records: [Record]

    /// Un récord: qué ejercicio, cuándo y de cuánto a cuánto.
    struct Record: Identifiable, Equatable {
        var id: String { "\(exercise)|\(date.timeIntervalSince1970)" }
        var exercise: String
        var date: Date
        var value: Double
        /// «100 kg · 6 reps».
        var said: String
        /// Lo que subió: «+2.5», «+1 rep»; vacío si no se dice así.
        var leap: String
        var workoutID: PersistentIdentifier
    }

    init(now: Date, routines: [Routine], workouts: [Workout], progress: HoyProgress, week: TrainingWeekData, days: [HoyData.Day],
         reachable: HoyReachableRecord?) {
        let calendar = WeekPlan.calendar, data = progress.progreso
        weeklyProgress = data
        let finished = workouts.filter { $0.endedAt != nil && $0.startedAt <= now }.sorted { $0.startedAt < $1.startedAt }
        let start = data.start, first = finished.first?.startedAt ?? now
        self.now = now
        since = max(start, calendar.startOfDay(for: first))
        isNew = first > (calendar.date(byAdding: .weekOfYear, value: -ProgresoData.fullWeeks, to: now) ?? start)
        // La cuenta única de récords, la misma de Tus récords.
        let highlights = WorkoutDigest.timeline(of: finished).highlights(since: start)
        recordCount = data.recordCount
        hasRecordToday = highlights.contains { calendar.isDate($0.date, inSameDayAs: now) }
        streak = progress.streaks.current
        goal = progress.streaks.goal
        doneThisWeek = Int(progress.towardGoal(week).done)
        workoutCount = finished.count { $0.startedAt >= start }
        marks = Self.marks(finished.filter { $0.startedAt >= start }, older: finished.filter { $0.startedAt < start }, highlights: highlights, data: data, days: days, now: now, reachable: reachable)
        records = highlights.sorted { $0.date > $1.date }.map {
            Record(exercise: $0.exerciseID, date: $0.date, value: $0.performance.weight == 0 ? Double($0.performance.reps) : $0.performance.weight,
                   said: data.mark($0.performance, of: $0.exerciseID), leap: Self.leap($0), workoutID: $0.workoutID)
        }
        recordDays = Set(highlights.map { calendar.startOfDay(for: $0.date) })
        weeks = Self.weeks(finished, routines: routines, days: days, now: now, records: recordDays)
    }

    // MARK: Las marcas

    private static func marks(_ recent: [Workout], older: [Workout], highlights: [RecordTimeline<PersistentIdentifier, TrainingType>.Highlight], data: ProgresoData,
                              days: [HoyData.Day], now: Date, reachable: HoyReachableRecord?) -> [HoyLiftMark] {
        let calendar = WeekPlan.calendar
        var tops: [String: [(workout: WorkoutDigest.Value, top: SetPerformance)]] = [:], kinds: [String: TrainingType] = [:]
        for workout in WorkoutDigest.values(of: recent) {
            var best: [String: SetPerformance] = [:]
            for set in workout.sets where set.kind.countsForRecords && set.performance.reps > 0 {
                // Un peso sin anotar no es cero: no entra a la gráfica.
                guard let key = set.exerciseKey, set.performance.weight != 0 || data.isBodyweight(key) else { continue }
                if let known = best[key], (known.weight, known.reps) >= (set.performance.weight, set.performance.reps) { continue }
                best[key] = set.performance
            }
            for (key, top) in best {
                tops[key, default: []].append((workout, top))
                kinds[key] = workout.type
            }
        }
        // El de hoy: el que rompió récord, el que puede romperlo y luego los básicos y lo que más entrenas.
        let today = highlights.filter { calendar.isDate($0.date, inSameDayAs: now) }.map(\.exerciseID)
        let often = tops.filter { $0.value.contains { $0.top.weight != 0 } }.sorted { ($1.value.count, $0.key) < ($0.value.count, $1.key) }.map(\.key)
        var chosen: [String] = []
        let wanted: [String] = today + (reachable.map { [$0.exerciseID] } ?? []) + ProgresoData.strengthLifts + often
        for key in wanted where tops[key] != nil && !chosen.contains(key) { chosen.append(key) }
        let records = Dictionary(highlights.map { ("\($0.workoutID)|\($0.exerciseID)", $0) }, uniquingKeysWith: { a, _ in a })
        var marks = chosen.prefix(maxMarks).map { key -> HoyLiftMark in
            let all = tops[key] ?? [], added = data.isBodyweight(key), reps = added && all.allSatisfy { $0.top.weight == 0 }
            let points = all.map { entry in
                HoyLiftMark.Point(date: entry.workout.startedAt, value: reps ? Double(entry.top.reps) : entry.top.weight, said: data.mark(entry.top, of: key),
                                  workoutID: entry.workout.id, leap: records["\(entry.workout.id)|\(key)"].map(leap))
            }
            var mark = HoyLiftMark(id: key, name: data.name(of: key), short: HoyHowYouDo.tileName(key) ?? data.name(of: key), type: kinds[key] ?? .full,
                                   points: points, countsReps: reps, isAdded: added && !reps)
            if let reachable, reachable.exerciseID == key, reachable.kind == .heaviestWeight, reachable.planned.weight > mark.high { mark.possible = reachable.planned.weight }
            return mark
        }
        // Un solo día en tres meses: ¿es la primera vez, o ya lo hacías?
        let single = Set(marks.filter(\.isSingle).map(\.id))
        if !single.isEmpty {
            var known: Set<String> = []
            for workout in WorkoutDigest.values(of: older) { known.formUnion(workout.sets.compactMap(\.exerciseKey).filter(single.contains)) }
            for index in marks.indices where known.contains(marks[index].id) { marks[index].hasOlder = true }
        }
        return ordered(marks, today: days.first { calendar.isDate($0.date, inSameDayAs: now) }?.type, now: now)
    }

    /// Lo que subió un récord: kilos o repeticiones. Un récord que no subió en ninguno de los dos no dice número.
    static func leap(_ record: RecordTimeline<PersistentIdentifier, TrainingType>.Highlight) -> String {
        guard let kind = record.recordKinds.first else { return "" }
        let goal = RecordGoal(exercise: "", kind: kind, from: record.previous, to: record.performance)
        guard goal.leapValue > 0.001, kind != .bestSetVolume else { return "" }
        return kind == .mostRepsAtWeight ? "\(goal.leap.number) \(goal.leap.unit)" : goal.leap.number
    }

    /// El ejercicio de hoy va primero: es el que se ve en la franja. Los demás, juntos por rutina, de la que más subió a la que menos.
    static func ordered(_ marks: [HoyLiftMark], today: TrainingType?, now: Date) -> [HoyLiftMark] {
        let best = marks.enumerated().sorted { ($1.element.rise, $0.offset) < ($0.element.rise, $1.offset) }.map(\.element)
        guard let front = marks.first(where: { $0.isRecordToday(now) }) ?? marks.first(where: { $0.possible != nil })
                ?? best.first(where: { $0.type == today && $0.change > 0 }) ?? best.first else { return [] }
        let rest = best.filter { $0.id != front.id }
        var types: [TrainingType] = []
        for mark in rest where !types.contains(mark.type) { types.append(mark.type) }
        return [front] + types.flatMap { type in rest.filter { $0.type == type } }
    }

    // MARK: Las semanas

    private static func weeks(_ finished: [Workout], routines: [Routine], days: [HoyData.Day], now: Date, records: Set<Date>) -> [[HoyPatchDay]] {
        let calendar = WeekPlan.calendar, byKey = Dictionary(routines.map { ($0.key, $0) }, uniquingKeysWith: { a, _ in a })
        let byDay = Dictionary(grouping: finished) { calendar.startOfDay(for: $0.startedAt) }
        let firstWeek = finished.first.flatMap { calendar.dateInterval(of: .weekOfYear, for: $0.startedAt)?.start }
        return (0..<weeksShown).reversed().compactMap { back -> [HoyPatchDay]? in
            guard let shown = calendar.date(byAdding: .weekOfYear, value: -back, to: now) else { return nil }
            let week = WeekPlan.week(containing: shown).map { calendar.startOfDay(for: $0) }
            guard let monday = week.first, back == 0 || firstWeek.map({ monday >= $0 }) ?? false else { return nil }
            return week.map { date in
                day(date, workouts: byDay[date] ?? [], routines: byKey, plan: back == 0 ? days.first { calendar.isDate($0.date, inSameDayAs: date) } : nil,
                    now: now, hasRecord: records.contains(date))
            }
        }
    }

    static func day(_ date: Date, workouts: [Workout], routines: [String: Routine], plan: HoyData.Day?, now: Date, hasRecord: Bool) -> HoyPatchDay {
        var day = HoyPatchDay(date: date, isToday: WeekPlan.calendar.isDate(date, inSameDayAs: now))
        if let workout = workouts.last {
            let routine = routines[workout.routineKey]
            day.state = .done
            day.type = workout.trainingType
            day.name = routine?.localizedName ?? workout.routineName
            day.cover = routine?.coverImage ?? RoutineArt.hero(theme: RoutineArt.theme(name: workout.routineName, type: workout.trainingType), key: workout.routineKey)
            day.hasRecord = hasRecord
        } else if let plan, [.today, .planned].contains(plan.kind), let routine = plan.routineKey.flatMap({ routines[$0] }) {
            day.state = .planned
            day.type = routine.trainingType
            day.name = routine.localizedName
            day.cover = routine.coverImage
        }
        return day
    }

    /// Esta semana con el entrenamiento abierto en el día de hoy.
    func thisWeek(session: SessionModel?, routines: [Routine]) -> [HoyPatchDay] {
        var days = weeks.last ?? []
        guard let session, !session.isFinished, !session.isDiscarded, !session.isFree, let index = days.firstIndex(where: \.isToday) else { return days }
        days[index].state = .open(CGFloat(session.progress.fraction))
        days[index].type = session.type
        days[index].name = session.session.routineName
        days[index].cover = routines.first { $0.key == session.routineKey }?.coverImage
            ?? RoutineArt.hero(theme: RoutineArt.theme(name: session.session.routineName, type: session.type), key: session.routineKey)
        days[index].hasRecord = false
        return days
    }

    // MARK: Lo que se lee

    /// «sep»; si empezaste hace poco, «7 dic».
    var sinceShort: String {
        let text = isNew ? HoyStrengthCard.day(since) : BodyWeightData.month(since)
        return String(localized: "desde \(text)", comment: "Inicio, muy corto bajo un número: desde sep, desde 7 dic")
    }

    /// En un tercio de la franja: «desde nov», que no llega a la raya.
    var sinceMonth: String {
        let text = BodyWeightData.month(since)
        return String(localized: "desde \(text)", comment: "Inicio, muy corto bajo un número: desde sep, desde 7 dic")
    }

    /// Junto a la cuenta de récords: «en 3 meses»; si empezaste hace poco, «desde el 7 dic».
    var sinceTitle: String { isNew ? String(localized: "desde el \(HoyStrengthCard.day(since))") : String(localized: "en 3 meses", comment: "Tu fuerza +12 % en 3 meses") }

    var recordsLine: String { String(localized: "\(recordCount) récords") }

    /// Arriba de la hoja de Tus marcas. La cuenta es de todos tus ejercicios: si ninguno de los de abajo tiene uno, lo dice.
    var recordsDetail: String {
        guard recordCount > 0 else { return String(localized: "Todavía sin récords.", comment: "La hoja de Tus marcas") }
        let shown = Set(marks.map(\.id))
        return records.contains { shown.contains($0.exercise) } ? "\(recordsLine) \(sinceTitle)"
            : String(localized: "\(recordCount) récords en otros ejercicios", comment: "La hoja de Tus marcas: ninguno de los cuatro ejercicios de la lista tiene récord")
    }

    /// La nota de la hoja de Series. Sin series no hay suma que explicar.
    static func seriesCounted(_ series: Int) -> String {
        series == 0 ? String(localized: "Cada serie cuenta 1 para el músculo que trabaja y ½ para los que ayudan.", comment: "La hoja de Series por músculo, sin series esta semana")
            : String(localized: "Cada serie cuenta 1 para el músculo que trabaja y ½ para los que ayudan. Por eso los músculos suman más que tus \(series) series.", comment: "La hoja de Series por músculo")
    }

    /// Nada entrenado en lo que cuenta el Inicio.
    var isEmpty: Bool { workoutCount == 0 }

    /// Tu semana contra tu meta. En cero se dice que empiezas; la cuenta va chica y dice de qué habla.
    func weekSaid(inSession: Bool) -> (number: String, detail: String) {
        guard doneThisWeek > 0 else {
            return (inSession ? String(localized: "Vas en uno", comment: "Tu semana: el primer entrenamiento está abierto") : String(localized: "Empiezas", comment: "Tu semana, sin entrenamientos todavía"),
                    // Quien todavía no entrena lee su meta, no un cero.
                    isEmpty ? String(localized: "Tu meta: \(goal) por semana", comment: "Tu semana, antes del primer entrenamiento: Tu meta: 3 por semana") : String(localized: "\(0) de \(goal) para tu meta", comment: "Tu semana: 0 de 5 para tu meta"))
        }
        return (doneThisWeek > goal ? String(localized: "\(doneThisWeek) hechos", comment: "Tu semana: más entrenamientos que tu meta, 6 hechos") : String(localized: "\(doneThisWeek) de \(goal)"),
                doneThisWeek < goal ? String(localized: "para tu meta", comment: "Tu semana: 3 de 5, para tu meta") : String(localized: "Meta cumplida", comment: "Tu semana: 5 de 5, Meta cumplida"))
    }

    /// El número de la franja: tus semanas seguidas; sin racha, los días entrenados que se ven arriba de él.
    var stripSaid: (number: Int, unit: String, detail: String) {
        guard streak == 0 else {
            return (streak, streak == 1 ? String(localized: "semana") : String(localized: "semanas"),
                    streak == 1 ? String(localized: "seguida", comment: "Inicio: 1 semana seguida") : String(localized: "seguidas", comment: "Inicio: 6 semanas seguidas"))
        }
        let days = weeks.joined().count { $0.state == .done }
        return (days, days == 1 ? String(localized: "día") : String(localized: "días"),
                weeks.count == 1 ? String(localized: "esta semana", comment: "Inicio: 2 días esta semana") : String(localized: "en \(weeks.count) semanas", comment: "Inicio: 9 días en 5 semanas"))
    }

    /// Las series de tu semana, en dos partes: lo hecho y lo que falta. Es la cuenta de `HoySeries`.
    static func seriesSaid(_ series: HoySeries) -> (count: String, rest: String) {
        if series.isEmpty { return ("", String(localized: "Tu semana todavía no trae series", comment: "Series por músculo, sin nada hecho ni planeado")) }
        if series.done == 0 { return (String(localized: "\(series.ahead) series"), String(localized: "por hacer esta semana", comment: "Series por músculo: 78 series por hacer esta semana")) }
        if series.ahead == 0 { return (String(localized: "\(series.done) series"), String(localized: "hechas esta semana", comment: "Series por músculo: 78 series hechas esta semana")) }
        return (String(localized: "\(series.done) hechas", comment: "Series por músculo: 43 hechas, 35 por hacer"),
                String(localized: "\(series.ahead) por hacer", comment: "Series por músculo: 43 hechas, 35 por hacer"))
    }
}

/// Cuándo se rehace el panorama.
struct HoyPanoramaKey: Equatable {
    var saves = ModelSaves.revision
    var day: Date
    var workouts: Int
    var routines: Int
    var goal: Int?
    var days: [HoyData.Day]
    var reachable: String?
    var unit = WeightDisplay.unit
    var locale = Locale.current.identifier
}

// MARK: - Dónde va cada tarjeta

/// Las cuentas del movimiento: qué parte de un tramo va, y suavizada.
enum HoyEase {
    static func span(_ p: CGFloat, _ from: CGFloat, _ to: CGFloat) -> CGFloat { min(1, max(0, (p - from) / (to - from))) }
    static func soft(_ t: CGFloat) -> CGFloat { t * t * (3 - 2 * t) }
    static func mix(_ from: CGFloat, _ to: CGFloat, _ share: CGFloat) -> CGFloat { from + (to - from) * share }
}

/// Los lugares de las cinco fichas en los dos modos y en medio. Todo sale de `p`: 0 contraído, 1 extendido. Primero bajan y luego se
/// ensanchan: así nunca se enciman y ninguna se queda sin su dibujo.
struct HoyZonePlan: Equatable, Sendable {
    /// Lo pone quien dibuja. El alto no depende de él.
    var width: CGFloat = 0
    /// Lo que creció la letra (1: la normal).
    let unit: CGFloat
    let marks: Int
    /// Las semanas del historial, contando esta.
    let weeks: Int
    /// Tu semana trae series, y alguna ya hecha.
    var hasSeries = true
    var hasDone = true

    static let gap: CGFloat = 12
    static let side: CGFloat = 16
    /// Lo más que crece la letra antes de pasar a la lista de letra enorme.
    static let maxUnit: CGFloat = 1.5
    /// Lo que mide la franja con la letra normal.
    static let least: CGFloat = 100
    /// Una columna de series y un día del historial.
    static let column: CGFloat = 112
    static let cell: CGFloat = 40
    static let cellGap: CGFloat = 6

    var strip: CGFloat { Self.least * unit }
    var lane: CGFloat { 78 * unit }
    var tile: CGFloat { 194 * unit }
    var title: CGFloat { 76 * unit }
    var third: CGFloat { width / 3 }
    var half: CGFloat { (width - Self.gap) / 2 }
    var marksHeight: CGFloat { marks > 0 ? 8 + lane * CGFloat(marks) : note }
    /// Una ficha que solo dice qué va a aparecer ahí.
    var note: CGFloat { 56 * unit }
    /// El número de una columna, con su renglón chico si ya hay algo hecho.
    var seriesNumber: CGFloat { (hasDone ? 40 : 24) * unit }
    var series: CGFloat { hasSeries ? Self.side + seriesNumber + Self.column + 66 * unit : note }
    var cellWidth: CGFloat { max(0, (width - 2 * Self.side - 6 * Self.cellGap) / 7) }
    var historyTop: CGFloat { 14 + 16 * unit + Self.cellGap }
    var history: CGFloat { historyTop + CGFloat(max(1, weeks)) * (Self.cell + Self.cellGap) - Self.cellGap + Self.side }

    /// Un día del historial dentro de su ficha.
    func cell(week: Int, day: Int) -> CGRect {
        CGRect(x: Self.side + CGFloat(day) * (cellWidth + Self.cellGap), y: historyTop + CGFloat(week) * (Self.cell + Self.cellGap), width: cellWidth, height: Self.cell)
    }

    struct Boxes: Equatable, Sendable {
        var marks = CGRect.zero
        var week = CGRect.zero
        var weight = CGRect.zero
        var series = CGRect.zero
        var history = CGRect.zero
        var seriesTitle: CGFloat = 0
        var historyTitle: CGFloat = 0
        var height: CGFloat = 0

        var all: [CGRect] { [marks, week, weight, series, history] }
    }

    static func grown(_ p: CGFloat) -> CGFloat { HoyEase.soft(HoyEase.span(p, 0, 0.7)) }
    static func widened(_ p: CGFloat) -> CGFloat { HoyEase.soft(HoyEase.span(p, 0.3, 0.84)) }

    func boxes(_ value: CGFloat) -> Boxes {
        let p = min(1, max(0, value)), mix = HoyEase.mix
        let drop = HoyEase.soft(HoyEase.span(p, 0, 0.3)), wide = Self.widened(p), tall = Self.grown(p)
        var box = Boxes()
        box.marks = CGRect(x: 0, y: title * HoyEase.soft(HoyEase.span(p, 0, 0.6)), width: mix(third, width, wide), height: mix(strip, marksHeight, tall))
        let below = (box.marks.maxY + Self.gap) * drop, height = mix(strip, tile, tall)
        box.week = CGRect(x: mix(third, 0, wide), y: below, width: mix(third, half, wide), height: height)
        box.weight = CGRect(x: mix(third * 2, half + Self.gap, wide), y: below, width: mix(third, half, wide), height: height)
        // Las series y el historial llegan completos, subiendo un poco: no hay nada a medio dibujar.
        let rise = 28 * (1 - HoyEase.soft(HoyEase.span(p, 0.4, 0.95)))
        box.seriesTitle = box.weight.maxY + Self.gap + rise
        box.series = CGRect(x: 0, y: box.seriesTitle + title, width: width, height: series)
        box.historyTitle = box.series.maxY + Self.gap
        box.history = CGRect(x: 0, y: box.historyTitle + title, width: width, height: history)
        let full = title + marksHeight + Self.gap + tile + Self.gap + title + series + Self.gap + title + history
        box.height = max(mix(strip, full, p), box.marks.maxY, box.week.maxY)
        return box
    }
}

// MARK: - El dedo

/// Qué tan extendido va el Inicio y dónde va de verdad en la pantalla, también a media animación.
@MainActor @Observable
final class HoyModeMotion {
    private(set) var p: CGFloat
    private(set) var isExtended: Bool
    @ObservationIgnored let shown: Shown
    @ObservationIgnored private var grab: (from: CGFloat, room: CGFloat)?
    /// Mientras cambia de modo, un segundo toque no abre otra cosa.
    @ObservationIgnored private var busyUntil = Date.distantPast

    /// Lo último que se dibujó. Solo lo escribe la animación y solo lo lee el dedo al agarrarlo.
    final class Shown: @unchecked Sendable {
        var p: CGFloat
        init(_ p: CGFloat) { self.p = p }
    }

    /// Las pantallas que recuerdan su modo por separado: el Duo cerrado es corto y ancho; ahí todo cabe contraído. Una normal y el Duo
    /// abierto abren extendidos.
    enum Screen: String, Sendable {
        case short = "cenit.inicio.extendido.corta", tall = "cenit.inicio.extendido"

        static func of(_ size: CGSize) -> Screen { size.width < 600 && size.height < size.width * 1.6 ? .short : .tall }
        var opensExtended: Bool { self == .tall }
    }

    @ObservationIgnored private(set) var screen: Screen
    @ObservationIgnored private let defaults: UserDefaults

    init(screen: Screen = .tall, defaults: UserDefaults = .standard) {
        self.screen = screen
        self.defaults = defaults
        let extended = Self.remembered(screen, defaults)
        isExtended = extended
        p = extended ? 1 : 0
        shown = Shown(extended ? 1 : 0)
    }

    private static func remembered(_ screen: Screen, _ defaults: UserDefaults) -> Bool {
        defaults.object(forKey: screen.rawValue) == nil ? screen.opensExtended : defaults.bool(forKey: screen.rawValue)
    }

    /// Se abrió o se cerró el Duo: el modo que dejaste en esa pantalla.
    func move(to screen: Screen) {
        guard screen != self.screen else { return }
        self.screen = screen
        isExtended = Self.remembered(screen, defaults)
        p = isExtended ? 1 : 0
        shown.p = p
        grab = nil
    }

    /// Lo que cuenta la velocidad del dedo al soltar, y lo que tarda en acomodarse.
    nonisolated static let throwShare: CGFloat = 0.16
    static let settles: TimeInterval = 0.4

    var isBusy: Bool { Date.now < busyUntil }

    /// Cuántos puntos pide el camino completo: menos si abajo del dedo no caben (el Duo cerrado).
    nonisolated static func room(below y: CGFloat, screen: CGFloat) -> CGFloat { min(240, max(110, (screen - y) * 0.8)) }
    nonisolated static func landsExtended(_ p: CGFloat, velocity: CGFloat) -> Bool { p + velocity * throwShare > 0.5 }

    func hold(_ translation: CGFloat, from y: CGFloat, screen: CGFloat) {
        let grab = grab ?? (from: shown.p - translation / Self.room(below: y, screen: screen), room: Self.room(below: y, screen: screen))
        self.grab = grab
        p = min(1, max(0, grab.from + translation / grab.room))
    }

    /// A dónde va al soltarlo; nil si no lo traía.
    func release(velocity: CGFloat) -> Bool? {
        guard let grab else { return nil }
        self.grab = nil
        return Self.landsExtended(p, velocity: velocity / grab.room)
    }

    func settle(extended: Bool) {
        busyUntil = .now.addingTimeInterval(Self.settles)
        isExtended = extended
        p = extended ? 1 : 0
        defaults.set(extended, forKey: screen.rawValue)
    }
}

import Foundation

// Progreso e Historial: tu fuerza en el periodo, los récords recientes, las series por semana de cada músculo y el historial
// agrupado por mes. Todo es puro y genérico: el id de la sesión (`ID`), el tipo de entrenamiento (`Kind`) y el músculo
// (`Muscle`) los pone la app. Nada se guarda: todo sale del historial, así que corregir o borrar una sesión recalcula los
// récords solos.

// MARK: - Periodo

/// El periodo de Progreso: Mes, 3 meses, Año o Todo. Cambia la curva, los récords y las series en el mismo lugar.
public enum ProgressPeriod: String, CaseIterable, Codable, Sendable {
    case month, threeMonths, year, all

    /// Meses que cubre. Nil: todo el historial.
    public var months: Int? {
        switch self {
        case .month: 1
        case .threeMonths: 3
        case .year: 12
        case .all: nil
        }
    }

    /// Desde cuándo cuenta, terminando hoy. Todo: desde la primera sesión.
    public func start(endingAt now: Date, firstDate: Date?, calendar: Calendar) -> Date {
        let today = calendar.startOfDay(for: now)
        guard let months else { return calendar.startOfDay(for: min(firstDate ?? now, now)) }
        return calendar.date(byAdding: .month, value: -months, to: today) ?? today
    }

    /// Cada cuánto se toma un punto de la curva de fuerza: por semana hasta 3 meses, cada dos semanas en el año, por mes en todo.
    public var sampleStep: DateComponents {
        switch self {
        case .month, .threeMonths: DateComponents(day: 7)
        case .year: DateComponents(day: 14)
        case .all: DateComponents(month: 1)
        }
    }
}

// MARK: - Lo guardado

/// Una serie guardada, tal como la necesita Progreso.
public struct LoggedSet: Hashable, Sendable {
    public var exerciseID: String
    public var kind: SetKind
    public var performance: SetPerformance
    /// Tramos del drop después del primero.
    public var dropSegments: [SetPerformance]
    public var rpe: Double?

    public init(exerciseID: String, kind: SetKind, performance: SetPerformance, dropSegments: [SetPerformance] = [], rpe: Double? = nil) {
        self.exerciseID = exerciseID
        self.kind = kind
        self.performance = performance
        self.dropSegments = dropSegments
        self.rpe = rpe
    }
}

/// Una sesión terminada, con sus series en el orden en que se hicieron.
public struct LoggedWorkout<ID: Hashable & Sendable, Kind: Hashable & Sendable>: Hashable, Sendable, Identifiable {
    public var id: ID
    public var startedAt: Date
    /// Tiempo activo, sin pausas.
    public var duration: TimeInterval
    public var kind: Kind
    public var sets: [LoggedSet]

    public init(id: ID, startedAt: Date, duration: TimeInterval, kind: Kind, sets: [LoggedSet]) {
        self.id = id
        self.startedAt = startedAt
        self.duration = max(0, duration)
        self.kind = kind
        self.sets = sets
    }

    /// Series de trabajo hechas (las que cuenta el Historial: "19 series").
    public var workingSets: Int { sets.filter(\.kind.isWorking).count }
}

// MARK: - Récords en el tiempo

/// Los récords de cada sesión, revisados en orden contra todo lo anterior (las mismas reglas que la sesión en vivo:
/// `RecordBook`, con los tramos de los drops y las series anteriores del mismo día).
public struct RecordTimeline<ID: Hashable & Sendable, Kind: Hashable & Sendable>: Sendable {
    /// Un récord roto en una sesión.
    public struct Entry: Hashable, Sendable {
        public var workoutID: ID
        public var date: Date
        public var kind: Kind
        public var record: RecordBreak
        /// Orden de la serie dentro de la sesión (para saber cuál fue el último).
        public var order: Int
    }

    /// De lo más viejo a lo más nuevo.
    public let entries: [Entry]

    public init(workouts: [LoggedWorkout<ID, Kind>]) {
        var book = RecordBook()
        var entries: [Entry] = []
        for workout in workouts.sorted(by: { $0.startedAt < $1.startedAt }) {
            for (order, set) in workout.sets.enumerated() where set.kind.countsForRecords {
                for performance in [set.performance] + set.dropSegments {
                    entries += book.register(performance, exerciseID: set.exerciseID).map {
                        Entry(workoutID: workout.id, date: workout.startedAt, kind: workout.kind, record: $0, order: order)
                    }
                }
            }
        }
        self.entries = entries
    }

    /// Los ejercicios con récord en una sesión, en el orden en que se rompieron (los halos del Historial).
    public func recordExercises(in workoutID: ID) -> [String] {
        var result: [String] = []
        for entry in entries where entry.workoutID == workoutID && !result.contains(entry.record.exerciseID) {
            result.append(entry.record.exerciseID)
        }
        return result
    }

    /// Cuántos ejercicios con récord hubo en cada sesión.
    public var recordCounts: [ID: Int] {
        var exercises: [ID: Set<String>] = [:]
        for entry in entries { exercises[entry.workoutID, default: []].insert(entry.record.exerciseID) }
        return exercises.mapValues(\.count)
    }

    /// Un récord para mostrar: el ejercicio, la serie del tipo de mayor prioridad y cuándo.
    public struct Highlight: Hashable, Sendable {
        public var workoutID: ID
        public var date: Date
        public var kind: Kind
        public var exerciseID: String
        /// Todos los tipos que rompió, en orden de prioridad.
        public var recordKinds: [RecordKind]
        public var performance: SetPerformance
        public var previous: SetPerformance
    }

    /// Todos los récords desde `start` (Tus récords): uno por ejercicio en cada sesión, con el tipo de mayor prioridad.
    /// Las sesiones van de la más nueva a la más vieja; dentro de una sesión, en el orden en que se rompieron.
    /// - Parameter start: nil, todo el historial.
    public func highlights(since start: Date? = nil) -> [Highlight] {
        var byWorkout: [ID: [Entry]] = [:]
        var order: [ID] = []
        for entry in entries where start.map({ entry.date >= $0 }) ?? true {
            if byWorkout[entry.workoutID] == nil { order.append(entry.workoutID) }
            byWorkout[entry.workoutID, default: []].append(entry)
        }
        var result: [Highlight] = []
        for id in order.reversed() {
            guard let mine = byWorkout[id] else { continue }
            var exercises: [String] = []
            for entry in mine.sorted(by: { $0.order < $1.order }) where !exercises.contains(entry.record.exerciseID) {
                exercises.append(entry.record.exerciseID)
            }
            for exercise in exercises {
                let own = mine.filter { $0.record.exerciseID == exercise }
                let breaks = own.map(\.record)
                let kinds = RecordKind.allCases.filter { kind in breaks.contains { $0.kind == kind } }
                guard let top = kinds.first, let pick = breaks.filter({ $0.kind == top }).max(by: { $0.value < $1.value }),
                      let first = own.first else { continue }
                result.append(Highlight(workoutID: id, date: first.date, kind: first.kind, exerciseID: exercise, recordKinds: kinds,
                                        performance: pick.performance, previous: pick.previous))
            }
        }
        return result
    }

    /// Los récords recientes desde `start`: uno por sesión (el último que se rompió en ella), de lo más nuevo a lo más viejo.
    public func recent(since start: Date, limit: Int) -> [Highlight] {
        var byWorkout: [ID: [Entry]] = [:]
        var order: [ID] = []
        for entry in entries where entry.date >= start {
            if byWorkout[entry.workoutID] == nil { order.append(entry.workoutID) }
            byWorkout[entry.workoutID, default: []].append(entry)
        }
        var result: [Highlight] = []
        for id in order.reversed() {
            guard let mine = byWorkout[id], let last = mine.max(by: { $0.order < $1.order }) else { continue }
            let exercise = last.record.exerciseID
            let breaks = mine.filter { $0.record.exerciseID == exercise }.map(\.record)
            let kinds = RecordKind.allCases.filter { kind in breaks.contains { $0.kind == kind } }
            guard let top = kinds.first, let pick = breaks.filter({ $0.kind == top }).max(by: { $0.value < $1.value }) else { continue }
            result.append(Highlight(workoutID: id, date: last.date, kind: last.kind, exerciseID: exercise, recordKinds: kinds,
                                    performance: pick.performance, previous: pick.previous))
            if result.count >= limit { break }
        }
        return result
    }
}

// MARK: - Tu fuerza

/// "Tu fuerza" (criterio de biomecánica): cuánto subió, en promedio, tu fuerza máxima en los básicos.
///
/// - La marca de cada levantamiento en cada punto es tu **mejor e1RM de las últimas tres semanas** (no la última sesión): mide
///   tu capacidad, no tu peor día. Sin sesión en esa ventana, cuenta la última que haya.
/// - Solo cuentan series de hasta 12 reps, donde las fórmulas de e1RM son confiables.
/// - Cada levantamiento **pesa igual**: el punto es el promedio geométrico de cuánto subió cada uno respecto a su marca de
///   partida, por 100 (el primer punto vale 100). Así el peso muerto no se come el número por ser el más pesado.
/// - En los levantamientos con el cuerpo (dominadas) la carga es el cuerpo más el lastre (`bodyLoad`): mover 75 kg + 5 kg
///   a 75 kg + 7.5 kg es subir 3 %, no 50 %.
/// - Solo cuentan los levantamientos que tienen marca desde el principio de la curva, para que no salte cuando aparece uno.
public struct StrengthTrend: Hashable, Sendable {
    public struct Point: Hashable, Sendable {
        public var date: Date
        public var value: Double
    }

    /// La ventana de la mejor marca.
    public static let window = DateComponents(day: -21)
    /// Las series con más reps no cuentan para la marca.
    public static let maxReps = 12
    /// El punto anterior al de hoy queda al menos a estos días; más cerca, la línea se doblaba al final.
    public static let minimumDaysToToday = 3

    /// De lo más viejo a hoy; el último punto es hoy.
    public let points: [Point]
    /// Los levantamientos que cuenta, en el orden pedido.
    public let lifts: [String]
    /// La serie más pesada detrás de la marca de cada punto, por levantamiento: los kilos que explican el cambio. Sin lo que
    /// pesa el cuerpo.
    public let tops: [String: [SetPerformance]]

    /// - Parameters:
    ///   - lifts: los ids de los levantamientos, en orden (press banca, sentadilla, peso muerto, dominadas).
    ///   - step: cada cuánto se toma un punto.
    ///   - bodyLoad: lo que se suma al peso de cada serie de los levantamientos con el cuerpo (el peso corporal).
    public init<ID, Kind>(workouts: [LoggedWorkout<ID, Kind>], lifts: [String], start: Date, end: Date, step: DateComponents,
                          calendar: Calendar, bodyLoad: [String: Double] = [:]) {
        // La marca de cada sesión de cada levantamiento.
        var marks: [String: [(date: Date, value: Double, top: SetPerformance)]] = [:]
        for workout in workouts.sorted(by: { $0.startedAt < $1.startedAt }) {
            for lift in lifts {
                let extra = bodyLoad[lift] ?? 0
                let logged = workout.sets.filter { $0.exerciseID == lift && $0.kind.countsForRecords && $0.performance.reps <= Self.maxReps }
                let sets = logged.map { set in
                    EffortSet(SetPerformance(weight: set.performance.weight + extra, reps: set.performance.reps), rpe: set.rpe)
                }
                if let band = OneRepMax.estimate(sets: sets),
                   let top = logged.map(\.performance).max(by: { ($0.weight, $0.reps) < ($1.weight, $1.reps) }) {
                    marks[lift, default: []].append((workout.startedAt, band.central, top))
                }
            }
        }
        // La mejor marca de las tres semanas hasta `date`; sin sesión en la ventana, la última que haya.
        func session(_ lift: String, at date: Date) -> (date: Date, value: Double, top: SetPerformance)? {
            guard let all = marks[lift] else { return nil }
            let from = calendar.date(byAdding: Self.window, to: date) ?? date
            let recent = all.filter { $0.date <= date && $0.date >= from }
            return recent.max { $0.value < $1.value } ?? all.last { $0.date <= date }
        }
        func mark(_ lift: String, at date: Date) -> Double? { session(lift, at: date)?.value }
        // Los puntos: desde el inicio, cada `step`, y hoy al final.
        var dates: [Date] = []
        var cursor = start
        while cursor < end {
            dates.append(cursor)
            guard let next = calendar.date(byAdding: step, to: cursor), next > cursor else { break }
            cursor = next
        }
        dates.append(end)
        // Qué se cuenta: lo que tiene marca al principio y hoy. Si nada la tiene al principio (historial corto), lo que
        // tiene marca hoy, desde el primer punto en que todos la tienen.
        var used = lifts.filter { mark($0, at: start) != nil && mark($0, at: end) != nil }
        if used.isEmpty {
            used = lifts.filter { mark($0, at: end) != nil }
            dates = dates.filter { date in used.allSatisfy { mark($0, at: date) != nil } }
        }
        self.lifts = used
        // El primero nunca se salta: de ahí parte el cambio.
        if dates.count > 2 {
            let days = calendar.dateComponents([.day], from: calendar.startOfDay(for: dates[dates.count - 2]), to: calendar.startOfDay(for: end)).day
            if let days, days < Self.minimumDaysToToday { dates.remove(at: dates.count - 2) }
        }
        guard let first = dates.first else { points = []; tops = [:]; return }
        let base = Dictionary(uniqueKeysWithValues: used.compactMap { lift in mark(lift, at: first).map { (lift, $0) } })
        let days = dates
        tops = Dictionary(uniqueKeysWithValues: used.map { lift in (lift, days.compactMap { session(lift, at: $0)?.top }) })
        points = used.isEmpty ? [] : days.map { date in
            let logs = used.compactMap { lift -> Double? in
                guard let now = mark(lift, at: date), let from = base[lift], from > 0 else { return nil }
                return log(now / from)
            }
            return Point(date: date, value: 100 * exp(logs.reduce(0, +) / Double(max(1, logs.count))))
        }
    }

    /// Tu fuerza relativa a tu peso: cuántas veces tu peso corporal podrías levantar en una repetición en cada
    /// levantamiento, como los estándares de fuerza (banca 1.5×). La marca es la mejor e1RM de las últimas tres semanas
    /// hasta `end` (series de hasta 12 reps); en los levantamientos con el cuerpo la carga es tu peso más el lastre. Un
    /// levantamiento sin sesión en esa ventana no sale.
    public static func relative<ID, Kind>(workouts: [LoggedWorkout<ID, Kind>], lifts: [String], bodyweightLifts: Set<String>,
                                          bodyMass: Double, end: Date, calendar: Calendar) -> [(lift: String, ratio: Double)] {
        guard bodyMass > 0 else { return [] }
        let from = calendar.date(byAdding: window, to: end) ?? end
        let recent = workouts.filter { $0.startedAt <= end && $0.startedAt >= from }
        return lifts.compactMap { lift in
            let extra = bodyweightLifts.contains(lift) ? bodyMass : 0
            let marks = recent.compactMap { workout -> Double? in
                let sets = workout.sets.filter { $0.exerciseID == lift && $0.kind.countsForRecords && $0.performance.reps <= maxReps }
                    .map { EffortSet(SetPerformance(weight: $0.performance.weight + extra, reps: $0.performance.reps), rpe: $0.rpe) }
                return OneRepMax.estimate(sets: sets)?.central
            }
            return marks.max().map { (lift, $0 / bodyMass) }
        }
    }

    /// Cuánto cambió del primer punto a hoy (0.12 es +12 %). Nil sin dos puntos.
    public var change: Double? {
        guard points.count >= 2, let first = points.first?.value, let last = points.last?.value, first > 0 else { return nil }
        return last / first - 1
    }
}

// MARK: - Qué la movió

extension StrengthTrend {
    /// Lo que cambió un levantamiento en el periodo (Tu progreso, "Qué la movió"): la marca de partida contra la de hoy, en
    /// el mismo eje de % para todos, y la serie más pesada de cada punta ("125 → 140 kg").
    public struct LiftChange: Hashable, Sendable {
        public var lift: String
        /// 0.12 es +12 %: la marca (e1RM; sin peso, las reps) de hoy contra la de partida.
        public var change: Double
        /// La serie más pesada de la sesión de partida.
        public var from: SetPerformance
        /// La serie más pesada de la última sesión.
        public var to: SetPerformance
    }

    /// Una sesión de un levantamiento: su marca y su serie más pesada.
    private struct LiftSession {
        var date: Date
        var mark: Double
        var top: SetPerformance
    }

    /// Cada levantamiento con su cambio, de mayor a menor. La partida es la última sesión hasta `start` (o, si no hay, la
    /// primera del periodo); la llegada, la última sesión del periodo. Un levantamiento sin sesión en el periodo, o con
    /// una sola, no sale.
    public static func liftChanges<ID, Kind>(workouts: [LoggedWorkout<ID, Kind>], lifts: [String], start: Date,
                                             end: Date) -> [LiftChange] {
        var sessions: [String: [LiftSession]] = [:]
        for workout in workouts.sorted(by: { $0.startedAt < $1.startedAt }) where workout.startedAt <= end {
            for lift in lifts {
                let sets = workout.sets.filter { $0.exerciseID == lift && $0.kind.countsForRecords && $0.performance.reps > 0 }
                guard let top = sets.map(\.performance).max(by: { ($0.weight, $0.reps) < ($1.weight, $1.reps) }) else { continue }
                let band = OneRepMax.estimate(sets: sets.map { EffortSet($0.performance, rpe: $0.rpe) })
                let mark = top.weight > 0 ? band?.central : Double(top.reps)
                guard let mark, mark > 0 else { continue }
                sessions[lift, default: []].append(LiftSession(date: workout.startedAt, mark: mark, top: top))
            }
        }
        let changes: [LiftChange] = lifts.compactMap { lift in
            guard let all = sessions[lift], let last = all.last, last.date >= start else { return nil }
            let before = all.last { $0.date <= start }
            guard let first = before ?? all.first(where: { $0.date >= start }), first.date < last.date else { return nil }
            return LiftChange(lift: lift, change: last.mark / first.mark - 1, from: first.top, to: last.top)
        }
        return changes.sorted { $0.change > $1.change }
    }
}

// MARK: - Series de cada semana

/// Las series de trabajo de cada una de las últimas semanas (Tu progreso, "Series por semana"): la última es la semana
/// en curso, que no entra al promedio.
public struct WeeklySetTotals: Hashable, Sendable {
    public struct Week: Hashable, Sendable {
        /// El lunes de la semana.
        public var start: Date
        public var sets: Int
    }

    /// De la más vieja a la semana en curso.
    public let weeks: [Week]

    public init<ID, Kind>(workouts: [LoggedWorkout<ID, Kind>], weeks count: Int, today: Date, calendar: Calendar) {
        guard count > 0, let current = calendar.dateInterval(of: .weekOfYear, for: today)?.start else {
            weeks = []
            return
        }
        let starts = (0..<count).reversed().compactMap { calendar.date(byAdding: .weekOfYear, value: -$0, to: current) }
        var totals: [Date: Int] = [:]
        for workout in workouts where workout.startedAt <= today {
            guard let start = calendar.dateInterval(of: .weekOfYear, for: workout.startedAt)?.start else { continue }
            totals[start, default: 0] += workout.workingSets
        }
        weeks = starts.map { Week(start: $0, sets: totals[$0] ?? 0) }
    }

    /// El promedio de las semanas completas (sin la de hoy), desde tu primera semana con series: las de antes de empezar no
    /// cuentan como cero. Nil sin semanas.
    public var average: Double? {
        let complete = weeks.dropLast().drop { $0.sets == 0 }
        guard !complete.isEmpty else { return nil }
        return Double(complete.reduce(0) { $0 + $1.sets }) / Double(complete.count)
    }
}

// MARK: - Series por semana

/// Series de trabajo por semana de cada músculo, en promedio en el periodo, contra el mínimo útil.
public struct WeeklySetAverage<Muscle: Hashable & Sendable>: Sendable {
    public struct Row: Hashable, Sendable {
        public var muscle: Muscle
        /// Promedio por semana.
        public var perWeek: Double
    }

    public let rows: [Row]
    /// Semanas del periodo (al menos una).
    public let weeks: Double

    /// - Parameters:
    ///   - muscles: los músculos que se muestran, en orden (aunque no tengan series).
    ///   - muscle: el músculo de un ejercicio.
    public init<ID, Kind>(workouts: [LoggedWorkout<ID, Kind>], muscles: [Muscle], start: Date, end: Date,
                          muscle: (String) -> Muscle?) {
        let weeks = max(1, end.timeIntervalSince(start) / (7 * 24 * 3600))
        var totals: [Muscle: Int] = [:]
        for workout in workouts where workout.startedAt >= start && workout.startedAt <= end {
            for set in workout.sets where set.kind.isWorking {
                guard let m = muscle(set.exerciseID) else { continue }
                totals[m, default: 0] += 1
            }
        }
        self.weeks = weeks
        rows = muscles.map { Row(muscle: $0, perWeek: Double(totals[$0] ?? 0) / weeks) }
    }

    /// Los que no llegan al mínimo (redondeado como se muestra).
    public func shortRows(goal: Int) -> [Row] { rows.filter { Int($0.perWeek.rounded()) < goal } }
}

// MARK: - Historial

/// Un grupo del Historial: un mes con sus sesiones, de la más nueva a la más vieja.
public struct HistoryGroup<Item> {
    /// El primer día del mes.
    public var start: Date
    public var items: [Item]
}

extension HistoryGroup: Sendable where Item: Sendable {}

public enum HistoryGrouping {
    /// Agrupa por mes, de lo más nuevo a lo más viejo; dentro del mes, también de lo más nuevo a lo más viejo.
    public static func byMonth<Item>(_ items: [Item], date: (Item) -> Date, calendar: Calendar) -> [HistoryGroup<Item>] {
        let sorted = items.sorted { date($0) > date($1) }
        var groups: [HistoryGroup<Item>] = []
        for item in sorted {
            let components = calendar.dateComponents([.year, .month], from: date(item))
            let start = calendar.date(from: components) ?? date(item)
            if groups.last?.start == start {
                groups[groups.count - 1].items.append(item)
            } else {
                groups.append(HistoryGroup(start: start, items: [item]))
            }
        }
        return groups
    }
}

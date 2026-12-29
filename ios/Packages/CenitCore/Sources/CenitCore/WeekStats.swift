import Foundation

// La semana en Entrenar: cuánto llevas contra la meta, lo que te falta con lo que toca, las series por músculo y la
// constancia de las últimas semanas. Todo es puro y genérico: el tipo de entrenamiento (`Kind`) y el músculo (`Muscle`) los
// pone la app.

/// Lo que se mide de la semana: entrenamientos, minutos o calorías.
public enum WeekMetric: String, CaseIterable, Codable, Sendable {
    case workouts, minutes, calories
}

/// Un entrenamiento de la semana: hecho, el de hoy (toca) o planeado para otro día.
public struct WeekSession<Kind: Hashable & Sendable>: Hashable, Sendable {
    public enum Status: Hashable, Sendable {
        case done, today, planned
    }

    /// Día de la semana desde el lunes (1 = lunes, 7 = domingo).
    public var weekday: Int
    public var kind: Kind
    public var status: Status
    public var minutes: Double
    public var kilocalories: Double

    public init(weekday: Int, kind: Kind, status: Status, minutes: Double, kilocalories: Double) {
        self.weekday = weekday
        self.kind = kind
        self.status = status
        self.minutes = minutes
        self.kilocalories = kilocalories
    }

    /// Lo que aporta a la métrica: un entrenamiento, sus minutos o sus calorías.
    public func value(_ metric: WeekMetric) -> Double {
        switch metric {
        case .workouts: 1
        case .minutes: minutes
        case .calories: kilocalories
        }
    }

    public var isDone: Bool { status == .done }
}

/// Cuánto llevas de la semana en una métrica, cuánto suma lo que toca y si llegas a la meta.
public struct WeekProgress<Kind: Hashable & Sendable>: Sendable {
    /// Un tramo de la barra de la semana.
    public struct Segment: Hashable, Sendable {
        public enum State: Hashable, Sendable {
            /// Hecho: lleno.
            case done
            /// Lo que toca hoy: contorno marcado.
            case today
            /// Planeado para otro día: contorno.
            case planned
            /// Lo que falta para la meta y nada lo cubre: gris.
            case missing
        }

        public var weekday: Int?
        public var kind: Kind?
        public var state: State
        public var weight: Double
    }

    public let metric: WeekMetric
    public let goal: Double
    /// Los entrenamientos de la semana, por día (lo hecho primero dentro de un día).
    public let sessions: [WeekSession<Kind>]

    public init(sessions: [WeekSession<Kind>], metric: WeekMetric, goal: Double) {
        self.metric = metric
        self.goal = max(0, goal)
        self.sessions = sessions.sorted { a, b in
            if a.weekday != b.weekday { return a.weekday < b.weekday }
            return a.isDone && !b.isDone
        }
    }

    /// Lo hecho.
    public var done: Double { sessions.filter(\.isDone).reduce(0) { $0 + $1.value(metric) } }
    /// Lo que suma lo que toca (hoy y lo planeado).
    public var pending: Double { sessions.filter { !$0.isDone }.reduce(0) { $0 + $1.value(metric) } }
    /// A dónde llegas si haces lo que toca.
    public var projected: Double { done + pending }
    public var reachesGoal: Bool { projected >= goal }
    /// Lo que falta aunque hagas todo lo que toca.
    public var shortfall: Double { max(0, goal - projected) }
    /// Lo que falta para la meta con lo hecho hasta ahora.
    public var remaining: Double { max(0, goal - done) }

    /// Los días que todavía tocan, en orden (hoy primero): "Con lo que toca hoy y el sábado…".
    public var pendingWeekdays: [Int] {
        var seen: [Int] = []
        for session in sessions where !session.isDone && !seen.contains(session.weekday) { seen.append(session.weekday) }
        return seen
    }

    /// ¿Lo que toca incluye hoy?
    public var includesToday: Bool { sessions.contains { $0.status == .today } }

    /// La barra: un tramo por entrenamiento, del ancho de lo que aporta, y el gris de lo que falta.
    public var segments: [Segment] {
        var result = sessions.map { session in
            Segment(weekday: session.weekday, kind: session.kind,
                    state: session.status == .done ? .done : session.status == .today ? .today : .planned,
                    weight: session.value(metric))
        }
        if shortfall > 0 { result.append(Segment(weekday: nil, kind: nil, state: .missing, weight: shortfall)) }
        return result.filter { $0.weight > 0 }
    }

    /// Dónde va la raya de la meta, de 0 a 1 del ancho de la barra.
    public var goalFraction: Double {
        let total = max(goal, projected)
        return total > 0 ? goal / total : 1
    }
}

// MARK: - Series por músculo

/// Series de un músculo que aporta un entrenamiento de un tipo.
public struct MuscleSets<Kind: Hashable & Sendable, Muscle: Hashable & Sendable>: Hashable, Sendable {
    public var muscle: Muscle
    public var kind: Kind
    public var sets: Int

    public init(muscle: Muscle, kind: Kind, sets: Int) {
        self.muscle = muscle
        self.kind = kind
        self.sets = sets
    }
}

/// Series por músculo de la semana: lo hecho (en el color del tipo de la sesión) y lo que toca, contra un mínimo útil.
public struct MuscleVolume<Kind: Hashable & Sendable, Muscle: Hashable & Sendable>: Sendable {
    public struct Row: Hashable, Sendable {
        public var muscle: Muscle
        /// Un elemento por serie hecha: el tipo de la sesión donde se hizo, en orden.
        public var done: [Kind]
        /// Un elemento por serie que toca esta semana.
        public var planned: [Kind]

        public var count: Int { done.count + planned.count }
    }

    public let rows: [Row]
    /// Series por músculo a la semana que se consideran el mínimo útil (10 por omisión).
    public let goal: Int

    /// - Parameters:
    ///   - muscles: los músculos que se muestran, en orden (aunque no tengan series).
    ///   - done: lo hecho, en el orden en que pasó.
    ///   - planned: lo que toca, en el orden de los días.
    public init(muscles: [Muscle], done: [MuscleSets<Kind, Muscle>], planned: [MuscleSets<Kind, Muscle>], goal: Int) {
        self.goal = goal
        rows = muscles.map { muscle in
            Row(muscle: muscle,
                done: done.filter { $0.muscle == muscle }.flatMap { Array(repeating: $0.kind, count: max(0, $0.sets)) },
                planned: planned.filter { $0.muscle == muscle }.flatMap { Array(repeating: $0.kind, count: max(0, $0.sets)) })
        }
    }

    /// Dónde cae un músculo contra la zona buena.
    public enum Level: Sendable { case short, even, over }

    /// El tope de la zona buena: el doble del mínimo (10 → 20 series). Arriba de eso ya no suma y cansa.
    public var ceiling: Int { goal * 2 }

    public func isShort(_ row: Row) -> Bool { row.count < goal }
    public func isOver(_ row: Row) -> Bool { row.count > ceiling }
    public func level(_ row: Row) -> Level { isShort(row) ? .short : isOver(row) ? .over : .even }
    /// Los que se pasan del tope, en el orden de las filas.
    public var overRows: [Row] { rows.filter(isOver) }
    /// Los que no llegan al mínimo ni con lo que toca, en el orden de las filas.
    public var shortRows: [Row] { rows.filter(isShort) }
    public var doneTotal: Int { rows.reduce(0) { $0 + $1.done.count } }
    public var plannedTotal: Int { rows.reduce(0) { $0 + $1.planned.count } }
}

// MARK: - Constancia

/// La constancia: un punto por día de las últimas semanas, una columna por semana (de lunes a domingo).
public struct ConsistencyCalendar<Kind: Hashable & Sendable>: Sendable {
    public enum Cell: Hashable, Sendable {
        /// Se entrenó: el punto grande en el color del tipo.
        case done(Kind)
        /// No se entrenó: el puntito.
        case rest
        /// Hoy, todavía sin entrenar: aro del tipo que toca (o nada si hoy es descanso).
        case today(Kind?)
        /// Días que no han llegado: vacío.
        case future
    }

    public struct Day: Hashable, Sendable {
        public var date: Date
        public var cell: Cell
        /// Semana (0 = la más vieja) y día desde el lunes (0 = lunes).
        public var column: Int
        public var row: Int
    }

    /// Una etiqueta de mes arriba de la columna donde empieza (la primera semana con lunes del 1 al 7).
    public struct MonthLabel: Hashable, Sendable {
        public var column: Int
        public var date: Date
    }

    public let columns: [[Day]]
    public let months: [MonthLabel]

    /// - Parameters:
    ///   - today: el día de hoy (la última columna es su semana).
    /// - weeks: cuántas semanas se muestran (17 en el diseño).
    ///   - workouts: lo hecho, por fecha. Si un día tiene varios, cuenta el último.
    ///   - todayPlan: lo que toca hoy, si algo.
    ///   - labelSpan: columnas que ocupa una etiqueta de mes; no se pone etiqueta si no cabe.
    public init(today: Date, weeks: Int = 17, calendar: Calendar, workouts: [(date: Date, kind: Kind)], todayPlan: Kind?,
                labelSpan: Int = 4) {
        let start = calendar.startOfDay(for: today)
        let todayIndex = Self.mondayIndex(start, calendar: calendar)
        let thisMonday = calendar.date(byAdding: .day, value: -todayIndex, to: start) ?? start
        var byDay: [Date: Kind] = [:]
        for workout in workouts.sorted(by: { $0.date < $1.date }) {
            byDay[calendar.startOfDay(for: workout.date)] = workout.kind
        }
        var columns: [[Day]] = []
        var months: [MonthLabel] = []
        for column in 0..<max(1, weeks) {
            let offset = column - (weeks - 1)
            guard let monday = calendar.date(byAdding: .day, value: offset * 7, to: thisMonday) else { continue }
            if calendar.component(.day, from: monday) <= 7, column <= weeks - labelSpan {
                months.append(MonthLabel(column: column, date: monday))
            }
            var days: [Day] = []
            for row in 0..<7 {
                guard let date = calendar.date(byAdding: .day, value: row, to: monday) else { continue }
                let cell: Cell
                if let kind = byDay[date] {
                    cell = .done(kind)
                } else if date == start {
                    cell = .today(todayPlan)
                } else if date > start {
                    cell = .future
                } else {
                    cell = .rest
                }
                days.append(Day(date: date, cell: cell, column: column, row: row))
            }
            columns.append(days)
        }
        self.columns = columns
        self.months = months
    }

    public var days: [Day] { columns.flatMap { $0 } }

    /// Días entrenados en el calendario.
    public var activeDays: Int {
        days.filter { if case .done = $0.cell { true } else { false } }.count
    }

    /// Semanas con al menos un entrenamiento.
    public var activeWeeks: Int {
        columns.filter { $0.contains { if case .done = $0.cell { true } else { false } } }.count
    }

    /// El día de una fecha, si está en el calendario.
    public func day(on date: Date, calendar: Calendar) -> Day? {
        days.first { calendar.isDate($0.date, inSameDayAs: date) }
    }

    /// 0 = lunes … 6 = domingo, sin importar el primer día de la semana del calendario.
    static func mondayIndex(_ date: Date, calendar: Calendar) -> Int {
        (calendar.component(.weekday, from: date) + 5) % 7
    }
}

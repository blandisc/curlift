import Foundation

// Hoy v10: la racha de Constancia, el próximo récord y mover un día de la semana. Lógica pura; la app junta los datos.

// MARK: - Semanas seguidas

/// "6 semanas seguidas": cuántas semanas seguidas, hacia atrás, cumplieron la meta de sesiones.
///
/// La semana en curso cuenta solo si ya cumplió; si todavía no, la racha se cuenta desde la semana pasada (no se rompe
/// por una semana que no ha terminado).
public enum WeekStreak {
    /// - Parameters:
    ///   - workouts: el día de cada entrenamiento terminado (varios el mismo día cuentan como varios).
    ///   - goal: sesiones por semana (la meta de `WeeklyGoals`, o lo planeado si no hay meta). Menos de 1 cuenta como 1.
    ///   - today: hoy (su semana es la semana en curso).
    ///   - calendar: con la semana desde el lunes.
    /// - excused: las semanas en pausa (su lunes; `excusedWeeks`): no rompen la racha ni suman.
    public static func current(workouts: [Date], goal: Int, today: Date, calendar: Calendar, excused: Set<Date> = []) -> Int {
        let goal = max(1, goal)
        guard let thisWeek = calendar.dateInterval(of: .weekOfYear, for: today)?.start else { return 0 }
        var counts: [Date: Int] = [:]
        for date in workouts where date <= today {
            guard let start = calendar.dateInterval(of: .weekOfYear, for: date)?.start else { continue }
            counts[start, default: 0] += 1
        }
        var streak = 0
        var week = thisWeek
        // La semana en curso suma si ya cumplió; si no, no rompe.
        if counts[week, default: 0] >= goal { streak += 1 }
        while let previous = calendar.date(byAdding: .weekOfYear, value: -1, to: week) {
            week = previous
            if counts[week, default: 0] >= goal {
                streak += 1
            } else if !excused.contains(week) {
                break
            }
            // Una semana en pausa sin cumplir: se brinca, sin romper ni sumar. Nunca antes del primer entrenamiento.
            if counts.keys.allSatisfy({ $0 > week }) { break }
        }
        return streak
    }

    /// Los lunes de las semanas que toca una pausa (de `start` a `end`, incluidos).
    public static func excusedWeeks(_ pauses: [ClosedRange<Date>], calendar: Calendar) -> Set<Date> {
        var weeks: Set<Date> = []
        for pause in pauses {
            guard var week = calendar.dateInterval(of: .weekOfYear, for: pause.lowerBound)?.start else { continue }
            while week <= pause.upperBound {
                weeks.insert(week)
                guard let next = calendar.date(byAdding: .weekOfYear, value: 1, to: week) else { break }
                week = next
            }
        }
        return weeks
    }

    /// Cuántos entrenamientos hubo en cada una de las últimas `weeks` semanas, de la más vieja a la semana en curso (las
    /// barritas de Constancia en Entrenar).
    public static func counts(workouts: [Date], weeks: Int, today: Date, calendar: Calendar) -> [Int] {
        guard weeks > 0, let thisWeek = calendar.dateInterval(of: .weekOfYear, for: today)?.start else { return [] }
        var counts: [Date: Int] = [:]
        for date in workouts where date <= today {
            guard let start = calendar.dateInterval(of: .weekOfYear, for: date)?.start else { continue }
            counts[start, default: 0] += 1
        }
        return (0..<weeks).reversed().compactMap { back in
            calendar.date(byAdding: .weekOfYear, value: -back, to: thisWeek).map { counts[$0] ?? 0 }
        }
    }

    /// La mejor racha de siempre: la serie más larga de semanas seguidas que cumplieron la meta (la misma regla que
    /// `current`). La semana en curso cuenta solo si ya cumplió; lo que viene después de hoy no cuenta.
    public static func best(workouts: [Date], goal: Int, today: Date, calendar: Calendar, excused: Set<Date> = []) -> Int {
        let goal = max(1, goal)
        var counts: [Date: Int] = [:]
        for date in workouts where date <= today {
            guard let start = calendar.dateInterval(of: .weekOfYear, for: date)?.start else { continue }
            counts[start, default: 0] += 1
        }
        let met = counts.filter { $0.value >= goal }.keys.sorted()
        var best = 0
        var run = 0
        var previous: Date?
        for week in met {
            // Las semanas en pausa entre dos cumplidas no cortan la serie.
            var next = previous.flatMap { calendar.date(byAdding: .weekOfYear, value: 1, to: $0) }
            while let gap = next, gap < week, excused.contains(gap) {
                next = calendar.date(byAdding: .weekOfYear, value: 1, to: gap)
            }
            run = next == week ? run + 1 : 1
            best = max(best, run)
            previous = week
        }
        return best
    }

    /// Cómo va la semana en curso para la racha: la frase de Constancia ("Racha en riesgo: te faltan 2 y quedan 2 días").
    public enum Outlook: Hashable, Sendable {
        /// La semana en curso ya cumplió la meta.
        case met
        /// Sin racha y sin ninguna antes: faltan `left` sesiones esta semana para empezarla.
        case start(left: Int)
        /// La racha se rompió y hubo una mejor: se retoma.
        case comeback(best: Int)
        /// Hay racha y alcanza con holgura.
        case onTrack(left: Int, daysLeft: Int)
        /// Hay racha y hace falta entrenar cada día que queda.
        case atRisk(left: Int, daysLeft: Int)
        /// Hay racha y ya no alcanzan los días: la racha se corta al terminar la semana.
        case out(left: Int, daysLeft: Int)
    }

    /// - Parameters: los mismos que `current`. Un día cuenta para una sesión: si hoy ya entrenaste, hoy no suma otra.
    public static func outlook(workouts: [Date], goal: Int, today: Date, calendar: Calendar, excused: Set<Date> = []) -> Outlook {
        let goal = max(1, goal)
        let done = counts(workouts: workouts, weeks: 1, today: today, calendar: calendar).last ?? 0
        if done >= goal { return .met }
        let left = goal - done
        let streak = current(workouts: workouts, goal: goal, today: today, calendar: calendar, excused: excused)
        if streak == 0 {
            let best = best(workouts: workouts, goal: goal, today: today, calendar: calendar, excused: excused)
            return best > 0 ? .comeback(best: best) : .start(left: left)
        }
        // Lunes = 1 … domingo = 7.
        let weekday = (calendar.component(.weekday, from: today) + 5) % 7 + 1
        let trainedToday = workouts.contains { $0 <= today && calendar.isDate($0, inSameDayAs: today) }
        let daysLeft = 8 - weekday - (trainedToday ? 1 : 0)
        if left > daysLeft { return .out(left: left, daysLeft: daysLeft) }
        if left == daysLeft { return .atRisk(left: left, daysLeft: daysLeft) }
        return .onTrack(left: left, daysLeft: daysLeft)
    }
}

// MARK: - Próximo récord

/// "Próximo récord · Banca 100 kg · te faltan 2.5 kg": entre los levantamientos con marca, el que está más cerca de
/// superar su mejor peso. La meta es el mejor peso más el incremento mínimo (el paso del equipo); el avance es el peso de
/// la última sesión entre la meta.
public struct NextRecord: Hashable, Sendable {
    /// Un levantamiento con marca.
    public struct Candidate: Hashable, Sendable {
        public var exerciseID: String
        /// El mejor peso de siempre (kilos).
        public var best: Double
        /// El peso más alto de la última sesión (kilos).
        public var last: Double
        /// El incremento mínimo (kilos): el paso del equipo.
        public var increment: Double

        public init(exerciseID: String, best: Double, last: Double, increment: Double) {
            self.exerciseID = exerciseID
            self.best = best
            self.last = last
            self.increment = increment
        }
    }

    public var exerciseID: String
    /// La meta: el mejor más el incremento.
    public var target: Double
    /// La última sesión.
    public var last: Double

    /// Lo que falta para la meta (kilos).
    public var remaining: Double { max(0, target - last) }
    /// La última sesión entre la meta, de 0 a 1.
    public var progress: Double { target > 0 ? min(1, max(0, last / target)) : 0 }

    /// El más cercano: el de mayor avance; en empate, el que pide menos kilos y luego por id (siempre el mismo).
    /// Nil si ninguno tiene marca con peso.
    public static func pick(_ candidates: [Candidate]) -> NextRecord? {
        let options = candidates.filter { $0.best > 0 && $0.last > 0 && $0.increment > 0 }.map {
            NextRecord(exerciseID: $0.exerciseID, target: $0.best + $0.increment, last: $0.last)
        }
        return options.min { a, b in
            if abs(a.progress - b.progress) > 1e-9 { return a.progress > b.progress }
            if abs(a.remaining - b.remaining) > 1e-9 { return a.remaining < b.remaining }
            return a.exerciseID < b.exerciseID
        }
    }
}

// MARK: - Mover un día

/// Un cambio de la semana que se ve, solo esa semana: intercambiar dos días o asignarle una rutina a un día (nil: descanso).
public enum WeekChange<Key: Hashable & Sendable>: Hashable, Sendable {
    case swap(from: Int, to: Int)
    case assign(weekday: Int, key: Key?)
}

/// Mover un día de la semana (Hoy: mantener presionado un día y tocar otro). Las rutinas de los dos días se
/// intercambian solo esa semana; si el otro era descanso, la rutina se pasa y el día de origen queda en descanso.
public enum WeekSwap {
    /// Aplica los intercambios en orden. `plan` es día de la semana (1 = lunes) → rutina; un día sin entrada es descanso.
    public static func apply<Key: Hashable & Sendable>(_ plan: [Int: Key], swaps: [(from: Int, to: Int)]) -> [Int: Key] {
        var result = plan
        for swap in swaps where swap.from != swap.to {
            let a = result[swap.from]
            let b = result[swap.to]
            result[swap.from] = b
            result[swap.to] = a
        }
        return result
    }

    /// Aplica los cambios de la semana en orden: intercambios y días asignados (`WeekChange`).
    public static func apply<Key: Hashable & Sendable>(_ plan: [Int: Key], changes: [WeekChange<Key>]) -> [Int: Key] {
        var result = plan
        for change in changes {
            switch change {
            case .swap(let from, let to):
                result = apply(result, swaps: [(from: from, to: to)])
            case .assign(let weekday, let key):
                guard (1...7).contains(weekday) else { continue }
                result[weekday] = key
            }
        }
        return result
    }

    /// Si a un día se le puede asignar una rutina solo esa semana: es descanso, de hoy en adelante y sin hacer.
    public static func canAssign<Key>(_ weekday: Int, plan: [Int: Key], todayWeekday: Int, done: Set<Int>) -> Bool {
        (1...7).contains(weekday) && plan[weekday] == nil && weekday >= todayWeekday && !done.contains(weekday)
    }

    /// Si se puede mover de `from` a `to`: el origen tiene rutina, el destino es otro día, de hoy en adelante y sin hacer.
    /// - Parameters:
    ///   - todayWeekday: el día de hoy (1 = lunes).
    ///   - done: los días que ya tienen entrenamiento.
    public static func canMove<Key>(from: Int, to: Int, plan: [Int: Key], todayWeekday: Int, done: Set<Int>) -> Bool {
        from != to && plan[from] != nil && from >= todayWeekday && to >= todayWeekday && !done.contains(to) && !done.contains(from)
            && (1...7).contains(to)
    }
}

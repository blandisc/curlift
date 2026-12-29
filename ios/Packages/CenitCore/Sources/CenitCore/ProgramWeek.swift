import Foundation

// MARK: - La semana de calendario con programa (Hoy)

/// Cómo cae en la semana de calendario lo que falta de la semana del programa.
///
/// Regla, determinista:
/// - Sin programa activo (terminado o en pausa) no reparte nada: manda el plan de cada rutina.
/// - Los días que faltan de la semana del programa se acomodan en orden, de hoy al domingo: cada uno en su día preferido
///   o, si ese día ya pasó (va atrasado), en el primer día libre desde hoy. Así "Hoy toca" es el día que sigue aunque
///   se haya movido de día de la semana.
/// - Si los días del programa llevan descanso entre ellos (5 × 5: lunes, miércoles y viernes), lo atrasado solo cae en
///   esos días y nunca pegado a la última sesión: empezar un viernes pone A el viernes y deja B y C para la semana que
///   entra, no tres días seguidos.
/// - Con descanso entre días, si la semana del programa empezó en otra semana de calendario, lo que falta sigue en los primeros días del
///   programa desde hoy (B el lunes, C el miércoles), sin esperar su día preferido.
/// - Si hoy ya se entrenó el programa, lo que sigue empieza mañana.
/// - Si la semana del programa anterior se cerró en esta misma semana de calendario y la nueva no ha empezado, la
///   nueva empieza la semana que entra (no se amontona en el fin de semana).
public enum ProgramCalendar {
    /// Proyecta solo para mostrar el calendario. No registra sesiones ni cambia el progreso.
    /// Nil devuelve el control a las rutinas normales. Un mapa vacío es una semana activa sin fechas disponibles.
    public static func forecast(program: Program, status: ProgramStatus, today: Date, calendar: Calendar,
                                weekOffset: Int) -> [Int: String]? {
        projection(program: program, status: status, today: today, calendar: calendar, weekOffset: weekOffset)?.days
    }

    /// Lo mismo, con la semana del programa a la que pertenecen esos días (para los que se alternan: `Program.inWeek(_:)`).
    public static func projection(program: Program, status: ProgramStatus, today: Date, calendar: Calendar,
                                  weekOffset: Int) -> (week: Int, days: [Int: String])? {
        guard weekOffset >= 0, status.nextDay(in: program) != nil else { return nil }
        var projected = status
        var date = calendar.startOfDay(for: today)
        for _ in 0..<weekOffset {
            guard let index = projected.weeks.firstIndex(where: { $0.index == projected.currentWeek }) else { return nil }
            let scheduled = upcoming(program: program, status: projected, today: date, calendar: calendar)
            let weekday = ProgramSchedule.mondayBasedWeekday(date, calendar: calendar)
            for (slot, id) in scheduled {
                guard let day = projected.weeks[index].days.firstIndex(where: { $0.dayID == id }) else { continue }
                projected.weeks[index].days[day].state = .done
                projected.weeks[index].days[day].date = calendar.date(byAdding: .day, value: slot - weekday, to: date)
            }
            guard let week = projected.weeks.first(where: { !$0.isComplete }),
                  let next = week.days.first(where: { $0.state != .done }),
                  let monday = calendar.date(byAdding: .day, value: 8 - weekday, to: date) else { return nil }
            projected.currentWeek = week.index
            projected.nextDayID = next.dayID
            date = monday
        }
        return (projected.currentWeek, upcoming(program: program, status: projected, today: date, calendar: calendar))
    }

    /// Los días del programa que tocan de hoy al domingo: día de la semana (1 = lunes … 7 = domingo) → `ProgramDay.id`.
    public static func upcoming(program: Program, status: ProgramStatus, today: Date, calendar: Calendar) -> [Int: String] {
        guard status.nextDay(in: program) != nil,
              let week = status.weeks.first(where: { $0.index == status.currentWeek }) else { return [:] }
        let doneDates = status.weeks.flatMap(\.days).compactMap(\.date)
        let doneToday = doneDates.contains { calendar.isDate($0, inSameDayAs: today) }
        let startedThisWeek = week.days.contains { $0.date != nil }
        let closedThisWeek = doneDates.contains { calendar.isDate($0, equalTo: today, toGranularity: .weekOfYear) }
        // La semana del programa anterior se cerró en esta semana de calendario: la nueva empieza el lunes que entra.
        if status.currentWeek > 1, !startedThisWeek, closedThisWeek { return [:] }
        let remaining = program.days.filter { day in week.days.contains { $0.dayID == day.id && $0.state != .done } }
        let todayWeekday = ProgramSchedule.mondayBasedWeekday(today, calendar: calendar)
        let gap = restGap(program)
        let allowed: Set<Int> = gap > 1 ? Set(program.days.compactMap(\.preferredWeekday)) : Set(1...7)
        var cursor = todayWeekday + (doneToday ? 1 : 0)
        // Con descanso entre días: nunca pegado a la última sesión hecha (aunque haya sido otro día de la semana).
        if gap > 1, let last = doneDates.max() {
            let days = calendar.dateComponents([.day], from: calendar.startOfDay(for: last),
                                               to: calendar.startOfDay(for: today)).day ?? 0
            cursor = max(cursor, todayWeekday + gap - days)
        }
        // La semana del programa viene de otra semana de calendario: lo que falta no espera su día preferido.
        let behind = gap > 1 && week.days.contains { day in
            day.date.map { $0 < today && !calendar.isDate($0, equalTo: today, toGranularity: .weekOfYear) } ?? false
        }
        var result: [Int: String] = [:]
        for day in remaining {
            let lower = behind ? cursor : max(cursor, day.preferredWeekday ?? cursor)
            guard lower <= 7, let slot = (lower...7).first(where: allowed.contains) else { break }
            result[slot] = day.id
            cursor = slot + gap
        }
        return result
    }

    /// Los días que separan las sesiones del programa: el menor salto entre sus días preferidos (contando del último al
    /// primero de la semana siguiente). 1 si se pueden hacer seguidos o si no trae días.
    public static func restGap(_ program: Program) -> Int {
        let weekdays = Set(program.days.compactMap(\.preferredWeekday)).sorted()
        guard weekdays.count > 1, let first = weekdays.first, let last = weekdays.last else { return 1 }
        let steps = zip(weekdays.dropFirst(), weekdays).map { $0 - $1 } + [first + 7 - last]
        return max(1, steps.min() ?? 1)
    }
}

// MARK: - El Training Max al cerrar el ciclo (5/3/1)

/// La AMRAP de un ejercicio en una semana del programa: las reps que salieron en la serie "tantas como puedas".
public struct ProgramAMRAP: Codable, Hashable, Sendable {
    public var exerciseKey: String
    public var week: Int
    public var weight: Double
    public var reps: Int

    public init(exerciseKey: String, week: Int, weight: Double, reps: Int) {
        self.exerciseKey = exerciseKey
        self.week = week
        self.weight = weight
        self.reps = reps
    }
}

/// Un cambio del Training Max al cerrar un ciclo, con su porqué (la regla, la AMRAP y el resultado).
public struct TrainingMaxUpdate: Codable, Hashable, Sendable {
    /// El ciclo que se cerró (desde 1).
    public var cycle: Int
    public var exerciseKey: String
    public var previous: Double
    public var trainingMax: Double
    public var reason: ProgressionReason
    /// Cuándo se cerró el ciclo: el fin de la sesión que lo cerró. Nil en los cambios guardados antes de que existiera
    /// (el Fin y Programa usan la fecha para decir "subió hoy" o "subió esta semana").
    public var date: Date? = nil

    public init(cycle: Int, exerciseKey: String, previous: Double, trainingMax: Double, reason: ProgressionReason,
                date: Date? = nil) {
        self.cycle = cycle
        self.exerciseKey = exerciseKey
        self.previous = previous
        self.trainingMax = trainingMax
        self.reason = reason
        self.date = date
    }

    public var change: ProgressionChange { trainingMax > previous + 1e-9 ? .increase : .hold }

    /// Las reps de la AMRAP con que se cerró el ciclo y las que pedía la regla para subir. Nil si el cambio no viene de
    /// cerrar un ciclo.
    public var amrap: (reps: Int, minimum: Int)? {
        guard case .trainingMaxCycle(_, let reps, let minimum) = reason.trigger else { return nil }
        return (reps, minimum)
    }
}

/// Cierra los ciclos del 5/3/1: al terminar la última semana de un ciclo, el Training Max de cada ejercicio por porcentaje
/// sube con `Progression.nextTrainingMax` si su AMRAP llegó al mínimo. Determinista y nunca dos veces el mismo ciclo.
public enum TrainingMaxCycle {
    /// Semanas por ciclo de una regla: las del programa, o las de su tabla.
    public static func cycleLength(program: Program, rule: ProgressionRule) -> Int? {
        guard case .percentOfTrainingMax(let weeks, _, _) = rule else { return nil }
        let length = program.cycleLength ?? weeks.count
        return length > 0 ? length : nil
    }

    /// Los ciclos cerrados: los que tienen completa su última semana (o la última del programa, si es más corto).
    public static func closedCycles(length: Int, status: ProgramStatus) -> [Int] {
        guard length > 0 else { return [] }
        let cycles = (status.weeksCount + length - 1) / length
        return (1...max(1, cycles)).filter { cycle in
            let last = min(cycle * length, status.weeksCount)
            return status.weeks.first { $0.index == last }?.isComplete == true
        }
    }

    /// Aplica los ciclos cerrados que todavía no se aplicaron (`applied`: "ejercicio#ciclo"). Devuelve los Training Max
    /// nuevos, los cambios (con su `reason` y la fecha `date` del cierre) y las marcas aplicadas. Un ejercicio sin Training
    /// Max no cambia.
    public static func apply(program: Program, status: ProgramStatus, trainingMaxes: [String: Double], applied: Set<String>,
                             amraps: [ProgramAMRAP], equipment: LoadEquipment = .free, date: Date? = nil)
        -> (trainingMaxes: [String: Double], updates: [TrainingMaxUpdate], applied: Set<String>) {
        var maxes = trainingMaxes
        var marks = applied
        var updates: [TrainingMaxUpdate] = []
        for (key, exercise) in program.exercisesByKey.sorted(by: { $0.key < $1.key }) {
            guard let length = cycleLength(program: program, rule: exercise.rule) else { continue }
            for cycle in closedCycles(length: length, status: status) {
                let mark = Self.mark(key, cycle: cycle)
                guard !marks.contains(mark), let current = maxes[key] else { continue }
                let weeks = ((cycle - 1) * length + 1)...min(cycle * length, status.weeksCount)
                // La AMRAP de la última semana pesada del ciclo (la que tenga AMRAP más tarde).
                let amrap = amraps.filter { $0.exerciseKey == key && weeks.contains($0.week) }
                    .max { ($0.week, $0.reps) < ($1.week, $1.reps) }
                let result = Progression.nextTrainingMax(current: current, rule: exercise.rule, amrapReps: amrap?.reps ?? 0)
                let input = amrap.map { [SetPerformance(weight: $0.weight, reps: $0.reps)] } ?? []
                let reason = ProgressionReason(rule: exercise.rule, trigger: result.trigger, input: input,
                                               unroundedWeight: result.trainingMax, equipment: equipment)
                maxes[key] = result.trainingMax
                marks.insert(mark)
                updates.append(TrainingMaxUpdate(cycle: cycle, exerciseKey: key, previous: current,
                                                 trainingMax: result.trainingMax, reason: reason, date: date))
            }
        }
        return (maxes, updates, marks)
    }

    public static func mark(_ exerciseKey: String, cycle: Int) -> String { "\(exerciseKey)#\(cycle)" }
}

/// Qué tan reciente es un cambio del Training Max: Programa lo pinta en el color del tipo durante esa semana.
public enum TrainingMaxRecency: Hashable, Sendable {
    /// Se cerró hoy ("subió hoy").
    case today
    /// Se cerró otro día de esta misma semana ("subió esta semana").
    case thisWeek
}

extension TrainingMaxUpdate {
    /// Hoy, esta semana o nada (de otra semana, del futuro o sin fecha). La semana es la de `calendar` (la de la app
    /// empieza en lunes).
    public func recency(now: Date, calendar: Calendar) -> TrainingMaxRecency? {
        guard let date, date <= now else { return nil }
        if calendar.isDate(date, inSameDayAs: now) { return .today }
        return calendar.isDate(date, equalTo: now, toGranularity: .weekOfYear) ? .thisWeek : nil
    }
}

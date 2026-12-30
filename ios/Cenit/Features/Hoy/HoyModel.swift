import Foundation
import SwiftData
import CenitCore
import CenitDesign

/// Lo que muestra Hoy, calculado de las rutinas, el historial y el plan de la semana.
@MainActor
struct HoyData {
    // Vive lo mismo que la instantánea de HoyKey (día, idioma, guardados y plan).
    let labels = HoyDayLabels()

    /// Un día de la tira de la semana.
    struct Day: Identifiable, Hashable {
        /// `missed`: tocaba en un día que ya pasó (esta semana, desde que empezaste) y no se hizo. Sigue planeado: entrenar
        /// otro día no lo vuelve descanso.
        enum Kind: Hashable { case done, today, planned, missed, rest }
        var id: Date { date }
        var date: Date
        var kind: Kind
        /// La rutina planeada o la que se hizo.
        var routineKey: String?
        var type: TrainingType?
        /// El entrenamiento de un día hecho ("Ver resumen" abre su Sesión pasada).
        var workoutID: PersistentIdentifier?
        var workoutName: String?
        /// Lo que duró, si está hecho.
        var minutes: Int?
        /// Hecho hoy ("Ya entrenaste hoy"): las series de trabajo y los récords de esa sesión.
        var doneSets: Int?
        /// Las series de trabajo de un día hecho que ya pasó.
        var pastSets: Int?
        var doneRecords: Int?

        /// Identifica la sugerencia, incluso si se vuelve a abrir la app.
        var returnSuggestionID: String { "\(date.timeIntervalSinceReferenceDate)|\(routineKey ?? "")" }

        /// El entrenamiento de hoy ya terminó.
        var isDoneToday: Bool { kind == .done && doneSets != nil }
    }

    /// Un entrenamiento terminado, para saber qué cambios de la semana siguen en pie.
    struct Finished: Hashable, Sendable {
        var date: Date
        var key: String
    }

    /// Un cambio de una semana (`DaySwap`), como valor: un intercambio de días o, con `routineKey`, una asignación.
    struct Swap: Hashable, Sendable {
        var weekStart: Date
        var from: Int
        var to: Int
        var createdAt: Date = .distantPast
        var routineKey: String? = nil

        /// El lunes se guardó con la hora de donde estabas: en otro huso cae unas horas antes o después y sigue siendo la misma semana.
        static func isSameWeek(_ a: Date, _ b: Date) -> Bool { abs(a.timeIntervalSince(b)) < 36 * 3_600 }

        /// Un día pendiente puede haberse desplazado automáticamente desde que se guardó
        /// el intercambio. Conservar el destino elegido sin mandar la sesión de vuelta al pasado.
        /// - Parameters:
        ///   - finished: lo que ya entrenaste.
        ///   - program: las rutinas del programa activo, que se acomodan solas en cuanto haces una.
        ///   - counted: los días que el programa ya cuenta como hechos. Una sesión que dejaste a la mitad no cuenta.
        static func applicable(_ swaps: [Self], weekStart: Date, now: Date, shifted: [Int: Int], finished: [Finished] = [],
                               program: Set<String> = [], counted: [Date] = []) -> [Self] {
            let calendar = WeekPlan.calendar
            let today = WeekPlan.mondayBasedWeekday(now)
            var ordered = swaps.filter { isSameWeek($0.weekStart, weekStart) && ($0.from >= 0 || $0.holds(in: swaps, now: now, finished: finished, program: program)) }
                .sorted { $0.createdAt < $1.createdAt }
            guard let first = WeekPlan.week(containing: now).first, calendar.isDate(weekStart, inSameDayAs: first)
            else { return ordered }
            // Los días en que ya hiciste algo del programa: él ya acomodó lo que falta contando con eso.
            let done = Set(counted.filter { isSameWeek(weekStart, WeekPlan.week(containing: $0).first ?? .distantPast) }.map { WeekPlan.mondayBasedWeekday($0) })
            let passed = { (day: Int) in day < today || done.contains(day) }
            var settled: Set<Int> = []
            for i in ordered.indices where ordered[i].routineKey == nil && ordered[i].from > 0 {
                let from = ordered[i].from
                let to = ordered[i].to
                if passed(from), let slot = shifted[from] {
                    ordered[i].from = slot
                    if passed(to) { ordered[i].to = slot }
                } else if passed(to), let slot = shifted[to] {
                    ordered[i].to = slot
                    if passed(from) { ordered[i].from = slot }
                } else if done.contains(from) != done.contains(to), !passed(from) || !passed(to) {
                    // Aplicarlo otra vez mandaría a un día que ya pasó lo que el programa puso en el que falta.
                    settled.insert(i)
                }
            }
            return ordered.enumerated().filter { !settled.contains($0.offset) }.map(\.element)
        }

        /// La segunda mitad de «Hacerla hoy» con una rutina de la semana que viene: su día queda libre (o con la que hoy tenías).
        /// `from` es el día en que la trajiste, en negativo. Vale mientras esa rutina siga puesta de hoy en adelante, y para
        /// siempre si la hiciste. Si no la hiciste, regresa sola a su día: nunca se pierde.
        private func holds(in swaps: [Self], now: Date, finished: [Finished], program: Set<String>) -> Bool {
            guard let origin = swaps.first(where: { $0.from == 0 && $0.to == -from && $0.createdAt == createdAt && $0.weekStart < weekStart }),
                  let key = origin.routineKey else { return false }
            let calendar = WeekPlan.calendar
            let brought = calendar.date(byAdding: .day, value: origin.to - 1, to: calendar.startOfDay(for: origin.weekStart)) ?? origin.weekStart
            if finished.contains(where: { $0.key == key && $0.date >= brought && $0.date < weekStart }) {
                // El programa ya la cuenta como hecha y acomoda lo que sigue.
                return !program.contains(routineKey ?? key)
            }
            guard now < weekStart else { return false }
            var place: Int? = origin.to
            for later in swaps.filter({ $0.from >= 0 && $0.createdAt > createdAt && Self.isSameWeek($0.weekStart, origin.weekStart) })
                .sorted(by: { $0.createdAt < $1.createdAt }) {
                if later.routineKey != nil {
                    if later.to == place { place = nil }
                } else if later.from == place { place = later.to } else if later.to == place { place = later.from }
            }
            return place.map { $0 >= WeekPlan.mondayBasedWeekday(now) } ?? false
        }

        var change: WeekChange<String> {
            if let routineKey { return .assign(weekday: to, key: routineKey) }
            return from < 0 ? .assign(weekday: to, key: nil) : .swap(from: from, to: to)
        }
    }

    let now: Date
    let days: [Day]
    let weekNumber: Int
    let routines: [Routine]
    let history: TrainingHistory
    /// La semana que se ve: 0 es la actual, −1 la pasada, 1 la que viene.
    let weekOffset: Int
    /// El lunes de la semana que se ve.
    let weekStart: Date
    /// Lo que tocaba cada día antes de tus cambios de esta semana (1 = lunes).
    let original: [Int: String]
    /// Tienes rutinas y ninguna tiene día (ni un programa se los pone): un día sin rutina no es descanso, tú eliges.
    let choosesDaily: Bool

    /// - Parameters:
    ///   - program: el programa activo (`ProgramStore.active`). Si está en curso, "Hoy toca" y lo que falta de la
    ///     semana salen de su avance (`ProgramEngine.today` y `ProgramCalendar`): el día que sigue, aunque se haya movido de
    ///     día. Las rutinas que no son del programa siguen en sus días. Sin programa, o en pausa, manda el plan de cada rutina.
    ///   - weekOffset: la semana que se ve (Hoy v10: deslizar a los lados). Las pasadas salen del historial; las que
    ///     vienen, del plan.
    ///   - swaps: los días movidos (`DaySwap`); solo cuentan los de la semana que se ve, en orden.
    ///   - startedAt: cuándo empezaste (al terminar "Antes de empezar"). Lo planeado de esta semana que ya pasó sale "sin
    ///     hacer" desde ese día o desde el primer entrenamiento, el que sea antes; lo de antes de empezar es descanso.
    ///   - countsRecords: contar los récords de hoy recorre todo el historial; Entrenar lo pide cuando ya se leyó.
    init(now: Date, routines: [Routine], workouts: [Workout], program: EnrolledProgram? = nil, weekOffset: Int = 0,
         swaps: [Swap] = [], startedAt: Date? = nil, countsRecords: Bool = true) {
        self.now = now
        self.routines = routines
        self.weekOffset = weekOffset
        // El resumen debe abrir la sesión más reciente incluso si SwiftData entrega otro orden.
        let finished = workouts.filter { $0.endedAt != nil && $0.startedAt < now }.sorted {
            if $0.startedAt != $1.startedAt { return $0.startedAt < $1.startedAt }
            return ($0.endedAt ?? .distantPast) < ($1.endedAt ?? .distantPast)
        }
        history = TrainingHistory(workouts: finished)
        weekNumber = WeekPlan.weekNumber(of: now, firstWorkout: history.firstDate)
        let calendar = WeekPlan.calendar
        let today = calendar.startOfDay(for: now)
        let byKey = Dictionary(routines.map { ($0.key, $0) }, uniquingKeysWith: { a, _ in a })
        let typeOf: (String) -> TrainingType? = { byKey[$0]?.trainingType }
        let schedule = Self.programSchedule(program, workouts: workouts, now: now, weekOffset: weekOffset)
        choosesDaily = !schedule.isActive && !routines.isEmpty && routines.allSatisfy { $0.weekdays.isEmpty }
        let others = routines.filter { !schedule.routineKeys.contains($0.key) }
        let shown = calendar.date(byAdding: .weekOfYear, value: weekOffset, to: now) ?? now
        let week = WeekPlan.week(containing: shown)
        weekStart = week.first.map { calendar.startOfDay(for: $0) } ?? today
        // Lo planeado de cada día, con los días movidos de esta semana encima.
        var plan: [Int: String] = [:]
        for date in week {
            let weekday = WeekPlan.mondayBasedWeekday(date)
            plan[weekday] = schedule.isActive
                ? schedule.byWeekday[weekday] ?? WeekPlan.plannedRoutineKey(on: date, routines: others)
                : WeekPlan.plannedRoutineKey(on: date, routines: routines)
        }
        let start = weekStart
        let mine = Swap.applicable(swaps, weekStart: start, now: now, shifted: schedule.shifted,
                                    finished: finished.map { Finished(date: $0.startedAt, key: $0.routineKey) }, program: schedule.routineKeys, counted: schedule.counted)
        original = plan
        plan = WeekSwap.apply(plan, changes: mine.map(\.change))
        // Desde cuándo lo planeado que pasó cuenta como "sin hacer" (solo en la semana actual: las pasadas salen del historial).
        let since = [startedAt, history.firstDate].compactMap { $0 }.min().map { calendar.startOfDay(for: $0) }
        days = week.map { date in
            let planned = plan[WeekPlan.mondayBasedWeekday(date)]
            if date < today, let workout = finished.last(where: { calendar.isDate($0.startedAt, inSameDayAs: date) }) {
                return Day(date: date, kind: .done, routineKey: workout.routineKey, type: workout.trainingType,
                           workoutID: workout.persistentModelID, workoutName: workout.routineName, minutes: workout.endedAt.map { Int(($0.timeIntervalSince(workout.startedAt) / 60).rounded()) },
                           pastSets: weekOffset == 0 ? workout.sortedSets.filter { $0.kind.isWorking }.count : nil)
            }
            if calendar.isDate(date, inSameDayAs: today) {
                // Ya entrenaste hoy: el día se llena con lo que hiciste (la duración real, las series y los récords).
                if let workout = finished.last(where: { calendar.isDate($0.startedAt, inSameDayAs: date) }) {
                    return Day(date: date, kind: .done, routineKey: workout.routineKey,
                               type: workout.trainingType, workoutID: workout.persistentModelID, workoutName: workout.routineName,
                               minutes: workout.endedAt.map { Int(($0.timeIntervalSince(workout.startedAt) / 60).rounded()) },
                               doneSets: workout.sortedSets.filter { $0.kind.isWorking }.count,
                               doneRecords: countsRecords ? Self.recordCount(of: workout, in: finished) : nil)
                }
                return Day(date: date, kind: planned == nil ? .rest : .today, routineKey: planned,
                           type: planned.flatMap(typeOf))
            }
            if date > today, let planned {
                return Day(date: date, kind: .planned, routineKey: planned, type: typeOf(planned))
            }
            if weekOffset == 0, date < today, let planned, let since, date >= since {
                return Day(date: date, kind: .missed, routineKey: planned, type: typeOf(planned))
            }
            return Day(date: date, kind: .rest)
        }
    }

    /// La semana leída del almacén, con el programa y los días movidos. Todo lo que diga qué toca fuera de Hoy (el reloj, el
    /// widget, los atajos) sale de aquí: así ninguno contradice a la pantalla.
    static func load(in context: ModelContext, now: Date, weekOffset: Int = 0, countsRecords: Bool = true) -> HoyData {
        HoyData(now: now, routines: (try? context.fetch(FetchDescriptor<Routine>(sortBy: [SortDescriptor(\.createdAt)]))) ?? [],
                workouts: (try? context.fetch(FetchDescriptor<Workout>(sortBy: [SortDescriptor(\.startedAt)]))) ?? [],
                program: ProgramStore.active(in: context), weekOffset: weekOffset,
                swaps: ((try? context.fetch(FetchDescriptor<DaySwap>(sortBy: [SortDescriptor(\.createdAt)]))) ?? []).map(\.value),
                countsRecords: countsRecords)
    }

    /// Los ejercicios con récord en una sesión, contra todo lo de antes (lo mismo que cuenta el Historial).
    static func recordCount(of workout: Workout, in finished: [Workout]) -> Int {
        return WorkoutDigest.timeline(of: finished.sorted { $0.startedAt < $1.startedAt }).recordCounts[workout.persistentModelID] ?? 0
    }

    /// Lo planeado de la semana que se ve, por día (1 = lunes), para mover un día.
    var plan: [Int: String] {
        Dictionary(days.compactMap { day in day.routineKey.map { (WeekPlan.mondayBasedWeekday(day.date), $0) } },
                   uniquingKeysWith: { a, _ in a })
    }

    /// Si se puede mover el día `from` al día `to` (índices de `days`): solo esta semana, de hoy en adelante y sin hacer.
    func canMove(from: Int, to: Int) -> Bool {
        guard weekOffset == 0, days.indices.contains(from), days.indices.contains(to),
              [.today, .planned].contains(days[from].kind) else { return false }
        let done = Set(days.filter { $0.kind == .done }.map { WeekPlan.mondayBasedWeekday($0.date) })
        return WeekSwap.canMove(from: WeekPlan.mondayBasedWeekday(days[from].date), to: WeekPlan.mondayBasedWeekday(days[to].date),
                                plan: plan, todayWeekday: WeekPlan.mondayBasedWeekday(now), done: done)
    }

    // MARK: Asignar un descanso y el equilibrio

    /// Si al día `index` se le puede asignar una rutina solo esa semana: un descanso de hoy en adelante (también en las
    /// semanas que vienen), sin hacer. Llevas una semana o más sin entrenar (la racha se rompió). La portada de hoy lo dice
    /// sin culpa: "Retomas hoy".
    var isComeback: Bool {
        guard let last = history.workouts.map(\.startedAt).max() else { return false }
        let calendar = WeekPlan.calendar
        let days = calendar.dateComponents([.day], from: calendar.startOfDay(for: last), to: calendar.startOfDay(for: now)).day ?? 0
        return days >= Self.comebackDays
    }

    /// Los días sin entrenar a partir de los cuales hoy "retomas".
    static let comebackDays = 8

    func canAssign(_ index: Int) -> Bool {
        guard weekOffset >= 0, days.indices.contains(index), days[index].kind == .rest, !routines.isEmpty else { return false }
        let today = weekOffset == 0 ? WeekPlan.mondayBasedWeekday(now) : 1
        let done = Set(days.filter { $0.kind == .done }.map { WeekPlan.mondayBasedWeekday($0.date) })
        return WeekSwap.canAssign(WeekPlan.mondayBasedWeekday(days[index].date), plan: plan, todayWeekday: today, done: done)
    }

    /// El equilibrio cuenta en medias series, para llevar el ½ de los que ayudan con números enteros.
    static let halves = 2

    /// Una rutina como la lee el equilibrio: sus medias series de trabajo por región y cuántas veces toca.
    static func planned(_ routine: Routine, times: Int) -> PlanBalance<TrainingType, MuscleRegion>.Routine {
        let sets = routine.sortedItems.flatMap { item in
            (item.exercise?.seriesShares ?? [:]).map { region, share in
                MuscleSets(muscle: region, kind: routine.trainingType, sets: Int(Double(item.workingSetCount * halves) * share))
            }
        }
        return .init(key: routine.key, kind: routine.trainingType, timesPerWeek: times, sets: sets)
    }

    /// El equilibrio de la semana que se ve: las series que el plan (con los días movidos y asignados) le da a cada músculo.
    func balance(goal: Int) -> PlanBalance<TrainingType, MuscleRegion> {
        var times: [String: Int] = [:]
        for key in plan.values { times[key, default: 0] += 1 }
        let planned = routines.compactMap { routine in times[routine.key].map { Self.planned(routine, times: $0) } }
        return PlanBalance(muscles: MuscleRegion.allCases, routines: planned, goal: goal * Self.halves)
    }

    /// Una rutina para el menú de un descanso, con sus minutos ("20 min").
    struct AssignmentOption {
        var routine: Routine
        var hint: String
    }

    /// Las rutinas para asignar, por lo que más le falta al equilibrio de la semana.
    func assignmentOptions(goal: Int) -> [AssignmentOption] {
        let balance = balance(goal: goal)
        let ordered = Routine.ordered(routines)
        let byKey = Dictionary(ordered.map { ($0.key, $0) }, uniquingKeysWith: { a, _ in a })
        return balance.rank(ordered.map { Self.planned($0, times: 1) }).compactMap { suggestion in
            guard let routine = byKey[suggestion.key] else { return nil }
            // Solo sus minutos. El orden sigue siendo lo que más empareja tu semana.
            let hint = String(localized: "\(routine.estimatedMinutes) min")
            return AssignmentOption(routine: routine, hint: hint)
        }
    }

    /// Lo que el programa pone en la semana: día de la semana → rutina, y las rutinas que son del programa.
    struct ProgramWeekPlan {
        var isActive = false
        var byWeekday: [Int: String] = [:]
        var shifted: [Int: Int] = [:]

        static func shifts(_ dates: [Int: String], program: Program) -> [Int: Int] {
            var result: [Int: Int] = [:]
            for (slot, id) in dates where program.day(id)?.preferredWeekday != slot {
                if let original = program.day(id)?.preferredWeekday { result[original] = slot }
            }
            return result
        }
        var routineKeys: Set<String> = []
        /// Los días que el programa ya cuenta como hechos.
        var counted: [Date] = []
    }

    static func programSchedule(_ enrolled: EnrolledProgram?, workouts: [Workout], now: Date, weekOffset: Int = 0) -> ProgramWeekPlan {
        guard let enrolled, enrolled.isActive, enrolled.pausedAt == nil, let program = enrolled.program else { return ProgramWeekPlan() }
        let status = ProgramStore.status(of: enrolled, program: program, workouts: workouts, now: now)
        guard let projected = ProgramCalendar.projection(program: program, status: status, today: now, calendar: WeekPlan.calendar,
                                                         weekOffset: weekOffset) else {
            return ProgramWeekPlan()
        }
        let dates = projected.days
        var schedule = ProgramWeekPlan(isActive: true, shifted: ProgramWeekPlan.shifts(dates, program: program),
                                       routineKeys: Set(program.days.compactMap(\.routineKey)), counted: status.weeks.flatMap(\.days).compactMap(\.date))
        for (weekday, dayID) in dates {
            if let key = program.inWeek(projected.week).day(dayID)?.routineKey { schedule.byWeekday[weekday] = key }
        }
        return schedule
    }

    var todayIndex: Int { days.firstIndex { WeekPlan.calendar.isDate($0.date, inSameDayAs: now) } ?? 0 }

    /// Si la semana que se ve es la actual.
    var isCurrentWeek: Bool { weekOffset == 0 }

    /// Cuándo te toca una rutina, para escogerla en Cambiar: el día que viene, el que ya la hiciste, si era la de este día o si
    /// no tiene día.
    func moment(of routine: Routine, changing day: Day) -> String? {
        let calendar = WeekPlan.calendar
        let mine = days.filter { $0.routineKey == routine.key && !calendar.isDate($0.date, inSameDayAs: day.date) }
        if let next = mine.first(where: { [.today, .planned].contains($0.kind) }) {
            return next.kind == .today ? String(localized: "Toca hoy")
                : String(localized: "Toca el \(next.date.formatted(.dateTime.weekday(.wide)))", comment: "Cambiar: el día de esta semana en que ya te toca esa rutina, Toca el sábado")
        }
        if let done = mine.last(where: { $0.kind == .done }) {
            return String(localized: "La hiciste el \(done.date.formatted(.dateTime.weekday(.wide)))", comment: "Cambiar: La hiciste el lunes")
        }
        if day.kind == .today, original[WeekPlan.mondayBasedWeekday(day.date)] == routine.key { return String(localized: "Era la de hoy") }
        return routine.weekdays.isEmpty ? String(localized: "Cuando quieras") : nil
    }

    /// "Pecho · hombro · tríceps": los tres músculos con más series de trabajo de la rutina (en empate, el que va primero).
    static func muscles(of routine: Routine) -> String {
        topMuscles(of: routine).enumerated().map { index, muscle in
            index == 0 ? muscle.localizedName : muscle.localizedName.inSentence
        }.joined(separator: " · ")
    }

    /// Los mismos músculos para la línea de datos de la tarjeta de hoy: "pecho, hombro y tríceps".
    static func muscleList(of routine: Routine) -> String {
        topMuscles(of: routine).map { $0.localizedName.inSentence }.formatted(.list(type: .and))
    }

    /// Los tres músculos con más series de la rutina, en el orden en que aparecen si empatan.
    private static func topMuscles(of routine: Routine) -> [MuscleGroup] {
        var sets: [MuscleGroup: Int] = [:]
        var order: [MuscleGroup] = []
        for item in routine.sortedItems {
            guard let muscle = item.exercise?.muscle else { continue }
            if sets[muscle] == nil { order.append(muscle) }
            sets[muscle, default: 0] += max(1, item.workingSetCount)
        }
        let top = order.enumerated().sorted { a, b in
            let (sa, sb) = (sets[a.element] ?? 0, sets[b.element] ?? 0)
            return sa != sb ? sa > sb : a.offset < b.offset
        }.prefix(3).map(\.element)
        return Array(top)
    }

    func routine(_ key: String?) -> Routine? {
        guard let key else { return nil }
        return routines.first { $0.key == key }
    }

    /// "Octubre · semana 6".
    var subtitle: String {
        let month = now.formatted(.dateTime.month(.wide)).capitalized(with: .autoupdatingCurrent)
        return String(localized: "\(month) · semana \(weekNumber)")
    }

    /// "Lunes 19". La rutina que te toca después de hoy: el primer día planeado de esta semana o de la que sigue, con
    /// "Mañana" o el nombre del día. Sin nada planeado, nil (la tira no lleva etiqueta).
    static func nextUp(now: Date, week: HoyData, following: () -> HoyData) -> (key: String, label: String)? {
        let calendar = WeekPlan.calendar
        let today = calendar.startOfDay(for: now)
        let upcoming = { (data: HoyData) in
            data.days.first { $0.kind == .planned && $0.date > today && $0.routineKey != nil }
        }
        guard let day = upcoming(week) ?? upcoming(following()), let key = day.routineKey else { return nil }
        let tomorrow = calendar.date(byAdding: .day, value: 1, to: today)
        let label = calendar.isDate(day.date, inSameDayAs: tomorrow ?? today) ? String(localized: "Mañana")
            : day.date.formatted(.dateTime.weekday(.wide)).capitalized(with: .autoupdatingCurrent)
        return (key, label)
    }

    static func dayName(_ date: Date) -> String {
        date.formatted(.dateTime.weekday(.wide).day()).replacingOccurrences(of: ",", with: "")
            .capitalized(with: .autoupdatingCurrent)
    }

    /// La inicial del día: L, M, X, J, V, S, D (en inglés M, T, W, T, F, S, S).
    static func dayInitial(_ date: Date) -> String {
        WeekPlan.initial(WeekPlan.mondayBasedWeekday(date))
    }
}

// MARK: - A dónde lleva cada toque de Hoy

/// Los toques de Entrenar que llevan a otra pantalla o pestaña, o empiezan algo: Empezar ya, Ver todas, Explorar programas,
/// las tarjetas de tus rutinas, Ver resumen y Ver rutina.
@MainActor
struct HoyActions {
    let app: AppModel
    let context: ModelContext

    /// Los cuatro de "Empezar ya".
    enum QuickStart: String, CaseIterable, Identifiable {
        case rapido, full, libre, reloj
        var id: String { rawValue }
    }

    /// Lo que pasó al tocar uno de "Empezar ya": empezó (o se abrió la sesión en curso), la sesión libre, o el reloj no se
    /// pudo despertar y hay que decir cómo.
    enum QuickStartOutcome: Equatable {
        case started, freeSession, watchHelp, watchOpened
    }

    /// La rutina de Rápido o Full body: la del ejemplo por su clave; si no está, la más nueva de ese tipo que sea tuya (no de
    /// un programa); y solo si no hay ninguna, la más nueva de un programa. Así Full body no lanza "5 × 5 · A".
    static func routine(for item: QuickStart, in routines: [Routine], programKeys: Set<String> = []) -> Routine? {
        let key: String
        let type: TrainingType
        switch item {
        case .rapido: (key, type) = (Seed.quickKey, .rapido)
        case .full: (key, type) = (Seed.fullKey, .full)
        case .libre, .reloj: return nil
        }
        if let seeded = routines.first(where: { $0.key == key }) { return seeded }
        let ofType = routines.filter { $0.trainingType == type }
        let newest: ([Routine]) -> Routine? = { $0.max { $0.createdAt < $1.createdAt } }
        return newest(ofType.filter { !programKeys.contains($0.key) }) ?? newest(ofType)
    }

    /// Las claves de las rutinas que son de un programa (de cualquier corrida, activa o terminada).
    static func programRoutineKeys(_ days: [EnrolledProgramDay]) -> Set<String> {
        Set(days.map(\.routineKey).filter { !$0.isEmpty })
    }

    static func programRoutineKeys(in context: ModelContext) -> Set<String> {
        programRoutineKeys((try? context.fetch(FetchDescriptor<EnrolledProgramDay>())) ?? [])
    }

    /// La plantilla de Rápido (20 min con mancuernas) o de Full body (la sugerida del Primer día, Full body A), sin pesos
    /// todavía: la primera sesión los aprende.
    static func template(for item: QuickStart, context: ModelContext) -> Routine? {
        switch item {
        case .full:
            let focus = (try? context.fetch(FetchDescriptor<UserProfile>()))?.first?.focus
            return StarterRoutine(goal: focus).materialize(weekdays: [], in: context)
        case .rapido: return QuickTemplate.materialize(in: context)
        case .libre, .reloj: return nil
        }
    }

    func quickStart(_ item: QuickStart, routines: [Routine], openWatch: () -> Bool = { WatchLink.shared.openWatchApp() })
        -> QuickStartOutcome {
        switch item {
        case .rapido, .full:
            // Con otra sesión abierta, `start` pregunta (la misma rutina abierta solo se abre). Sin rutina de ese tipo (una
            // instalación nueva): la plantilla, guardada sin días, y empieza.
            guard let routine = Self.routine(for: item, in: routines, programKeys: Self.programRoutineKeys(in: context))
                    ?? Self.template(for: item, context: context) else {
                return .freeSession
            }
            app.start(routine, context: context)
            return .started
        case .libre:
            return .freeSession
        case .reloj:
            return openWatch() ? .watchOpened : .watchHelp
        }
    }

    /// "Ver todas": Rutinas y programas, empujada en la pila de Entrenar.
    func allRoutines() {
        app.tab = .entrenar
        app.entrenarRoute = .routines
    }

    /// Una tarjeta de tus rutinas o "Ver rutina": el Detalle de rutina, en Entrenar.
    func openRoutine(_ key: String) {
        app.tab = .entrenar
        app.entrenarRoute = .routine(key)
    }

    /// "Explorar programas": Explorar, en Entrenar.
    func explore() {
        app.tab = .entrenar
        app.entrenarRoute = .explore
    }

    /// "Ver resumen" de un día hecho: la Sesión pasada, empujada en Entrenar.
    func openSummary(_ id: PersistentIdentifier) {
        app.tab = .entrenar
        app.entrenarRoute = .session(id)
    }
}

/// Rápido sin rutina: 20 minutos con mancuernas, dos series de cada uno y sin pesos todavía.
@MainActor
enum QuickTemplate {
    static let minutes = 20
    static let items: [(key: String, sets: [SetSpec])] = [
        ("goblet-squat", Array(repeating: .work(0, reps: 10), count: 2)),
        ("db-bench-press", Array(repeating: .work(0, reps: 10), count: 2)),
        ("db-row", Array(repeating: .work(0, reps: 10), count: 2)),
        ("plank", Array(repeating: .timed(seconds: 30), count: 2)),
    ]

    /// La guarda como "Rápido", sin días (o devuelve la que ya existe).
    @discardableResult
    static func materialize(in context: ModelContext) -> Routine? {
        let key = Seed.quickKey
        if let found = try? context.fetch(FetchDescriptor<Routine>(predicate: #Predicate { $0.key == key })).first { return found }
        let routine = Routine(key: key, name: "Rápido", nameEN: "Quick", type: .rapido, estimatedMinutes: minutes)
        context.insert(routine)
        for (order, item) in items.enumerated() {
            let itemKey = item.key
            guard let exercise = try? context.fetch(FetchDescriptor<Exercise>(predicate: #Predicate { $0.key == itemKey })).first
            else { continue }
            let entry = RoutineExercise(order: order, exercise: exercise, progression: .linear(increment: exercise.loadKind.step))
            context.insert(entry)
            entry.routine = routine
            for (n, spec) in item.sets.enumerated() {
                let set = RoutineSet(order: n, spec: spec)
                context.insert(set)
                set.item = entry
            }
        }
        context.saveOrReport()
        return routine
    }
}

/// A dónde lleva la pila de Entrenar: Rutinas y programas ("Ver todas"), el detalle de una rutina, un programa (nil: el
/// activo), Explorar programas, Gimnasios y discos (desde Tu programa) y, desde Cómo vas, sus destinos: el Historial, una
/// Sesión pasada, Tus récords y Metas de la semana.
enum EntrenarRoute: Hashable {
    case routines
    case routine(String)
    case program(String?)
    case explore
    case gyms
    case history
    /// Una Sesión pasada ("Ver resumen" de un día hecho, "La última vez" del detalle, una fila del Historial).
    case session(PersistentIdentifier)
    /// "Todos" en Récords: Tus récords, con el periodo elegido en Tu progreso.
    case records(ProgressPeriod)
    /// "Metas" en Esta semana: Metas de la semana (la pantalla de Tú).
    case goals
}

// MARK: - Demos de la tarjeta de hoy y de Constancia

#if DEBUG || MUESTRA || VACIA
/// `-cenitScreen hoy -cenitHoy hecho | racha-rota | nuevo | sin-dias` (capturas): los estados que piden otro historial.
@MainActor
enum HoyDemo {
    static func prepare(context: ModelContext, today: Date) {
        switch LaunchFlags.string("cenitHoy") {
        case "hecho": finishToday(context: context, today: today)
        case "hecho-sin-record": finishToday(context: context, today: today, records: false)
        case "hecho-sin-rutina": finishToday(context: context, today: today, detached: true)
        case "racha-rota": breakStreak(context: context, today: today)
        case "nombres-largos": longNames(context: context)
        case "con-programa": startProgram(context: context, today: today)
        case "nuevo": keepOnlyLast(context: context)
        case "descansa-hoy": restToday(context: context, today: today)
        case "sin-dias": ((try? context.fetch(FetchDescriptor<Routine>())) ?? []).forEach { $0.weekdays = [] }
        case "nombre-largo":
            let key = Seed.pushKey
            (try? context.fetch(FetchDescriptor<Routine>(predicate: #Predicate { $0.key == key })))?.first?.name = "Empuje pesado con énfasis en hombro"
        default: return
        }
        context.saveOrReport()
    }

    /// Ya entrenaste hoy: Empuje B de 8:30 a 9:22 (52 min), como la vez pasada pero con press banca y press inclinado un
    /// paso más arriba (2 récords).
    static func finishToday(context: ModelContext, today: Date, detached: Bool = false, records: Bool = true) {
        let key = Seed.pushKey
        guard let routine = try? context.fetch(FetchDescriptor<Routine>(predicate: #Predicate { $0.key == key })).first,
              let last = (try? context.fetch(FetchDescriptor<Workout>(sortBy: [SortDescriptor(\.startedAt)])))?
                .last(where: { $0.routineKey == key && $0.endedAt != nil }),
              let start = WeekPlan.calendar.date(bySettingHour: 8, minute: 30, second: 0, of: today) else { return }
        let workout = Workout(startedAt: start, routineName: routine.name, routineKey: routine.key, type: routine.trainingType)
        if detached { workout.routineKey = "archived" }
        workout.endedAt = start.addingTimeInterval(52 * 60)
        workout.activeKilocalories = last.activeKilocalories
        context.insert(workout)
        let stronger: Set<String> = records ? ["bench-press", "incline-db-press"] : []
        workout.sets = last.sortedSets.enumerated().map { order, set in
            let exerciseID = set.exercise?.key ?? set.slot
            var weight = set.weight
            if set.kind.isWorking, stronger.contains(exerciseID), let step = set.exercise?.loadKind.step { weight += step }
            let log = SetLog(ref: SetRef(slot: set.slot, index: set.setIndex), exerciseID: exerciseID, kind: set.kind, side: set.side,
                             performance: SetPerformance(weight: weight, reps: set.reps), seconds: set.seconds,
                             completedAt: start.addingTimeInterval(Double(order) * 140))
            return WorkoutSet(order: order, exercise: set.exercise, log: log, target: nil)
        }
    }

    /// A la mitad de un programa de la lista: lo que has entrenado desde hace cuatro semanas cuenta como sus días.
    static func startProgram(context: ModelContext, today: Date) {
        let calendar = WeekPlan.calendar
        guard let program = ProgramCatalog.program("musculo-5"), let monday = WeekPlan.week(containing: today).first,
              let start = calendar.date(byAdding: .day, value: -28, to: monday) else { return }
        let enrolled = ProgramStore.start(program, context: context, now: start)
        let done = ((try? context.fetch(FetchDescriptor<Workout>(sortBy: [SortDescriptor(\.startedAt)]))) ?? []).filter { $0.endedAt != nil && $0.startedAt >= start }
        for (index, workout) in done.enumerated() {
            workout.programTag = ProgramSessionTag(runID: enrolled.runID, week: index / program.days.count + 1, dayID: program.days[index % program.days.count].id)
        }
    }

    /// Meses de entrenamientos con lo más largo que cabe leer: nombres de ejercicio y de rutina, y pesos de tres cifras con decimal.
    static func longNames(context: ModelContext) {
        let names = ["incline-db-press": ("Press inclinado con mancuernas y pausa", "Paused incline dumbbell press"), "bench-press": ("Press de banca con agarre cerrado", "Close-grip barbell bench press"), "squat": ("Sentadilla con barra y pausa abajo", "Paused barbell back squat"),
                     "deadlift": ("Peso muerto rumano con barra", "Romanian barbell deadlift"), "pull-up": ("Dominadas con lastre, agarre neutro", "Weighted neutral-grip pull-ups")]
        for exercise in (try? context.fetch(FetchDescriptor<Exercise>())) ?? [] {
            guard let name = names[exercise.key] else { continue }
            (exercise.name, exercise.nameEN) = name
            for set in exercise.sets ?? [] where set.weight > 0 { set.weight = set.weight.rounded(.down) + 100.5 }
        }
        for routine in (try? context.fetch(FetchDescriptor<Routine>())) ?? [] where routine.key == Seed.pushKey { routine.name = "Empuje pesado con énfasis en hombro" }
    }

    /// Alguien que empieza (U3c): solo su última sesión terminada.
    static func keepOnlyLast(context: ModelContext) {
        guard let workouts = try? context.fetch(FetchDescriptor<Workout>(sortBy: [SortDescriptor(\.startedAt)])) else { return }
        let finished = workouts.filter { $0.endedAt != nil }
        for workout in finished.dropLast() { context.delete(workout) }
    }

    /// `-cenitScreen hoy -cenitHoy descansa-hoy -cenitToday 2026-12-27`: hoy toca descanso y la semana va en cero. Cuatro
    /// rutinas en cuatro días que no son hoy, ningún programa, seis entrenamientos terminados y 107 series.
    static func restToday(context: ModelContext, today: Date) {
        let calendar = WeekPlan.calendar
        guard let routines = try? context.fetch(FetchDescriptor<Routine>(sortBy: [SortDescriptor(\.createdAt)])),
              let workouts = try? context.fetch(FetchDescriptor<Workout>(sortBy: [SortDescriptor(\.startedAt)])),
              let monday = WeekPlan.week(containing: today).first else { return }
        for routine in routines where routine.key == Seed.quickKey { context.delete(routine) }
        let isToday = WeekPlan.mondayBasedWeekday(today)
        let days = [1, 2, 4, 6, 3, 5, 7].filter { $0 != isToday }
        for (routine, day) in zip(routines.filter { $0.key != Seed.quickKey }, days) { routine.weekdays = [day] }
        let kept = workouts.filter { $0.endedAt != nil && $0.startedAt < calendar.startOfDay(for: monday) }.suffix(restWorkouts)
        let ids = Set(kept.map(\.persistentModelID))
        for workout in workouts where !ids.contains(workout.persistentModelID) { context.delete(workout) }
        // Las que faltan para 107: repeticiones de la última serie del primer entrenamiento.
        guard let first = kept.first, let last = first.sortedSets.last, let exercise = last.exercise else { return }
        var total = kept.reduce(0) { $0 + $1.sortedSets.count }, order = last.order
        while total < restSets {
            order += 1
            total += 1
            let log = SetLog(ref: SetRef(slot: last.slot, index: last.setIndex + order - last.order), exerciseID: exercise.key, kind: last.kind,
                             side: last.side, performance: SetPerformance(weight: last.weight, reps: last.reps), seconds: last.seconds,
                             completedAt: first.startedAt.addingTimeInterval(Double(order) * 170))
            first.sets?.append(WorkoutSet(order: order, exercise: exercise, log: log, target: nil))
        }
    }

    static let restWorkouts = 6
    static let restSets = 107

    /// La racha se rompió: sin entrenar la semana pasada ni esta (las de antes siguen, y con ellas la mejor racha).
    static func breakStreak(context: ModelContext, today: Date) {
        let calendar = WeekPlan.calendar
        guard let monday = WeekPlan.week(containing: today).first,
              let lastMonday = calendar.date(byAdding: .weekOfYear, value: -1, to: calendar.startOfDay(for: monday)),
              let workouts = try? context.fetch(FetchDescriptor<Workout>()) else { return }
        for workout in workouts where workout.startedAt >= lastMonday { context.delete(workout) }
    }
}
#endif

extension HoyData {
    /// Solo se ofrece la última falta mientras no haya vuelto a entrenar.
    var returnDay: Day? {
        guard isCurrentWeek, days.indices.contains(todayIndex),
              let last = days.prefix(todayIndex + 1).last(where: { $0.kind == .missed || $0.kind == .done }),
              last.kind == .missed, last.routineKey != days[todayIndex].routineKey,
              routine(last.routineKey) != nil else { return nil }
        return last
    }
}

/// Trabaja sobre una copia del plan calculado, nunca sobre los ejercicios de la plantilla.
@MainActor
struct HoyAdjustment {
    let source: Planner.Plan
    let floorPress: ExerciseInfo?
    let available: Set<LoadKind>
    let duration: Int

    /// Carga y soporte son independientes. Por ejemplo, el remo con mancuerna se apoya en un banco.
    /// Claves de los ejercicios cuya guía de ejecución especifica ese soporte.
    private static let benchExercises: Set<String> = [
        "alternating-db-bench-press", "b-stance-hip-thrust", "barbell-pullover", "bench-dip", "bench-knee-tuck",
        "bench-press", "bulgarian-split-squat", "cable-preacher-curl", "cable-skull-crusher", "chest-supported-row",
        "close-grip-bench-press", "close-grip-incline-press", "copenhagen-plank", "db-bench-press", "db-fly",
        "db-hip-thrust", "db-preacher-curl", "db-pullover", "db-row", "decline-crunch", "decline-db-fly",
        "decline-db-press", "decline-press", "decline-skull-crusher", "elevated-pike-push-up", "ez-bar-skull-crusher",
        "ez-bar-spider-curl", "feet-elevated-bench-dip", "feet-elevated-glute-bridge", "feet-elevated-inverted-row",
        "feet-elevated-push-up", "feet-up-bench-press", "flat-cable-fly", "hammer-preacher-curl", "hip-thrust",
        "incline-barbell-press", "incline-cable-fly", "incline-cable-press", "incline-db-curl", "incline-db-fly",
        "incline-db-press", "incline-db-shrug", "incline-hammer-curl", "incline-neutral-db-press", "incline-push-up",
        "incline-rear-delt-fly", "incline-skull-crusher", "jm-press", "kettlebell-row", "low-incline-db-press",
        "neutral-grip-db-press", "pause-bench-press", "pause-hip-thrust", "preacher-curl", "reverse-grip-bench-press",
        "reverse-wrist-curl", "seal-row", "seated-db-curl", "side-lying-lateral-raise", "single-arm-db-press",
        "single-arm-incline-db-press", "single-leg-box-squat", "single-leg-hip-thrust", "smith-bench-press",
        "smith-bulgarian-split-squat", "smith-close-grip-press", "smith-decline-press", "smith-hip-thrust",
        "smith-incline-press", "spider-curl", "squeeze-press", "wide-grip-bench-press", "wrist-curl", "y-raise"
    ]

    func preview(minutes: Int?, withoutBench: Bool, home: Bool = false) -> Planner.Plan {
        let available = home ? self.available.intersection([.dumbbells, .bodyweight]) : self.available
        let total = source.exercises.reduce(0) { $0 + $1.workingSetCount }
        let estimate = duration > 0 ? duration : total * 2
        var budget = minutes.map { max(1, total * $0 / max(estimate, 1)) } ?? total
        let shorter = budget < total
        var result = Planner.Plan(exercises: [], info: [:])
        let originalIDs = Set(source.exercises.map(\.exerciseID))
        for var exercise in source.exercises where budget > 0 && exercise.workingSetCount > 0 {
            guard var info = source.info[exercise.exerciseID] else { continue }
            let needsBench = Self.benchExercises.contains(info.key) || ["bench", "banca", "banco"].contains {
                info.key.contains($0) || info.equipment.lowercased().contains($0)
            }
            let otherGear = home && ["pull-up", "chin-up", "dip", "inverted-row", "hanging-", "band-", "ring-",
                                     "kettlebell", "trx-", "ab-wheel", "box-jump"].contains { info.key.contains($0) }
            if (withoutBench || home) && needsBench || otherGear || !available.contains(info.loadKind) {
                guard ["bench-press", "db-bench-press", "incline-db-press"].contains(info.key),
                      let floorPress, available.contains(floorPress.loadKind),
                      !originalIDs.contains(floorPress.key), result.info[floorPress.key] == nil else { continue }
                // No transferir al suelo la carga del press en banco.
                let sets = exercise.sets.filter(\.kind.isWorking).compactMap { set in set.reps.map { SetSpec.work(0, reps: $0) } }
                guard !sets.isEmpty else { continue }
                exercise = SessionExercise(exerciseID: floorPress.key, name: floorPress.name, sets: sets,
                                           supersetGroup: exercise.supersetGroup, replacedExerciseID: info.key)
                info = floorPress
            }
            var remaining = shorter ? min(3, budget) : budget
            exercise.sets = exercise.sets.filter { set in
                guard remaining > 0 else { return false }
                if set.kind.isWorking { remaining -= 1 }
                return true
            }
            budget -= exercise.workingSetCount
            result.exercises.append(exercise)
            result.info[info.key] = info
        }
        for i in result.exercises.indices {
            guard let group = result.exercises[i].supersetGroup else { continue }
            if result.exercises.filter({ $0.supersetGroup == group }).count == 1 {
                result.exercises[i].supersetGroup = nil
            }
        }
        return result
    }
}

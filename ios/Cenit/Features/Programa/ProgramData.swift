import Foundation
import SwiftData
import CenitCore
import CenitDesign

/// Todo lo que muestra Programa v2, calculado desde lo guardado: el camino, la semana, lo que toca, cómo sube cada ejercicio
/// y los ajustes. Sirve también para ver un programa del catálogo antes de empezarlo.
@MainActor
struct ProgramData {
    enum Mode {
        /// El programa activo.
        case active(EnrolledProgram)
        /// Un programa del catálogo (o importado) que todavía no empieza.
        case preview
    }

    let program: Program
    let mode: Mode
    let status: ProgramStatus
    let swaps: [HoyData.Swap]
    let now: Date
    let routines: [Routine]
    let workouts: [Workout]
    let history: TrainingHistory
    let exercises: [String: Exercise]

    init(program: Program, mode: Mode, now: Date, routines: [Routine], workouts: [Workout], exercises: [Exercise], swaps: [HoyData.Swap] = []) {
        self.swaps = swaps
        self.mode = mode
        self.now = now
        self.routines = routines
        self.workouts = workouts
        self.history = TrainingHistory(workouts: workouts.filter { $0.endedAt != nil && $0.startedAt < now })
        self.exercises = Dictionary(exercises.map { ($0.key, $0) }, uniquingKeysWith: { a, _ in a })
        switch mode {
        case .active(let enrolled):
            status = ProgramStore.status(of: enrolled, program: program, workouts: workouts, now: now)
        case .preview:
            status = ProgramSchedule.status(program: program,
                                            enrollment: ProgramEnrollment(id: "", programID: program.id, startedAt: now),
                                            records: [], today: now, calendar: WeekPlan.calendar)
        }
        // Con días que se alternan, lo que toca depende de la semana.
        self.program = program.inWeek(status.currentWeek)
    }

    var isActive: Bool { if case .active = mode { true } else { false } }
    var enrolled: EnrolledProgram? { if case .active(let enrolled) = mode { enrolled } else { nil } }
    var isPaused: Bool { enrolled?.pausedAt != nil }

    // MARK: Cabecera

    /// Los tipos del programa sin repetir, en el orden del sistema (empuje, tirón, pierna…): los puntos de la cabecera.
    var types: [TrainingType] {
        let present = Set(program.days.map(Self.type(of:)))
        return TrainingType.allCases.filter(present.contains)
    }

    /// El degradado de arriba: el tipo del primer día y el del segundo.
    var tintTypes: [TrainingType] { program.days.prefix(2).map(Self.type(of:)) }

    static func type(of day: ProgramDay) -> TrainingType { TrainingType(rawValue: day.trainingType) ?? .full }

    var name: String { program.name.resolved(english: AppLanguage.isEnglish) }
    var summary: String { program.summary.resolved(english: AppLanguage.isEnglish) }

    /// "Tu programa · intermedio" (o "Programa · 3 días por semana" en la vista previa).
    var stageKicker: String {
        guard isActive else { return kicker }
        let level = ExploreData.levelName(program.level).lowercased(with: .autoupdatingCurrent)
        return String(localized: "Tu programa · \(level)")
    }

    /// "Programa · 3 días por semana".
    var kicker: String { String(localized: "Programa · \(program.daysPerWeek) días por semana") }

    /// "Lo empezaste el 8 de septiembre" (o el resumen del programa si todavía no empieza).
    var startLine: String {
        guard let enrolled else { return summary }
        let date = enrolled.startedAt.formatted(.dateTime.day().month(.wide))
        return String(localized: "Lo empezaste el \(date)")
    }

    // MARK: La escalera

    /// La escalera de un programa (una barrita por semana, a la altura de su carga de `ProgramProjector`): con avance, las
    /// hechas llenas, la actual en contorno, la de descarga tenue y las que vienen apagadas; sin avance (un programa que no
    /// has empezado), todas iguales salvo la descarga.
    nonisolated static func ladder(_ program: Program, status: ProgramStatus?) -> [CenitLadder.Step] {
        let load = ProgramProjector.weeklyLoad(program: program)
        return load.enumerated().map { offset, height in
            let week = offset + 1
            let kind = status?.weeks.first { $0.index == week }?.kind ?? program.kind(ofWeek: week)
            guard let status else { return .init(id: week, height: height, state: kind == .deload ? .deload : .preview) }
            let state: CenitLadder.State
            if week < status.currentWeek || (status.isFinished && week == status.currentWeek) {
                state = .done
            } else if week == status.currentWeek {
                state = .current
            } else {
                state = kind == .deload ? .deload : .upcoming
            }
            return .init(id: week, height: height, state: state)
        }
    }

    var ladder: [CenitLadder.Step] { Self.ladder(program, status: isActive ? status : nil) }

    /// El último día del programa si sigues al ritmo: el domingo de la última semana. Nil en pausa o sin empezar.
    var endDate: Date? {
        guard isActive, !isPaused, !status.isFinished, let sunday = WeekPlan.week(containing: now).last else { return nil }
        return WeekPlan.calendar.date(byAdding: .day, value: 7 * (program.weeksCount - status.currentWeek), to: sunday)
    }

    /// Las descargas se leen del programa, incluso cuando la gráfica ya las marca como hechas.
    func ladderSentence(long: Bool) -> String {
        let deloads = status.weeks.filter { $0.kind == .deload }.map(\.index)
        var parts = [String]()
        if deloads.isEmpty {
            parts.append(String(localized: "Subes de carga cada semana."))
        } else {
            let weeks = deloads.map { String($0) }.formatted(.list(type: .and))
            parts.append(String(localized: "La carga sube salvo en las semanas de descarga: \(weeks)."))
            if long, let next = deloads.first(where: { !isActive || $0 >= status.currentWeek }) {
                parts.append(String(localized: "La \(next) es de descarga: menos peso para llegar fresco."))
            }
        }
        if let endDate {
            parts.append(String(localized: "Terminas el \(endDate.formatted(.dateTime.day().month(.wide))).",
                                comment: "Terminas el 14 de diciembre."))
        } else if isPaused {
            parts.append(String(localized: "En pausa."))
        }
        return parts.joined(separator: " ")
    }

    // MARK: El camino

    var pathWeeks: [ProgramPath.Week] {
        status.weeks.map { week in
            ProgramPath.Week(index: week.index, kind: Self.pathKind(week.kind),
                             isCurrent: isActive && !status.isFinished && week.index == status.currentWeek,
                             days: zip(program.days, week.days).map { day, state in
                                 ProgramPath.Day(Self.type(of: day), isActive ? Self.pathState(state.state) : .pending)
                             })
        }
    }

    static func pathKind(_ kind: ProgramWeekKind) -> ProgramPath.WeekKind {
        switch kind {
        case .normal: .normal
        case .deload: .deload
        case .test: .test
        }
    }

    static func pathState(_ state: ProgramDayState) -> ProgramPath.DayState {
        switch state {
        case .done: .done
        case .next: .next
        case .pending: .pending
        }
    }

    /// "Semana 6" (o "12 semanas" en la vista previa).
    var bigNumber: String {
        isActive ? String(localized: "Semana \(status.currentWeek)") : String(localized: "\(program.weeksCount) semanas")
    }

    /// " de 12".
    var bigSuffix: String? { isActive ? String(localized: "de \(program.weeksCount)", comment: "Semana 6 de 12") : nil }

    /// "16 de 17 sesiones a tiempo. Hoy cierras la semana."
    var progressLine: String {
        guard isActive else {
            return String(localized: "\(program.totalSessions) sesiones, \(program.daysPerWeek) por semana.")
        }
        if status.isFinished { return String(localized: "Terminaste las \(program.totalSessions) sesiones.") }
        var parts: [String] = []
        if status.plannedToDate > 0 {
            parts.append(String(localized: "\(status.onTimeSessions) de \(status.plannedToDate) sesiones a tiempo."))
        }
        if isPaused {
            parts.append(String(localized: "En pausa."))
        } else if let today, today.isScheduledToday {
            parts.append(status.remainingThisWeek == 1 ? String(localized: "Hoy cierras la semana.")
                         : String(localized: "Hoy toca \(dayName(today.day))."))
        } else if status.remainingThisWeek > 0 {
            parts.append(String(localized: "Te faltan \(status.remainingThisWeek) sesiones esta semana."))
        }
        return parts.joined(separator: " ")
    }

    private var effectiveSchedule: [Int: String] {
        let plan = ProgramCalendar.upcoming(program: program, status: status, today: now, calendar: WeekPlan.calendar)
        guard isActive, let monday = WeekPlan.week(containing: now).first else { return plan }
        let finished = status.weeks.flatMap { week in
            let days = program.inWeek(week.index)
            return week.days.compactMap { day in
                day.date.flatMap { date in days.day(day.dayID)?.routineKey.map { HoyData.Finished(date: date, key: $0) } }
            }
        }
        let changes = HoyData.Swap.applicable(swaps, weekStart: monday, now: now, shifted: HoyData.ProgramWeekPlan.shifts(plan, program: program),
                                              finished: finished, program: Set(program.days.compactMap(\.routineKey)), counted: finished.map(\.date))
        return WeekSwap.apply(plan, changes: changes.map { swap -> WeekChange<String> in
            switch swap.change {
            case .swap(let from, let to): return .swap(from: from, to: to)
            case .assign(let slot, let key):
                // Una rutina añadida a un descanso no crea una segunda sesión del programa.
                var keep = plan[slot].flatMap { program.day($0)?.routineKey == key ? $0 : nil }
                // «Hacerla hoy» adelanta la que sigue cuando esta semana ya no la trae.
                if keep == nil, let next = status.nextDay(in: program), next.routineKey == key, !plan.values.contains(next.id) { keep = next.id }
                return .assign(weekday: slot, key: keep)
            }
        })
    }

    var today: ProgramToday? {
        guard var next = ProgramEngine.today(program: program, status: status, today: now, calendar: WeekPlan.calendar) else { return nil }
        if !swaps.isEmpty {
            let plan = effectiveSchedule
            if let first = plan.keys.min(), let id = plan[first], let day = program.day(id) {
                next.day = day
            }
            next.isScheduledToday = plan[WeekPlan.mondayBasedWeekday(now)] == next.day.id
        }
        return next
    }

    /// VoiceOver del camino: "Semana 6 de 12. 5 semanas hechas y 2 sesiones de esta semana. Toca Empuje B. Semana 8 de
    /// descarga y semana 12 de prueba."
    var pathAccessibility: String {
        var parts: [String] = []
        if isActive {
            let fullWeeks = status.weeks.filter(\.isComplete).count
            let thisWeek = status.weeks.first { $0.index == status.currentWeek }?.doneCount ?? 0
            parts.append(String(localized: "Semana \(status.currentWeek) de \(program.weeksCount)."))
            parts.append(String(localized: "\(fullWeeks) semanas hechas y \(thisWeek) sesiones de esta semana."))
            if let next = today {
                let name = dayName(next.day)
                parts.append(next.isScheduledToday ? String(localized: "Toca \(name).") : String(localized: "Sigue · \(name)"))
            }
        } else {
            parts.append(String(localized: "\(program.weeksCount) semanas de \(program.daysPerWeek) sesiones."))
        }
        if let deload = deloadLegend { parts.append(deload + ".") }
        if let test = testLegend { parts.append(test + ".") }
        return parts.joined(separator: " ")
    }

    /// "Semana 8: descarga" (o "Semanas 4, 8 y 12: descarga").
    var deloadLegend: String? {
        let weeks = status.weeks.filter { $0.kind == .deload }.map(\.index)
        guard !weeks.isEmpty else { return nil }
        if weeks.count == 1 { return String(localized: "Semana \(weeks[0]): descarga") }
        return String(localized: "Semanas \(Self.list(weeks)): descarga")
    }

    var testLegend: String? {
        let weeks = status.weeks.filter { $0.kind == .test }.map(\.index)
        guard !weeks.isEmpty else { return nil }
        if weeks.count == 1 { return String(localized: "Semana \(weeks[0]): prueba de récords") }
        return String(localized: "Semanas \(Self.list(weeks)): prueba de récords")
    }

    static func list(_ numbers: [Int]) -> String {
        numbers.map { $0.formatted() }.formatted(.list(type: .and))
    }

    // MARK: Lo que toca

    func dayName(_ day: ProgramDay) -> String {
        routine(of: day)?.localizedName ?? day.name.resolved(english: AppLanguage.isEnglish)
    }

    func routine(of day: ProgramDay) -> Routine? {
        guard let key = day.routineKey else { return nil }
        return routines.first { $0.key == key }
    }

    /// La rutina de lo que toca (para "Empezar Empuje B").
    var nextRoutine: Routine? { today.flatMap { routine(of: $0.day) } }

    /// Una fila de "Esta semana".
    struct WeekRow: Identifiable {
        enum State { case done, today, next, pending, missing }
        var id: String
        var name: String
        var detail: String
        var stateText: String
        var state: State
        var weekday: Int?
        var type: TrainingType
        var routineKey: String?
    }

    /// "Esta semana": cada día con su estado ("Hecha", "Hoy"), o "Cada semana" en la vista previa.
    var weekRows: [WeekRow] {
        let week = status.weeks.first { $0.index == status.currentWeek }
        let schedule = effectiveSchedule
        let upcoming = today
        return program.days.map { day in
            let dayStatus = week?.days.first { $0.dayID == day.id }
            let routine = routine(of: day)
            let exerciseCount = routine?.sortedItems.count ?? day.exercises.count
            let minutes = routine?.estimatedMinutes ?? day.estimatedMinutes ?? 0
            let plan = minutes > 0 ? String(localized: "\(exerciseCount) ejercicios · \(minutes) min")
                : String(localized: "\(exerciseCount) ejercicios")
            // En la vista previa se enseña el plan base. En el programa activo manda el calendario de Entrenar.
            let slot = isActive && !isPaused ? schedule.first(where: { $0.value == day.id })?.key : day.preferredWeekday
            let weekday = slot.map(Self.weekdayName)
            guard isActive, let dayStatus else {
                return WeekRow(id: day.id, name: dayName(day), detail: plan, stateText: weekday ?? "", state: .pending,
                               weekday: slot, type: Self.type(of: day), routineKey: day.routineKey)
            }
            if routine == nil, dayStatus.state != .done {
                return WeekRow(id: day.id, name: dayName(day), detail: String(localized: "Sin rutina"),
                               stateText: String(localized: "Crear rutina"), state: .missing, weekday: slot,
                               type: Self.type(of: day), routineKey: nil)
            }
            switch dayStatus.state {
            case .done:
                let date = dayStatus.date ?? now
                // La de esta corrida y de ese día: no la de otra vez que hiciste el programa ni un intento que dejaste a medias.
                let workout = workouts.first {
                    $0.startedAt == dayStatus.date && $0.programTag?.dayID == day.id && $0.programTag?.runID == enrolled?.runID
                }
                let mins = workout.map { Int(TrainingWeekData.minutes(of: $0)) } ?? minutes
                let detail = routine == nil ? [String(localized: "Sin rutina"), String(localized: "Crear rutina")].joined(separator: " · ")
                    : String(localized: "\(HoyData.dayName(date)) · \(mins) min")
                return WeekRow(id: day.id, name: dayName(day), detail: detail, stateText: String(localized: "Hecha"), state: .done,
                               weekday: dayStatus.date.map { ProgramSchedule.mondayBasedWeekday($0, calendar: WeekPlan.calendar) },
                               type: Self.type(of: day), routineKey: routine?.key)
            case .next, .pending:
                guard upcoming?.day.id == day.id else {
                    return WeekRow(id: day.id, name: dayName(day), detail: plan, stateText: weekday ?? "", state: .pending,
                                   weekday: slot, type: Self.type(of: day), routineKey: day.routineKey)
                }
                let isToday = upcoming?.isScheduledToday == true && !isPaused
                return WeekRow(id: day.id, name: dayName(day), detail: plan,
                               stateText: isToday ? String(localized: "Hoy") : String(localized: "Sigue"),
                               state: isToday ? .today : .next, weekday: slot, type: Self.type(of: day), routineKey: day.routineKey)
            }
        }
    }

    /// "Lun", "Jue".
    static func shortWeekday(_ weekday: Int) -> String {
        let symbols = WeekPlan.calendar.shortStandaloneWeekdaySymbols
        return symbols[weekday % 7].replacingOccurrences(of: ".", with: "").capitalized(with: .autoupdatingCurrent)
    }

    /// "Lunes", "Jueves".
    static func weekdayName(_ weekday: Int) -> String {
        let calendar = WeekPlan.calendar
        let symbols = calendar.standaloneWeekdaySymbols // domingo primero
        let index = weekday % 7 // 7 (domingo) → 0
        return symbols[index].capitalized(with: .autoupdatingCurrent)
    }

    // MARK: Cómo sube cada ejercicio

    struct RuleRow: Identifiable {
        var id: String
        var name: String
        var rule: String
        /// La regla con el Training Max que cambió esta semana marcado en negritas (va en el color del tipo):
        /// "Training Max **145 kg · subió hoy**", o "… · se queda: la AMRAP pedía 5 y salieron 4". Nil: `rule` tal cual.
        var ruleStyled: AttributedString? = nil
        var history: [Double]
        var next: Double
        var unit: String
        var type: TrainingType
        var accessibility: String
        /// "Cómo sube": de dónde empezó en este programa a dónde termina y dónde vas (si el programa trae proyección).
        var path: ProgramProjector.LiftPath? = nil
        /// Nunca lo has hecho: el peso es una sugerencia para empezar y se puede cambiar (tocando la fila).
        var isStart = false
        /// Trae un peso para empezar. Sin él (los programas de Cénit no suponen cuánto cargas), lo eliges tú.
        var suggestsStart: Bool { isStart && next > 0 }
        /// El paso del equipo, para cambiar el peso de arranque.
        var step: Double = 2.5
    }

    /// Algún levantamiento arranca con un peso sugerido (nunca lo has hecho).
    var hasStartWeights: Bool { ruleRows.contains(where: \.suggestsStart) }

    var ruleRows: [RuleRow] {
        let todayDay = today.flatMap { $0.isScheduledToday ? $0.day : nil }
        let todayRoutine = isActive ? todayDay.flatMap(routine(of:)) : nil
        let plan = todayRoutine.map { Planner.plan(for: $0, history: history, now: now) }
        let items = todayRoutine?.sortedItems ?? []
        return program.keyLifts.compactMap { key in
            let lift = plan?.exercises.first { $0.exerciseID == key }
            let isToday = lift != nil || (!isActive && todayDay?.exercises.contains { $0.exerciseKey == key } == true)
            guard let day = isToday ? todayDay : program.days.first(where: { $0.exercises.contains { $0.exerciseKey == key } }) else { return nil }
            let item = items.first { $0.exercise?.key == key }
            let exercise = exercises[key]
            let outcomes = history.outcomes(of: key)
            let declared = day.exercises.first { $0.exerciseKey == key }
            let past = declared.map { history.outcomes(of: $0, routineKey: day.routineKey, program: program) }
            let progression = declared?.rule ?? item?.progression ?? exercise?.progression ?? .linear(increment: exercise?.loadKind.step ?? 2.5)
            let top: Double
            let trigger: ProgressionTrigger
            if let lift {
                top = lift.sets.filter(\.kind.isWorking).map(\.weight).max() ?? 0
                trigger = plan?.info[key]?.proposal?.reason.trigger ?? .noHistory
            } else if let declared, let past {
                let prescription = ProgramEngine.prescribe(declared, week: status.currentWeek, program: program, history: past.own,
                                                           trainingMax: enrolled?.trainingMaxes[key], equipment: exercise?.loadKind.equipment ?? .free,
                                                           loadIsExtra: exercise?.isBodyweight ?? false,
                                                           extraDeloads: enrolled?.enrollment.acceptedDeloads ?? [], now: now,
                                                           otherHistory: past.other)
                top = prescription.sets.filter(\.kind.isWorking).map(\.weight).max() ?? prescription.proposal.weight
                trigger = prescription.proposal.reason.trigger
            } else { return nil }
            let used = (past?.own ?? outcomes).suffix(5).map { $0.sets.map(\.weight).max() ?? $0.targetWeight }
            let isBodyweight = exercise?.isBodyweight ?? false
            let symbol = MassText.symbol()
            let unit = isBodyweight ? String(localized: "\(symbol) extra", comment: "Unidad del peso: kg extra (lastre)")
                : isToday ? String(localized: "\(symbol) hoy", comment: "Unidad del peso: kg hoy") : symbol
            let name = exercise?.localizedName ?? declared?.name?.resolved(english: AppLanguage.isEnglish) ?? key
            let styled = Self.trainingMaxText(enrolled?.trainingMaxLog.last { $0.exerciseKey == key }, now: now)
            let rule = styled.map { String($0.characters) }
                ?? Self.ruleText(progression, trainingMax: trigger, week: status.currentWeek,
                                 program: program)
            let isStart = outcomes.isEmpty && !isBodyweight
            let suggestsStart = isStart && top > 0
            let accessibility = isStart && !suggestsStart
                ? [name, rule, String(localized: "Elige el peso")].joined(separator: ". ") + "."
                : String(localized: "\(name). \(rule). Sigue \(MassText.number(top)) \(unit).")
            let startedAt = enrolled?.startedAt ?? .distantFuture
            let start = outcomes.first { ($0.date ?? .distantPast) >= startedAt }.flatMap { $0.sets.map(\.weight).max() }
            let path = start.flatMap { ProgramProjector.path(start: $0, current: max($0, top), program: program,
                                                             equipment: exercise?.loadKind.equipment ?? .free) }
            return RuleRow(id: key, name: name,
                           rule: suggestsStart ? String(localized: "\(rule) · para empezar", comment: "Cómo sube: un peso sugerido que nunca has hecho") : rule,
                           ruleStyled: isStart ? nil : styled, history: used, next: top, unit: unit,
                           type: Self.type(of: day),
                           accessibility: suggestsStart ? String(localized: "\(accessibility) Peso para empezar: se puede cambiar.") : accessibility,
                           path: path, isStart: isStart, step: exercise?.loadKind.step ?? 2.5)
        }
    }

    /// El Training Max que cambió al cerrar un ciclo, durante esa semana (Agregados v1): "Training Max **145 kg ·
    /// subió hoy**" (o "subió esta semana"), o, si no subió, "Training Max 130 kg · se queda: la AMRAP pedía 5 y
    /// salieron 4". Sale de `trainingMaxLog`; nil fuera de esa semana.
    static func trainingMaxText(_ update: TrainingMaxUpdate?, now: Date) -> AttributedString? {
        guard let update, let recency = update.recency(now: now, calendar: WeekPlan.calendar) else { return nil }
        let tm = MassText.string(update.trainingMax)
        switch update.change {
        case .increase:
            return recency == .today
                ? AttributedString(localized: "Training Max **\(tm) · subió hoy**", comment: "Programa: el TM subió hoy")
                : AttributedString(localized: "Training Max **\(tm) · subió esta semana**",
                                   comment: "Programa: el TM subió esta semana")
        default:
            guard let amrap = update.amrap else { return nil }
            return AttributedString(localized: "Training Max \(tm) · se queda: la AMRAP pedía \(amrap.minimum) y salieron \(amrap.reps)",
                                    comment: "Programa: el TM no subió al cerrar el ciclo")
        }
    }

    /// "Lineal · +2.5 kg si te sobran reps", "TM 140 · esta semana 85 %", "Doble progresión · 8 a 10 reps",
    /// "Por reserva · deja 2 en reserva".
    static func ruleText(_ rule: ProgressionRule, trainingMax trigger: ProgressionTrigger, week: Int, program: Program) -> String {
        switch rule {
        case .linear(let increment, _, _):
            return String(localized: "Lineal · \(MassText.increment(increment)) si te sobran reps", comment: "Con su incremento: +2.5 kg")
        case .doubleProgression(let minReps, let maxReps, _):
            return String(localized: "Doble progresión · \(minReps) a \(maxReps) reps")
        case .percentOfTrainingMax(let weeks, _, _):
            let percent = weeks.isEmpty ? 0 : weeks[(program.weekInCycle(week) - 1) % weeks.count].topPercent
            if case .percentOfTrainingMax(let tm, _, _, _) = trigger {
                return String(localized: "TM \(MassText.number(tm)) · esta semana \(CenitFormat.percent(percent))")
            }
            return String(localized: "Esta semana \(CenitFormat.percent(percent))")
        case .reserve(_, let rir, _):
            return String(localized: "Por reserva · deja \(CenitFormat.number(rir)) en reserva")
        }
    }

    // MARK: Ajustes

    /// "L · M · J".
    var trainingDays: String {
        let weekdays = program.days.compactMap(\.preferredWeekday).sorted()
        guard !weekdays.isEmpty else { return String(localized: "Sin días") }
        let monday = WeekPlan.week(containing: now).first ?? now
        return weekdays.compactMap { weekday in
            WeekPlan.calendar.date(byAdding: .day, value: weekday - 1, to: monday).map(HoyData.dayInitial)
        }.joined(separator: " · ")
    }

    /// Los mismos días para VoiceOver: "lunes, miércoles y jueves".
    var spokenTrainingDays: String { RoutineDays.spoken(Set(program.days.compactMap(\.preferredWeekday))) }

    /// "Semana 8" o "Semanas 5 y 10".
    var deloadValue: String {
        let weeks = status.weeks.filter { $0.kind == .deload }.map(\.index)
        if weeks.isEmpty { return String(localized: "Sin descarga") }
        if weeks.count == 1 { return String(localized: "Semana \(weeks[0])") }
        return String(localized: "Semanas \(Self.list(weeks))")
    }

    /// La descarga detectada (nunca se inserta sola): la tendencia de e1RM de los ejercicios clave y las semanas sin descargar.
    var deloadSuggestion: DeloadSuggestion? {
        guard isActive, status.currentWeekKind == .normal else { return nil }
        // Lo aligerado a propósito no es una caída: sin esto, al salir de una descarga proponía otra.
        let deloads = Set(status.weeks.filter { $0.kind == .deload }.map(\.index))
        let runID = enrolled?.runID
        let counted = history.workouts.filter { workout in
            guard let tag = workout.programTag, tag.runID == runID else { return true }
            return !deloads.contains(tag.week)
        }
        var trends: [String: [OneRepMaxPoint]] = [:]
        for key in program.keyLifts {
            trends[key] = counted.compactMap { workout in
                let sets = workout.sortedSets.filter { $0.exercise?.key == key && $0.kind.isWorking && !$0.kind.isTimed }
                guard !sets.isEmpty,
                      let band = OneRepMax.estimate(sets: sets.map { EffortSet(weight: $0.weight, reps: $0.reps, rpe: $0.rpe) })
                else { return nil }
                let rpes = sets.compactMap(\.rpe)
                return OneRepMaxPoint(date: workout.startedAt, oneRepMax: band.central,
                                      rpe: rpes.isEmpty ? nil : rpes.reduce(0, +) / Double(rpes.count))
            }
        }
        let lastDeload = status.weeks.filter { $0.kind == .deload && $0.index < status.currentWeek }.map(\.index).max() ?? 0
        return DeloadDetector.suggest(trends: trends, weeksSinceDeload: status.currentWeek - 1 - lastDeload, today: now,
                                      calendar: WeekPlan.calendar)
    }

    /// "Tu press banca bajó 6 % en 4 semanas con el mismo esfuerzo." o "Llevas 6 semanas sin descargar."
    func deloadReason(_ suggestion: DeloadSuggestion) -> String {
        switch suggestion.trigger {
        case .oneRepMaxDrop(let key, let drop, let weeks):
            let name = exercises[key]?.localizedName ?? key
            return String(localized: "Tu \(name.inSentence) bajó \(CenitFormat.percent(drop)) en \(weeks) semanas con el mismo esfuerzo.")
        case .weeksWithoutDeload(let weeks):
            return String(localized: "Llevas \(weeks) semanas sin descargar.")
        }
    }
}

import Foundation
import SwiftData
import CenitCore
import CenitDesign

/// El historial guardado, leído una vez: entrenamientos terminados antes de una fecha, de lo más viejo a lo más nuevo.
/// Las series se leen como valores (`WorkoutDigest`) y por ejercicio una sola vez (`index`), no en cada pregunta: la
/// progresión de una rutina pregunta tres cosas por ejercicio y cada una recorría todo el historial.
@MainActor
struct TrainingHistory {
    let workouts: [Workout]
    private let index = Index()
    /// Las semanas ligeras (SL).
    var lightWeeks = LightWeek.stored()
    /// Lo que se aceptó de un asistente y todavía no se entrena.
    var accepted = AcceptedLoad.stored()
    /// Si la progresión mira el esfuerzo que anotaste, y lo que te tocó por él. Para lo que sale del iPhone, no: comparar el
    /// peso que toca con lo que hiciste diría qué tan duro fue. Ahí se parte de lo que hiciste y de las reps de la rutina.
    var usesEffort = true

    init(context: ModelContext, before date: Date) {
        let descriptor = FetchDescriptor<Workout>(
            predicate: #Predicate { $0.endedAt != nil && $0.startedAt < date },
            sortBy: [SortDescriptor(\.startedAt)])
        workouts = (try? context.fetch(descriptor)) ?? []
    }

    init(workouts: [Workout]) {
        self.workouts = workouts.sorted { $0.startedAt < $1.startedAt }
    }

    var firstDate: Date? { workouts.first?.startedAt }

    /// Las series de cada ejercicio por sesión, armadas la primera vez que se pregunta.
    @MainActor
    private final class Index {
        /// Por clave de ejercicio: cada sesión (en orden) con sus series de ese ejercicio, en el orden en que se hicieron.
        var byExercise: [String: [(date: Date, sets: [WorkoutDigest.SetValue])]]?
        /// La sesión de cada fecha de `byExercise`, para saber cuántas series tocaban.
        var workouts: [Date: Workout] = [:]
        var values: [WorkoutDigest.Value]?
    }

    private var values: [WorkoutDigest.Value] {
        if let values = index.values { return values }
        let values = WorkoutDigest.values(of: workouts)
        index.values = values
        return values
    }

    private func sessions(of exerciseKey: String) -> [(date: Date, sets: [WorkoutDigest.SetValue])] {
        if let byExercise = index.byExercise { return byExercise[exerciseKey] ?? [] }
        var byExercise: [String: [(date: Date, sets: [WorkoutDigest.SetValue])]] = [:]
        for workout in values {
            var mine: [String: [WorkoutDigest.SetValue]] = [:]
            var order: [String] = []
            for set in workout.sets {
                guard let key = set.exerciseKey else { continue }
                if mine[key] == nil { order.append(key) }
                mine[key, default: []].append(set)
            }
            for key in order { byExercise[key, default: []].append((workout.startedAt, mine[key] ?? [])) }
        }
        index.byExercise = byExercise
        return byExercise[exerciseKey] ?? []
    }

    /// Series de trabajo previas por ejercicio, para los récords en vivo (incluye los tramos de los drops).
    func recordBook() -> RecordBook {
        var sets: [String: [SetPerformance]] = [:]
        for workout in values {
            for set in workout.sets where set.kind.countsForRecords {
                guard let key = set.exerciseKey else { continue }
                sets[key, default: []] += [set.performance] + set.dropSegments
            }
        }
        return RecordBook(history: sets)
    }

    /// Cada sesión pasada de un ejercicio: lo que tocaba y lo que salió (series de trabajo). Las de una semana ligera no
    /// cuentan para la progresión (SL): el peso regresa a donde iba. `includingLight` las trae todas.
    func outcomes(of exerciseKey: String, includingLight: Bool = false) -> [ExerciseOutcome] {
        let light = includingLight ? [] : lightWeeks.filter { $0.exerciseKey == exerciseKey }
        let all = sessions(of: exerciseKey)
        // Cuántas tocaban solo importa en las últimas: leer la foto de cada sesión de dos años haría lenta la pantalla.
        let recent = all.count - Self.plannedWindow
        return all.enumerated().compactMap { position, session in
            if light.contains(where: { $0.contains(session.date) }) { return nil }
            let sets = session.sets.filter { $0.kind.isWorking && !$0.kind.isTimed }
            guard let first = sets.first else { return nil }
            let performances = sets.map(\.performance)
            let planned = position < recent ? 0 : workout(at: session.date).map { WorkoutDigest.plannedSets(of: $0, slots: Set(sets.map(\.slot))) } ?? 0
            return ExerciseOutcome(targetWeight: Self.target(planned: first.targetWeight, done: performances),
                                   targetReps: first.targetReps, plannedSets: max(sets.count, planned),
                                   sets: performances, date: session.date, rpes: usesEffort ? sets.map(\.rpe) : [])
        }
    }

    /// Las mismas sesiones sin lo que tocaba en ellas, que se calculó con el esfuerzo: el peso que más se usó y las reps que
    /// pide la rutina.
    func fromDone(_ outcomes: [ExerciseOutcome], reps: Int?) -> [ExerciseOutcome] {
        outcomes.map { outcome in
            var outcome = outcome
            let used = Dictionary(outcome.sets.map { ($0.weight, 1) }, uniquingKeysWith: +)
            outcome.targetWeight = used.max { ($0.value, $0.key) < ($1.value, $1.key) }?.key ?? 0
            outcome.targetReps = reps ?? outcome.sets.map(\.reps).min() ?? 0
            return outcome
        }
    }

    /// La historia que sirve para un ejercicio de un programa. `own`: de donde sube. `other`: lo que has hecho con otras
    /// reps; solo dice con cuánto empezar.
    ///
    /// - Si el programa lo pide pesado un día y moderado otro, cada día sube con lo suyo: después de 100 kg a 5 reps, el día
    ///   de 6 a 8 no toca con 100.
    /// - Si nunca has hecho este día y tu última vez fue con reps de otro rango, se empieza con un peso para estas.
    func outcomes(of exercise: ProgramExercise, routineKey: String?, program: Program) -> (own: [ExerciseOutcome], other: [ExerciseOutcome]) {
        // Lo que sale del iPhone tampoco mira aquí lo que tocaba: de ahí también se deduce el esfuerzo.
        guard usesEffort else {
            let past = split(fromDone(outcomes(of: exercise.exerciseKey), reps: nil), for: exercise, routineKey: routineKey, program: program)
            return (fromDone(past.own, reps: exercise.reps), past.other)
        }
        return split(outcomes(of: exercise.exerciseKey), for: exercise, routineKey: routineKey, program: program)
    }

    private func split(_ all: [ExerciseOutcome], for exercise: ProgramExercise, routineKey: String?,
                       program: Program) -> (own: [ExerciseOutcome], other: [ExerciseOutcome]) {
        switch exercise.rule {
        case .percentOfTrainingMax: return (all, [])
        case .linear, .doubleProgression, .reserve: break
        }
        let mine = all.filter { outcome in outcome.date.flatMap(workout(at:))?.routineKey == routineKey }
        if program.variesByDay(exercise.exerciseKey) { return (mine, all) }
        if case .linear = exercise.rule { return (all, []) }
        guard mine.isEmpty, let last = all.last, !exercise.covers(reps: last.targetReps) else { return (all, []) }
        return ([], all)
    }

    /// Sesiones recientes de un ejercicio en las que se mira cuántas series tocaban.
    private static let plannedWindow = 6

    private func workout(at date: Date) -> Workout? {
        if index.workouts.isEmpty { index.workouts = Dictionary(workouts.map { ($0.startedAt, $0) }, uniquingKeysWith: { first, _ in first }) }
        return index.workouts[date]
    }

    /// El peso de donde sube la progresión. Planeado en 0 ("Primera vez: elige un peso") no es un plan: manda el peso
    /// que se usó (el más repetido; en empate, el más pesado). Así la segunda vez propone 12.5 y no 0.
    static func target(planned: Double, done: [SetPerformance]) -> Double {
        guard planned <= 0 else { return planned }
        let used = done.map(\.weight).filter { $0 > 0 }
        guard !used.isEmpty else { return planned }
        let counts = Dictionary(used.map { ($0, 1) }, uniquingKeysWith: +)
        return counts.max { ($0.value, $0.key) < ($1.value, $1.key) }?.key ?? planned
    }

    /// La mejor serie de la última vez (la más pesada y, en empate, la de más reps): "La vez pasada 32 × 10".
    func lastTop(of exerciseKey: String) -> SetPerformance? {
        outcomes(of: exerciseKey, includingLight: true).last?.sets.max { ($0.weight, $0.reps) < ($1.weight, $1.reps) }
    }

    /// La serie más larga de cada sesión, con la carga de esa misma serie.
    func timedHistory(of key: String) -> [(date: Date, seconds: Int, weight: Double)] {
        sessions(of: key).compactMap { session in
            let sets = session.sets.filter { $0.kind.isTimed && ($0.seconds ?? 0) > 0 }
            guard let top = sets.max(by: { ($0.seconds ?? 0) < ($1.seconds ?? 0) }), let seconds = top.seconds else { return nil }
            return (session.date, seconds, top.performance.weight)
        }
    }

    /// El mayor tiempo de la última vez que se hizo un ejercicio por tiempo (la plancha): "La vez pasada 45 s" (T1-B).
    func lastSeconds(of exerciseKey: String) -> Int? {
        for session in sessions(of: exerciseKey).reversed() {
            let seconds = session.sets.filter { $0.kind.isTimed }.compactMap(\.seconds)
            if let best = seconds.max() { return best }
        }
        return nil
    }

    /// El entrenamiento terminado de un día, si lo hay.
    func workout(on day: Date) -> Workout? {
        let calendar = WeekPlan.calendar
        return workouts.last { calendar.isDate($0.startedAt, inSameDayAs: day) }
    }
}

/// Lo que la pantalla necesita de un ejercicio, además de sus series: nombre, equipo, nota,
/// la vez pasada y la propuesta de `Progression`.
struct ExerciseInfo: Hashable, Sendable {
    var key: String
    var name: String
    var equipment: String
    var note: String?
    var loadKind: LoadKind
    var isBodyweight: Bool
    var repRange: ClosedRange<Int>?
    /// La mejor serie de la última vez. Nil: primera vez.
    var lastTime: SetPerformance?
    var proposal: ProgressionProposal?
    /// Modo de descanso guardado para este ejercicio.
    var restSetting: RestSetting?
    /// Lo que descansa este ejercicio en el programa. Manda solo si no elegiste otro descanso (ver `restPreferences`).
    var programRest: Int?
    /// Por tiempo: el mayor tiempo de la última vez (T1-B). Nil: primera vez o no es por tiempo.
    var lastSeconds: Int?
    /// Cómo se mide: con "peso y tiempo" la placa lleva el peso además de los segundos.
    var measure: ExerciseMeasure = .weightAndReps
    /// Se hace de un lado a la vez: la placa dice qué lado toca.
    var isUnilateral: Bool = false

    var isFirstTime: Bool { lastTime == nil }
    /// Va con dos mancuernas; se ve «2 × 20» y el volumen cuenta las dos.
    var isPair: Bool { PairedDumbbells.isPair(key: key, loadKind: loadKind, isUnilateral: isUnilateral, equipment: equipment) }
}

extension Routine {
    /// Sesión y reloj guardan notas por clave de ejercicio. Dos dosis no identifican una sola fila.
    func uniqueItem(for exerciseKey: String) -> RoutineExercise? {
        let matches = (items ?? []).filter { $0.exercise?.key == exerciseKey }
        return matches.count == 1 ? matches.first : nil
    }
}

extension RestPreferences {
    /// Los descansos de una sesión. Manda lo que elegiste: el del ejercicio y luego el general. Si no has elegido ninguno,
    /// el que trae el programa.
    @MainActor
    static func session(_ chosen: RestSetting?, info: [String: ExerciseInfo]) -> RestPreferences {
        var preferences = RestPreferences(always: chosen ?? .defaultRecovery)
        for (key, value) in info {
            if let setting = value.restSetting {
                preferences.byExercise[key] = setting
            } else if chosen == nil, let seconds = value.programRest {
                preferences.byExercise[key] = .fixed(rounding: seconds)
            }
        }
        return preferences
    }
}

extension ProgressionRule {
    /// Las series salen de un porcentaje de tu máximo, no de la rutina.
    var isPercent: Bool { if case .percentOfTrainingMax = self { true } else { false } }
}

/// Arma la sesión de hoy desde una rutina: las series planeadas con la progresión ya aplicada.
@MainActor
enum Planner {
    struct Plan {
        var exercises: [SessionExercise]
        var info: [String: ExerciseInfo]
        /// El mismo ejercicio puede tener dos dosis en una rutina. Conservar la identidad y propuesta de cada fila.
        var routineItems: [(id: PersistentIdentifier, info: ExerciseInfo)] = []
    }

    static func plan(for routine: Routine, history: TrainingHistory, now: Date) -> Plan {
        var exercises: [SessionExercise] = []
        var info: [String: ExerciseInfo] = [:]
        var routineItems: [(id: PersistentIdentifier, info: ExerciseInfo)] = []
        // Con programa activo, el programa manda: su regla, la semana (5/3/1) y la descarga.
        let program = ProgramStore.sessionPlan(for: routine, now: now)
        for item in routine.sortedItems {
            guard let exercise = item.exercise else { continue }
            // La regla de la rutina; si no trae, la del ejercicio ("Cómo sube" de Nuevo ejercicio); si no, lineal.
            let rule = item.progression ?? exercise.progression ?? .linear(increment: exercise.loadKind.step)
            var outcomes = history.outcomes(of: exercise.key)
            if !history.usesEffort { outcomes = history.fromDone(outcomes, reps: item.specs.first { $0.kind.isWorking && !$0.kind.isTimed }?.reps) }
            // Un peso aceptado de Claude o ChatGPT manda hasta entrenarlo: sin vez pasada, van las series de la rutina. Lo que
            // decide el programa o un porcentaje de tu máximo no se toca.
            if !history.accepted.isEmpty, program?.day.exercises.contains(where: { $0.exerciseKey == exercise.key }) != true, !rule.isPercent {
                let last = history.outcomes(of: exercise.key, includingLight: true).last?.date
                if history.accepted.contains(where: { $0.holds(routine: routine.key, exercise: exercise.key, specs: item.specs, lastTrained: last) }) {
                    outcomes = []
                }
            }
            // "Tú decides": sin propuesta; las series van como en la rutina y la pista solo dice la vez pasada.
            var proposal = outcomes.isEmpty || item.isManualProgression ? nil
                : Progression.next(rule: rule, history: outcomes, equipment: exercise.loadKind.equipment,
                                   context: routineContext(rule: rule, item: item, outcomes: outcomes, now: now))
            var sets = item.specs
            if let program {
                let prescription = programSets(item: item, exercise: exercise, rule: rule, outcomes: outcomes, plan: program, now: now,
                                               history: history)
                sets = prescription.sets
                proposal = prescription.proposal
            } else if let proposal, let prescribed = proposal.prescribedSets, !prescribed.isEmpty {
                // % del Training Max fuera de un programa: las series de la semana del ciclo (con su AMRAP) y el
                // calentamiento de la rutina.
                sets = sets.filter { !$0.kind.isWorking } + prescribed
            } else if let proposal {
                // La progresión manda en las series de trabajo; el calentamiento y los tramos del drop siguen como en la
                // rutina. Un drop planeado con otro peso que la primera serie de trabajo (3 × 30 y el drop desde 20)
                // conserva el suyo: la progresión sale de la primera y lo subía a 30 con su tramo de 12.5 (QA de tipos de
                // serie).
                let base = sets.first { $0.kind.isWorking && !$0.kind.isTimed }?.weight
                for i in sets.indices where sets[i].kind.isWorking && !sets[i].kind.isTimed {
                    if sets[i].kind == .drop, let base, abs(sets[i].weight - base) > 1e-9 { continue }
                    setWeight(&sets[i], proposal.weight, equipment: exercise.loadKind.equipment)
                    if proposal.reps > 0 { sets[i].reps = proposal.reps }
                }
            }
            // SL: en su semana ligera, desde el peso de la última vez de verdad (no desde lo que tocaría subir).
            if program == nil, history.lightWeeks.contains(where: { $0.exerciseKey == exercise.key && $0.contains(now) }) {
                let equipment = exercise.loadKind.equipment
                if var light = proposal, let last = outcomes.last {
                    if light.prescribedSets == nil {
                        for i in sets.indices where sets[i].kind.isWorking && !sets[i].kind.isTimed && abs(sets[i].weight - light.weight) < 1e-9 {
                            setWeight(&sets[i], last.targetWeight, equipment: equipment)
                            if last.targetReps > 0 { sets[i].reps = last.targetReps }
                        }
                    }
                    light.previousWeight = last.targetWeight
                    light.weight = LightWeek.weight(from: last.targetWeight, equipment: equipment)
                    if last.targetReps > 0 { light.reps = last.targetReps }
                    light.change = light.weight < light.previousWeight ? .decrease : .hold
                    light.reason.trigger = .lightWeek
                    light.prescribedSets = nil
                    proposal = light
                }
                sets = LightWeek.lighten(sets, equipment: equipment)
            }
            // Lo planeado se ajusta a lo que hay en el gimnasio activo (Gimnasios y discos): en casa, con mancuernas hasta 25,
            // el press de 32 queda en 25. Con lo estándar no cambia nada.
            let equipment = exercise.loadKind.equipment
            for i in sets.indices where sets[i].weight > 0 && !sets[i].kind.isTimed {
                setWeight(&sets[i], equipment.rounded(sets[i].weight), equipment: equipment)
            }
            exercises.append(SessionExercise(exerciseID: exercise.key, name: exercise.localizedName, sets: sets,
                                             supersetGroup: item.supersetGroup))
            let rowInfo = ExerciseInfo(key: exercise.key, name: exercise.localizedName, equipment: exercise.localizedEquipment,
                                              note: item.localizedNote, loadKind: exercise.loadKind, isBodyweight: exercise.isBodyweight,
                                              repRange: item.repRange, lastTime: history.lastTop(of: exercise.key),
                                              proposal: proposal, restSetting: exercise.restSetting,
                                              lastSeconds: history.lastSeconds(of: exercise.key),
                                              measure: exercise.measure, isUnilateral: exercise.isUnilateral)
            var sessionInfo = rowInfo
            sessionInfo.programRest = program?.day.exercises.first { $0.exerciseKey == exercise.key }?.restSeconds
            if info[exercise.key] != nil || rowInfo.note == nil { sessionInfo.note = exercise.note }
            info[exercise.key] = sessionInfo
            routineItems.append((item.persistentModelID, rowInfo))
        }
        return Plan(exercises: exercises, info: info, routineItems: routineItems)
    }

    /// Las series de un ejercicio en una sesión del programa. Si el programa lo declara: el calentamiento de la rutina y las
    /// series de trabajo que prescribe (su regla, el Training Max y la descarga de la semana). Si no (un extra de la
    /// rutina): las de la rutina con su progresión, y en descarga el 60 % de las series y −10 %.
    private static func programSets(item: RoutineExercise, exercise: Exercise, rule: ProgressionRule, outcomes: [ExerciseOutcome],
                                    plan: ProgramStore.SessionPlan, now: Date, history: TrainingHistory) -> (sets: [SetSpec], proposal: ProgressionProposal?) {
        let equipment = exercise.loadKind.equipment
        let specs = item.specs
        let warmups = specs.filter { !$0.kind.isWorking }
        // La receta de programa solo expresa una duración y ninguna carga por tiempo.
        // En una importación, aplicar la progresión y la descarga sobre las series reales de la rutina.
        let declared = plan.day.exercises.first { $0.exerciseKey == exercise.key }
        let importedTime = declared != nil && plan.program.source == .imported && specs.contains(where: { $0.kind.isTimed })
        if let declared, !importedTime {
            let past = history.outcomes(of: declared, routineKey: plan.day.routineKey, program: plan.program)
            // Sin historial, las series revisadas son la receta inicial. La regla solo describe una
            // serie y perdería, por ejemplo, los distintos pesos de una pirámide.
            if plan.program.source == .imported, past.own.isEmpty, past.other.isEmpty, !declared.rule.isPercent,
               plan.program.kind(ofWeek: plan.week, extraDeloads: plan.acceptedDeloads) != .deload {
                return (specs, nil)
            }
            let prescription = ProgramEngine.prescribe(declared, week: plan.week, program: plan.program, history: past.own,
                                                       trainingMax: plan.trainingMaxes[exercise.key], equipment: equipment,
                                                       loadIsExtra: exercise.isBodyweight, extraDeloads: plan.acceptedDeloads, now: now,
                                                       otherHistory: past.other, lastSeconds: history.lastSeconds(of: exercise.key))
            let proposal = prescription.proposal.reason.trigger == .noHistory ? nil : prescription.proposal
            return (warmups + prescription.sets, proposal)
        }
        var working = specs.filter { $0.kind.isWorking }
        let proposal = outcomes.isEmpty || (importedTime && working.allSatisfy(\.kind.isTimed)) ? nil
            : Progression.next(rule: rule, history: outcomes, equipment: equipment,
                               context: routineContext(rule: rule, item: item, outcomes: outcomes, now: now))
        if let proposal {
            for i in working.indices where !working[i].kind.isTimed {
                setWeight(&working[i], proposal.weight, equipment: equipment)
                if proposal.reps > 0 { working[i].reps = proposal.reps }
            }
        }
        if plan.program.kind(ofWeek: plan.week, extraDeloads: plan.acceptedDeloads) == .deload {
            working = Array(working.prefix(plan.program.deload.sets(from: working.count))).map { spec in
                var s = spec
                if !s.kind.isTimed {
                    let lighter = Progression.lighter(spec.weight, by: 1 - plan.program.deload.weightFraction)
                    setWeight(&s, equipment.rounded(lighter), equipment: equipment)
                }
                return s
            }
        }
        return (warmups + working, proposal)
    }

    /// Cambia el peso de una serie planeada. En un drop, sus tramos lo siguen en la misma proporción (T2-C): al subir de 25
    /// a 27.5, el 25 → 15 pasa a 27.5 → 17.5 (redondeado a lo que existe), nunca a un tramo igual o más pesado.
    static func setWeight(_ spec: inout SetSpec, _ weight: Double, equipment: LoadEquipment) {
        if spec.kind == .drop, abs(spec.weight - weight) > 1e-9 || !SetSpec.isValidDrop(spec.weight, spec.dropWeights) {
            spec.dropWeights = SetSpec.followingDrops(spec.dropWeights, from: spec.weight, to: weight, equipment: equipment)
        }
        spec.weight = weight
    }

    /// El contexto de la regla fuera de un programa. % del Training Max: el TM que eligió la persona (o, sin él, el 90 %
    /// del e1RM) y la semana del ciclo, que avanza una por cada sesión hecha de ese ejercicio. Por reserva: si es lastre.
    static func routineContext(rule: ProgressionRule, item: RoutineExercise, outcomes: [ExerciseOutcome], now: Date) -> ProgressionContext {
        switch rule {
        case .percentOfTrainingMax(let weeks, _, _):
            let week = weeks.isEmpty ? 1 : outcomes.count % weeks.count + 1
            return ProgressionContext(trainingMax: item.trainingMax, weekInCycle: week, now: now)
        case .reserve:
            return ProgressionContext(loadIsExtra: item.exercise?.isBodyweight ?? false, now: now)
        case .linear, .doubleProgression:
            // Las reps de la rutina (hasta 4 más antes de un salto grande) y hoy (tras una pausa larga, más ligero).
            return ProgressionContext(loadIsExtra: item.exercise?.isBodyweight ?? false,
                                      plannedReps: item.specs.first { $0.kind.isWorking && !$0.kind.isTimed }?.reps, now: now)
        }
    }

    /// Info de un ejercicio del catálogo que no viene de una rutina (demos, reemplazos).
    static func info(for exercise: Exercise, note: String? = nil, history: TrainingHistory) -> ExerciseInfo {
        // Fuera de una rutina, la nota del ejercicio (la fijada en una sesión libre o en uno agregado hoy).
        ExerciseInfo(key: exercise.key, name: exercise.localizedName, equipment: exercise.localizedEquipment, note: note ?? exercise.note,
                     loadKind: exercise.loadKind, isBodyweight: exercise.isBodyweight, repRange: nil,
                     lastTime: history.lastTop(of: exercise.key), proposal: nil, restSetting: exercise.restSetting,
                     lastSeconds: history.lastSeconds(of: exercise.key),
                     measure: exercise.measure, isUnilateral: exercise.isUnilateral)
    }
}

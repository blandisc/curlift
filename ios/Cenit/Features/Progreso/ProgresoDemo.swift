import Foundation
import SwiftData
import CenitCore
import CenitDesign

// Solo en compilaciones de demostración (Debug, o "Cénit muestra" con MUESTRA/VACIA); fuera de la app real.
#if DEBUG || MUESTRA || VACIA
/// `-cenitScreen progreso | historial | sesion-pasada | sesion-pasada-menu | records` con los datos del diseño (y
/// `PendientesV1` para Tus récords): historial desde marzo de 2024 (214 sesiones contando la de hoy) y la sesión de hoy,
/// Empuje B de 9:41 a 10:37 con dos récords (100 × 6 y 34 × 10), como el Fin del diseño. Con `-cenitToday 2026-10-22`.
@MainActor
enum ProgresoDemo {
    /// El primer día del historial del diseño ("Desde marzo de 2024").
    static let firstDay = DateComponents(year: 2024, month: 3, day: 4)
    /// Sesiones en total, con la de hoy ("214 sesiones").
    static let totalSessions = 214
    /// Minutos de la sesión de hoy (9:41 a 10:37).
    static let todayMinutes: Double = 56

    static func prepare(app: AppModel, context: ModelContext, today: Date) {
        // Tu progreso vive en Entrenar: la demo abre Entrenar y `HoyView.openDemo` empuja la ruta.
        app.tab = .entrenar
        seedOlderHistory(context: context, today: today)
        let key = Seed.pushKey
        guard let routine = try? context.fetch(FetchDescriptor<Routine>(predicate: #Predicate { $0.key == key })).first else { return }
        let end = today.addingTimeInterval(todayMinutes * 60)
        let clock = FixedClock(now: end)
        app.setClock(clock)
        // La sesión de hoy, igual que `-cenitScreen fin`: los 21 pasos, terminar y "muy duro".
        let model = DemoScreen.push(routine: routine, context: context, start: today, clock: clock, rest: .defaultRecovery)
        let steps = 21
        model.simulate(count: steps, from: today, spacing: min(150, (todayMinutes * 60 - 60) / Double(steps)))
        model.finish()
        model.setSessionEffort(.veryHard)
        model.save()
    }

    /// Lo de antes de las semanas sembradas (`Seed.seedHistory`): desde marzo de 2024, con el plan de la semana y Rápido
    /// de vez en cuando, repartido parejo hasta llegar a 214 sesiones. Más ligero mientras más viejo.
    /// `firstDay` y `totalSessions` cambian el tramo (la prueba de rendimiento siembra dos años y 400 sesiones).
    static func seedOlderHistory(context: ModelContext, today: Date, firstDay: DateComponents = Self.firstDay,
                                 totalSessions: Int = Self.totalSessions) {
        let calendar = WeekPlan.calendar
        guard let thisMonday = WeekPlan.week(containing: today).first,
              let seededStart = calendar.date(byAdding: .day, value: -WeekPlan.historyWeeks * 7, to: thisMonday),
              let first = calendar.date(from: firstDay) else { return }
        let existing = (try? context.fetchCount(FetchDescriptor<Workout>(predicate: #Predicate { $0.endedAt != nil }))) ?? 0
        let need = totalSessions - existing - 1
        guard need > 0 else { return }
        let routines = Dictionary(uniqueKeysWithValues: ((try? context.fetch(FetchDescriptor<Routine>())) ?? []).map { ($0.key, $0) })
        // Lunes Pierna, martes Tirón A, miércoles Full body, jueves Empuje B, viernes Rápido (cada tres semanas), sábado Tirón A.
        let plan: [Int: String] = [0: Seed.legsKey, 1: Seed.pullKey, 2: Seed.fullKey, 3: Seed.pushKey, 5: Seed.pullKey]
        var candidates: [(Date, String)] = []
        var day = first
        var index = 0
        while day < seededStart {
            let weekday = index % 7
            if let key = plan[weekday] { candidates.append((day, key)) }
            if weekday == 4, (index / 7) % 3 == 0 { candidates.append((day, Seed.quickKey)) }
            guard let next = calendar.date(byAdding: .day, value: 1, to: day) else { break }
            day = next
            index += 1
        }
        guard !candidates.isEmpty else { return }
        let picks = (0..<min(need, candidates.count)).map { candidates[$0 * candidates.count / min(need, candidates.count)] }
        for (n, (date, key)) in picks.enumerated() {
            guard let routine = routines[key], let start = calendar.date(bySettingHour: 19, minute: 0, second: 0, of: date) else { continue }
            let weeksBack = Double(calendar.dateComponents([.day], from: date, to: seededStart).day ?? 0) / 7
            let factor = max(0.6, 0.875 - 0.0025 * weeksBack)
            let minutes = Double(routine.estimatedMinutes + n % 5 - 2)
            let workout = Workout(startedAt: start, routineName: routine.name, routineKey: routine.key, type: routine.trainingType)
            workout.endedAt = start.addingTimeInterval(minutes * 60)
            workout.activeKilocalories = Seed.kilocalories[key]
            context.insert(workout)
            var order = 0
            var made: [WorkoutSet] = []
            for item in routine.sortedItems {
                guard let exercise = item.exercise else { continue }
                for (setIndex, base) in item.specs.enumerated() {
                    var spec = base
                    if spec.kind.isWorking, !spec.kind.isTimed {
                        let step = exercise.loadKind.step
                        spec.weight = ((spec.weight * factor) / step + 1e-9).rounded(.down) * step
                    }
                    spec.dropWeights = []
                    if spec.kind == .drop { spec.kind = .normal }
                    let log = SetLog(ref: SetRef(slot: exercise.key, index: setIndex), exerciseID: exercise.key, kind: spec.kind,
                                     side: spec.side, performance: SetPerformance(weight: spec.weight, reps: spec.reps ?? 0),
                                     seconds: spec.seconds, completedAt: start.addingTimeInterval(Double(order) * 170))
                    made.append(WorkoutSet(order: order, exercise: exercise, log: log, target: spec))
                    order += 1
                }
            }
            workout.sets = made
        }
        try? context.save()
    }
}
#endif

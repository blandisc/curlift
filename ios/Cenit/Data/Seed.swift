import Foundation
import SwiftData
import CenitCore
import CenitDesign

/// Dos semillas, separadas:
/// - **Catálogo** (`Seed.catalog(in:)`): los ejercicios en español e inglés. Toda instalación lo tiene; es lo único que
///   siembra una instalación nueva (después vienen "Antes de empezar" y el Primer día, sin rutinas ni historial).
/// - **Demostración** (`Seed.run`): las cinco rutinas del diseño (`HoyV9`, `SesionV10`, `EntrenarV5`) con sus días y unas
/// semanas de historial para que existan "la vez pasada", los récords, la semana y la constancia. Solo para el almacén en
/// memoria de `-cenitScreen` y las pruebas.
@MainActor
enum Seed {
    nonisolated static let pushKey = "empuje-b"
    nonisolated static let pullKey = "tiron-a"
    nonisolated static let legsKey = "pierna"
    nonisolated static let fullKey = "full-body"
    nonisolated static let quickKey = "rapido"

    /// La semilla de catálogo: agrega los ejercicios que falten (por su clave). Correrla de nuevo no hace nada.
    @discardableResult
    static func catalog(in context: ModelContext) -> Catalog {
        let catalog = Catalog(context: context)
        context.saveOrReport()
        return catalog
    }

    /// La semilla de demostración (rutinas e historial del diseño), sobre el catálogo. Siembra una sola vez.
    static func run(in context: ModelContext, now: Date = .now, history: Bool = true) throws {
        let key = pushKey
        guard try context.fetchCount(FetchDescriptor<Routine>(predicate: #Predicate { $0.key == key })) == 0 else { return }
        let catalog = try Catalog(context: context, exercises: context.fetch(FetchDescriptor<Exercise>()))
        let routines = makeRoutines(catalog, in: context)
        if history { seedHistory(routines, catalog: catalog, in: context, now: now) }
        try context.save()
    }

    // MARK: Catálogo

    /// Los ejercicios sembrados, con su nombre y su equipo en los dos idiomas.
    struct Catalog {
        let all: [String: Exercise]

        /// Toma los que ya existen y agrega los que falten.
        @MainActor
        init(context: ModelContext) {
            do {
                self = try Catalog(context: context, exercises: context.fetch(FetchDescriptor<Exercise>()))
            } catch {
                SaveProblems.current.report(error, target: nil, origin: #function)
                self.all = [:]
            }
        }

        init(context: ModelContext, exercises: [Exercise]) {
            let existing = Dictionary(exercises.map { ($0.key, $0) },
                                      uniquingKeysWith: { a, _ in a })
            let entries: [Exercise] = [
                Exercise(key: "bench-press", name: "Press banca", nameEN: "Bench press", equipment: "Banca 2", equipmentEN: "Bench 2",
                         muscle: .chest, load: .barbell),
                Exercise(key: "incline-db-press", name: "Press inclinado", nameEN: "Incline press", equipment: "Mancuernas",
                         equipmentEN: "Dumbbells", muscle: .chest, load: .dumbbells),
                Exercise(key: "lateral-raise", name: "Elevaciones laterales", nameEN: "Lateral raises", equipment: "Mancuernas",
                         equipmentEN: "Dumbbells", muscle: .shoulders, load: .dumbbells),
                Exercise(key: "face-pull", name: "Face pull", nameEN: "Face pull", equipment: "Polea alta", equipmentEN: "High cable",
                         muscle: .shoulders, load: .cable),
                Exercise(key: "dips", name: "Fondos", nameEN: "Dips", equipment: "Con lastre", equipmentEN: "Weighted",
                         muscle: .triceps, load: .bodyweight, isBodyweight: true),
                Exercise(key: "triceps-pushdown", name: "Tríceps en polea", nameEN: "Triceps pushdown", equipment: "Barra recta",
                         equipmentEN: "Straight bar", muscle: .triceps, load: .cable),
                Exercise(key: "pull-up", name: "Dominadas", nameEN: "Pull-ups", equipment: "Barra fija", equipmentEN: "Pull-up bar",
                         muscle: .back, load: .bodyweight, isBodyweight: true),
                Exercise(key: "barbell-row", name: "Remo con barra", nameEN: "Barbell row", equipment: "Barra", equipmentEN: "Barbell",
                         muscle: .back, load: .barbell),
                Exercise(key: "lat-pulldown", name: "Jalón al pecho", nameEN: "Lat pulldown", equipment: "Polea", equipmentEN: "Cable",
                         muscle: .back, load: .cable),
                Exercise(key: "hammer-curl", name: "Curl martillo", nameEN: "Hammer curl", equipment: "Mancuernas", equipmentEN: "Dumbbells",
                         muscle: .biceps, load: .dumbbells),
                Exercise(key: "squat", name: "Sentadilla", nameEN: "Squat", equipment: "Rack 1", equipmentEN: "Rack 1",
                         muscle: .legs, load: .barbell),
                Exercise(key: "bulgarian-split-squat", name: "Zancadas búlgaras", nameEN: "Bulgarian split squats",
                         equipment: "Mancuernas", equipmentEN: "Dumbbells", muscle: .legs, load: .dumbbells),
                Exercise(key: "leg-press", name: "Prensa", nameEN: "Leg press", equipment: "Máquina", equipmentEN: "Machine",
                         muscle: .legs, load: .machine),
                Exercise(key: "hack-squat", name: "Sentadilla hack", nameEN: "Hack squat", equipment: "Máquina", equipmentEN: "Machine",
                         muscle: .legs, load: .machine),
                Exercise(key: "leg-curl", name: "Curl femoral", nameEN: "Leg curl", equipment: "Máquina", equipmentEN: "Machine",
                         muscle: .legs, load: .machine),
                Exercise(key: "seated-leg-curl", name: "Curl femoral sentado", nameEN: "Seated leg curl", equipment: "Máquina",
                         equipmentEN: "Machine", muscle: .legs, load: .machine),
                Exercise(key: "calf-raise", name: "Pantorrilla", nameEN: "Calf raise", equipment: "Máquina", equipmentEN: "Machine",
                         muscle: .legs, load: .machine),
                Exercise(key: "deadlift", name: "Peso muerto", nameEN: "Deadlift", equipment: "Barra", equipmentEN: "Barbell",
                         muscle: .back, load: .barbell),
                Exercise(key: "overhead-press", name: "Press militar", nameEN: "Overhead press", equipment: "Barra", equipmentEN: "Barbell",
                         muscle: .shoulders, load: .barbell),
                Exercise(key: "lunge", name: "Zancadas", nameEN: "Lunges", equipment: "Mancuernas", equipmentEN: "Dumbbells",
                         muscle: .legs, load: .dumbbells),
                Exercise(key: "db-row", name: "Remo con mancuerna", nameEN: "Dumbbell row", equipment: "Mancuernas",
                         equipmentEN: "Dumbbells", muscle: .back, load: .dumbbells),
                Exercise(key: "plank", name: "Plancha", nameEN: "Plank", equipment: "Peso corporal", equipmentEN: "Bodyweight",
                         muscle: .core, load: .bodyweight, isBodyweight: true),
                // El primer entrenamiento sugerido (Full body A).
                Exercise(key: "goblet-squat", name: "Sentadilla con copa", nameEN: "Goblet squat", equipment: "Mancuernas",
                         equipmentEN: "Dumbbells", muscle: .legs, load: .dumbbells),
                Exercise(key: "db-bench-press", name: "Press con mancuernas", nameEN: "Dumbbell bench press", equipment: "Mancuernas",
                         equipmentEN: "Dumbbells", muscle: .chest, load: .dumbbells),
                // Sustitutos y extras de la biblioteca (Reemplazar y Agregar ejercicio del diseño).
                Exercise(key: "incline-machine-press", name: "Press inclinado en máquina", nameEN: "Incline machine press",
                         equipment: "Hammer · asiento 4", equipmentEN: "Hammer · seat 4", muscle: .chest, load: .machine),
                Exercise(key: "incline-barbell-press", name: "Press inclinado con barra", nameEN: "Incline barbell press",
                         equipment: "Banco 2", equipmentEN: "Bench 2", muscle: .chest, load: .barbell),
                Exercise(key: "low-cable-fly", name: "Aperturas en polea baja", nameEN: "Low cable fly", equipment: "Polea doble",
                         equipmentEN: "Dual cable", muscle: .chest, load: .cable),
                Exercise(key: "cable-fly", name: "Aperturas en polea", nameEN: "Cable fly", equipment: "Polea doble",
                         equipmentEN: "Dual cable", muscle: .chest, load: .cable),
                Exercise(key: "feet-elevated-push-up", name: "Flexiones con pies elevados", nameEN: "Feet-elevated push-ups",
                         equipment: "Peso corporal", equipmentEN: "Bodyweight", muscle: .chest, load: .bodyweight, isBodyweight: true),
                Exercise(key: "db-shoulder-press", name: "Press militar con mancuernas", nameEN: "Dumbbell shoulder press",
                         equipment: "Mancuernas", equipmentEN: "Dumbbells", muscle: .shoulders, load: .dumbbells),
                Exercise(key: "overhead-triceps-extension", name: "Extensión de tríceps sobre la cabeza",
                         nameEN: "Overhead triceps extension", equipment: "Polea", equipmentEN: "Cable", muscle: .triceps, load: .cable),
                Exercise(key: "machine-row", name: "Remo en máquina", nameEN: "Machine row", equipment: "Máquina", equipmentEN: "Machine",
                         muscle: .back, load: .machine),
                Exercise(key: "barbell-curl", name: "Curl con barra", nameEN: "Barbell curl", equipment: "Barra", equipmentEN: "Barbell",
                         muscle: .biceps, load: .barbell),
            ]
            var all = existing
            for entry in entries where all[entry.key] == nil {
                // Los de un lado a la vez llegan marcados.
                if LibraryCatalog.unilateralKeys.contains(entry.key) { entry.isUnilateral = true }
                if entry.key == "plank" { entry.measure = .time }
                context.insert(entry)
                all[entry.key] = entry
            }
            self.all = all
        }

        subscript(_ key: String) -> Exercise { all[key]! }
    }

    // MARK: Rutinas

    /// Un ejercicio de una rutina: sus series, nota, regla y superserie.
    private struct Item {
        var key: String
        var sets: [SetSpec]
        var superset: Int? = nil
        var note: (String, String)? = nil
        var rule: ProgressionRule? = nil
        var range: ClosedRange<Int>? = nil
    }

    private static func work(_ count: Int, _ weight: Double, _ reps: Int) -> [SetSpec] {
        Array(repeating: .work(weight, reps: reps), count: count)
    }

    /// Los pesos del ejemplo están en kilos (los del diseño). Con libras (`-cenitUnits lb`) se siembran como los sembraría
    /// alguien en un gimnasio en libras: lo más cercano de 5 en 5 lb (34 kg → 75 lb, 32 → 70, 100 → 220), guardado en kilos
    /// exactos. Así "la vez pasada 70 × 10 · sube 5 lb" y nada de 70.5 lb.
    static func load(_ kilograms: Double) -> Double {
        guard WeightDisplay.unit == .pounds, kilograms > 0 else { return kilograms }
        let pounds = max(5, (MassUnit.pounds.value(kilograms) / 5).rounded() * 5)
        return MassUnit.pounds.kilograms(pounds)
    }

    /// Una serie del ejemplo en la unidad de la demo (ver `load`).
    static func load(_ spec: SetSpec) -> SetSpec {
        var spec = spec
        spec.weight = load(spec.weight)
        spec.dropWeights = spec.dropWeights.map(load)
        return spec
    }

    /// Calorías activas de una sesión de cada rutina.
    static let kilocalories: [String: Double] = [legsKey: 430, pullKey: 380, fullKey: 430, pushKey: 410, quickKey: 180]

    /// Los días de cada rutina (1 = lunes): lunes Pierna, martes y sábado Tirón A, miércoles Full body y jueves Empuje B.
    /// Rápido no tiene días.
    static let weekdays: [String: Set<Int>] = [legsKey: [1], pullKey: [2, 6], fullKey: [3], pushKey: [4]]

    static func makeRoutines(_ catalog: Catalog, in context: ModelContext) -> [String: Routine] {
        let definitions: [(String, String, String, TrainingType, Int, [Item])] = [
            (pushKey, "Empuje B", "Push B", .empuje, 55, [
                Item(key: "bench-press", sets: [.warmup(60, reps: 10), .warmup(80, reps: 5)] + work(4, 100, 6),
                     note: ("agarre a un puño del anillo", "grip a fist from the ring"), rule: .linear(increment: 2.5)),
                Item(key: "incline-db-press", sets: work(3, 34, 10), note: ("banco en la muesca 3", "bench on notch 3"),
                     rule: .linear(increment: 2), range: 8...10),
                Item(key: "lateral-raise", sets: work(3, 12, 15), superset: 1, rule: .linear(increment: 2)),
                Item(key: "face-pull", sets: work(3, 20, 15), superset: 1, note: ("cuerda", "rope"), rule: .linear(increment: 2.5)),
                Item(key: "dips", sets: work(3, 10, 8), rule: .linear(increment: 2.5)),
                Item(key: "triceps-pushdown", sets: work(2, 25, 12) + [.drop(25, reps: 12, then: [15])],
                     note: ("la última es drop", "the last one is a drop"), rule: .linear(increment: 2.5)),
            ]),
            (pullKey, "Tirón A", "Pull A", .tiron, 50, [
                Item(key: "pull-up", sets: work(4, 5, 6), rule: .linear(increment: 2.5)),
                Item(key: "barbell-row", sets: work(4, 70, 8), rule: .linear(increment: 2.5)),
                Item(key: "lat-pulldown", sets: work(3, 55, 10), rule: .linear(increment: 2.5)),
                Item(key: "face-pull", sets: work(3, 20, 15), rule: .linear(increment: 2.5)),
                Item(key: "hammer-curl", sets: work(3, 14, 12), rule: .linear(increment: 2)),
            ]),
            (legsKey, "Pierna", "Legs", .pierna, 60, [
                Item(key: "squat", sets: work(3, 110, 5), rule: .linear(increment: 5)),
                Item(key: "bulgarian-split-squat", sets: Array(repeating: SetSpec(kind: .unilateral, weight: 20, reps: 10), count: 3),
                     rule: .linear(increment: 2)),
                Item(key: "leg-press", sets: work(3, 180, 12), rule: .linear(increment: 5)),
                Item(key: "leg-curl", sets: work(3, 40, 12), rule: .linear(increment: 2.5)),
                Item(key: "calf-raise", sets: work(3, 60, 15), rule: .linear(increment: 5)),
            ]),
            (fullKey, "Full body", "Full body", .full, 45, [
                Item(key: "deadlift", sets: work(3, 130, 5), rule: .linear(increment: 5)),
                Item(key: "overhead-press", sets: work(3, 45, 8), rule: .linear(increment: 2.5)),
                Item(key: "lunge", sets: work(3, 20, 10), rule: .linear(increment: 2)),
                Item(key: "db-row", sets: work(3, 32, 10), rule: .linear(increment: 2)),
                Item(key: "plank", sets: Array(repeating: .timed(seconds: 45), count: 3)),
            ]),
            (quickKey, "Rápido", "Quick", .rapido, 20, [
                Item(key: "feet-elevated-push-up", sets: work(2, 0, 12), rule: .linear(increment: 2.5)),
                Item(key: "db-row", sets: work(2, 32, 10), rule: .linear(increment: 2)),
                Item(key: "lunge", sets: work(2, 20, 10), rule: .linear(increment: 2)),
                Item(key: "plank", sets: Array(repeating: .timed(seconds: 45), count: 2)),
            ]),
        ]
        var result: [String: Routine] = [:]
        for (index, (key, name, nameEN, type, minutes, items)) in definitions.enumerated() {
            let routine = Routine(key: key, name: name, nameEN: nameEN, type: type, estimatedMinutes: minutes)
            routine.createdAt = Date(timeIntervalSince1970: 1_790_000_000 + Double(index))
            routine.weekdays = weekdays[key] ?? []
            context.insert(routine)
            for (order, item) in items.enumerated() {
                let entry = RoutineExercise(order: order, exercise: catalog[item.key], supersetGroup: item.superset,
                                            note: item.note?.0, noteEN: item.note?.1, progression: item.rule, repRange: item.range)
                context.insert(entry)
                entry.routine = routine
                for (n, spec) in item.sets.map(load).enumerated() {
                    let set = RoutineSet(order: n, spec: spec)
                    context.insert(set)
                    set.item = entry
                }
            }
            result[key] = routine
        }
        return result
    }

    // MARK: Historial

    /// La vez pasada de Empuje B (jueves de la semana anterior): de aquí salen "La vez pasada 32 × 10 · sube 2 kg"
    /// y los récords del Fin ("antes 97.5 × 6").
    static let lastPush: [String: [SetSpec]] = [
        "bench-press": [.warmup(60, reps: 10), .warmup(80, reps: 5)] + work(4, 97.5, 6),
        "incline-db-press": work(3, 32, 10),
        "lateral-raise": work(3, 12, 15),
        "face-pull": work(3, 20, 15),
        "dips": work(3, 7.5, 8),
        "triceps-pushdown": work(3, 25, 12),
    ]

    /// Reps hechas la vez pasada cuando no se llegó al objetivo (por serie de trabajo).
    static let lastPushMisses: [String: [Int]] = [
        "lateral-raise": [15, 15, 13],
        "face-pull": [15, 15, 14],
        "triceps-pushdown": [12, 12, 11],
    ]

    /// Redondea hacia abajo al paso del equipo. Más simple que `LoadEquipment.rounded` (que arma todas las combinaciones
    /// de discos) y suficiente para sembrar.
    private static func roundedDown(_ weight: Double, step: Double) -> Double {
        (weight / step + 1e-9).rounded(.down) * step
    }

    /// Cinco semanas de historial y lo de esta semana hasta ayer, según los días de cada rutina.
    static func seedHistory(_ routines: [String: Routine], catalog: Catalog, in context: ModelContext, now: Date) {
        let calendar = WeekPlan.calendar
        let today = calendar.startOfDay(for: now)
        guard let monday = WeekPlan.week(containing: now).first else { return }
        let plan = routines.values.flatMap { routine in routine.weekdays.map { ($0, routine.key) } }.sorted { $0.0 < $1.0 }
        for weekOffset in -WeekPlan.historyWeeks...0 {
            for (weekday, key) in plan {
                guard let routine = routines[key],
                      let day = calendar.date(byAdding: .day, value: weekOffset * 7 + weekday - 1, to: monday), day < today,
                      let start = calendar.date(bySettingHour: 19, minute: 0, second: 0, of: day) else { continue }
                let isLastPush = key == pushKey && weekOffset == -1
                // Semanas más viejas, un poco más ligeras: −2.5 % por semana, redondeado a lo que existe.
                let back = Double(-weekOffset)
                let factor = 1 - 0.025 * back
                let workout = Workout(startedAt: start, routineName: routine.name, routineKey: routine.key, type: routine.trainingType)
                workout.endedAt = start.addingTimeInterval(Double(routine.estimatedMinutes) * 60)
                workout.activeKilocalories = kilocalories[key]
                context.insert(workout)
                var order = 0
                var made: [WorkoutSet] = []
                for item in routine.sortedItems {
                    guard let exercise = item.exercise else { continue }
                    var specs: [SetSpec]
                    if key == pushKey, let last = lastPush[exercise.key] {
                        specs = last.map(load)
                        if !isLastPush {
                            // Antes de la vez pasada: más ligero. Los fondos llegaron a +10 hace cuatro semanas (no hay récord hoy).
                            specs = specs.map { spec in
                                var s = spec
                                if s.kind.isWorking {
                                    s.weight = exercise.key == "dips" && weekOffset == -4
                                        ? load(10) : roundedDown(s.weight * (1 - 0.025 * (back - 1)), step: exercise.loadKind.step)
                                }
                                return s
                            }
                        }
                    } else {
                        specs = item.specs.map { spec in
                            var s = spec
                            if s.kind.isWorking, !s.kind.isTimed { s.weight = roundedDown(s.weight * factor, step: exercise.loadKind.step) }
                            s.dropWeights = []
                            if s.kind == .drop { s.kind = .normal }
                            return s
                        }
                    }
                    // El face pull también va en Tirón A: ahí tampoco se completó la última serie (por eso hoy "igual").
                    let misses = isLastPush ? lastPushMisses[exercise.key]
                        : exercise.key == "face-pull" ? lastPushMisses["face-pull"] : nil
                    var workingIndex = 0
                    for (index, spec) in specs.enumerated() {
                        var reps = spec.reps ?? 0
                        if spec.kind.isWorking {
                            if let misses, misses.indices.contains(workingIndex) { reps = misses[workingIndex] }
                            workingIndex += 1
                        }
                        let log = SetLog(ref: SetRef(slot: exercise.key, index: index), exerciseID: exercise.key, kind: spec.kind,
                                         side: spec.side, performance: SetPerformance(weight: spec.weight, reps: reps),
                                         seconds: spec.seconds, completedAt: start.addingTimeInterval(Double(order) * 170))
                        made.append(WorkoutSet(order: order, exercise: exercise, log: log, target: spec))
                        order += 1
                    }
                }
                // Hace tres semanas, el press inclinado en máquina también entró en Empuje B: de ahí sale "60 kg · tu
                // historial" al reemplazar el press inclinado.
                if key == pushKey, weekOffset == -3, let machine = catalog.all["incline-machine-press"] {
                    for index in 0..<3 {
                        let log = SetLog(ref: SetRef(slot: machine.key, index: index), exerciseID: machine.key, kind: .normal, side: .both,
                                         performance: SetPerformance(weight: load(60), reps: 10),
                                         completedAt: start.addingTimeInterval(Double(order) * 170))
                        made.append(WorkoutSet(order: order, exercise: machine, log: log, target: .work(load(60), reps: 10)))
                        order += 1
                    }
                }
                // De una vez: asignar la relación serie por serie hace lento el primer arranque.
                workout.sets = made
            }
        }
    }
}

import Foundation
import SwiftData
import CenitCore
import CenitDesign

/// El primer entrenamiento que Cénit sugiere a quien no tiene rutinas: Full body A, cinco ejercicios básicos de tres series,
/// sin pesos. Es un valor: no entra a SwiftData hasta que la persona lo empieza o lo abre ("Empezar", "Ver rutina");
/// entonces se guarda como rutina con los días propuestos.
struct StarterRoutine: Equatable {
    struct Item: Equatable {
        var key: String
        var sets: [SetSpec]
    }

    static let key = "full-body-a"

    var name: String { String(localized: "Full body A") }
    /// Full body: también para lo que se dibuja antes de que exista (la semana vacía de Entrenar).
    static let trainingType: TrainingType = .full
    var type: TrainingType { Self.trainingType }
    let minutes = 45
    let items: [Item]

    /// Las reps según lo que busca: fuerza 8, músculo 10, salud 12. La plancha va por tiempo.
    init(goal: TrainingFocus?) {
        let reps = switch goal {
        case .strength: 8
        case .muscle, nil: 10
        case .health: 12
        }
        let work = Array(repeating: SetSpec.work(0, reps: reps), count: 3)
        items = [
            Item(key: "goblet-squat", sets: work),
            Item(key: "db-bench-press", sets: work),
            Item(key: "db-row", sets: work),
            Item(key: "romanian-deadlift", sets: work),
            Item(key: "plank", sets: Array(repeating: .timed(seconds: 30), count: 3)),
        ]
    }

    var setCount: Int { items.reduce(0) { $0 + $1.sets.count } }

    /// El nombre de cada ejercicio, del catálogo.
    @MainActor
    func exerciseNames(in context: ModelContext) -> [String] {
        items.map { item in
            let key = item.key
            let exercise = try? context.fetch(FetchDescriptor<Exercise>(predicate: #Predicate { $0.key == key })).first
            return exercise?.localizedName ?? key
        }
    }

    /// Vista previa sin crear una rutina al cancelar o volver a elegir el objetivo.
    @MainActor
    func preview(history: TrainingHistory, in context: ModelContext) -> Planner.Plan {
        var plan = Planner.Plan(exercises: [], info: [:])
        for item in items {
            guard let exercise = LibraryActions.exercise(item.key, in: context) else {
                return Planner.Plan(exercises: [], info: [:])
            }
            plan.exercises.append(SessionExercise(exerciseID: item.key, name: exercise.localizedName, sets: item.sets))
            plan.info[item.key] = Planner.info(for: exercise, history: history)
        }
        return plan
    }

    /// La guarda como rutina con sus días (o devuelve la que ya se guardó).
    @MainActor
    @discardableResult
    func materialize(weekdays: Set<Int>, in context: ModelContext) -> Routine? {
        let key = Self.key
        let exercises: [Exercise]
        do {
            if let found = try context.fetch(FetchDescriptor<Routine>(predicate: #Predicate { $0.key == key })).first {
                return found.workingSetCount > 0 ? found : nil
            }
            exercises = try items.compactMap { item in
                let itemKey = item.key
                return try context.fetch(FetchDescriptor<Exercise>(predicate: #Predicate { $0.key == itemKey })).first
            }
        } catch {
            SaveProblems.current.report(error, target: nil, origin: #function)
            return nil
        }
        guard !exercises.isEmpty, exercises.count == items.count, items.contains(where: { item in
            item.sets.contains { $0.kind.isWorking }
        }) else { return nil }
        let routine = Routine(key: key, name: "Full body A", nameEN: "Full body A", type: type, estimatedMinutes: minutes)
        routine.weekdays = weekdays
        context.insert(routine)
        for (order, item) in items.enumerated() {
            let exercise = exercises[order]
            let entry = RoutineExercise(order: order, exercise: exercise, progression: .linear(increment: exercise.loadKind.step))
            context.insert(entry)
            entry.routine = routine
            for (n, spec) in item.sets.enumerated() {
                let set = RoutineSet(order: n, spec: spec)
                context.insert(set)
                set.item = entry
            }
        }
        do {
            try context.save()
            return routine
        } catch {
            // Se reintenta desde la vista previa. El contexto ya no contiene la inserción.
            context.delete(routine)
            SaveProblems.current.report(error, target: nil, origin: #function)
            return nil
        }
    }
}

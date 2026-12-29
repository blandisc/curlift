#if DEBUG
import Foundation
import SwiftData
import CenitCore

/// `-cenitEscenario <nombre>` (solo Debug, sobre una demo `-cenitScreen`): prepara los casos de borde de la sesión para
/// recorrerlos en el simulador (`SessionSafetyUITests`).
///
/// - `medianoche`: son las 00:10 y quedó abierta Empuje B de anoche (empezó a las 23:30, 4 series). Al abrir se retoma.
/// - `vacia`: agrega "Rutina vacía" (sin ejercicios) para probar que no se puede empezar.
///
/// Los tipos de serie (QA), para ver cada caso en el simulador (sobre `-cenitScreen entrenar`)
/// - `plancha`, `plancha-teclado` y `plancha-editar`: la plancha con una serie hecha; con el teclado de segundos abierto;
///   o con "Editar una serie hecha" abierta.
/// - `drop`, `drop-tramo` y `drop-editar`: el drop 25 → 15 → 10 en la placa, después de su primer tramo y ya hecho, abierto.
/// - `drop-cero` y `drop-cero-tramo`: un drop que se eligió sin peso y luego se le puso 40 kg en el editor; en la placa, en su
///   primer tramo o en el segundo.
/// - `unilateral-editar` y `unilateral-fin`: las búlgaras con una serie hecha y abierta; o terminadas, en el Fin.
/// - `solo-calentamiento`: empezar una rutina que solo tiene calentamientos.
/// - `amrap-editor`: Editar rutina con una serie AMRAP.
enum DebugScenario: String {
    case midnight = "medianoche"
    case empty = "vacia"
    case plank = "plancha"
    case plankEdit = "plancha-editar"
    case plankKeypad = "plancha-teclado"
    case drop = "drop"
    case dropSegment = "drop-tramo"
    case dropEdit = "drop-editar"
    case dropZero = "drop-cero"
    case dropZeroSegment = "drop-cero-tramo"
    case unilateralEdit = "unilateral-editar"
    case unilateralFin = "unilateral-fin"
    case onlyWarmups = "solo-calentamiento"
    case amrapEditor = "amrap-editor"
    /// Sobre `primer-hoy`: un solo entrenamiento, hecho hoy.
    case oneWorkout = "una-sesion"
    /// Cinco años de entrenamientos inventados, guardados en disco en su propio archivo: la primera vez se siembran y las
    /// siguientes la app abre como en un iPhone con años de uso (la lectura del historial, en frío).
    case fiveYears = "cinco-anos"

    /// El archivo de `cinco-anos`; nil en los demás, que viven en memoria.
    static var storeURL: URL? {
        current == .fiveYears ? URL.temporaryDirectory.appending(path: "cinco-anos.store") : nil
    }

    static var current: DebugScenario? {
        LaunchFlags.string("cenitEscenario").flatMap(DebugScenario.init(rawValue:))
    }

    @MainActor
    func prepare(app: AppModel, context: ModelContext, today: Date) {
        switch self {
        case .midnight:
            let calendar = WeekPlan.calendar
            guard let midnight = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: today)),
                  let routine = Self.routine(Seed.pushKey, in: context) else { return }
            let start = midnight.addingTimeInterval(-30 * 60)
            let model = SessionModel(routine: routine, context: context, clock: FixedClock(now: start))
            model.simulate(count: 4, from: start.addingTimeInterval(120), spacing: 300) // diseño: libre — segundos entre series, no un espacio
            app.setClock(FixedClock(now: midnight.addingTimeInterval(10 * 60)))
            app.restoreOpenSession(context: context)
        case .fiveYears:
            let calendar = WeekPlan.calendar
            guard let start = calendar.date(byAdding: .year, value: -5, to: today) else { return }
            ProgresoDemo.seedOlderHistory(context: context, today: today,
                                          firstDay: calendar.dateComponents([.year, .month, .day], from: start), totalSessions: 1_200)
            try? context.save()
        case .oneWorkout:
            let bench: [SetSpec] = [.work(60, reps: 8), .work(60, reps: 8), .work(60, reps: 8)], squat: [SetSpec] = [.work(80, reps: 6), .work(80, reps: 6)]
            guard let routine = Self.make("Full body A", [("bench-press", bench), ("squat", squat), ("plank", [.timed(seconds: 45)])], context: context) else { return }
            let start = today.addingTimeInterval(-90 * 60), model = SessionModel(routine: routine, context: context, clock: FixedClock(now: start))
            model.simulate(count: 6, from: start.addingTimeInterval(120))
            model.finish(watchEnd: start.addingTimeInterval(45 * 60))
        case .empty:
            let routine = Routine(key: "rutina-vacia", name: "Rutina vacía", nameEN: "Empty routine", type: .full, estimatedMinutes: 30)
            routine.createdAt = today
            context.insert(routine)
            try? context.save()
        case .plank, .plankEdit, .plankKeypad:
            guard let model = Self.start("Core", [("plank", [.timed(seconds: 45), .timed(seconds: 45)])], app: app, context: context)
            else { return }
            model.simulate(count: 1, from: model.session.startedAt)
            if self == .plankEdit { model.destination = .editDoneSet(SetRef(slot: "plank", index: 0)) }
            if self == .plankKeypad { model.toggle(.keypad) }
        case .drop, .dropSegment, .dropEdit:
            let sets: [SetSpec] = [.work(25, reps: 12), .drop(25, reps: 12, then: [15, 10]), .work(25, reps: 12)]
            guard let model = Self.start("Tríceps", [("triceps-pushdown", sets)], app: app, context: context) else { return }
            model.simulate(count: self == .dropEdit ? 2 : 1, from: model.session.startedAt)
            if self == .dropSegment { model.primaryAction() }
            if self == .dropEdit { model.destination = .editDoneSet(SetRef(slot: "triceps-pushdown", index: 1)) }
        case .dropZero, .dropZeroSegment:
            guard let exercise = Self.exercise("triceps-pushdown", in: context) else { return }
            var draft = RoutineDraft(type: .empuje)
            draft.name = "Tríceps"
            draft.add(exercise, last: nil)
            let item = draft.items[0]
            draft.setKind(.drop, item: item.id, set: item.sets[2].id)
            for i in draft.items[0].sets.indices { draft.items[0].sets[i].weight = 40 }
            let routine = draft.save(into: nil, context: context, now: today)
            app.start(routine, context: context)
            guard let model = app.session else { return }
            model.simulate(count: 2, from: model.session.startedAt)
            if self == .dropZeroSegment { model.primaryAction() }
        case .unilateralEdit, .unilateralFin:
            let side = SetSpec(kind: .unilateral, weight: 20, reps: 10)
            guard let model = Self.start("Pierna", [("bulgarian-split-squat", [side, side])], app: app, context: context) else { return }
            model.simulate(count: 1, from: model.session.startedAt)
            if self == .unilateralEdit {
                model.destination = .editDoneSet(SetRef(slot: "bulgarian-split-squat", index: 0))
            } else {
                model.primaryAction()
            }
        case .onlyWarmups:
            guard let routine = Self.make("Movilidad", [("squat", [.warmup(20, reps: 10), .warmup(30, reps: 8)])], context: context)
            else { return }
            app.start(routine, context: context)
        case .amrapEditor:
            let sets: [SetSpec] = [.warmup(40, reps: 8), .work(60, reps: 5), SetSpec(kind: .amrap, weight: 60, reps: 5)]
            guard let routine = Self.make("Remo", [("barbell-row", sets)], context: context) else { return }
            app.routineEditor = .edit(routine.key)
        }
    }

    /// Una rutina hecha con el editor, con sus series tal cual.
    @MainActor
    private static func make(_ name: String, _ items: [(String, [SetSpec])], context: ModelContext) -> Routine? {
        var draft = RoutineDraft(type: .full)
        draft.name = name
        for (key, sets) in items {
            guard let exercise = exercise(key, in: context) else { return nil }
            draft.add(exercise, last: nil)
            draft.items[draft.items.count - 1].sets = sets.map(RoutineDraft.DraftSet.init(spec:))
        }
        return draft.save(into: nil, context: context, now: .now)
    }

    /// Hace la rutina y la empieza.
    @MainActor
    private static func start(_ name: String, _ items: [(String, [SetSpec])], app: AppModel, context: ModelContext) -> SessionModel? {
        guard let routine = make(name, items, context: context) else { return nil }
        app.start(routine, context: context)
        return app.session
    }

    @MainActor
    private static func exercise(_ key: String, in context: ModelContext) -> Exercise? {
        try? context.fetch(FetchDescriptor<Exercise>(predicate: #Predicate { $0.key == key })).first
    }

    @MainActor
    private static func routine(_ key: String, in context: ModelContext) -> Routine? {
        try? context.fetch(FetchDescriptor<Routine>(predicate: #Predicate { $0.key == key })).first
    }
}
#endif

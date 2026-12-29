import Testing
import Foundation
import SwiftData
import CenitCore
@testable import Cenit

/// Un almacén con el catálogo y sin historial (nada que superar ni de dónde subir).
@MainActor
private func freshContext() throws -> ModelContext {
    let container = try CenitSchema.makeContainer(inMemory: true)
    let context = ModelContext(container)
    try Seed.run(in: context, now: canvasToday, history: false)
    return context
}

@MainActor
private func exercise(_ key: String, in context: ModelContext) throws -> Exercise {
    try #require(try context.fetch(FetchDescriptor<Exercise>(predicate: #Predicate { $0.key == key })).first)
}

/// Arma y guarda una rutina desde el editor (`RoutineDraft`): cada ejercicio con sus series y su superserie.
@MainActor
private func routine(_ name: String, _ items: [(key: String, sets: [SetSpec], superset: Int?)], in context: ModelContext) throws -> Routine {
    var draft = RoutineDraft(type: .full)
    draft.name = name
    for item in items {
        draft.add(try exercise(item.key, in: context), last: nil)
        draft.items[draft.items.count - 1].sets = item.sets.map(RoutineDraft.DraftSet.init(spec:))
        draft.items[draft.items.count - 1].supersetGroup = item.superset
    }
    draft.normalizeSupersets()
    return draft.save(into: nil, context: context, now: canvasToday)
}

/// Marca la serie que toca con el botón y, si queda descansando, salta el descanso.
@MainActor
private func tap(_ model: SessionModel, clock: TestClock) {
    if model.isResting { model.endRest(ready: false) }
    model.primaryAction()
    clock.advance(60)
}

/// Lo guardado en el almacén para una serie.
@MainActor
private func stored(_ model: SessionModel, _ ref: SetRef, in context: ModelContext) throws -> WorkoutSet {
    let start = model.session.startedAt
    let workout = try #require(try context.fetch(FetchDescriptor<Workout>(predicate: #Predicate { $0.startedAt == start })).first)
    let matching = (workout.sets ?? []).filter { $0.slot == ref.slot && $0.setIndex == ref.index }
    #expect(matching.count == 1)
    return try #require(matching.first)
}

/// La matriz de QA de los tipos de serie y las superseries: cada tipo de punta a punta (editor → Detalle → sesión → Fin →
/// Historial) en sus casos raros. Lo común ya lo cubren SessionTests y SubflowTests de CenitCore.
@MainActor
@Suite("QA: tipos de serie y superseries")
struct QATiposDeSerieTests {
    // MARK: Por tiempo

    @Test("Por tiempo: se guardan los segundos y el lastre, no los segundos como kilos (T-23)")
    func timedKeepsSecondsAndLoad() throws {
        let context = try freshContext()
        let plank = try routine("Core", [("plank", [.timed(seconds: 45), .timed(seconds: 30, weight: 10)], nil)], in: context)
        let clock = TestClock(canvasToday)
        let model = SessionModel(routine: plank, context: context, clock: clock)
        let slot = try #require(model.current?.slot)
        // La placa muestra los segundos en el lugar del peso.
        #expect(model.draftWeight == 45)
        tap(model, clock: clock)
        tap(model, clock: clock)
        let first = try #require(model.session.log(SetRef(slot: slot, index: 0)))
        let second = try #require(model.session.log(SetRef(slot: slot, index: 1)))
        #expect(first.seconds == 45 && first.performance.weight == 0 && first.performance.reps == 0)
        #expect(second.seconds == 30 && second.performance.weight == 10, "La plancha con lastre conserva sus 10 kg")
        // En el almacén (lo que leen Historial, la Ficha y la exportación CSV) tampoco hay 45 kg.
        #expect(try stored(model, SetRef(slot: slot, index: 0), in: context).weight == 0)
        let summary = try #require(model.summary)
        #expect(summary.volume == 0 && summary.workingSetsDone == 2 && summary.records.isEmpty)
        #expect(summary.exercises[0].best == nil && summary.exercises[0].bestSeconds == 45)
    }

    // MARK: Calentamiento

    @Test("El calentamiento no cuenta: ni series de trabajo, ni volumen, ni la vez pasada")
    func warmupDoesNotCount() throws {
        let context = try freshContext()
        let bench = try routine("Pecho", [("bench-press", [.warmup(20, reps: 10), .work(30, reps: 8), .work(30, reps: 8)], nil)], in: context)
        let clock = TestClock(canvasToday)
        let model = SessionModel(routine: bench, context: context, clock: clock)
        #expect(SessionText.primary(model: model) == String(localized: "Hecho el calentamiento"))
        // Después del calentamiento descansa lo de calentamiento (60 s en automático).
        guard case .rest(let plan, _) = model.nextStep else { Issue.record("Sin descanso de calentamiento"); return }
        switch plan {
        case .timer(let seconds, let category): #expect(category == .warmup && seconds == 60)
        case .heartRate(_, _, _, _, let category): #expect(category == .warmup)
        default: Issue.record("Descanso inesperado: \(plan)")
        }
        for _ in 0..<3 { tap(model, clock: clock) }
        let summary = try #require(model.summary)
        #expect(summary.workingSetsDone == 2 && summary.workingSetsPlanned == 2)
        #expect(summary.volume == 480)
        let next = SessionModel(routine: bench, context: context, clock: TestClock(canvasToday.addingTimeInterval(86_400)))
        #expect(next.info(for: next.session.exercises[0])?.lastTime == SetPerformance(weight: 30, reps: 8))
    }

    // MARK: Drop

    @Test("Drop tramo por tramo (T3-B): cada toque anota uno con sus reps y pasa al siguiente sin descanso; deshacer quita el último tramo")
    func dropSegmentBySegment() throws {
        let context = try freshContext()
        let triceps = try routine("Tríceps", [("triceps-pushdown", [.drop(25, reps: 12, then: [15, 10]), .work(25, reps: 12)], nil)], in: context)
        let clock = TestClock(canvasToday)
        let model = SessionModel(routine: triceps, context: context, clock: clock)
        let ref = try #require(model.current)
        #expect(SessionText.dropSegment(model) == String(localized: "drop: tramo \(1) de \(3)"))
        #expect(SessionText.primary(model: model).contains("25") && !SessionText.primary(model: model).contains("→"))
        // Lo que sigue al primer tramo es el segundo, sin descanso.
        guard case .dropNoRest(15) = model.nextStep else { Issue.record("Esperaba el tramo de 15"); return }
        model.primaryAction()
        #expect(model.session.log(ref) == nil && model.current == ref && !model.isResting)
        #expect(model.draftWeight == 15 && model.session.currentSegment == 1)
        model.setReps(8)
        model.primaryAction()
        #expect(model.draftWeight == 10)
        // Deshacer quita el último tramo: vuelve el de 15.
        model.performUndo()
        #expect(model.session.currentSegment == 1 && model.draftWeight == 15)
        model.setReps(8)
        model.primaryAction()
        model.setReps(6)
        model.primaryAction()
        let log = try #require(model.session.log(ref))
        #expect(log.performance == SetPerformance(weight: 25, reps: 12))
        #expect(log.dropSegments == [SetPerformance(weight: 15, reps: 8), SetPerformance(weight: 10, reps: 6)])
        #expect(log.volume == 25 * 12 + 15 * 8 + 10 * 6)
        #expect(model.isResting, "Al cerrar el drop sí descansa")
        let next = try #require(model.current)
        let draft = (model.draftWeight, model.draftReps)
        // Corregir la serie hecha corrige cada tramo, también en lo guardado.
        model.editDoneSet(ref, DoneSetChange(weight: 25, reps: 12, effort: nil,
                                             dropSegments: [SetPerformance(weight: 15, reps: 9), SetPerformance(weight: 10, reps: 7)]))
        #expect(model.session.logs.count == 1)
        #expect(model.current == next)
        #expect(model.draftWeight == draft.0 && model.draftReps == draft.1)
        #expect(model.session.log(ref)?.dropSegments.map(\.reps) == [9, 7])
        #expect(try stored(model, ref, in: context).dropSegments.map(\.reps) == [9, 7])
    }

    @Test("Un tramo planeado igual o más pesado que lo que se hizo baja al 60 % de lo hecho (T2-C en la placa)")
    func dropSegmentBelowWhatWasDone() throws {
        let context = try freshContext()
        let triceps = try routine("Tríceps", [("triceps-pushdown", [.drop(25, reps: 12, then: [15])], nil)], in: context)
        let model = SessionModel(routine: triceps, context: context, clock: TestClock(canvasToday))
        model.setWeight(12.5)
        model.primaryAction()
        #expect(model.draftWeight > 0 && model.draftWeight < 12.5)
    }

    @Test("Los tramos del drop siguen al peso de la serie en el editor y con la progresión (T2-C)")
    func dropSegmentsFollowTheWeight() throws {
        let context = try freshContext()
        var draft = RoutineDraft(type: .full)
        draft.add(try exercise("triceps-pushdown", in: context), last: nil)
        let item = draft.items[0].id, set = draft.items[0].sets[0].id
        // Elegido sin peso: todavía sin tramo (antes quedaba en 0 kg).
        draft.setKind(.drop, item: item, set: set)
        #expect(draft.items[0].sets[0].dropWeights.isEmpty)
        draft.items[0].sets[0].weight = 40
        let first = try #require(draft.items[0].sets[0].dropWeights.first)
        #expect(first > 0 && first < 40)
        // Bajar el peso nunca deja el tramo más pesado que la serie.
        draft.items[0].sets[0].weight = 20
        #expect(SetSpec.isValidDrop(20, draft.items[0].sets[0].dropWeights) && !draft.items[0].sets[0].dropWeights.isEmpty)
        // Un tramo que ya no servía (igual o más pesado) vuelve al 60 %.
        #expect(SetSpec.followingDrops([30], from: 25, to: 25) == [15])
        #expect(SetSpec.followingDrops([15, 10], from: 25, to: 50) == [30, 20])
        // Con la progresión (Empuje B: 2 × 25 y el drop 25 → 15), el tramo sube con la serie y sigue más ligero.
        let seeded = try makeContext()
        let push = SessionModel(routine: try pushRoutine(seeded), context: seeded, clock: TestClock(canvasToday))
        let pushdown = try #require(push.session.exercises.first { $0.exerciseID == "triceps-pushdown" })
        let drop = try #require(pushdown.sets.first { $0.kind == .drop })
        #expect(drop.weight == pushdown.sets[0].weight && SetSpec.isValidDrop(drop.weight, drop.dropWeights))
        #expect(drop.dropWeights.count == 1)
    }

    @Test("Drop sin tramos se porta como una serie normal: descansa y no se queda abierto")
    func dropWithoutSegments() throws {
        let spec = SetSpec(kind: .drop, weight: 20, reps: 10, dropWeights: [])
        var session = WorkoutSession(routineName: "x", exercises: [SessionExercise(exerciseID: "a", name: "A", sets: [spec, spec])],
                                     startedAt: canvasToday)
        guard case .rest = session.nextStep else { Issue.record("Esperaba descanso"); return }
        let outcome = session.logCurrent(.target(spec), at: canvasToday)
        #expect(outcome?.log?.dropSegments == [] && session.inProgress == nil)
        #expect(SessionText.bigWeight(spec, weight: 20, bodyweight: false) == SessionText.weight(20, bodyweight: false))
    }

    // MARK: AMRAP y al fallo

    @Test("AMRAP con menos reps que el mínimo: la próxima vez no sube")
    func amrapBelowMinimumDoesNotIncrease() throws {
        let context = try freshContext()
        // 15 kg en discos (con la barra, 35): ligero, sin calentamiento sugerido delante (93faf300: el peso son los discos).
        let row = try routine("Remo", [("barbell-row", [SetSpec(kind: .amrap, weight: 15, reps: 8)], nil)], in: context)
        let clock = TestClock(canvasToday)
        let model = SessionModel(routine: row, context: context, clock: clock)
        #expect(SessionText.compact(try #require(model.currentSpec), bodyweight: false).hasSuffix("+"))
        model.setReps(6)
        model.primaryAction()
        #expect(model.summary != nil)
        let next = SessionModel(routine: row, context: context, clock: TestClock(canvasToday.addingTimeInterval(2 * 86_400)))
        let proposal = next.info(for: next.session.exercises[0])?.proposal
        #expect(proposal?.change != .increase)
        #expect(next.session.exercises[0].sets[0].kind == .amrap, "Sigue siendo AMRAP")
    }

    // MARK: Unilateral

    @Test("Unilateral: una sola serie por los dos lados, con 'por lado' (H16); el volumen no se duplica ni pierde un lado")
    func unilateralOneLogBothSides() throws {
        let context = try freshContext()
        let split = try routine("Pierna", [("bulgarian-split-squat", Array(repeating: SetSpec(kind: .unilateral, weight: 20, reps: 10), count: 2), nil)],
                                in: context)
        let clock = TestClock(canvasToday)
        let model = SessionModel(routine: split, context: context, clock: clock)
        #expect(SessionText.primary(model: model).contains("por lado"))
        tap(model, clock: clock)
        tap(model, clock: clock)
        #expect(model.session.logs.count == 2 && model.session.logs.allSatisfy { $0.side == .both && $0.kind == .unilateral })
        #expect(model.summary?.volume == 400)
    }

    // MARK: Superseries

    @Test("Superserie desigual (3 y 2): A1 → B1 sin descanso, B1 → A2 descansa, la A3 sola descansa y termina")
    func unevenSuperset() {
        let a = SessionExercise(exerciseID: "a", name: "A", sets: Array(repeating: .work(10, reps: 12), count: 3), supersetGroup: 1)
        let b = SessionExercise(exerciseID: "b", name: "B", sets: Array(repeating: .work(20, reps: 15), count: 2), supersetGroup: 1)
        var session = WorkoutSession(routineName: "x", exercises: [a, b], startedAt: canvasToday)
        #expect(session.steps.map(\.description) == ["a#0", "b#0", "a#1", "b#1", "a#2"])
        var kinds: [String] = []
        while session.current != nil {
            switch session.nextStep {
            case .supersetNoRest: kinds.append("sin")
            case .rest: kinds.append("descansa")
            case .finish: kinds.append("fin")
            case .dropNoRest: kinds.append("drop")
            }
            session.logCurrent(.target(session.spec(session.current!)!), at: canvasToday)
        }
        #expect(kinds == ["sin", "descansa", "sin", "descansa", "fin"])
    }

    @Test("Reemplazar el ejercicio A de una superserie a media ronda: el nuevo sigue alternando con B (T-31)")
    func replaceInsideSupersetKeepsAlternating() {
        let a = SessionExercise(exerciseID: "a", name: "A", sets: Array(repeating: .work(10, reps: 12), count: 3), supersetGroup: 1)
        let b = SessionExercise(exerciseID: "b", name: "B", sets: Array(repeating: .work(20, reps: 15), count: 3), supersetGroup: 1)
        var session = WorkoutSession(routineName: "x", exercises: [a, b], startedAt: canvasToday)
        session.logCurrent(.target(.work(10, reps: 12)), at: canvasToday) // A1
        session.logCurrent(.target(.work(20, reps: 15)), at: canvasToday)
        let new = session.replaceExercise("a", with: "c", name: "C", scope: .today)
        #expect(new == "c")
        // Lo que falta son las rondas 2 y 3: sigue la ronda donde iba.
        var order: [String] = []
        var rests: [Bool] = []
        while let ref = session.current {
            order.append(ref.description)
            if case .supersetNoRest = session.nextStep { rests.append(false) } else { rests.append(true) }
            session.logCurrent(.target(session.spec(ref)!), at: canvasToday)
        }
        #expect(order == ["c#0", "b#1", "c#1", "b#2"])
        #expect(rests == [false, true, false, true])
    }

    @Test("Quitar B de una superserie a media sesión: A sigue sola y descansa entre series")
    func removeFromSupersetMidSession() {
        let a = SessionExercise(exerciseID: "a", name: "A", sets: Array(repeating: .work(10, reps: 12), count: 3), supersetGroup: 1)
        let b = SessionExercise(exerciseID: "b", name: "B", sets: Array(repeating: .work(20, reps: 15), count: 3), supersetGroup: 1)
        var session = WorkoutSession(routineName: "x", exercises: [a, b], startedAt: canvasToday)
        session.logCurrent(.target(.work(10, reps: 12)), at: canvasToday)
        session.logCurrent(.target(.work(20, reps: 15)), at: canvasToday)
        session.removeExercise("b")
        #expect(session.current == SetRef(slot: "a", index: 1))
        guard case .rest = session.nextStep else { Issue.record("Sola, A descansa"); return }
        #expect(session.blocks == [["a"]])
    }

    @Test("Reordenar dentro de una superserie en el editor: siguen juntos y el orden nuevo manda en la sesión")
    func reorderInsideSuperset() throws {
        let context = try freshContext()
        let saved = try routine("Hombro", [("lateral-raise", [.work(10, reps: 12)], 1), ("face-pull", [.work(20, reps: 15)], 1),
                                           ("triceps-pushdown", [.work(25, reps: 12)], nil)], in: context)
        var draft = RoutineDraft(routine: saved)
        draft.move(draft.items[1].id, by: -1)
        #expect(draft.items.map(\.exerciseKey) == ["face-pull", "lateral-raise", "triceps-pushdown"])
        #expect(draft.items[0].supersetGroup != nil && draft.items[0].supersetGroup == draft.items[1].supersetGroup)
        // Sacarlo de la superserie (moverlo después del suelto) lo deja suelto.
        draft.move(draft.items[1].id, by: 1)
        #expect(draft.items.allSatisfy { $0.supersetGroup == nil })
    }

    // MARK: Mezclas

    @Test("Mezclar tipos en un ejercicio: el peso anotado sigue en las normales y al fallo, no en el calentamiento ni en el drop")
    func mixedKindsCarryWeight() throws {
        let sets: [SetSpec] = [.warmup(20, reps: 10), .work(40, reps: 8), .work(40, reps: 8), SetSpec(kind: .failure, weight: 40, reps: 8),
                               .drop(40, reps: 8, then: [25])]
        var session = WorkoutSession(routineName: "x", exercises: [SessionExercise(exerciseID: "a", name: "A", sets: sets)], startedAt: canvasToday)
        session.logCurrent(.target(sets[0]), at: canvasToday)
        session.logCurrent(SetEntry(weight: 42.5, reps: 8), at: canvasToday)
        session.carryWeight(from: SetRef(slot: "a", index: 1))
        // La hecha conserva lo planeado (lo hecho está en su registro); las que faltan pasan a 42.5, menos el drop.
        #expect(session.exercises[0].sets.map(\.weight) == [20, 40, 42.5, 42.5, 40])
    }

    @Test("Cambiar el tipo de una serie en la rutina después de hacerla no cambia lo que ya quedó en el historial")
    func changingKindLaterKeepsHistory() throws {
        let context = try freshContext()
        let saved = try routine("Tríceps", [("triceps-pushdown", [.drop(25, reps: 12, then: [15])], nil)], in: context)
        let clock = TestClock(canvasToday)
        let model = SessionModel(routine: saved, context: context, clock: clock)
        model.primaryAction()
        model.primaryAction()
        let start = model.session.startedAt
        let workout = try #require(try context.fetch(FetchDescriptor<Workout>(predicate: #Predicate { $0.startedAt == start })).first)
        var draft = RoutineDraft(routine: saved)
        draft.setKind(.normal, item: draft.items[0].id, set: draft.items[0].sets[0].id)
        draft.save(into: saved, context: context, now: canvasToday)
        #expect(saved.sortedItems[0].specs[0].kind == .normal && saved.sortedItems[0].specs[0].dropWeights.isEmpty)
        let set = try #require(workout.sets?.first)
        #expect(set.kind == .drop && set.dropSegments == [SetPerformance(weight: 15, reps: 12)])
        let past = PastSession.summary(of: workout, all: [workout], routines: [saved])
        #expect(past.exercises[0].sets[0].kind == .drop && past.volume == (25 + 15) * 12)
    }

    @Test("Un drop con su propio peso no lo pierde con la progresión: 3 × 30 y el drop desde 20 → 12.5 sigue así (T-12)")
    func dropKeepsItsOwnWeightWithProgression() throws {
        let context = try freshContext()
        let triceps = try routine("Tríceps", [("triceps-pushdown", [.work(30, reps: 12), .drop(20, reps: 12, then: [12.5])], nil)],
                                  in: context)
        let clock = TestClock(canvasToday)
        let model = SessionModel(routine: triceps, context: context, clock: clock)
        for _ in 0..<3 { tap(model, clock: clock) }
        #expect(model.summary != nil)
        let next = SessionModel(routine: triceps, context: context, clock: TestClock(canvasToday.addingTimeInterval(3 * 86_400)))
        let sets = next.session.exercises[0].sets
        #expect(sets[1].kind == .drop && sets[1].weight == 20 && sets[1].dropWeights == [12.5])
    }

    // MARK: Lo construido (T1-B … T6-B)

    @Test("T1-B: los segundos se cambian en la placa y al corregir; la pista dice la vez pasada; el editor no acepta 0 s")
    func timedSecondsAreEditable() throws {
        let context = try freshContext()
        let plank = try routine("Core", [("plank", [.timed(seconds: 45), .timed(seconds: 45)], nil)], in: context)
        let clock = TestClock(canvasToday)
        let model = SessionModel(routine: plank, context: context, clock: clock)
        let slot = try #require(model.current?.slot)
        model.toggle(.keypad)
        for digit in [5, 2] { model.key(.digit(digit), decimalSeparator: ".") }
        #expect(SessionText.primary(model: model) == String(localized: "Hecha · \(SessionText.seconds(52))"))
        tap(model, clock: clock)
        let first = SetRef(slot: slot, index: 0)
        #expect(model.session.log(first)?.seconds == 52 && model.session.log(first)?.performance.weight == 0)
        // Corregir la serie hecha: 40 s, también en lo guardado.
        model.editDoneSet(first, DoneSetChange(weight: 0, reps: 0, effort: nil, seconds: 40))
        #expect(model.session.log(first)?.seconds == 40)
        #expect(try stored(model, first, in: context).seconds == 40)
        tap(model, clock: clock)
        let workout = try #require(try context.fetch(FetchDescriptor<Workout>()).first { $0.endedAt != nil })
        // En la sesión pasada, también.
        PastSession.editSet(first, of: workout, DoneSetChange(weight: 0, reps: 0, effort: nil, seconds: 50), context: context)
        #expect(workout.sets?.first { $0.setIndex == 0 }?.seconds == 50)
        #expect(workout.session?.log(first)?.seconds == 50)
        // La siguiente vez: "La vez pasada 50 s · igual", no "Primera vez".
        let next = SessionModel(routine: plank, context: context, clock: TestClock(canvasToday.addingTimeInterval(86_400)))
        let info = next.info(for: next.session.exercises[0])
        #expect(info?.lastSeconds == 50)
        #expect(String(SessionText.hint(info, timed: true).characters) == String(localized: "La vez pasada \(SessionText.seconds(50)) · igual"))
        // El editor no acepta 0 s.
        var set = RoutineDraft.DraftSet(spec: .timed(seconds: 0))
        #expect(set.spec.seconds == RoutineDraft.DraftSet.minimumSeconds)
        set.seconds = 0
        #expect(set.spec.seconds == RoutineDraft.DraftSet.minimumSeconds)
    }

    @Test("T4-B: una unilateral de un solo lado cuenta la mitad, se guarda su lado y dice 'por lado' o el lado")
    func unilateralOneSide() throws {
        let context = try freshContext()
        let split = try routine("Pierna", [("bulgarian-split-squat", Array(repeating: SetSpec(kind: .unilateral, weight: 20, reps: 10), count: 2), nil)],
                                in: context)
        let clock = TestClock(canvasToday)
        let model = SessionModel(routine: split, context: context, clock: clock)
        let ref = try #require(model.current)
        tap(model, clock: clock)
        model.editDoneSet(ref, DoneSetChange(weight: 20, reps: 10, effort: nil, side: .left))
        #expect(model.session.log(ref)?.side == .left && model.session.log(ref)?.volume == 100)
        #expect(try stored(model, ref, in: context).side == .left)
        tap(model, clock: clock)
        let summary = try #require(model.summary)
        #expect(summary.volume == 300)
        #expect(summary.exercises[0].sets[0].side == .left)
        #expect(FinText.best(summary.exercises[0], bodyweight: false)
                == SessionText.perSide(FinText.performance(SetPerformance(weight: 20, reps: 10), bodyweight: false)))
        #expect(SessionText.perSide("20 × 10", side: .right) == String(localized: "\("20 × 10") · solo derecho"))
    }

    @Test("T5-B: una rutina solo con calentamiento no empieza: avisa y lleva al editor")
    func warmupOnlyRoutineDoesNotStart() throws {
        let context = try freshContext()
        let mobility = try routine("Movilidad", [("squat", [.warmup(20, reps: 10), .warmup(30, reps: 8)], nil)], in: context)
        let app = AppModel(clock: TestClock(canvasToday))
        app.start(mobility, context: context)
        #expect(app.session == nil)
        let notice = try #require(app.emptyRoutine)
        app.editEmptyRoutine(notice)
        #expect(app.routineEditor == .edit(mobility.key))
    }

    @Test("T6-B: AMRAP se elige en el editor con su nombre y se respeta; los avanzados siguen escondidos")
    func amrapIsEditable() throws {
        #expect(RoutineDraft.editableKinds.contains(.amrap))
        #expect(!RoutineDraft.editableKinds.contains(.restPause) && !RoutineDraft.editableKinds.contains(.emom))
        #expect(RoutineDraft.kindName(.amrap) == "AMRAP" && RoutineDraft.kindName(.failure) != RoutineDraft.kindName(.amrap))
        let context = try freshContext()
        let saved = try routine("Remo", [("barbell-row", [SetSpec(kind: .amrap, weight: 30, reps: 8)], nil)], in: context)
        var draft = RoutineDraft(routine: saved)
        #expect(draft.items[0].sets[0].kind == .amrap)
        draft.setKind(.amrap, item: draft.items[0].id, set: draft.items[0].sets[0].id)
        draft.save(into: saved, context: context, now: canvasToday)
        #expect(saved.sortedItems[0].specs[0].kind == .amrap)
    }
}

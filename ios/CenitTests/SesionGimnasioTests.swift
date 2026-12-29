import Testing
import Foundation
import SwiftData
import SwiftUI
import CenitCore
import CenitMotion
@testable import Cenit

// Las seis piezas de la sesión en el gimnasio: discos por lado, tipo de serie a media sesión, cronómetro, nota de la sesión,
// crear un ejercicio desde Agregar y el lado de una serie por lado.

/// Un almacén con el catálogo y sin historial.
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

/// Una rutina armada con el editor: cada ejercicio con sus series.
@MainActor
private func routine(_ name: String, _ items: [(key: String, sets: [SetSpec])], in context: ModelContext) throws -> Routine {
    var draft = RoutineDraft(type: .full)
    draft.name = name
    for item in items {
        draft.add(try exercise(item.key, in: context), last: nil)
        draft.items[draft.items.count - 1].sets = item.sets.map(RoutineDraft.DraftSet.init(spec:))
    }
    return draft.save(into: nil, context: context, now: canvasToday)
}

/// Lo de siempre en kilos: barra de 20 y discos de 25 a 1.25.
@MainActor
private func inKilograms(_ body: () throws -> Void) throws {
    try WeightDisplay.$scope.withValue(WeightDisplay.Box(.kilograms)) {
        try ActiveGym.$scope.withValue(ActiveGym.Box()) { try body() }
    }
}

@MainActor
@Suite("Sesión en el gimnasio: discos por lado (G2)")
struct PlateLoadingSessionTests {
    @Test func sideLoadUsesTheUnitsOfThePlates() {
        let kg = PlatesSheet.loadDescription(kilograms: 102.5, unit: .kilograms)
        #expect(kg.hasPrefix(MassText.native(51.25, unit: .kilograms)))
        let lb = PlatesSheet.loadDescription(kilograms: MassText.kilograms(90, unit: .pounds), unit: .pounds)
        #expect(lb.hasPrefix(MassText.native(45, unit: .pounds)))
        #expect(lb.contains(MassText.native(90, unit: .pounds)))
    }

    @Test func assistanceKeepsItsSignThroughTheKeypad() throws {
        try inKilograms {
            let context = try freshContext()
            let dips = try routine("Fondos", [("dips", [.work(0, reps: 8), .work(0, reps: 8)])], in: context)
            let model = SessionModel(routine: dips, context: context, clock: TestClock(canvasToday))
            model.setBodyLoad(.assist, step: 5)
            model.openKeypad()
            model.key(.digit(1), decimalSeparator: ".")
            model.key(.digit(5), decimalSeparator: ".")
            #expect(model.draftWeight == -15)
            model.setBodyLoad(.added, step: 5)
            #expect(model.draftWeight == 15)
            model.setBodyLoad(.own, step: 5)
            #expect(model.draftWeight == 0)
        }
    }

    @Test("Ayuda abre la regla de la máquina y subir el esfuerzo reduce el contrapeso")
    func assistanceUsesMachineIncrements() throws {
        var gym = GymSetup.standard
        gym.machineStep = 5
        try ActiveGym.$scope.withValue(ActiveGym.Box(gym)) {
            let context = try freshContext()
            let dips = try routine("Fondos", [("dips", [.work(0, reps: 8)])], in: context)
            let model = SessionModel(routine: dips, context: context, clock: TestClock(canvasToday))
            model.selectBodyLoad(.added)
            #expect(model.weightControlKind == .bodyweight && model.draftWeight == 2.5)
            model.selectBodyLoad(.assist)
            #expect(model.editor == .weight && model.weightControlKind == .machine && model.draftWeight == -5)
            #expect(model.rulerValues(step: model.weightControlKind.step).prefix(3).elementsEqual([0, 5, 10]))
            model.setWeight(10)
            model.nudgeWeightControl(by: model.weightControlKind.step)
            #expect(model.draftWeight == -5)
            model.cancelEdit()
            #expect(model.bodyLoad == .added && model.draftWeight == 2.5)
        }
    }

    @Test("En barra, la placa dice qué discos van por lado y sigue a la regla")
    func barbellShowsPlates() throws {
        try inKilograms {
            let context = try freshContext()
            let bench = try routine("Pecho", [("bench-press", [.work(100, reps: 5)])], in: context)
            let model = SessionModel(routine: bench, context: context, clock: TestClock(canvasToday))
            // Con o sin calentamiento sugerido, la placa trae el peso que se elige. El peso son los discos, sin la barra: 80
            // kg son 25 + 15 por lado.
            model.setWeight(80)
            let loading = try #require(model.plateLoading)
            #expect(loading.isExact && loading.perSide == [25, 15])
            #expect(SessionText.plates(loading, unit: .kilograms) == "25 + 15 = 40 kg · la barra no cuenta")
            model.setWeight(82.5)
            #expect(model.plateLoading?.perSide == [25, 15, 1.25])
            model.setWeight(20)
            #expect(model.plateLoading?.perSide == [10])
            model.setWeight(0)
            #expect(model.plateLoading.map { SessionText.plates($0, unit: .kilograms) } == String(localized: "Solo la barra"))
            // 81 kg no se arma con discos de 1.25: lo más cercano.
            model.setWeight(81)
            let near = try #require(model.plateLoading)
            #expect(!near.isExact && near.total == 80)
        }
    }

    @Test("Con mancuernas o peso corporal no hay discos")
    func notBarbell() throws {
        try inKilograms {
            let context = try freshContext()
            let rows = try routine("Espalda", [("db-row", [.work(32, reps: 10)])], in: context)
            let model = SessionModel(routine: rows, context: context, clock: TestClock(canvasToday))
            #expect(model.plateLoading == nil)
        }
    }
}

@MainActor
@Suite("Sesión en el gimnasio: tipo de serie a media sesión (G3)")
struct SetKindSessionTests {
    @Test("Antes de hacerla: la actual pasa a al fallo y por tiempo, y se guarda con su tipo")
    func pendingKind() throws {
        try inKilograms {
            let context = try freshContext()
            let legs = try routine("Pierna", [("leg-press", [.work(120, reps: 10), .work(120, reps: 10), .work(120, reps: 10)])], in: context)
            let model = SessionModel(routine: legs, context: context, clock: TestClock(canvasToday))
            let ref = try #require(model.current)
            model.setWeight(125)
            model.setKind(.failure, for: ref)
            #expect(model.session.spec(ref)?.kind == .failure)
            #expect(model.draftWeight == 125, "El peso elegido se queda al cambiar el tipo")
            model.primaryAction()
            #expect(model.session.log(ref)?.kind == .failure)
            let last = SetRef(slot: ref.slot, index: 2)
            model.setKind(.timed, for: last)
            #expect(model.session.spec(last)?.seconds == 45 && model.session.spec(last)?.reps == nil)
        }
    }

    @Test("Ya hecha: la hoja cambia el tipo y el almacén lo guarda")
    func doneKind() throws {
        try inKilograms {
            let context = try freshContext()
            let legs = try routine("Pierna", [("leg-press", [.work(120, reps: 10), .work(120, reps: 10)])], in: context)
            let model = SessionModel(routine: legs, context: context, clock: TestClock(canvasToday))
            let ref = try #require(model.current)
            model.primaryAction()
            model.editDoneSet(ref, DoneSetChange(weight: 120, reps: 10, kind: .warmup))
            #expect(model.session.log(ref)?.kind == .warmup)
            let start = model.session.startedAt
            let workout = try #require(try context.fetch(FetchDescriptor<Workout>(predicate: #Predicate { $0.startedAt == start })).first)
            #expect(workout.sets?.first { $0.slot == ref.slot && $0.setIndex == ref.index }?.kindRaw == SetKind.warmup.rawValue)
        }
    }
}

@MainActor
@Suite("Sesión en el gimnasio: cronómetro y peso y tiempo (G4)")
struct StopwatchSessionTests {
    @Test func editedTimeSurvivesPauseAndCorrection() throws {
        try inKilograms {
            let context = try freshContext()
            let core = try routine("Core", [("plank", [.timed(seconds: 40), .timed(seconds: 40)])], in: context)
            let clock = TestClock(canvasToday)
            let model = SessionModel(routine: core, context: context, clock: clock)
            let ref = try #require(model.current)
            model.openKeypad()
            model.key(.digit(2), decimalSeparator: ".")
            model.key(.digit(3), decimalSeparator: ".")
            model.pause()
            clock.advance(40)
            model.resume()
            model.primaryAction()
            #expect(model.session.log(ref)?.seconds == 23)
            model.editDoneSet(ref, DoneSetChange(weight: 0, reps: 0, effort: nil, seconds: 27))
            #expect(model.session.log(ref)?.seconds == 27)
            #expect(model.session.logs.count == 1)
        }
    }

    @Test("Empezar cuenta desde la hora guardada: sigue al volver a la app y Parar deja el tiempo listo")
    func survivesLeavingTheApp() throws {
        try inKilograms {
            let context = try freshContext()
            let clock = TestClock(canvasToday)
            let core = try routine("Core", [("plank", [.timed(seconds: 45), .timed(seconds: 45)])], in: context)
            let model = SessionModel(routine: core, context: context, clock: clock)
            #expect(model.offersStopwatch)
            model.startStopwatch()
            clock.advance(30)
            model.tick()
            #expect(model.stopwatchSeconds == 30)
            // iOS cerró la app: la sesión se retoma del almacén y el cronómetro sigue contando desde su hora.
            let open = try #require(try context.fetch(FetchDescriptor<Workout>(predicate: #Predicate { $0.endedAt == nil })).first)
            clock.advance(20)
            let resumed = try #require(SessionModel(resuming: open, context: context, clock: clock))
            resumed.tick()
            #expect(resumed.isStopwatchRunning)
            #expect(resumed.stopwatchSeconds == 50)
            resumed.stopStopwatch()
            #expect(!resumed.isStopwatchRunning)
            #expect(resumed.draftWeight == 50, "Parar deja los segundos en la placa")
            let ref = try #require(resumed.current)
            resumed.primaryAction()
            #expect(resumed.session.log(ref)?.seconds == 50)
        }
    }

    @Test("Al llegar al objetivo avisa una vez; Hecha con el cronómetro corriendo marca lo contado")
    func targetAndDone() throws {
        try inKilograms {
            let context = try freshContext()
            let clock = TestClock(canvasToday)
            let core = try routine("Core", [("plank", [.timed(seconds: 45), .timed(seconds: 45)])], in: context)
            let model = SessionModel(routine: core, context: context, clock: clock)
            let ref = try #require(model.current)
            model.startStopwatch()
            clock.advance(44)
            model.tick()
            #expect(model.stopwatchReachedCount == 0)
            clock.advance(1)
            model.tick()
            #expect(model.stopwatchReachedCount == 1)
            clock.advance(1)
            model.tick()
            #expect(model.stopwatchReachedCount == 1, "Un aviso por serie")
            // En pausa no cuenta.
            model.pause()
            clock.advance(60)
            model.resume()
            model.tick()
            #expect(model.stopwatchSeconds == 46)
            model.primaryAction()
            #expect(model.session.log(ref)?.seconds == 46)
            #expect(!model.isStopwatchRunning)
        }
    }

    @Test("Peso y tiempo: el paseo del granjero guarda el peso y los segundos, y el peso sigue en la siguiente")
    func weightAndTime() throws {
        try inKilograms {
            let context = try freshContext()
            LibraryCatalog.ensure(in: context)
            let farmer = try exercise("farmer-walk", in: context)
            #expect(farmer.measure == .weightAndTime)
            #expect(farmer.defaultSpec(last: nil, seconds: nil).kind == .timed)
            let carries = try routine("Cargas", [("farmer-walk", [.timed(seconds: 40, weight: 24), .timed(seconds: 40, weight: 24)])],
                                      in: context)
            let model = SessionModel(routine: carries, context: context, clock: TestClock(canvasToday))
            #expect(model.weighsTimed)
            #expect(model.draftLoad == 24 && model.draftWeight == 40)
            model.toggle(.weight)
            model.setWeight(32)
            #expect(model.draftLoad == 32 && model.draftWeight == 40, "La regla cambia el peso, no los segundos")
            model.toggle(.weight)
            let ref = try #require(model.current)
            model.primaryAction()
            let log = try #require(model.session.log(ref))
            #expect(log.performance.weight == 32 && log.seconds == 40)
            model.endRest(ready: false)
            #expect(model.draftLoad == 32, "El peso de hoy sigue en la siguiente")
        }
    }

    @Test("Al reloj: en peso y tiempo viajan el peso y los segundos de la placa (E2); la plancha, sin peso")
    func watchGetsWeightAndSeconds() throws {
        try inKilograms {
            let context = try freshContext()
            LibraryCatalog.ensure(in: context)
            let carries = try routine("Cargas", [("farmer-walk", [.timed(seconds: 40, weight: 24)]), ("plank", [.timed(seconds: 45)])],
                                      in: context)
            let model = SessionModel(routine: carries, context: context, clock: TestClock(canvasToday))
            model.toggle(.weight)
            model.setWeight(32)
            model.toggle(.weight)
            let display = model.watchDisplay
            #expect(display.seconds == 40)
            #expect(display.load.weight == 32 && display.load.reps == 0)
            #expect(model.watchState.weight == 32, "Ya no manda los segundos como peso")
            // El mensaje viaja y vuelve igual (lo lee un reloj de antes: los campos ya existían).
            let message = try WatchMessage.decode(try WatchMessage.state(model.watchState).encoded())
            guard case .state(let state) = message else { Issue.record("No es un estado"); return }
            #expect(state.display?.load.weight == 32 && state.display?.seconds == 40)
            model.primaryAction()
            model.endRest(ready: false)
            #expect(model.watchDisplay.seconds == 45)
            #expect(model.watchDisplay.load.weight == 0)
        }
    }

    @Test("El catálogo se ajusta una sola vez: lo que la persona cambie después se respeta")
    func catalogFixups() throws {
        let context = try freshContext()
        let defaults = try #require(UserDefaults(suiteName: "g4g7-\(UUID().uuidString)"))
        let row = try exercise("db-row", in: context)
        #expect(row.isUnilateral, "La siembra ya lo trae por lado")
        row.isUnilateral = false
        let farmer = Exercise(key: "farmer-walk", name: "Paseo del granjero", nameEN: "Farmer's walk", muscle: .core, load: .dumbbells)
        farmer.measure = .time
        context.insert(farmer)
        LibraryCatalog.applyFixups(to: [row, farmer], defaults: defaults)
        #expect(row.isUnilateral && farmer.measure == .weightAndTime)
        row.isUnilateral = false
        LibraryCatalog.applyFixups(to: [row, farmer], defaults: defaults)
        #expect(!row.isUnilateral, "Ya ajustado: no se vuelve a tocar")
    }
}

@MainActor
@Suite("Sesión en el gimnasio: nota de la sesión (G5)")
struct SessionNoteTests {
    @Test("En el Fin se escribe la nota: se guarda limpia, en blanco se quita, y sale en el CSV")
    func noteInFin() throws {
        try inKilograms {
            let context = try freshContext()
            let legs = try routine("Pierna", [("leg-press", [.work(120, reps: 10)])], in: context)
            let model = SessionModel(routine: legs, context: context, clock: TestClock(canvasToday))
            model.primaryAction()
            #expect(model.summary != nil)
            model.setNote("  Me dolió el hombro en el press \n")
            let start = model.session.startedAt
            let workout = try #require(try context.fetch(FetchDescriptor<Workout>(predicate: #Predicate { $0.startedAt == start })).first)
            #expect(workout.notes == "Me dolió el hombro en el press")
            #expect(model.note == "Me dolió el hombro en el press")
            #expect(DataExport.csv([workout]).contains("Me dolió el hombro en el press"))
            model.setNote("   ")
            #expect(workout.notes == nil)
        }
    }
}

@MainActor
@Suite("Sesión en el gimnasio: crear un ejercicio desde Agregar (G6)")
struct CreateExerciseTests {
    @Test("Se ofrece crear lo que no existe con ese nombre exacto (sin acentos ni mayúsculas)")
    func offer() throws {
        let catalog = [CatalogEntry(key: "db-row", name: "Remo con mancuerna", equipment: "Mancuernas", muscle: .back,
                                    loadKind: .dumbbells, isBodyweight: false, lastSets: [], sessions: 0)]
        #expect(AddExerciseSheet.creatableName("  Remo Kroc ", catalog: catalog) == "Remo Kroc")
        #expect(AddExerciseSheet.creatableName("remo con MANCUERNA", catalog: catalog) == nil)
        #expect(AddExerciseSheet.creatableName("Remo", catalog: catalog) == "Remo", "Se parece pero no es: sí se ofrece")
        #expect(AddExerciseSheet.creatableName("   ", catalog: catalog) == nil)
        #expect(AddExerciseSheet.defaultMuscle(for: .pierna).trainingType == .pierna)
    }

    @Test("En la sesión: se crea en la biblioteca y entra al final de hoy con sus series")
    func inSession() throws {
        try inKilograms {
            let context = try freshContext()
            let legs = try routine("Pierna", [("leg-press", [.work(120, reps: 10)])], in: context)
            let model = SessionModel(routine: legs, context: context, clock: TestClock(canvasToday))
            let draft = AddExerciseSheet.draft(name: "Remo Kroc", muscle: .back, equipment: .dumbbell)
            let slot = try #require(model.createExercise(draft))
            let added = try #require(model.session.exercise(slot))
            #expect(added.name == "Remo Kroc")
            #expect(added.sets.count == 3)
            let key = added.exerciseID
            let stored = try #require(try context.fetch(FetchDescriptor<Exercise>(predicate: #Predicate { $0.key == key })).first)
            #expect(stored.isCustom && stored.muscle == .back && stored.loadKind == .dumbbells)
            #expect(model.catalog().contains { $0.key == key }, "Ya está en la biblioteca")
        }
    }

    @Test("En el editor de rutina: entra a la rutina")
    func inRoutineEditor() throws {
        let context = try freshContext()
        var routine = RoutineDraft(type: .pierna)
        let new = AddExerciseSheet.draft(name: "Sentadilla Zercher", muscle: .legs, equipment: .barbell)
        routine.add(new.create(in: context, now: canvasToday), last: nil)
        #expect(routine.items.last?.name == "Sentadilla Zercher")
        #expect(routine.items.last?.loadKind == .barbell)
    }
}

@MainActor
@Suite("Sesión en el gimnasio: izquierda y derecha (G7)")
struct SideSessionTests {
    @Test("Por lado: de los dos lados por defecto; tras uno solo, la siguiente propone el otro y se cambia de un toque")
    func alternates() throws {
        try inKilograms {
            let context = try freshContext()
            let unilateral = SetSpec(kind: .unilateral, weight: 20, reps: 10)
            let legs = try routine("Pierna", [("bulgarian-split-squat", [unilateral, unilateral, unilateral, unilateral])], in: context)
            let model = SessionModel(routine: legs, context: context, clock: TestClock(canvasToday))
            #expect(model.offersSide)
            #expect(model.draftSide == .both)
            let first = try #require(model.current)
            model.setSide(.left)
            #expect(SessionText.primary(model: model).contains(SessionText.perSide("20 kg · 10 reps", side: .left)))
            model.primaryAction()
            model.endRest(ready: false)
            #expect(model.session.log(first)?.side == .left)
            #expect(model.pendingSide(in: first.slot) == .right)
            let partial = model.session.summary(effort: nil, health: nil, now: canvasToday)
            let firstExercise = try #require(partial.exercises.first)
            #expect(FinText.best(firstExercise, bodyweight: false) == SessionText.perSide("20 kg · 10 reps", side: .left))
            #expect(model.draftSide == .right, "Alterna solo")
            let second = try #require(model.current)
            model.primaryAction()
            model.endRest(ready: false)
            #expect(model.session.log(second)?.side == .right)
            #expect(model.pendingSide(in: first.slot) == nil)
            #expect(model.draftSide == .left)
            model.setSide(.both)
            let third = try #require(model.current)
            model.primaryAction()
            #expect(model.session.log(third)?.side == .both)
            // Los puntos y el historial lo dicen.
            #expect(SessionText.compact(unilateral, performance: SetPerformance(weight: 20, reps: 10), side: .left, bodyweight: false)
                    == String(localized: "20\u{202F}×\u{202F}10 izq."))
            #expect(SessionText.compact(unilateral, performance: SetPerformance(weight: 20, reps: 10), side: .both, bodyweight: false)
                    == String(localized: "20\u{202F}×\u{202F}10 ×2"))
            let summary = model.session.summary(effort: nil, health: nil, now: canvasToday)
            let sides = summary.exercises.first?.sets.compactMap(\.side)
            #expect(sides?.prefix(3) == [.left, .right, .both])
        }
    }

    @Test("Una serie normal no pide lado; el catálogo trae por lado la búlgara, las zancadas y el remo con mancuerna")
    func notUnilateral() throws {
        try inKilograms {
            let context = try freshContext()
            let legs = try routine("Pierna", [("leg-press", [.work(120, reps: 10)])], in: context)
            let model = SessionModel(routine: legs, context: context, clock: TestClock(canvasToday))
            #expect(!model.offersSide)
            for key in ["bulgarian-split-squat", "lunge", "db-row"] {
                let exercise = try exercise(key, in: context)
                #expect(exercise.isUnilateral, "\(key)")
                #expect(exercise.defaultSpec(last: nil, seconds: nil).kind == .unilateral)
            }
        }
    }
}

@Suite("Sesión · avisos en el pie y lo que se ve al abrir")
struct SesionAvisosTests {
    @Test func undoAndAlertShareOneSpace() {
        // Entre los segundos 10 y 12 puede seguir la pregunta aunque ya se retiró Deshacer.
        #expect(!SessionView.allowsRestAlert(voiceOver: false, undoVisible: false, effortVisible: true))
        #expect(!SessionView.allowsRestAlert(voiceOver: false, undoVisible: true, effortVisible: false))
        #expect(SessionView.allowsRestAlert(voiceOver: false, undoVisible: false, effortVisible: false))
        #expect(SessionView.allowsRestAlert(voiceOver: true, undoVisible: true, effortVisible: false))
    }

    /// Al empezar se ven pulso, tiempo y series; al volver a una sesión con series hechas, la lista va a la tarjeta.
    @Test func startStaysOnTopAndReturnGoesToThePlate() {
        #expect(SessionView.staysOnTop(opening: true, setsDone: 0, landscape: false, largeText: false))
        #expect(!SessionView.staysOnTop(opening: true, setsDone: 3, landscape: false, largeText: false))
        #expect(!SessionView.staysOnTop(opening: false, setsDone: 0, landscape: false, largeText: false))
        #expect(!SessionView.staysOnTop(opening: true, setsDone: 0, landscape: true, largeText: false))
        #expect(!SessionView.staysOnTop(opening: true, setsDone: 0, landscape: false, largeText: true))
    }
}

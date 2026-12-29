import Testing
import Foundation
import SwiftData
import CenitCore
import CenitDesign
import CenitMotion
@testable import Cenit

// La corrida del flujo de entrenar: cada error con la prueba que fallaba antes del arreglo.

@MainActor
private func openWorkout(_ context: ModelContext) throws -> Workout {
    try #require(try context.fetch(FetchDescriptor<Workout>()).first { $0.endedAt == nil && $0.startedAt >= canvasToday })
}

@MainActor
private func savedSets(_ context: ModelContext, _ ref: SetRef) throws -> Int {
    try openWorkout(context).sets?.filter { $0.slot == ref.slot && $0.setIndex == ref.index }.count ?? 0
}

/// Empuje B en su primera serie de trabajo (los calentamientos hechos).
@MainActor
private func pushAtWork() throws -> (SessionModel, ModelContext, TestClock) {
    let context = try makeContext()
    let clock = TestClock(canvasToday)
    let model = SessionModel(routine: try pushRoutine(context), context: context, clock: clock)
    model.isVoiceOverRunning = { false }
    for _ in 0..<10 where model.currentSpec?.kind == .warmup {
        model.primaryAction()
        if model.isResting { model.endRest(ready: false) }
        clock.advance(30)
    }
    return (model, context, clock)
}

/// Escribir cero elige una carga válida (por ejemplo, la barra sola). Borrar el último
/// dígito deja el campo sin elegir, incluso en ejercicios con mancuernas o máquina.
@MainActor
private func clearWeightEntry(_ model: SessionModel) throws {
    model.key(.digit(0), decimalSeparator: ".")
    try #require(!model.weightMissing && model.draftWeight == 0)
    model.key(.delete, decimalSeparator: ".")
    try #require(model.weightMissing)
}

/// La serie actual se vuelve un drop y se hace su primer tramo.
@MainActor
private func firstDropSegment(_ model: SessionModel) throws -> SetRef {
    let ref = try #require(model.current)
    model.setKind(.drop, for: ref)
    model.complete()
    #expect(model.session.inProgress?.ref == ref, "el drop queda a medias")
    return ref
}

/// Una sesión libre con la sentadilla (3 series con el peso de la última vez).
@MainActor
private func freeWithSquat() throws -> (SessionModel, ModelContext, TestClock, String) {
    let context = try makeContext()
    let clock = TestClock(canvasToday)
    let model = SessionModel(freeWith: context, clock: clock, livePulse: false)
    model.isVoiceOverRunning = { false }
    let slot = try #require(model.addExercise(key: "squat"))
    return (model, context, clock, slot)
}

@MainActor
@Suite("Corrida de entrenar: el drop a medias llega al historial")
struct CorridaDropTests {
    @Test("E1: saltar el ejercicio con un tramo hecho lo guarda en el historial")
    func skipExercise() throws {
        let (model, context, _) = try pushAtWork()
        let ref = try firstDropSegment(model)
        model.skipWholeExercise(ref.slot)
        #expect(try savedSets(context, ref) == 1)
    }

    @Test("E1: reemplazar con un tramo hecho lo guarda en el historial")
    func replace() throws {
        let (model, context, _) = try pushAtWork()
        let ref = try firstDropSegment(model)
        let alternative = try #require(model.alternatives(for: ref.slot, reason: .busy).first)
        model.replace(ref.slot, with: alternative, scope: .today, reason: .busy)
        #expect(try savedSets(context, ref) == 1)
    }

    @Test("E1: empezar desde otro ejercicio con un tramo hecho lo guarda en el historial")
    func startFromOther() throws {
        let (model, context, _) = try pushAtWork()
        let ref = try firstDropSegment(model)
        let other = try #require(model.session.exercises.first { $0.id != ref.slot })
        model.start(from: other.id)
        #expect(try savedSets(context, ref) == 1)
    }

    @Test("E2: saltar con un drop a medias y deshacer no duplica la serie")
    func skipUndoNoDuplicate() throws {
        let (model, context, _) = try pushAtWork()
        let ref = try firstDropSegment(model)
        model.skip(ref)
        #expect(try savedSets(context, ref) == 1)
        model.performUndo()
        #expect(try savedSets(context, ref) == 0)
        for _ in 0..<10 where model.session.inProgress != nil { model.complete() }
        #expect(try savedSets(context, ref) == 1)
    }
}

@MainActor
@Suite("Corrida de entrenar: la sesión")
struct CorridaSesionTests {
    @Test("E3: marcar más peso por error y deshacer regresa las siguientes al peso planeado")
    func undoRestoresWeight() throws {
        let (model, _, _) = try pushAtWork()
        let ref = try #require(model.current)
        let planned = try #require(model.currentSpec?.weight)
        model.setWeight(planned + 10)
        model.complete()
        let next = SetRef(slot: ref.slot, index: ref.index + 1)
        #expect(model.session.spec(next)?.weight == planned + 10)
        model.performUndo()
        #expect(model.session.spec(next)?.weight == planned)
        #expect(model.draftWeight == planned)
    }

    @Test("E3: borrar la serie hecha regresa el peso de las siguientes")
    func deleteRestoresWeight() throws {
        let (model, _, _) = try pushAtWork()
        let ref = try #require(model.current)
        let planned = try #require(model.currentSpec?.weight)
        model.setWeight(planned + 10)
        model.complete()
        model.deleteDoneSet(ref)
        #expect(model.session.spec(SetRef(slot: ref.slot, index: ref.index + 1))?.weight == planned)
    }

    @Test("E4: reemplazar por uno sin datos deja la placa en «Elige el peso», no con el peso del anterior")
    func replaceWithoutData() throws {
        let (model, _, _) = try pushAtWork()
        let slot = try #require(model.current?.slot)
        let today = Set(model.session.exercises.map(\.exerciseID))
        let entry = try #require(model.catalog().first { !today.contains($0.key) && !$0.isBodyweight })
        let suggestion = try JSONDecoder().decode(SubstituteSuggestion.self,
                                                  from: Data(#"{"reps":10,"source":{"noData":{}},"isEstimate":false}"#.utf8))
        let alternative = Alternative(key: entry.key, name: entry.name, equipment: entry.equipment, loadKind: entry.loadKind,
                                      isBodyweight: false, suggestion: suggestion)
        let newSlot = try #require(model.replace(slot, with: alternative, scope: .today, reason: .busy))
        let sets = try #require(model.session.exercise(newSlot)?.sets)
        #expect(sets.allSatisfy { $0.weight == 0 })
        #expect(!sets.contains { $0.kind == .warmup })
        #expect(model.needsWeight)
    }

    @Test("E5: si iOS cierra la app en el descanso, al volver el descanso sigue")
    func restSurvivesRelaunch() throws {
        let (model, context, clock) = try pushAtWork()
        model.primaryAction()
        let rest = try #require(model.rest)
        clock.advance(20)
        let resumed = try #require(SessionModel(resuming: try openWorkout(context), context: context, clock: clock))
        #expect(resumed.rest == rest)
        #expect(resumed.isResting)
    }

    @Test("E6: desde la pantalla bloqueada no se marca una serie sin peso")
    func noZeroFromLockScreen() throws {
        let (model, _, _) = try pushAtWork()
        try clearWeightEntry(model)
        let before = model.session.logs.count
        model.handle(.completeSet)
        #expect(model.session.logs.count == before)
        model.completeFromIntent(kilograms: nil, reps: 8)
        #expect(model.session.logs.count == before)
        model.completeFromIntent(kilograms: 60, reps: 8)
        #expect(model.session.logs.count == before + 1)
    }

    @Test("Sin peso, «Hecha» de la Live Activity es «Elige el peso» y abre la serie con el teclado")
    func chooseWeightFromLiveActivity() throws {
        let (model, _, _) = try pushAtWork()
        try clearWeightEntry(model)
        let current = model.current
        let state = model.activityState(now: canvasToday)
        #expect(state.opensWeightKeypad && state.needsWeight == true)
        let app = AppModel(clock: FixedClock(now: canvasToday))
        app.adopt(model, presented: false)
        app.open(try #require(URL(string: "cenit://sesion/peso")))
        #expect(app.isSessionPresented)
        #expect(model.editor == .keypad, "llega con el teclado del peso abierto")
        #expect(model.current == current, "en la misma serie, sin marcar nada")
        model.setWeight(60)
        #expect(!model.activityState(now: canvasToday).opensWeightKeypad, "con peso vuelve a ser «Hecha»")
    }

    @Test("E7: la nota fijada de una sesión libre se queda para la próxima vez")
    func pinnedNoteInFreeSession() throws {
        let (model, context, _, slot) = try freeWithSquat()
        model.saveNote(slot: slot, pinned: "banco en la muesca 3", today: nil)
        let squat = try #require(try context.fetch(FetchDescriptor<Exercise>()).first { $0.key == "squat" })
        #expect(squat.note == "banco en la muesca 3")
        let next = SessionModel(freeWith: context, clock: FixedClock(now: canvasToday.addingTimeInterval(86_400)), livePulse: false)
        let nextSlot = try #require(next.addExercise(key: "squat"))
        let exercise = try #require(next.session.exercise(nextSlot))
        #expect(next.info(for: exercise)?.note == "banco en la muesca 3")
    }

    @Test("E8: «Siempre en …» solo se ofrece si el ejercicio está en la rutina")
    func alwaysOnlyInRoutine() throws {
        let (free, _, _, slot) = try freeWithSquat()
        #expect(!free.canReplaceInRoutine(slot: slot))
        let (push, _, _) = try pushAtWork()
        let first = try #require(push.current?.slot)
        #expect(push.canReplaceInRoutine(slot: first))
        let today = Set(push.session.exercises.map(\.exerciseID))
        let other = try #require(push.catalog().first { !today.contains($0.key) })
        let added = try #require(push.addExercise(key: other.key))
        #expect(!push.canReplaceInRoutine(slot: added))
    }

    @Test("E9: la última serie marcada desde fuera de la app no cierra la sesión; se puede deshacer")
    func lastFromOutsideKeepsSession() throws {
        let (model, _, _, _) = try freeWithSquat()
        for _ in 0..<20 where model.current != nil {
            if model.draftWeight <= 0 { model.setWeight(60) }
            model.handle(.completeSet)
        }
        #expect(model.current == nil)
        #expect(!model.isFinished)
        #expect(SessionText.primary(model: model) == String(localized: "Terminar sesión"))
        model.performUndo()
        #expect(model.current != nil)
    }

    @Test("E10: Repetir respeta el calentamiento apagado y el descanso sin reloj")
    func repeatRespectsPreferences() throws {
        let context = try makeContext()
        Preferences.current(in: context).suggestedWarmup = false
        let past = try #require(try context.fetch(FetchDescriptor<Workout>(sortBy: [SortDescriptor(\.startedAt, order: .reverse)]))
            .first { $0.routineKey == Seed.pushKey && $0.endedAt != nil })
        let model = SessionModel(repeating: past, context: context, clock: FixedClock(now: canvasToday), livePulse: false)
        #expect(model.currentSpec?.kind.isWorking == true, "los calentamientos quedan saltados")
        #expect(!model.session.restPreferences.always.usesHeartRate)
        #expect(model.session.restPreferences.byExercise.values.allSatisfy { !$0.usesHeartRate })
    }

    @Test("E11: un descanso que terminó hace rato no suena al volver a la app")
    func lateRestIsSilent() throws {
        let (model, _, clock) = try pushAtWork()
        model.applyRest(.fixed(seconds: 120), scope: .thisSet)
        model.primaryAction()
        #expect(model.isResting)
        clock.advance(120 + 300)
        model.tick()
        #expect(!model.isResting)
        #expect(model.readyCount == 0)
    }

    @Test("E11: un descanso que termina con la app abierta sí suena")
    func onTimeRestRings() throws {
        let (model, _, clock) = try pushAtWork()
        model.applyRest(.fixed(seconds: 120), scope: .thisSet)
        model.primaryAction()
        clock.advance(121)
        model.tick()
        #expect(model.readyCount == 1)
    }

    @Test("E12: la primera serie de trabajo es la serie 1, aunque haya calentamiento")
    func numberingSkipsWarmups() throws {
        let (model, _, _) = try pushAtWork()
        let ref = try #require(model.current)
        #expect(ref.index > 0, "Empuje B empieza con calentamiento")
        #expect(model.setNumber(ref) == 1)
        let position = try #require(model.session.position)
        #expect(SessionText.setPosition(position) == String(localized: "Serie \(1) de \(position.workingSetCount)"))
        model.complete()
        #expect(model.lastAnnouncement?.hasPrefix(String(localized: "Serie \(1) hecha")) == true)
    }

    @Test("E12: en un calentamiento la línea de arriba no dice «Serie 1 de 6»")
    func warmupHasNoSetPosition() throws {
        let context = try makeContext()
        let model = SessionModel(routine: try pushRoutine(context), context: context, clock: FixedClock(now: canvasToday))
        #expect(model.currentSpec?.kind == .warmup)
        let position = try #require(model.session.position)
        #expect(SessionText.setPosition(position) == nil)
    }

    @Test("E13: las pausas de antes de que se cerrara la app se descuentan en Salud")
    func pausesSurviveRelaunch() throws {
        let (model, context, clock) = try pushAtWork()
        model.pause()
        clock.advance(300)
        model.resume()
        let resumed = try #require(SessionModel(resuming: try openWorkout(context), context: context, clock: clock))
        #expect(resumed.healthRange.pauses == [DateInterval(start: clock.now.addingTimeInterval(-300), end: clock.now)])
    }

    @Test("E15: «Igual que la anterior» copia el peso y las reps")
    func sameAsPreviousCopiesReps() throws {
        let (model, _, _) = try pushAtWork()
        model.setWeight(80)
        model.setReps(4)
        model.complete()
        model.endRest(ready: false)
        model.setWeight(20)
        model.setReps(12)
        model.sameAsPrevious()
        #expect(model.draftWeight == 80)
        #expect(model.draftReps == 4)
    }
}

@MainActor
@Suite("Corrida de entrenar: hojas y textos")
struct CorridaTextosTests {
    @Test("E14: sin nada escrito, el estado vacío no dice «Nada con ese nombre»")
    func emptyAddSheet() {
        let empty = AddExerciseSheet.emptyState(query: "", filtered: false, libraryIsEmpty: true, canCreate: true)
        #expect(empty.title == String(localized: "Tu biblioteca está vacía"))
        let all = AddExerciseSheet.emptyState(query: "", filtered: false, libraryIsEmpty: false, canCreate: true)
        #expect(all.title == String(localized: "Ya está todo en tu sesión"))
        let typed = AddExerciseSheet.emptyState(query: "kroc", filtered: false, libraryIsEmpty: false, canCreate: true)
        #expect(typed.title == String(localized: "Nada con ese nombre"))
    }

    @Test("E17: Libre y Repetir con otra sesión abierta preguntan antes, como Empezar")
    func freeAsksWithOpenSession() throws {
        let context = try makeContext()
        let app = AppModel(clock: FixedClock(now: canvasToday))
        app.start(try pushRoutine(context), context: context)
        let open = try #require(app.session)
        app.minimize()
        app.startFree(context: context)
        #expect(app.session === open)
        #expect(app.startConflict != nil)
        app.startConflict = nil
        let past = try #require(try context.fetch(FetchDescriptor<Workout>()).first { $0.routineKey == Seed.legsKey && $0.endedAt != nil })
        app.repeatSession(past, context: context)
        #expect(app.startConflict != nil)
        app.close()
    }

    @Test("E18: Reemplazar dice las series que faltan, no siempre 3")
    func replaceSetCount() throws {
        let suggestion = try JSONDecoder().decode(SubstituteSuggestion.self,
                                                  from: Data(#"{"reps":12,"source":{"noData":{}},"isEstimate":false}"#.utf8))
        let alternative = Alternative(key: "x", name: "X", equipment: "", loadKind: .bodyweight, isBodyweight: true, suggestion: suggestion)
        #expect(ReplaceSheet.load(alternative, sets: 4) == String(localized: "\(4) × \(12)"))
    }

    @Test("E18: un nombre a media frase conserva sus siglas y sus nombres propios")
    func inSentence() {
        #expect("RDL".inSentence == "RDL")
        #expect("Press Arnold".inSentence == "press Arnold")
        #expect("Press banca".inSentence == "press banca")
        #expect("TRX remo".inSentence == "TRX remo")
    }
}


@MainActor
@Suite("Lienzo 60: Reemplazar elige el alcance antes del ejercicio (RZ1)")
struct ReplaceScopeFirstTests {
    @Test("RE-A: buscador y parecidos arriba; «Solo hoy / También en la rutina» al elegir")
    func scopeBeforeList() {
        // Reemplazar: el buscador arriba, los parecidos debajo y el alcance al elegir, abajo.
        #expect(ReplaceSheet.parts == [.search, .alternatives])
        #expect(ReplaceSheet.scopes(offersAlways: true) == [.today, .always])
        // Sin rutina que cambiar, no se ofrece.
        #expect(ReplaceSheet.scopes(offersAlways: false) == [.today])
    }

    @Test("RZ1: con «Siempre» elegido arriba, tocar el sustituto cambia la rutina; con «Solo hoy», no")
    func scopeApplies() throws {
        let (today, todayContext, _) = try pushAtWork()
        let slot = try #require(today.current?.slot)
        let original = try #require(today.session.exercise(slot)?.exerciseID)
        let first = try #require(today.alternatives(for: slot, reason: .busy).first)
        today.replace(slot, with: first, scope: .today, reason: .busy)
        #expect(try pushRoutine(todayContext).sortedItems.contains { $0.exercise?.key == original })

        let (always, alwaysContext, _) = try pushAtWork()
        let alternative = try #require(always.alternatives(for: slot, reason: .busy).first)
        #expect(always.canReplaceInRoutine(slot: slot))
        always.replace(slot, with: alternative, scope: .always, reason: .busy)
        let items = try pushRoutine(alwaysContext).sortedItems
        #expect(items.contains { $0.exercise?.key == alternative.key })
        #expect(!items.contains { $0.exercise?.key == original })
    }
}

@MainActor
@Suite("Lienzo 60: bajar la sesión sin pausarla (MN1)")
struct MinimizeSessionTests {
    @Test("MN1: la flecha baja la sesión; el tiempo sigue corriendo y la barra de abajo la regresa")
    func minimizeKeepsRunning() throws {
        let context = try makeContext()
        let clock = TestClock(canvasToday)
        let app = AppModel(clock: clock)
        app.start(try pushRoutine(context), context: context)
        let session = try #require(app.session)
        #expect(app.isSessionPresented)
        let before = session.elapsed
        app.minimize()
        #expect(!app.isSessionPresented)
        #expect(app.session === session)
        #expect(!session.isPaused, "bajarla no la pausa")
        clock.advance(90)
        session.tick()
        #expect(session.elapsed >= before + 90)
        app.presentSession()
        #expect(app.isSessionPresented)
        app.close()
    }

    @Test("MN1: la flecha tiene su propio ícono, distinto de pausa")
    func ownSymbol() {
        #expect(CenitSymbol.minimize != CenitSymbol.pause)
        #expect(CenitSymbol.all.contains { $0.name == "minimize" })
    }
}

/// Marca con el botón principal hasta que falte solo la última (sin marcarla).
@MainActor
private func markUntilLast(_ model: SessionModel, clock: TestClock, stopBeforeLastSet: Bool = false) {
    // Empuje B termina con un drop. Para saltar la última serie, hay que parar
    // antes del primer tramo. Los demás casos llegan al último toque.
    for _ in 0..<120 where model.current != nil && !(stopBeforeLastSet ? model.isLastSet : model.finishesNow) {
        if model.isResting { model.endRest(ready: false) }
        if model.needsWeight { model.setWeight(60) }
        model.primaryAction()
        clock.advance(30)
    }
    if model.isResting { model.endRest(ready: false) }
}

/// Salud ya escribió la primera sesión, pero todavía no le ha devuelto su respuesta a Cénit.
private struct DelayedFirstSave: HealthSource {
    let base: HealthKitHealthSource
    let firstEnd: Date
    let saved: AsyncStream<HealthSaveOutcome>.Continuation
    let release: AsyncStream<Void>

    func immediateReport(for range: HealthWorkoutRange) -> HealthReport? { nil }
    func report(for range: HealthWorkoutRange) async -> HealthReport { await base.report(for: range) }
    func save(_ range: HealthWorkoutRange, report: HealthReport?, effort: EffortLevel?) async -> HealthSaveOutcome {
        let result = await base.save(range, report: report, effort: effort)
        if range.end == firstEnd {
            saved.yield(result)
            for await _ in release { break }
        }
        return result
    }
    func update(after outcome: HealthSaveOutcome?, range: HealthWorkoutRange, report: HealthReport?,
                effort: EffortLevel?) async -> HealthSaveOutcome {
        await base.update(after: outcome, range: range, report: report, effort: effort)
    }
    func removeWorkout(_ id: UUID, range: HealthWorkoutRange) async -> Bool { await base.removeWorkout(id, range: range) }
    func bodyMeasurements() async -> BodyMeasurements { await base.bodyMeasurements() }
    func bodyMassHistory(from start: Date, to end: Date) async -> [BodyMassReading] { await base.bodyMassHistory(from: start, to: end) }
    var connection: HealthConnection { base.connection }
}

@MainActor
@Suite("Lienzo 60: «Seguir entrenando» en el Fin (SG1)")
struct ContinueTrainingTests {
    @Test("Cerrar el resumen y pasar a segundo plano conserva un solo guardado y un esfuerzo")
    func saveWhileLeavingSummary() async throws {
        let context = try makeContext()
        let store = FakeHealthStore()
        let clock = TestClock(canvasToday)
        let completion: Task<Void, Never>?
        do {
            let model = SessionModel(routine: try pushRoutine(context), context: context, clock: clock,
                                     heartRate: HealthKitHeartRateSource(store: store), health: HealthKitHealthSource(store: store))
            model.isVoiceOverRunning = { false }
            model.primaryAction()
            clock.advance(60)
            model.finish()
            model.setSessionEffort(.hard)
            model.save()
            completion = model.persistForBackground()
        }
        await completion?.value
        #expect(store.drafts.count == 1)
        #expect(store.related.map(\.score) == [EffortLevel.hard.healthEffortScore])
        #expect(store.related.first?.workout == store.existing.first?.id)
    }

    @Test("Continuar al terminar conserva todas las series y propone una pendiente")
    func continueKeepsLastSet() throws {
        let (model, context, clock) = try pushAtWork()
        markUntilLast(model, clock: clock)
        let last = try #require(model.current)
        model.primaryAction()
        let count = model.session.logs.count
        #expect(model.extraSetExercise != nil)
        model.continueTraining()
        #expect(model.session.logs.count == count)
        #expect(try savedSets(context, last) == 1)
        #expect(model.current?.slot == last.slot)
        #expect(model.current != last)
        #expect(model.current != nil)
        model.continueTraining(undoFinalSet: true)
        #expect(model.session.logs.count == count)
    }

    @Test("SG1: elegir deshacer explícitamente quita la última y regresa a su tarjeta")
    func lastSetUndone() throws {
        let (model, context, clock) = try pushAtWork()
        markUntilLast(model, clock: clock)
        let last = try #require(model.current)
        model.primaryAction()
        #expect(model.isFinished)
        #expect(try context.fetch(FetchDescriptor<Workout>()).contains { $0.endedAt != nil && $0.startedAt >= canvasToday })
        let done = model.session.logs.count
        #expect(model.canContinueTraining)
        model.continueTraining(undoFinalSet: true)
        #expect(!model.isFinished)
        #expect(model.current == last)
        #expect(model.session.logs.count == done - 1)
        #expect(try savedSets(context, last) == 0, "la serie deshecha sale del historial")
        #expect(try openWorkout(context).endedAt == nil, "el entrenamiento vuelve a estar abierto (se retoma si iOS cierra la app)")
        // Y se vuelve a terminar normal (si la última era un drop, tramo por tramo, como la primera vez).
        for _ in 0..<5 where !model.isFinished {
            if model.needsWeight { model.setWeight(60) }
            model.primaryAction()
        }
        #expect(model.isFinished)
        let finished = try #require(try context.fetch(FetchDescriptor<Workout>()).first { $0.endedAt != nil && $0.startedAt >= canvasToday })
        #expect(finished.sets?.filter { $0.slot == last.slot && $0.setIndex == last.index }.count == 1)
    }

    @Test("SG1: si la última la contó el reloj, «Seguir entrenando» la deshace")
    func watchLastUndone() throws {
        let (model, _, clock) = try pushAtWork()
        markUntilLast(model, clock: clock)
        let last = try #require(model.current)
        let end = clock.now.addingTimeInterval(-4)
        let report = WatchSetReport(ref: last, start: end.addingTimeInterval(-30), end: end, estimatedReps: 10, confidence: 0.8,
                                    repConfidence: 0.8, mobility: .moving)
        #expect(model.completeFromWatch(report) == last)
        #expect(model.isFinished)
        model.continueTraining(undoFinalSet: true)
        #expect(!model.isFinished)
        #expect(model.current == last)
        #expect(model.session.log(last) == nil)
    }

    @Test("SG1: marcada desde la pantalla bloqueada y luego «Terminar sesión»: también se deshace")
    func lockScreenLastUndone() throws {
        let (model, _, clock) = try pushAtWork()
        markUntilLast(model, clock: clock)
        let last = try #require(model.current)
        model.handle(.completeSet)
        #expect(!model.isFinished, "E9: desde fuera no termina sola")
        model.primaryAction()
        #expect(model.isFinished)
        model.continueTraining(undoFinalSet: true)
        #expect(model.current == last)
    }

    @Test("Continuar conserva el tramo registrado al cerrar la última serie descendente")
    func continueKeepsPartialDrop() throws {
        let (model, context, _) = try pushAtWork()
        for ref in model.session.steps where model.session.status(of: ref) == .pending {
            model.skip(ref)
        }
        let last = try firstDropSegment(model)
        let performed = try #require(model.session.inProgress)
        model.skipCurrent()
        try #require(model.isFinished)
        #expect(model.extraSetExercise != nil)
        model.continueTraining()
        #expect(model.session.inProgress == nil)
        #expect(model.session.log(last)?.performance == performed.performance)
        #expect(try savedSets(context, last) == 1)
        #expect(model.current != nil && model.current != last)
    }

    @Test("Saltar desde el menú, terminar y continuar recupera la pendiente aunque se cierre el aviso")
    func menuSkipThenFinish() throws {
        let (model, _, clock) = try pushAtWork()
        markUntilLast(model, clock: clock, stopBeforeLastSet: true)
        try #require(model.session.inProgress == nil)
        let last = try #require(model.current)
        let done = model.session.logs
        model.skip(last)
        try #require(!model.isFinished && model.current == nil)
        model.dismissUndo()
        model.primaryAction()
        try #require(model.isFinished)
        #expect(model.extraSetExercise == nil)
        model.continueTraining()
        #expect(model.current == last)
        #expect(!model.session.skipped.contains(last))
        #expect(model.session.logs == done)
    }

    @Test("Continuar tras saltar el ejercicio final recupera solo sus series pendientes")
    func continueAfterSkippingWholeExercise() throws {
        let (model, _, _) = try pushAtWork()
        let ref = try #require(model.current)
        for step in model.session.steps where step.slot != ref.slot && model.session.status(of: step) == .pending {
            model.skip(step)
        }
        let previousSkips = model.session.skipped
        let done = model.session.logs
        model.skipWholeExercise(ref.slot)
        try #require(model.current == nil && model.session.skipped.count > previousSkips.count + 1)
        model.primaryAction()
        try #require(model.isFinished)
        #expect(model.extraSetExercise == nil)
        model.continueTraining()
        #expect(model.current == ref)
        #expect(model.session.skipped == previousSkips)
        #expect(model.session.logs == done)
    }

    @Test("Continuar tras saltar y pausar conserva los segundos de pausa y la última corrección")
    func continueAfterSkippingAndPausing() throws {
        let (model, _, clock) = try pushAtWork()
        markUntilLast(model, clock: clock, stopBeforeLastSet: true)
        let last = try #require(model.current)
        let previous = try #require(model.session.logs.last?.ref)
        model.skip(last)
        model.editDoneSet(previous, weight: 27.5, reps: 9, effort: nil)
        let paused = model.session.pausedSeconds
        model.pause()
        clock.advance(45)
        model.finish()
        try #require(model.isFinished)
        let intervals = model.session.pauseIntervals
        model.continueTraining()
        #expect(model.current == last)
        #expect(!model.isPaused)
        #expect(model.session.pausedSeconds == paused + 45)
        #expect(model.session.pauseIntervals == intervals)
        #expect(model.session.log(previous)?.performance.weight == 27.5)
        #expect(model.session.log(previous)?.performance.reps == 9)
    }

    @Test("Un salto previo no borra una serie agregada después")
    func addedSetAfterMenuSkip() throws {
        let (model, _, clock) = try pushAtWork()
        markUntilLast(model, clock: clock, stopBeforeLastSet: true)
        try #require(model.session.inProgress == nil)
        let last = try #require(model.current)
        model.skip(last)
        model.addSet(to: last.slot)
        markUntilLast(model, clock: clock)
        let added = try #require(model.current)
        model.primaryAction()
        try #require(model.isFinished)
        #expect(model.extraSetExercise != nil)
        model.continueTraining()
        #expect(model.session.log(added) != nil)
        #expect(model.session.skipped.contains(last))
    }

    @Test("SG1: si lo último fue saltar la serie, se deshace el salto (no la serie hecha de antes)")
    func skipUndone() throws {
        let (model, _, clock) = try pushAtWork()
        markUntilLast(model, clock: clock, stopBeforeLastSet: true)
        try #require(model.session.inProgress == nil)
        let last = try #require(model.current)
        let done = model.session.logs.count
        model.skipCurrent()
        #expect(model.isFinished)
        model.continueTraining()
        #expect(model.current == last)
        #expect(!model.session.skipped.contains(last))
        #expect(model.session.logs.count == done)
    }

    @Test("SG1: «Terminar» con series pendientes regresa tal cual, sin deshacer nada")
    func earlyFinishKeepsSets() throws {
        let (model, _, _) = try pushAtWork()
        model.primaryAction()
        model.finish()
        #expect(model.isFinished)
        let done = model.session.logs.count
        model.continueTraining()
        #expect(!model.isFinished)
        #expect(model.session.logs.count == done)
        #expect(model.current != nil)
    }

    @Test("Al terminar dos veces, una respuesta tardía de Salud se limpia antes del segundo guardado", .timeLimit(.minutes(1)))
    func finishAgainDuringHealthSave() async throws {
        let context = try makeContext()
        let store = FakeHealthStore()
        let clock = TestClock(canvasToday)
        let saved = AsyncStream<HealthSaveOutcome>.makeStream()
        let release = AsyncStream<Void>.makeStream()
        defer { saved.continuation.finish(); release.continuation.finish() }
        let health = DelayedFirstSave(base: HealthKitHealthSource(store: store), firstEnd: canvasToday.addingTimeInterval(60),
                                      saved: saved.continuation, release: release.stream)
        let model = SessionModel(routine: try pushRoutine(context), context: context, clock: clock,
                                 heartRate: HealthKitHeartRateSource(store: store), health: health)
        model.isVoiceOverRunning = { false }
        model.primaryAction()
        clock.advance(60)
        model.finish()
        var answers = saved.stream.makeAsyncIterator()
        guard case .saved(let first) = await answers.next() else { Issue.record("Faltó el primer guardado"); return }
        model.continueTraining()
        clock.advance(120)
        model.finish()
        release.continuation.finish()
        await model.healthTask?.value
        guard case .saved(let final) = model.healthSaveOutcome else { Issue.record("Faltó el segundo guardado"); return }
        #expect(store.deleted == [first])
        #expect(store.existing.map(\.id) == [final])
        #expect(store.existing.first?.end == clock.now)
        #expect(model.healthReport?.cenitWorkoutID == nil, "El segundo cierre debe leer Salud después de limpiar el primero")
    }

    @Test("SG1: el entrenamiento que Cénit ya guardó solo en Salud se quita; al terminar otra vez se guarda el bueno")
    func healthWorkoutRemoved() async throws {
        let context = try makeContext()
        let store = FakeHealthStore()
        let clock = TestClock(canvasToday)
        let model = SessionModel(routine: try pushRoutine(context), context: context, clock: clock,
                                 heartRate: HealthKitHeartRateSource(store: store), health: HealthKitHealthSource(store: store))
        model.isVoiceOverRunning = { false }
        model.primaryAction()
        model.finish()
        await model.healthTask?.value
        guard case .saved(let first) = model.healthSaveOutcome else { Issue.record("Esperaba el guardado en Salud"); return }
        model.continueTraining()
        await model.healthTask?.value
        #expect(store.deleted == [first])
        #expect(model.healthSaveOutcome == nil)
        model.finish()
        await model.healthTask?.value
        guard case .saved(let second) = model.healthSaveOutcome else { Issue.record("Esperaba otro guardado"); return }
        #expect(second != first)
    }
}

@MainActor
@Suite("Lienzo 60: una nota libre «solo de hoy» (NT1)")
struct FreeTodayNoteTests {
    @Test("NT1: lo escrito se guarda con las series de hoy, antes de las rápidas, y se ve en el historial de esa sesión")
    func freeNoteSavedAndShown() throws {
        let (model, context, clock) = try pushAtWork()
        let slot = try #require(model.current?.slot)
        model.saveNote(slot: slot, pinned: nil, today: "Agarre cerrado", free: "  Me dolió el codo en la 3 ")
        #expect(model.todayNote(slot: slot) == "Me dolió el codo en la 3 · Agarre cerrado")
        #expect(model.todayNoteParts[slot] == TodayNoteParts(free: "Me dolió el codo en la 3", quick: ["Agarre cerrado"]))
        model.primaryAction()
        clock.advance(60)
        let workout = try openWorkout(context)
        #expect(workout.sets?.filter { $0.slot == slot }.allSatisfy { $0.note == "Me dolió el codo en la 3 · Agarre cerrado" } == true)
        model.finish()
        #expect(model.todayNotes[slot] == "Me dolió el codo en la 3 · Agarre cerrado", "el Fin lo muestra bajo el ejercicio")
        #expect(PastSession.exerciseNotes(of: workout)[slot] == "Me dolió el codo en la 3 · Agarre cerrado")
    }

    @Test("NT1: la nota de un ejercicio sin ninguna serie hecha también llega al historial y vuelve al retomar")
    func noteWithoutSets() throws {
        let (model, context, clock) = try pushAtWork()
        let slot = try #require(model.session.exercises.last?.id)
        #expect(slot != model.current?.slot)
        model.saveNote(slot: slot, pinned: nil, today: nil, free: "No alcancé, se me hizo tarde")
        let workout = try openWorkout(context)
        #expect(SessionStore(context: context, resuming: workout).todayNotes[slot] == "No alcancé, se me hizo tarde")
        model.primaryAction()
        clock.advance(60)
        model.finish()
        #expect(workout.sets?.contains { $0.slot == slot } == false, "ese ejercicio no tiene series")
        #expect(PastSession.exerciseNotes(of: workout)[slot] == "No alcancé, se me hizo tarde")
        model.saveNote(slot: slot, pinned: nil, today: nil, free: "")
        #expect(PastSession.exerciseNotes(of: workout)[slot] == nil, "borrada, ya no se ve")
    }

    @Test("NT1: solo lo escrito, sin notas rápidas, también se guarda; vacío no deja nota")
    func onlyFree() throws {
        let (model, _, _) = try pushAtWork()
        let slot = try #require(model.current?.slot)
        model.saveNote(slot: slot, pinned: nil, today: nil, free: "Banco duro")
        #expect(model.todayNote(slot: slot) == "Banco duro")
        model.saveNote(slot: slot, pinned: nil, today: nil, free: "   ")
        #expect(model.todayNote(slot: slot) == nil)
    }

    @Test("NT1: al retomar la sesión, lo que coincide con una nota rápida se vuelve a marcar y lo demás vuelve al campo")
    func partsFromCombined() {
        let parts = TodayNoteParts(combined: "Me dolió el codo · Agarre cerrado · Más lento", known: ["Agarre cerrado", "Más lento", "Pesado"])
        #expect(parts.free == "Me dolió el codo")
        #expect(parts.quick == ["Agarre cerrado", "Más lento"])
        #expect(parts.combined == "Me dolió el codo · Agarre cerrado · Más lento")
        #expect(TodayNoteParts(combined: nil, known: []).combined == nil)
    }
}

@MainActor
@Suite("Lienzo 60: «Hecha» marca desde el descanso (HD1)")
struct DoneFromRestTests {
    /// Empuje B en su primera serie de trabajo, con un descanso de 2 min después de cada una.
    private func resting() throws -> (SessionModel, TestClock, SetRef) {
        let (model, _, clock) = try pushAtWork()
        model.applyRest(.fixed(seconds: 120), scope: .always)
        model.primaryAction()
        #expect(model.isResting)
        clock.advance(40)
        model.tick()
        return (model, clock, try #require(model.current))
    }

    @Test("DS-A: en el descanso el botón principal dice «Saltar descanso · serie N» y abajo solo va el tiempo")
    func labels() throws {
        let (model, _, next) = try resting()
        let primary = SessionText.primary(model: model)
        #expect(primary == String(localized: "Saltar descanso · serie \(model.setNumber(next))"))
        #expect(SessionText.showsSkipRest(model: model))
        #expect(SessionText.primaryIcon(model: model) == "forward.end.fill")
    }

    @Test("BT-A: un toque del principal en el descanso solo lo termina; la serie se marca después con «Hecha»")
    func endsRestOnly() throws {
        let (model, _, next) = try resting()
        let done = model.session.logs.count
        model.primaryAction()
        #expect(!model.isResting)
        #expect(model.session.log(next) == nil)
        #expect(model.session.logs.count == done)
        #expect(model.current == next)
    }

    @Test("HD1: «Saltar descanso» solo termina el descanso, sin marcar")
    func skipOnly() throws {
        let (model, _, next) = try resting()
        let done = model.session.logs.count
        model.skipRest()
        #expect(!model.isResting)
        #expect(model.session.logs.count == done)
        #expect(model.current == next)
        #expect(!SessionText.showsSkipRest(model: model))
    }

    @Test("Sin peso elegido: el descanso termina sin marcar un 0 y luego el principal pide el peso")
    func noWeightOpensKeypad() throws {
        let (model, _, _) = try resting()
        try clearWeightEntry(model)
        let done = model.session.logs.count
        model.primaryAction()
        #expect(!model.isResting)
        #expect(model.session.logs.count == done)
        #expect(SessionText.primary(model: model) == String(localized: "Elige el peso"))
        model.primaryAction()
        #expect(model.editor == .keypad)
        #expect(model.session.logs.count == done)
    }
}

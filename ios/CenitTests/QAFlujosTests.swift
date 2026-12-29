import Testing
import Foundation
import SwiftData
import CenitCore
@testable import Cenit

@MainActor
private func routine(_ key: String, in context: ModelContext) throws -> Routine {
    try #require(try context.fetch(FetchDescriptor<Routine>(predicate: #Predicate { $0.key == key })).first)
}

/// Marca `count` series con el botón, saltando los descansos.
@MainActor
private func logSets(_ model: SessionModel, count: Int, clock: TestClock) {
    var done = 0
    while done < count, model.current != nil {
        if model.isResting { model.endRest(ready: false) }
        model.primaryAction()
        clock.advance(60)
        done += 1
    }
    if model.isResting { model.endRest(ready: false) }
}

/// La matriz de QA de los flujos críticos: empezar, crear, modificar y descartar un entrenamiento, en sus casos raros. Lo
/// común ya lo cubren SessionSafetyTests, SubflowTests, EntrenarTests, PastSessionTimeTests y compañía.
@MainActor
@Suite("QA: flujos críticos en sus casos raros")
struct QAFlujosTests {
    @Test("Duplicar dos veces numera las copias y el nombre se compara sin mayúsculas ni acentos (Q4 B)")
    func copiesAreNumbered() {
        #expect(RoutineDraft.copyName("Empuje B", existing: ["Empuje B"]) == "Empuje B (copia)")
        #expect(RoutineDraft.copyName("Empuje B", existing: ["Empuje B", "Empuje B (copia)"]) == "Empuje B (copia 2)")
        #expect(RoutineDraft.copyName("Empuje B", existing: ["Empuje B", "empuje b (copia)", "Empuje B (copia 2)"]) == "Empuje B (copia 3)")
        #expect(RoutineDraft.normalized("  Tirón A ") == RoutineDraft.normalized("tiron a"))
    }

    // MARK: Empezar

    @Test("Todas las puertas preparan la sesión igual: aviso del descanso en la rutina, la libre y Repetir")
    func everyDoorPreparesTheSession() throws {
        let context = try makeContext()
        let clock = TestClock(canvasToday)
        let app = AppModel(clock: clock)
        app.makeRestAlert = { RecordingRestAlerts() }

        app.start(try pushRoutine(context), context: context)
        #expect(app.session?.restAlert != nil)
        app.session?.discard()
        app.settleSession(isActive: true)

        app.startFree(context: context)
        #expect(app.session?.isFree == true)
        #expect(app.session?.restAlert != nil)
        app.session?.discard()
        app.settleSession(isActive: true)

        let past = try #require(try context.fetch(FetchDescriptor<Workout>(sortBy: [SortDescriptor(\.startedAt)])).last { $0.endedAt != nil })
        app.repeatSession(past, context: context)
        #expect(app.session?.restAlert != nil)
    }

    @Test("Con el Fin de otra sesión pendiente, Libre y Repetir empiezan la nueva (la terminada se queda guardada)")
    func freeAndRepeatAfterAFinishedSession() throws {
        let context = try makeContext()
        let clock = TestClock(canvasToday)
        let app = AppModel(clock: clock)
        app.start(try pushRoutine(context), context: context)
        let push = try #require(app.session)
        logSets(push, count: 2, clock: clock)
        push.finish()
        app.minimize()

        app.startFree(context: context)
        #expect(app.session !== push)
        #expect(app.session?.isFree == true)
        let start = push.session.startedAt
        let saved = try #require(try context.fetch(FetchDescriptor<Workout>(predicate: #Predicate { $0.startedAt == start })).first)
        #expect(saved.endedAt != nil)

        // Lo mismo con Repetir: la libre (vacía) se termina y se descarta, y empieza la repetida.
        let free = try #require(app.session)
        free.finish()
        #expect(free.isDiscarded)
        app.repeatSession(saved, context: context)
        #expect(app.session !== free)
        #expect(app.session?.routineKey == Seed.pushKey)
    }

    @Test("Una rutina cuyos ejercicios no tienen series no empieza: es como una rutina vacía")
    func routineWithoutSetsDoesNotStart() throws {
        let context = try makeContext()
        var draft = RoutineDraft(type: .full)
        draft.name = "Sin series"
        let exercise = try #require(try context.fetch(FetchDescriptor<Exercise>(predicate: #Predicate { $0.key == "lunge" })).first)
        draft.add(exercise, last: nil)
        draft.items[0].sets = []
        let saved = draft.save(into: nil, context: context, now: canvasToday)
        let app = AppModel(clock: TestClock(canvasToday))
        app.start(saved, context: context)
        #expect(app.session == nil)
        #expect(app.emptyRoutine?.routineKey == saved.key)
    }

    @Test("Libre sin ejercicios: terminar la descarta, no queda entrenamiento")
    func emptyFreeSessionDiscards() throws {
        let context = try makeContext()
        let app = AppModel(clock: TestClock(canvasToday))
        let before = try context.fetchCount(FetchDescriptor<Workout>())
        app.startFree(context: context)
        let free = try #require(app.session)
        free.finish()
        #expect(free.isDiscarded && !free.isFinished)
        app.settleSession(isActive: true)
        #expect(app.session == nil)
        #expect(try context.fetchCount(FetchDescriptor<Workout>()) == before)
    }

    @Test("Con una libre abierta, empezar una rutina pregunta antes (no se pierde la libre)")
    func startRoutineWithFreeOpenAsks() throws {
        let context = try makeContext()
        let clock = TestClock(canvasToday)
        let app = AppModel(clock: clock)
        app.startFree(context: context)
        let free = try #require(app.session)
        _ = free.addExercise(key: "lunge")
        logSets(free, count: 1, clock: clock)
        app.minimize()
        app.start(try pushRoutine(context), context: context)
        #expect(app.startConflict != nil)
        #expect(app.session === free)
    }

    // MARK: Modificar y borrar a media sesión

    @Test("Borrar la rutina con su sesión abierta: la sesión sigue y al terminar se guarda con su nombre")
    func deleteRoutineWhileTraining() throws {
        let context = try makeContext()
        let clock = TestClock(canvasToday)
        let app = AppModel(clock: clock)
        let push = try pushRoutine(context)
        let name = push.localizedName
        app.start(push, context: context)
        let model = try #require(app.session)
        logSets(model, count: 2, clock: clock)
        RoutineDeletion.delete(push, context: context)
        logSets(model, count: 1, clock: clock)
        model.finish()
        model.save()
        let start = model.session.startedAt
        let saved = try #require(try context.fetch(FetchDescriptor<Workout>(predicate: #Predicate { $0.startedAt == start })).first)
        #expect(saved.endedAt != nil)
        #expect(saved.routineName == name)
        #expect((saved.sets ?? []).count == 3)
    }

    @Test("Quitar el de en medio de una superserie de tres deja juntos a los otros dos")
    func removeMiddleOfTriset() throws {
        let context = try makeContext()
        var draft = RoutineDraft(routine: try pushRoutine(context))
        draft.joinWithNext(draft.items[3].id)
        draft.joinWithNext(draft.items[4].id)
        let group = try #require(draft.items[3].supersetGroup)
        #expect(draft.items[5].supersetGroup == group)
        let kept = [draft.items[3].id, draft.items[5].id]
        draft.remove(draft.items[4].id)
        let a = try #require(draft.items.first { $0.id == kept[0] })
        let b = try #require(draft.items.first { $0.id == kept[1] })
        #expect(a.supersetGroup != nil && a.supersetGroup == b.supersetGroup)
    }

    @Test("Abrir el editor y no tocar nada: Cancelar no pregunta (el borrador es igual al original)")
    func untouchedDraftEqualsOriginal() throws {
        let context = try makeContext()
        for key in [Seed.pushKey, Seed.pullKey, Seed.legsKey, Seed.fullKey, Seed.quickKey] {
            let draft = RoutineDraft(routine: try routine(key, in: context))
            var copy = draft
            copy.name = draft.name
            #expect(copy == draft)
        }
    }

    @Test("Guardar sin tocar nada no cambia la rutina (series, pesos, superseries, días)")
    func savingUntouchedDraftKeepsTheRoutine() throws {
        let context = try makeContext()
        let push = try pushRoutine(context)
        let before = RoutineDraft(routine: push)
        before.save(into: push, context: context, now: canvasToday)
        let after = RoutineDraft(routine: try pushRoutine(context))
        #expect(after.items.map(\.exerciseKey) == before.items.map(\.exerciseKey))
        #expect(after.items.map { $0.sets.map(\.spec) } == before.items.map { $0.sets.map(\.spec) })
        #expect(after.items.map(\.supersetGroup) == before.items.map(\.supersetGroup))
        #expect(after.weekdays == before.weekdays)
        #expect(after.name == before.name)
    }

    // MARK: Sesión pasada

    @Test("Borrar la sesión del récord: el récord vuelve al mejor de lo que queda")
    func deletingTheRecordSessionRecalculates() throws {
        let context = try makeContext()
        let clock = TestClock(canvasToday)
        let app = AppModel(clock: clock)
        let push = try pushRoutine(context)
        app.start(push, context: context)
        let model = try #require(app.session)
        // Los calentamientos no son récord: se salta hasta la primera serie de trabajo.
        while model.currentSpec?.kind.isWorking == false { model.skipCurrent() }
        let slot = try #require(model.current?.slot)
        let exerciseID = try #require(model.currentExercise?.exerciseID)
        let previousBest = TrainingHistory(context: context, before: canvasToday).recordBook().best(.heaviestWeight, exerciseID: exerciseID)?.value ?? 0
        // Una serie muy pesada: récord seguro.
        model.setWeight(previousBest + 50)
        model.primaryAction()
        #expect(model.session.logs.contains { $0.ref.slot == slot })
        model.finish()
        model.save()
        app.close()
        let start = model.session.startedAt
        let later = canvasToday.addingTimeInterval(86_400)
        #expect(TrainingHistory(context: context, before: later).recordBook().best(.heaviestWeight, exerciseID: exerciseID)?.value == previousBest + 50)
        let workout = try #require(try context.fetch(FetchDescriptor<Workout>(predicate: #Predicate { $0.startedAt == start })).first)
        PastSession.delete(workout, context: context)
        #expect(TrainingHistory(context: context, before: later).recordBook().best(.heaviestWeight, exerciseID: exerciseID)?.value == previousBest)
    }

    @Test("Mover la hora de inicio después del fin deja la sesión en 0 minutos (sin series fuera de rango)")
    func movingStartPastEnd() throws {
        let context = try makeContext()
        let key = Seed.pushKey
        let start = canvasToday
        let past = try #require(try context.fetch(FetchDescriptor<Workout>(predicate: #Predicate { $0.routineKey == key && $0.startedAt < start },
                                                                         sortBy: [SortDescriptor(\.startedAt)])).last)
        let end = try #require(past.endedAt)
        let newStart = end.addingTimeInterval(3600)
        PastSession.setTime(of: past, start: newStart, end: end, context: context)
        #expect(past.endedAt == newStart)
        #expect(PastSession.duration(of: past) == 0)
        #expect(past.sortedSets.allSatisfy { $0.completedAt == newStart })
    }

    @Test("Borrar todas las series de una sesión pasada la deja en el historial con 0 series")
    func deletingEverySetKeepsAnEmptyWorkout() throws {
        let context = try makeContext()
        let key = Seed.pushKey
        let start = canvasToday
        let past = try #require(try context.fetch(FetchDescriptor<Workout>(predicate: #Predicate { $0.routineKey == key && $0.startedAt < start },
                                                                         sortBy: [SortDescriptor(\.startedAt)])).last)
        let id = past.persistentModelID
        for log in PastSession.session(of: past).logs.reversed() { PastSession.deleteSet(log.ref, of: past, context: context) }
        let again = try #require(context.model(for: id) as? Workout)
        #expect((again.sets ?? []).isEmpty)
        #expect(again.endedAt != nil)
    }
}

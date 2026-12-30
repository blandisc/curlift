import Testing
import Foundation
import SwiftData
import CenitCore
import CenitMotion
@testable import Cenit

/// Anota los avisos del fin del descanso que la sesión programa y cancela.
@MainActor
final class RecordingRestAlerts: RestAlertSink {
    var scheduled: [RestAlertRequest] = []
    var cancelled = 0
    func schedule(_ request: RestAlertRequest) { scheduled.append(request) }
    func cancel() { cancelled += 1 }
}

@MainActor
private func routine(_ key: String, in context: ModelContext) throws -> Routine {
    try #require(try context.fetch(FetchDescriptor<Routine>(predicate: #Predicate { $0.key == key })).first)
}

@MainActor
private func openWorkouts(_ context: ModelContext) throws -> [Workout] {
    try context.fetch(FetchDescriptor<Workout>(predicate: #Predicate { $0.endedAt == nil }))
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

@MainActor
@Suite("La sesión no se pierde")
struct SessionSafetyTests {
    @Test func repeatingPastWhileTrainingKeepsTheOpenSession() throws {
        let context = try makeContext()
        let clock = TestClock(canvasToday)
        let app = AppModel(clock: clock)
        let past = try #require(try context.fetch(FetchDescriptor<Workout>()).first { $0.routineKey == Seed.pullKey && $0.endedAt != nil })
        app.start(try pushRoutine(context), context: context)
        let current = try #require(app.session)
        logSets(current, count: 2, clock: clock)
        app.minimize()
        app.repeatSession(past, context: context)
        let conflict = try #require(app.startConflict)
        app.resolve(conflict, .continueOpen)
        #expect(app.session === current && app.isSessionPresented)
        #expect(current.session.logs.count == 2)
        #expect(try openWorkouts(context).count == 1)
    }

    // MARK: Empezar con una sesión abierta

    @Test("Empezar otra rutina con una sesión abierta pregunta; Continuar abre la abierta")
    func startWithOpenSessionAsks() throws {
        let context = try makeContext()
        let clock = TestClock(canvasToday)
        let app = AppModel(clock: clock)
        app.start(try pushRoutine(context), context: context)
        let push = try #require(app.session)
        logSets(push, count: 2, clock: clock)
        app.minimize()

        app.start(try routine(Seed.pullKey, in: context), context: context)
        let conflict = try #require(app.startConflict)
        #expect(app.session === push)
        #expect(conflict.openName == push.session.routineName)
        #expect(conflict.openDetail.contains(push.session.startedAt.formatted(date: .abbreviated, time: .shortened)))
        #expect(conflict.openDetail.contains(String(localized: "\(2) series registradas")))
        #expect(!conflict.discardsOpen)

        app.resolve(conflict, .continueOpen)
        #expect(app.startConflict == nil)
        #expect(app.session === push && app.isSessionPresented)
        #expect(try openWorkouts(context).count == 1)
    }

    @Test("Terminar y empezar guarda la abierta como terminada antes y abre la nueva")
    func finishAndStartSavesTheOpenOne() throws {
        let context = try makeContext()
        let clock = TestClock(canvasToday)
        let app = AppModel(clock: clock)
        app.start(try pushRoutine(context), context: context)
        let push = try #require(app.session)
        logSets(push, count: 3, clock: clock)
        let pushWorkoutStart = push.session.startedAt
        app.minimize()

        app.start(try routine(Seed.pullKey, in: context), context: context)
        app.resolve(try #require(app.startConflict), .finishAndStart)

        #expect(app.session?.routineKey == Seed.pullKey)
        #expect(app.isSessionPresented)
        let saved = try #require(try context.fetch(FetchDescriptor<Workout>()).first { $0.startedAt == pushWorkoutStart && $0.routineKey == Seed.pushKey })
        #expect(saved.endedAt != nil)
        #expect(saved.endedEarly)
        #expect((saved.sets ?? []).count == 3)
        // Solo la nueva queda abierta.
        #expect(try openWorkouts(context).map(\.routineKey) == [Seed.pullKey])
    }

    @Test("Terminar una abierta sin series la descarta: no cuenta como hecha")
    func finishAndStartDiscardsAnEmptyOne() throws {
        let context = try makeContext()
        let clock = TestClock(canvasToday)
        let app = AppModel(clock: clock)
        let before = try context.fetchCount(FetchDescriptor<Workout>())
        app.start(try pushRoutine(context), context: context)
        app.minimize()
        app.start(try routine(Seed.pullKey, in: context), context: context)
        let conflict = try #require(app.startConflict)
        #expect(conflict.discardsOpen)
        app.resolve(conflict, .finishAndStart)
        #expect(app.session?.routineKey == Seed.pullKey)
        // La de Empuje se borró; solo existe la nueva.
        #expect(try context.fetchCount(FetchDescriptor<Workout>()) == before + 1)
    }

    @Test("Cancelar no cambia nada; la misma rutina abre la abierta sin preguntar")
    func cancelAndSameRoutine() throws {
        let context = try makeContext()
        let app = AppModel(clock: TestClock(canvasToday))
        app.start(try pushRoutine(context), context: context)
        let push = try #require(app.session)
        app.minimize()
        app.start(try pushRoutine(context), context: context)
        #expect(app.startConflict == nil)
        #expect(app.session === push && app.isSessionPresented)
        app.minimize()
        app.start(try routine(Seed.pullKey, in: context), context: context)
        app.resolve(try #require(app.startConflict), .cancel)
        #expect(app.session === push && !app.isSessionPresented)
    }

    // MARK: Rutinas y entrenamientos vacíos

    @Test("Una rutina sin ejercicios no empieza: avisa y lleva al editor")
    func emptyRoutineGoesToTheEditor() throws {
        let context = try makeContext()
        let empty = Routine(key: "vacia", name: "Vacía", nameEN: "Empty", type: .full, estimatedMinutes: 30)
        context.insert(empty)
        let app = AppModel(clock: TestClock(canvasToday))
        let before = try context.fetchCount(FetchDescriptor<Workout>())
        app.start(empty, context: context)
        #expect(app.session == nil)
        let notice = try #require(app.emptyRoutine)
        #expect(notice.routineKey == "vacia")
        app.editEmptyRoutine(notice)
        #expect(app.emptyRoutine == nil)
        #expect(app.routineEditor == .edit("vacia"))
        #expect(try context.fetchCount(FetchDescriptor<Workout>()) == before)
    }

    @Test("Terminar sin ninguna serie descarta: no queda entrenamiento ni Fin")
    func finishingWithoutSetsDiscards() throws {
        let context = try makeContext()
        let app = AppModel(clock: TestClock(canvasToday))
        let before = try context.fetchCount(FetchDescriptor<Workout>())
        app.start(try pushRoutine(context), context: context)
        let model = try #require(app.session)
        #expect(!model.hasLoggedSets)
        model.finish()
        #expect(model.isDiscarded)
        #expect(!model.isFinished)
        app.settleSession(isActive: true)
        #expect(app.session == nil)
        #expect(try context.fetchCount(FetchDescriptor<Workout>()) == before)
    }

    // MARK: El Fin siempre aparece

    @Test("La última serie marcada fuera de la cubierta presenta el Fin al estar al frente")
    func finishedOutsideTheCoverShowsTheFin() throws {
        let context = try makeContext()
        let clock = TestClock(canvasToday)
        let app = AppModel(clock: clock)
        app.start(try pushRoutine(context), context: context)
        let model = try #require(app.session)
        logSets(model, count: 1, clock: clock)
        app.minimize()
        // Desde la mini barra o la Live Activity: se salta todo lo demás y la sesión termina.
        while model.current != nil { model.skipCurrent() }
        #expect(model.isFinished)
        app.settleSession(isActive: false)
        #expect(!app.isSessionPresented)
        app.settleSession(isActive: true)
        #expect(app.isSessionPresented && app.session === model)
    }

    // MARK: Medianoche

    @Test("Una sesión que cruza la medianoche se retoma al abrir la app")
    func sessionAcrossMidnightIsRestored() throws {
        let context = try makeContext()
        let calendar = WeekPlan.calendar
        let night = try #require(calendar.date(bySettingHour: 23, minute: 30, second: 0, of: canvasToday))
        let clock = TestClock(night)
        let model = SessionModel(routine: try pushRoutine(context), context: context, clock: clock)
        logSets(model, count: 4, clock: clock)
        // La app se cierra; se abre a las 00:10 del día siguiente.
        let app = AppModel(clock: FixedClock(now: night.addingTimeInterval(40 * 60)))
        app.restoreOpenSession(context: context)
        let restored = try #require(app.session)
        #expect(restored.routineKey == Seed.pushKey)
        #expect(restored.progress.done == 4)
        #expect(restored.session.startedAt == night)
        let overnight = restored.session.summary(effort: nil, health: nil, now: night.addingTimeInterval(40 * 60))
        #expect(calendar.isDate(overnight.startedAt, inSameDayAs: night))
        #expect(!calendar.isDate(overnight.endedAt, inSameDayAs: night))
        // La última serie fue hace menos de 2 horas, así que se abre la sesión directo con "Seguimos · …" (antes quedaba
        // solo la mini barra).
        #expect(app.isSessionPresented)
        #expect(restored.resumeLine != nil)
    }

    @Test("Las abiertas viejas se cierran guardando lo hecho; las vacías se borran")
    func staleOpenSessionsAreClosed() throws {
        let context = try makeContext()
        let twoDaysAgo = canvasToday.addingTimeInterval(-2 * 86_400)
        let clock = TestClock(twoDaysAgo)
        let old = SessionModel(routine: try pushRoutine(context), context: context, clock: clock)
        logSets(old, count: 3, clock: clock)
        let lastSet = try #require(old.session.logs.map(\.completedAt).max())
        let oldStart = old.session.startedAt
        let emptyClock = TestClock(twoDaysAgo.addingTimeInterval(3_600))
        let empty = SessionModel(routine: try routine(Seed.pullKey, in: context), context: context, clock: emptyClock)
        let emptyStart = empty.session.startedAt

        let app = AppModel(clock: FixedClock(now: canvasToday))
        app.restoreOpenSession(context: context)
        #expect(app.session == nil)
        #expect(try openWorkouts(context).isEmpty)
        let all = try context.fetch(FetchDescriptor<Workout>())
        let closed = try #require(all.first { $0.startedAt == oldStart })
        #expect(closed.endedAt == lastSet)
        #expect(closed.endedEarly)
        #expect(closed.session?.endedAt == lastSet)
        #expect(!all.contains { $0.startedAt == emptyStart && $0.routineKey == Seed.pullKey })
    }

    @Test func failedFinalSaveRestoresHistoryAndRecordings() throws {
        let context = try makeContext()
        let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString, directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let file = folder.appending(path: "a.cenitmotion.json")
        try Data([42]).write(to: file)
        let archive = MotionRecordingArchive(folder: folder)
        let before = try context.fetchCount(FetchDescriptor<Workout>())
        var attempted = false
        do {
            try DataReset.eraseAll(in: context, recordings: archive) { _ in
                attempted = true
                throw CocoaError(.fileWriteOutOfSpace)
            }
            Issue.record("Se esperaba un error al guardar")
        } catch {}
        #expect(attempted)
        #expect(try context.fetchCount(FetchDescriptor<Workout>()) == before)
        #expect(try Data(contentsOf: file) == Data([42]))
        #expect(!context.hasChanges)
    }

    @Test(arguments: [false, true])
    func reopeningUsesTheSavedCatalog(saved: Bool) throws {
        let context = try makeContext()
        let fm = FileManager.default
        let root = fm.temporaryDirectory.appending(path: UUID().uuidString, directoryHint: .isDirectory)
        defer { try? fm.removeItem(at: root) }
        let folder = root.appending(path: "original", directoryHint: .isDirectory)
        let snapshot = root.appending(path: "interrupcion", directoryHint: .isDirectory)
        try fm.createDirectory(at: folder, withIntermediateDirectories: true)
        try Data([42]).write(to: folder.appending(path: "a.cenitmotion.json"))
        let archive = MotionRecordingArchive(folder: folder)
        let suite = UUID().uuidString
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        defaults.set(true, forKey: "cenitDatosBorrados")
        do {
            try DataReset.eraseAll(in: context, defaults: defaults, recordings: archive) { database in
                if saved { try database.save() }
                // Estado en disco justo antes o después de guardar, sin ejecutar la limpieza.
                try fm.copyItem(at: folder, to: snapshot)
                if !saved { throw CocoaError(.fileWriteOutOfSpace) }
            }
        } catch let error as CocoaError where !saved && error.code == .fileWriteOutOfSpace {}
        let reopened = MotionRecordingArchive(folder: snapshot)
        let fresh = ModelContext(context.container)
        try DataReset.recoverRecordings(in: fresh, recordings: reopened)
        #expect(reopened.items().isEmpty == saved)
        let count = try fresh.fetchCount(FetchDescriptor<Workout>())
        #expect((count == 0) == saved)
    }

    @Test func failedEraseKeepsMinimizedSession() throws {
        let context = try makeContext()
        let app = AppModel(clock: TestClock(canvasToday))
        app.start(try pushRoutine(context), context: context)
        let model = try #require(app.session)
        model.primaryAction()
        app.minimize()
        let file = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        try Data().write(to: file)
        defer { try? FileManager.default.removeItem(at: file) }
        let archive = MotionRecordingArchive(folder: file)
        let before = try context.fetchCount(FetchDescriptor<Workout>())
        do {
            try app.eraseAllData(context: context, recordings: archive)
            Issue.record("Se esperaba un error de lectura")
        } catch {}
        #expect(app.session === model)
        #expect(!model.isDiscarded)
        #expect(model.session.logs.count == 1)
        #expect(try context.fetchCount(FetchDescriptor<Workout>()) == before)
    }

    // MARK: Borrar todos mis datos

    @Test("Borrar todo con una sesión abierta la descarta y vuelve a la bienvenida")
    func eraseWithOpenSession() throws {
        let context = try makeContext()
        let clock = TestClock(canvasToday)
        let app = AppModel(clock: clock)
        app.start(try pushRoutine(context), context: context)
        let model = try #require(app.session)
        let alerts = RecordingRestAlerts()
        model.restAlert = alerts
        logSets(model, count: 1, clock: clock)
        model.primaryAction()
        app.minimize()
        app.tab = .biblioteca
        let suite = "SessionSafetyTests.erase"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defaults.removePersistentDomain(forName: suite)

        try app.eraseAllData(context: context, defaults: defaults, recordings: emptyTestRecordings())

        #expect(model.isDiscarded)
        #expect(app.session == nil && !app.isSessionPresented)
        #expect(app.welcomeRequested)
        #expect(app.tab == .entrenar)
        #expect(alerts.cancelled >= 1)
        #expect(try context.fetchCount(FetchDescriptor<Workout>()) == 0)
        #expect(FirstRun.needsOnboarding(in: context))
        defaults.removePersistentDomain(forName: suite)
    }

    // MARK: Aviso del fin del descanso

    @Test("AD-A: con el aviso del descanso apagado en Ajustes no se programa; apagarlo a medio descanso lo quita")
    func restAlertCanBeOff() throws {
        let context = try makeContext()
        let model = SessionModel(routine: try pushRoutine(context), context: context, clock: TestClock(canvasToday))
        model.applyRest(.automatic, scope: .always)
        let alerts = RecordingRestAlerts()
        model.restAlert = alerts
        var isOn = false
        model.restAlertsOn = { isOn }
        model.primaryAction()
        #expect(model.rest != nil && alerts.scheduled.isEmpty)
        isOn = true
        model.syncRestAlert()
        #expect(alerts.scheduled.count == 1)
        let cancelled = alerts.cancelled
        isOn = false
        model.syncRestAlert()
        #expect(alerts.cancelled == cancelled + 1 && model.restAlertRequest == nil)
    }

    @Test("El descanso programa su aviso; +30 s lo mueve, pausar lo cancela y terminarlo lo quita")
    func restAlertFollowsTheRest() throws {
        let context = try makeContext()
        let clock = TestClock(canvasToday)
        let model = SessionModel(routine: try pushRoutine(context), context: context, clock: clock)
        model.applyRest(.automatic, scope: .always)
        let alerts = RecordingRestAlerts()
        model.restAlert = alerts

        model.primaryAction()
        let rest = try #require(model.rest)
        let first = try #require(alerts.scheduled.last)
        guard case .timer(let seconds, _) = rest.plan else { Issue.record("Se esperaba temporizador"); return }
        #expect(first.fireAt == rest.startedAt.addingTimeInterval(Double(seconds)))
        #expect(first.title == "Descanso terminado")
        let name = try #require(model.session.exercise(rest.then.ref.slot)?.name)
        #expect(first.body.contains(name))

        model.extendRest(by: 30)
        #expect(alerts.scheduled.last?.fireAt == first.fireAt.addingTimeInterval(30))

        let cancelledBefore = alerts.cancelled
        model.pause()
        #expect(alerts.cancelled == cancelledBefore + 1)
        clock.advance(20)
        model.resume()
        #expect(alerts.scheduled.last?.fireAt == first.fireAt.addingTimeInterval(50))

        model.endRest(ready: false)
        #expect(alerts.cancelled == cancelledBefore + 2)
        #expect(model.restAlertRequest == nil)
    }

    @Test("El descanso que termina a su hora no borra su aviso: suena a la vez en el iPhone y en el reloj")
    func restAlertSurvivesItsOwnEnd() throws {
        let context = try makeContext()
        let clock = TestClock(canvasToday)
        let model = SessionModel(routine: try pushRoutine(context), context: context, clock: clock)
        model.applyRest(.automatic, scope: .always)
        let alerts = RecordingRestAlerts()
        model.restAlert = alerts

        model.primaryAction()
        guard case .timer(let seconds, _) = try #require(model.rest).plan else { Issue.record("Se esperaba temporizador"); return }
        let cancelledBefore = alerts.cancelled
        clock.advance(Double(seconds))
        model.tick()
        #expect(!model.isResting)
        #expect(alerts.cancelled == cancelledBefore)
        #expect(model.restAlertRequest == nil)
    }

    @Test("−30 s quita sin bajar de «ya»: mueve el aviso y, si faltaba menos, termina el descanso (DS-B)")
    func restShortensWithoutGoingNegative() throws {
        let context = try makeContext()
        let clock = TestClock(canvasToday)
        let model = SessionModel(routine: try pushRoutine(context), context: context, clock: clock)
        model.applyRest(.automatic, scope: .always)
        let alerts = RecordingRestAlerts()
        model.restAlert = alerts

        model.primaryAction()
        let first = try #require(alerts.scheduled.last)
        #expect(model.canExtendRest && model.canShortenRest)
        model.extendRest(by: -SessionModel.restStep)
        #expect(alerts.scheduled.last?.fireAt == first.fireAt.addingTimeInterval(-30))

        // Faltan 10 s: quitar 30 cierra el descanso ahora (no queda en negativo ni espera al siguiente segundo).
        guard case .timer(let seconds, _) = try #require(model.rest).plan else { Issue.record("Se esperaba temporizador"); return }
        clock.advance(Double(seconds) - 10)
        model.tick()
        #expect(model.isResting)
        model.extendRest(by: -SessionModel.restStep)
        #expect(!model.isResting)
        #expect(!model.canShortenRest)
    }

    @Test("Por pulso, ±30 s mueven el mínimo; pasado el mínimo, −30 s se apaga (DF-A)")
    func heartRateRestShortensTheMinimum() throws {
        let context = try makeContext()
        let clock = TestClock(canvasToday)
        let model = SessionModel(routine: try pushRoutine(context), context: context, clock: clock)
        model.applyRest(.defaultRecovery, scope: .always)
        model.primaryAction()
        guard case .heartRate(_, let minimum, _, _, _) = try #require(model.rest).plan else {
            Issue.record("Se esperaba descanso por pulso"); return
        }
        model.extendRest(by: SessionModel.restStep)
        model.extendRest(by: -SessionModel.restStep)
        model.extendRest(by: -SessionModel.restStep)
        guard case .heartRate(_, let shorter, _, _, _) = try #require(model.rest).plan else { return }
        #expect(shorter == minimum - 30)
        clock.advance(Double(shorter) + 1)
        model.tick()
        if model.isResting { #expect(!model.canShortenRest) }
    }

    // MARK: Almacén versionado

    @Test("Un almacén sin versión (el de antes de versionar) abre y migra a V2 sin perder nada")
    func unversionedStoreOpensAsV1() throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: "cenit-migracion-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let url = folder.appending(path: "default.store")
        do {
            let legacy = try ModelContainer(for: Schema(CenitSchema.v1Models),
                                            configurations: ModelConfiguration(schema: Schema(CenitSchema.v1Models), url: url,
                                                                               cloudKitDatabase: .none))
            let context = ModelContext(legacy)
            context.insert(Workout(startedAt: canvasToday, routineName: "Empuje B", routineKey: Seed.pushKey, type: .empuje))
            try context.save()
        }
        let container = try CenitSchema.makeContainer(inMemory: false, iCloud: false, url: url)
        let workouts = try ModelContext(container).fetch(FetchDescriptor<Workout>())
        #expect(workouts.map(\.routineName) == ["Empuje B"])
        #expect(CenitSchemaV1.versionIdentifier == Schema.Version(1, 0, 0))
        #expect(CenitSchemaV2.versionIdentifier == Schema.Version(2, 0, 0))
        #expect(CenitSchemaV3.versionIdentifier == Schema.Version(3, 0, 0))
        #expect(CenitMigrationPlan.schemas.count == 3)
        #expect(Schema(versionedSchema: CenitSchemaV1.self).entities.count == CenitSchema.v1Models.count)
        #expect(Schema(versionedSchema: CenitSchemaV2.self).entities.count == CenitSchema.v2Models.count)
        #expect(Schema(versionedSchema: CenitSchemaV3.self).entities.count == CenitSchema.models.count)
    }

    @Test("La recuperación aparta los archivos del almacén sin borrarlos")
    func recoveryMovesTheStoreAside() throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: "cenit-recuperacion-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let store = folder.appending(path: "default.store")
        try Data("a".utf8).write(to: store)
        try Data("b".utf8).write(to: URL(fileURLWithPath: store.path + "-wal"))
        #expect(StoreRecovery.files(of: store).count == 2)
        let backup = try StoreRecovery.moveAside(store, now: canvasToday)
        #expect(StoreRecovery.files(of: store).isEmpty)
        #expect(FileManager.default.fileExists(atPath: backup.appending(path: "default.store").path))
        #expect(FileManager.default.fileExists(atPath: backup.appending(path: "default.store-wal").path))
    }

    @Test("Lo apartado se puede volver a abrir con sus fotos: SwiftData las guarda fuera del almacén")
    func recoveryKeepsThePhotos() throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: "cenit-fotos-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let store = folder.appending(path: "default.store")
        let photo = Data((0..<400_000).map { UInt8($0 % 251) })
        do {
            let context = ModelContext(try CenitSchema.makeContainer(inMemory: false, iCloud: false, url: store))
            let exercise = Exercise(key: "propio-foto", name: "Remo", nameEN: "", muscle: .back, load: .dumbbells)
            exercise.isCustom = true
            exercise.photoData = photo
            context.insert(exercise)
            try context.save()
        }
        #expect(StoreRecovery.photos(of: store) != nil, "La foto no salió del almacén: la prueba no comprobaría nada")
        let aside = try StoreRecovery.moveAside(store, now: canvasToday)
        #expect(StoreRecovery.photos(of: store) == nil)
        let context = ModelContext(try CenitSchema.makeContainer(inMemory: false, iCloud: false, url: aside.appending(path: "default.store")))
        #expect(try context.fetch(FetchDescriptor<Exercise>()).first?.photoData == photo)
    }

    @Test("Si apartar falla a la mitad, el almacén se queda completo donde estaba")
    func recoveryIsAllOrNothing() throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: "cenit-medias-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let store = folder.appending(path: "default.store")
        let wal = URL(fileURLWithPath: store.path + "-wal")
        try Data("a".utf8).write(to: store)
        try Data("b".utf8).write(to: wal)
        // La misma carpeta ya tiene un `-wal`: el almacén se mueve y el segundo archivo ya no cabe.
        let aside = try StoreRecovery.moveAside(store, now: canvasToday)
        try FileManager.default.removeItem(at: aside.appending(path: "default.store"))
        try Data("c".utf8).write(to: store)
        try Data("d".utf8).write(to: wal)
        #expect(throws: (any Error).self) { try StoreRecovery.moveAside(store, now: canvasToday) }
        #expect(try Data(contentsOf: store) == Data("c".utf8))
        #expect(try Data(contentsOf: wal) == Data("d".utf8))
        #expect(try Data(contentsOf: aside.appending(path: "default.store-wal")) == Data("b".utf8))
    }
}

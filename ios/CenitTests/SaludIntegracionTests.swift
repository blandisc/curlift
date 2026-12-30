import Testing
import Foundation
import SwiftData
import HealthKit
import CenitCore
import CenitMotion
@testable import Cenit

/// El peso anotado y las sesiones registradas a mano van a Salud, se corrigen y se borran allá; los entrenamientos de otras
/// apps se reconocen sin duplicar; con el reloj queda uno solo. Todo con el almacén falso (`FakeHealthStore`): en el
/// simulador Salud está vacío.
@MainActor
@Suite("Salud conectada (S1–S7)")
struct SaludIntegracionTests {
    private let day: TimeInterval = 86_400

    // MARK: Peso

    @Test("Tu peso va a Salud: una muestra por día; anotar otra vez la reemplaza y quitarla la borra")
    func weightOneSamplePerDay() async {
        let store = FakeHealthStore()
        #expect(BodyWeightHealth.syncIdentifier(for: canvasToday) == "cenit.peso.2026-10-22")
        #expect(await BodyWeightHealth.push(date: canvasToday, kilograms: 80.2, store: store))
        #expect(await BodyWeightHealth.push(date: canvasToday.addingTimeInterval(1_800), kilograms: 79.8, store: store))
        #expect(store.savedBodyMass.count == 1)
        #expect(store.bodyMassReplaced == 1)
        #expect(store.savedBodyMass["cenit.peso.2026-10-22"]?.kilograms == 79.8)
        #expect(await BodyWeightHealth.push(date: canvasToday.addingTimeInterval(-day), kilograms: 80.4, store: store))
        #expect(store.savedBodyMass.count == 2, "Otro día es otra muestra")
        #expect(await BodyWeightHealth.remove(date: canvasToday, store: store))
        #expect(store.savedBodyMass.keys.sorted() == ["cenit.peso.2026-10-21"])
    }

    @Test("Anotar, corregir y quitar en Cénit hace lo mismo en Salud")
    func weightLogFollowsInHealth() async throws {
        let context = try makeContext()
        let store = FakeHealthStore()
        let old = try #require(BodyWeightLog.record(81, now: canvasToday.addingTimeInterval(-3 * day), in: context, health: store))
        await eventually { store.savedBodyMass.count == 1 }
        BodyWeightLog.record(80, now: canvasToday, in: context, health: store)
        await eventually { store.savedBodyMass.count == 2 }
        BodyWeightLog.correct(old, to: 81.4, in: context, health: store)
        await eventually { store.savedBodyMass["cenit.peso.2026-10-19"]?.kilograms == 81.4 }
        #expect(store.savedBodyMass["cenit.peso.2026-10-19"]?.kilograms == 81.4)
        BodyWeightLog.delete(old, in: context, health: store)
        await eventually { store.savedBodyMass.count == 1 }
        #expect(store.savedBodyMass.keys.sorted() == ["cenit.peso.2026-10-22"])
        #expect(BodyWeightLog.entries(in: context).map(\.kilograms) == [80])
    }

    @Test("Si falla el almacén se conserva el peso, el perfil y lo ajeno sin escribir ni borrar en Salud")
    func failedWeightChangesStayLocal() async throws {
        let context = try makeContext()
        let health = FakeHealthStore()
        let disk = FailingSaveTarget()
        let entry = try #require(BodyWeightLog.record(80, now: canvasToday, in: context, health: nil))
        let profile = UserProfile.current(in: context)
        profile.name = "Ana"
        let previous = SaveProblems.current
        SaveProblems.current = SaveProblems()
        do {
            defer { SaveProblems.current = previous }
            #expect(BodyWeightLog.record(81, now: canvasToday.addingTimeInterval(day), in: context, health: health, target: disk) == nil)
            #expect(BodyWeightLog.entries(in: context) == [entry])
            #expect(BodyWeightLog.record(82, now: canvasToday.addingTimeInterval(60), in: context, health: health, target: disk) == nil)
            #expect(entry.date == canvasToday && entry.kilograms == 80)
            #expect(!BodyWeightLog.correct(entry, to: 83, in: context, health: health, target: disk))
            #expect(entry.kilograms == 80 && profile.bodyMassKilograms == 80)
            #expect(!BodyWeightLog.delete(entry, in: context, health: health, target: disk))
            #expect(BodyWeightLog.entries(in: context) == [entry])
            #expect(profile.name == "Ana")
            #expect(disk.attempts == 4 && !SaveProblems.current.canRetry)
            #expect(BodyWeightLog.correct(entry, to: 79, in: context, health: nil))
            #expect(entry.kilograms == 79 && profile.bodyMassKilograms == 79)
            #expect(SaveProblems.current.notice == nil)
        }
        try await Task.sleep(for: .milliseconds(100))
        #expect(health.bodyMassCalls == 0)
    }

    @Test("Sin permiso para el peso, se guarda solo en Cénit; los estados de la hoja")
    func weightWithoutPermission() async throws {
        let context = try makeContext()
        let store = FakeHealthStore()
        store.statuses[.bodyMass] = .denied
        BodyWeightLog.record(79.5, now: canvasToday, in: context, health: store)
        try? await Task.sleep(for: .milliseconds(50))
        #expect(store.savedBodyMass.isEmpty)
        #expect(BodyWeightLog.entries(in: context).count == 1)
        #expect(BodyWeightHealth.permission(store: store) == .denied)
        store.statuses[.bodyMass] = nil
        #expect(BodyWeightHealth.permission(store: store) == .asks)
        store.statuses[.bodyMass] = .authorized
        #expect(BodyWeightHealth.permission(store: store) == .saves)
        store.isAvailable = false
        #expect(BodyWeightHealth.permission(store: store) == .unavailable)
        #expect(BodyWeightHealth.permission(store: nil) == .saves, "Las demos se ven como el canvas")
        #expect(BodyWeightEditor.healthLine(.saves) == inRunLanguage("Se guarda en Curlift y en Apple Salud.", en: "Saved in Curlift and in Apple Health."))
        #expect(BodyWeightEditor.healthLine(.denied).hasPrefix(inRunLanguage("Se guarda solo en Curlift", en: "Saved only in Curlift")))
    }

    @Test("La muestra que Cénit escribió en Salud no cuenta dos veces en la curva")
    func ownSampleIsNotCountedTwice() {
        let health = [BodyMassReading(date: canvasToday.addingTimeInterval(-3 * day), kilograms: 81),
                      BodyMassReading(date: canvasToday.addingTimeInterval(-60), kilograms: 80, fromCenit: true)]
        let own = [BodyMassReading(date: canvasToday, kilograms: 80, isOwn: true)]
        let merged = BodyWeightLog.merged(health, own: own)
        #expect(merged.count == 2)
        #expect(merged.last?.isOwn == true)
    }

    @Test("Quien conectó antes: le falta solo el peso y dice «Faltan permisos»")
    func missingOnlyWeight() {
        let store = FakeHealthStore()
        #expect(HealthKitHealthSource(store: store).connection == .connected)
        store.statuses[.bodyMass] = .notDetermined
        #expect(HealthKitHealthSource(store: store).connection == .partial)
        #expect(HealthStatus(.partial).value == inRunLanguage("Faltan permisos", en: "Missing access"))
    }

    // MARK: Sesiones a mano

    private func logged(_ context: ModelContext, start: Date, minutes: Int = 50) -> Workout {
        PastSession.logForgotten(routine: nil, start: start, minutes: minutes, now: canvasToday, context: context)
    }

    @Test("Registrar una sesión la guarda en Salud con su inicio, su fin y las calorías estimadas; la hora nueva la reemplaza")
    func loggedSessionGoesToHealth() async throws {
        let context = try makeContext()
        UserProfile.current(in: context).bodyMassKilograms = 80
        let store = FakeHealthStore()
        let health = HealthKitHealthSource(store: store)
        let start = canvasToday.addingTimeInterval(-day)
        let workout = logged(context, start: start)
        let outcome = await PastSession.sendToHealth(workout, context: context, health: health)
        guard case .saved(let id) = outcome else { Issue.record("No se guardó: \(outcome)"); return }
        let draft = try #require(store.drafts.first)
        #expect(draft.start == start)
        #expect(draft.end == start.addingTimeInterval(50 * 60))
        let estimate = HealthMath.estimatedKilocalories(activeDuration: 50 * 60, bodyMassKilograms: 80)
        #expect(draft.activeKilocalories == estimate)
        #expect(workout.healthWorkoutID == id.uuidString)
        #expect(workout.activeKilocalories == estimate)
        // Mandarla otra vez no hace otra.
        #expect(await PastSession.sendToHealth(workout, context: context, health: health) == .notSaved)
        #expect(store.drafts.count == 1)

        // Editar la hora: el de Salud se reemplaza (misma identidad).
        let later = start.addingTimeInterval(3_600)
        let before = try #require(PastSession.setTime(of: workout, start: later, end: later.addingTimeInterval(40 * 60), context: context))
        await PastSession.updateHealthTime(of: workout, from: before, context: context, health: health)
        #expect(store.drafts.count == 1)
        #expect(store.drafts.first?.start == later)
        #expect(store.drafts.first?.end == later.addingTimeInterval(40 * 60))
        #expect(store.existing.count == 1)
        #expect(store.existing.first.map { $0.id.uuidString } == workout.healthWorkoutID)
    }

    @Test("Borrar la sesión borra su entrenamiento de Salud si es de Cénit; el del reloj no se toca")
    func deletingRemovesOnlyCenits() async throws {
        let context = try makeContext()
        let store = FakeHealthStore()
        let health = HealthKitHealthSource(store: store)
        let own = logged(context, start: canvasToday.addingTimeInterval(-2 * day))
        _ = await PastSession.sendToHealth(own, context: context, health: health)
        let ownID = try #require(own.healthWorkoutID.flatMap(UUID.init(uuidString:)))
        let ownPlan = await PastSession.removalPlan(of: own, health: health)
        PastSession.delete(own, context: context, plan: ownPlan, health: health, queue: HealthDeletionQueue(file: nil))
        await eventually { store.deleted == [ownID] }
        #expect(store.deleted == [ownID])
        #expect(store.existing.isEmpty)

        let watchID = UUID()
        let start = canvasToday.addingTimeInterval(-day)
        store.existing.append(HealthWorkoutInfo(id: watchID, start: start, end: start.addingTimeInterval(50 * 60), isCenit: false,
                                                activeKilocalories: 310))
        let associated = logged(context, start: start)
        #expect(await PastSession.sendToHealth(associated, context: context, health: health) == .associated(watchID),
                "Ya estaba en Salud (el reloj): se liga, no se guarda otro")
        #expect(store.drafts.count == 1)
        #expect(associated.activeKilocalories == 310)
        #expect(await health.removeWorkout(watchID, range: PastSession.healthRange(of: associated)) == false)
        PastSession.delete(associated, context: context, health: health)
        try? await Task.sleep(for: .milliseconds(50))
        #expect(store.deleted == [ownID])
        #expect(store.existing.map(\.id) == [watchID])
    }

    @Test func failedDeleteKeepsWorkoutHereAndInHealth() async throws {
        let context = try makeContext()
        let store = FakeHealthStore()
        let health = HealthKitHealthSource(store: store)
        let workout = logged(context, start: canvasToday.addingTimeInterval(-day))
        _ = await PastSession.sendToHealth(workout, context: context, health: health)
        let linked = try #require(workout.healthWorkoutID.flatMap(UUID.init(uuidString:)))
        let disk = FailingSaveTarget()
        let previous = SaveProblems.current
        SaveProblems.current = SaveProblems()
        do {
            defer { SaveProblems.current = previous }
            let queue = HealthDeletionQueue(file: nil)
            PastSession.delete(workout, context: context, plan: .removesFromHealth(linked), health: health, watch: nil, target: disk, queue: queue)
            await queue.retry(in: ModelContext(context.container), health: health)
            #expect(disk.attempts == 1 && SaveProblems.current.notice != nil)
            #expect(!context.hasChanges && !workout.isDeleted)
            #expect(try context.fetch(FetchDescriptor<Workout>()).contains(workout))
        }
        try await Task.sleep(for: .milliseconds(100))
        #expect(store.deleted.isEmpty && store.existing.map(\.id) == [linked])
    }

    @Test("Sin permiso de entrenamientos, la sesión registrada se queda solo en Cénit")
    func deniedLoggedSessionStays() async throws {
        let context = try makeContext()
        let store = FakeHealthStore.denied()
        let workout = logged(context, start: canvasToday.addingTimeInterval(-day))
        #expect(await PastSession.sendToHealth(workout, context: context, health: HealthKitHealthSource(store: store)) == .notSaved)
        #expect(workout.healthWorkoutID == nil)
        #expect(store.drafts.isEmpty)
        #expect(LogForgottenSheet.healthLine(.denied, matchesSuggestion: false).hasPrefix(inRunLanguage("Se guarda solo en Curlift", en: "Saved only in Curlift")))
    }

    @Test("Cambiar el esfuerzo de una sesión pasada lo liga a su entrenamiento de Salud")
    func pastEffortIsRelated() async throws {
        let context = try makeContext()
        let store = FakeHealthStore()
        let health = HealthKitHealthSource(store: store)
        let workout = logged(context, start: canvasToday.addingTimeInterval(-day))
        _ = await PastSession.sendToHealth(workout, context: context, health: health)
        workout.effort = .hard
        await PastSession.updateHealthEffort(of: workout, health: health)
        #expect(store.related.map(\.score) == [EffortLevel.hard.healthEffortScore])
        #expect(store.related.map(\.workout.uuidString) == [workout.healthWorkoutID ?? ""])
    }

    // MARK: Entrenamientos de otras apps

    private func foreign(_ start: Date, minutes: Double, strength: Bool = true, cenit: Bool = false, name: String = "Entrenamiento") -> HealthWorkoutInfo {
        HealthWorkoutInfo(id: UUID(), start: start, end: start.addingTimeInterval(minutes * 60), isCenit: cenit, activeKilocalories: nil,
                          sourceName: name, bundleIdentifier: "com.apple.workout", isStrength: strength, metadata: ["HKIndoorWorkout": "1"])
    }

    @Test("Se sugiere el entrenamiento de fuerza reciente de otra app que no tiene sesión en Cénit")
    func suggestsForeignStrengthWorkout() {
        let calendar = WeekPlan.calendar
        let yesterday = calendar.date(bySettingHour: 7, minute: 10, second: 0, of: canvasToday.addingTimeInterval(-day))!
        let wanted = foreign(yesterday, minutes: 52)
        let session = canvasToday.addingTimeInterval(-2 * day)
        let withSession = foreign(session.addingTimeInterval(120), minutes: 55)
        let walk = foreign(canvasToday.addingTimeInterval(-3 * 3_600), minutes: 40, strength: false)
        let mine = foreign(canvasToday.addingTimeInterval(-3 * 3_600), minutes: 40, cenit: true)
        let tiny = foreign(canvasToday.addingTimeInterval(-3_600), minutes: 3)
        let old = foreign(canvasToday.addingTimeInterval(-10 * day), minutes: 50)
        let linked = foreign(canvasToday.addingTimeInterval(-5 * day), minutes: 50)
        let all = [old, linked, withSession, wanted, walk, mine, tiny]
        let suggestion = HealthForeignWorkouts.suggestion(all, sessions: [DateInterval(start: session, duration: 3_600)],
                                                          linked: [linked.id], now: canvasToday)
        #expect(suggestion?.id == wanted.id)
        let title = LogForgottenSheet.suggestionTitle(wanted, now: canvasToday)
        #expect(title.hasPrefix(inRunLanguage("Encontramos un entrenamiento de fuerza de 52 min ayer a las ",
                                              en: "We found a 52-min strength workout yesterday at ")))
        #expect(LogForgottenSheet.useLine(wanted) == inRunLanguage("De Entrenamiento · Usar estos datos", en: "From Entrenamiento · Use this"))
        // Encimados con una sesión de Cénit (aunque sea poco): los ajenos, para el registro.
        let overlapping = HealthForeignWorkouts.overlapping(session, session.addingTimeInterval(3_600), in: all)
        #expect(overlapping.map(\.id) == [withSession.id])
    }

    @Test("De Salud solo vienen los de fuerza de otras apps")
    func foreignStrengthFromStore() async {
        let store = FakeHealthStore()
        let strength = foreign(canvasToday.addingTimeInterval(-day), minutes: 50)
        store.existing = [strength, foreign(canvasToday.addingTimeInterval(-day), minutes: 30, strength: false),
                          foreign(canvasToday.addingTimeInterval(-2 * day), minutes: 50, cenit: true)]
        let found = await HealthKitHealthSource(store: store).foreignStrengthWorkouts(from: canvasToday.addingTimeInterval(-7 * day),
                                                                                    to: canvasToday)
        #expect(found.map(\.id) == [strength.id])
    }

    // MARK: Con el reloj, uno solo

    private func finished(_ store: FakeHealthStore, watch: Bool) async throws -> (SessionModel, ModelContext) {
        let context = try makeContext()
        let clock = TestClock(canvasToday)
        let model = SessionModel(routine: try pushRoutine(context), context: context, clock: clock,
                                 heartRate: HealthKitHeartRateSource(store: store), health: HealthKitHealthSource(store: store))
        model.watchRecords = watch
        model.watchWaitAttempts = 3
        model.watchWaitInterval = .milliseconds(10)
        for _ in 0..<4 {
            clock.advance(90)
            if model.isResting { model.endRest(ready: false) } else { model.primaryAction() }
        }
        clock.advance(600)
        model.finish()
        await model.healthTask?.value
        return (model, context)
    }

    private func savedWorkout(_ context: ModelContext) throws -> Workout {
        try #require(try context.fetch(FetchDescriptor<Workout>(predicate: #Predicate { $0.endedAt != nil },
                                                               sortBy: [SortDescriptor(\.startedAt, order: .reverse)])).first)
    }

    @Test("Con el reloj midiendo, el iPhone no guarda otro: liga el del reloj al llegar, con el esfuerzo")
    func watchRecordsOnlyOne() async throws {
        let store = FakeHealthStore()
        let (model, context) = try await finished(store, watch: true)
        #expect(store.drafts.isEmpty, "Al terminar no se guarda el de Curlift")
        #expect(model.healthSaveOutcome == nil)
        let watchID = UUID()
        let range = model.healthRange
        store.existing.append(HealthWorkoutInfo(id: watchID, start: range.start, end: range.end.addingTimeInterval(60),
                                                isCenit: false, activeKilocalories: 280))
        model.setSessionEffort(.good)
        model.save()
        await model.healthTask?.value
        #expect(model.healthSaveOutcome == .associated(watchID))
        #expect(store.drafts.isEmpty)
        #expect(store.related.map(\.workout) == [watchID])
        #expect(try savedWorkout(context).healthWorkoutID == watchID.uuidString)
    }

    @Test("Si el del reloj no llega, queda pendiente y al abrir se guarda el de Cénit (una vez)")
    func watchNeverArrives() async throws {
        let store = FakeHealthStore()
        let (model, context) = try await finished(store, watch: true)
        model.save()
        await model.healthTask?.value
        #expect(store.drafts.isEmpty)
        let workout = try savedWorkout(context)
        #expect(workout.healthWorkoutID == nil)
        let linked = await HealthBackfill.run(context: context, health: HealthKitHealthSource(store: store),
                                              now: canvasToday.addingTimeInterval(3 * 3_600))
        #expect(linked == 1)
        #expect(store.drafts.count == 1)
    }

    @Test("Si el reloj nunca guarda: espera su plazo, luego guarda el de Cénit una vez y, si el del reloj llega tarde, sin duplicar")
    func watchNeverSavesFallsBackAfterGrace() async throws {
        let store = FakeHealthStore()
        let (model, context) = try await finished(store, watch: true)
        model.save()
        await model.healthTask?.value
        let workout = try savedWorkout(context)
        let end = try #require(workout.endedAt)
        let health = HealthKitHealthSource(store: store)
        // Al volver a la app enseguida: el reloj todavía puede mandar el suyo; no se guarda nada.
        await HealthBackfill.catchUp(context: context, health: health, now: end.addingTimeInterval(5 * 60))
        #expect(store.drafts.isEmpty)
        #expect(workout.healthWorkoutID == nil)
        // Pasado el plazo sin el del reloj: el de Cénit, una sola vez.
        let after = end.addingTimeInterval(HealthBackfill.watchGrace + 60)
        await HealthBackfill.catchUp(context: context, health: health, now: after)
        await HealthBackfill.catchUp(context: context, health: health, now: after.addingTimeInterval(60))
        #expect(store.drafts.count == 1)
        let own = try #require(workout.healthWorkoutID.flatMap(UUID.init(uuidString:)))
        // El del reloj llega tarde (sincronizó al día siguiente): se queda el del reloj y el de Cénit se quita.
        let watchID = UUID()
        let range = model.healthRange
        store.existing.append(HealthWorkoutInfo(id: watchID, start: range.start, end: range.end.addingTimeInterval(60),
                                                isCenit: false, activeKilocalories: 280))
        await HealthBackfill.catchUp(context: context, health: health, now: end.addingTimeInterval(86_400))
        #expect(store.deleted == [own])
        #expect(workout.healthWorkoutID == watchID.uuidString)
        #expect(store.existing.filter { $0.end > range.start && $0.start < range.end }.map(\.id) == [watchID],
                "Un solo entrenamiento en Salud")
    }

    @Test("Si el del reloj llegó después del de Cénit, al abrir se queda el del reloj")
    func reconcileKeepsTheWatch() async throws {
        let store = FakeHealthStore()
        let (model, context) = try await finished(store, watch: false)
        guard case .saved(let own) = model.healthSaveOutcome else { Issue.record("No se guardó"); return }
        let watchID = UUID()
        let range = model.healthRange
        store.existing.append(HealthWorkoutInfo(id: watchID, start: range.start, end: range.end, isCenit: false, activeKilocalories: 300))
        let health = HealthKitHealthSource(store: store)
        store.failsDeleting = true
        #expect(await HealthBackfill.reconcile(context: context, health: health, now: canvasToday.addingTimeInterval(3_600)) == 0)
        #expect(try savedWorkout(context).healthWorkoutID == own.uuidString)
        #expect(store.deleted.isEmpty)
        store.failsDeleting = false
        #expect(await HealthBackfill.reconcile(context: context, health: health, now: canvasToday.addingTimeInterval(3_600)) == 1)
        #expect(store.deleted == [own])
        #expect(try savedWorkout(context).healthWorkoutID == watchID.uuidString)
        #expect(await HealthBackfill.reconcile(context: context, health: health, now: canvasToday.addingTimeInterval(3_600)) == 0,
                "La segunda vez no hay nada que cambiar")
    }

    // MARK: Lo que se dice

    @Test("La lista de la bienvenida y de Ajustes dice lo que de verdad se pide")
    func permissionListIsHonest() {
        let share = Set(HealthKitAuthorizer.shareTypes.map(\.identifier))
        #expect(share == [HKObjectType.workoutType().identifier, HKQuantityTypeIdentifier.activeEnergyBurned.rawValue,
                          HKQuantityTypeIdentifier.workoutEffortScore.rawValue, HKQuantityTypeIdentifier.bodyMass.rawValue])
        let read = Set(HealthKitAuthorizer.readTypes.map(\.identifier))
        for id in [HKQuantityTypeIdentifier.heartRate, .bodyMass, .height, .bodyFatPercentage, .leanBodyMass, .bodyMassIndex] {
            #expect(read.contains(id.rawValue))
        }
        let byTitle = Dictionary(uniqueKeysWithValues: HealthPermissionList.items.map { (String(localized: $0.title), $0.access) })
        #expect(byTitle[inRunLanguage("Peso", en: "Weight")] == .readsAndSaves)
        #expect(byTitle[inRunLanguage("Entrenamientos", en: "Workouts")] == .readsAndSaves)
        #expect(byTitle[inRunLanguage("Pulso", en: "Heart rate")] == .reads)
        #expect(HealthServices.savesEffort, "Las demos dicen «Se guarda en Salud» como el canvas")
    }
}

/// El reloj de mentiras: anota lo que se le pide.
@MainActor
final class FakeWatchHealthChannel: WatchHealthChannel {
    var canAskWatch = true
    private(set) var sent: [WatchHealthRequest] = []
    func send(_ request: WatchHealthRequest) { sent.append(request) }
}

/// Borrar en Cénit borra en Salud; lo del reloj lo borra el reloj; lo de otra app nunca; y nada se queda a medias sin
/// decirlo.
extension SaludIntegracionTests {
    private func watchWorkout(_ store: FakeHealthStore, start: Date, minutes: Double = 50) -> HealthWorkoutInfo {
        let info = HealthWorkoutInfo(id: UUID(), start: start, end: start.addingTimeInterval(minutes * 60), isCenit: false,
                                     activeKilocalories: 310, bundleIdentifier: HealthWorkoutInfo.cenitWatchBundle)
        store.existing.append(info)
        return info
    }

    @Test("BS2: el del reloj de Cénit se le pide al reloj (el iPhone no puede: es otra fuente) y la hoja lo dice")
    func deletingAsksTheWatch() async throws {
        let context = try makeContext()
        let store = FakeHealthStore()
        let health = HealthKitHealthSource(store: store)
        let channel = FakeWatchHealthChannel()
        let requests = WatchHealthRequests(defaults: nil)
        let start = canvasToday.addingTimeInterval(-day)
        let info = watchWorkout(store, start: start)
        // Llegó del reloj sin iPhone: todavía sin ligar.
        let session = logged(context, start: start)
        #expect(session.healthWorkoutID == nil)
        #expect(await PastSession.removalPlan(of: session, health: health, watch: channel) == .nothing)
        session.healthWorkoutID = info.id.uuidString
        try context.save()
        let plan = await PastSession.removalPlan(of: session, health: health, watch: channel)
        #expect(plan == .removesFromHealth(info.id))
        #expect(PastSession.deleteMessage(plan)
            .contains(inRunLanguage("También se borra de Salud: pulso, calorías y minutos", en: "It's also deleted from Health: heart rate, calories and minutes")))
        #expect(PastSession.deleteConfirm(plan) == inRunLanguage("Borrar de los dos", en: "Delete from both"))
        channel.canAskWatch = false
        #expect(await PastSession.removalPlan(of: session, health: health, watch: channel) == .watchWorkoutStays)
        #expect(PastSession.deleteMessage(.watchWorkoutStays)
            .contains(inRunLanguage("El entrenamiento del reloj se queda en Salud; bórralo en la app Salud",
                                    en: "The watch workout stays in Health; delete it in the Health app")))
        channel.canAskWatch = true

        PastSession.delete(session, context: context, plan: plan, health: health, watch: channel, requests: requests,
                           queue: HealthDeletionQueue(file: nil))
        await eventually { !channel.sent.isEmpty }
        #expect(store.deleted.isEmpty, "HealthKit no deja al iPhone")
        let request = try #require(channel.sent.first)
        #expect(request.workoutUUID == info.id && request.action == .delete)
        #expect(requests.pending.count == 1)
        // El reloj lo borró: no queda nada pendiente ni aviso.
        requests.receive(WatchHealthResult(requestID: request.id, workoutUUID: info.id, outcome: .deleted), context: context)
        #expect(requests.pending.isEmpty && requests.notices.isEmpty)
    }

    @Test("BS2: si el reloj no pudo o no contesta en 3 días, el Historial lo dice; «Entendido» lo quita")
    func watchCouldNotDelete() throws {
        let requests = WatchHealthRequests(defaults: nil)
        let channel = FakeWatchHealthChannel()
        let start = canvasToday.addingTimeInterval(-day)
        let failed = WatchHealthRequest(workoutUUID: UUID(), start: start, end: start.addingTimeInterval(3_000), action: .delete)
        requests.ask(failed, via: channel, now: canvasToday)
        requests.receive(WatchHealthResult(requestID: failed.id, workoutUUID: failed.workoutUUID, outcome: .failed), context: nil)
        let notice = try #require(requests.notices.first)
        #expect(WatchHealthRequests.line(notice).hasPrefix(inRunLanguage("El entrenamiento del reloj del", en: "The watch workout from")))
        #expect(WatchHealthRequests.line(notice).hasSuffix(inRunLanguage("se quedó en Salud. Bórralo en la app Salud.",
                                                                      en: "stayed in Health. Delete it in the Health app.")))
        requests.dismiss(notice)
        #expect(requests.notices.isEmpty)

        let silent = WatchHealthRequest(workoutUUID: UUID(), start: start, end: start.addingTimeInterval(3_000),
                                        action: .retime(start: start, end: start.addingTimeInterval(1_800)))
        requests.ask(silent, via: channel, now: canvasToday)
        requests.expire(now: canvasToday.addingTimeInterval(2 * day))
        #expect(requests.notices.isEmpty, "Todavía se espera")
        requests.expire(now: canvasToday.addingTimeInterval(4 * day))
        #expect(requests.pending.isEmpty)
        #expect(requests.notices.map(\.kind) == [.notMoved])
        // Ya borrado en la app Salud: no hay nada que decir.
        let gone = WatchHealthRequest(workoutUUID: UUID(), start: start, end: start, action: .delete)
        requests.ask(gone, via: channel)
        requests.receive(WatchHealthResult(requestID: gone.id, workoutUUID: gone.workoutUUID, outcome: .notFound), context: nil)
        #expect(requests.notices.count == 1)
    }

    @Test("BS2: lo de otra app (el Entreno de Apple) nunca se toca ni se le pide al reloj")
    func otherAppNeverTouched() async throws {
        let context = try makeContext()
        let store = FakeHealthStore()
        let health = HealthKitHealthSource(store: store)
        let channel = FakeWatchHealthChannel()
        let start = canvasToday.addingTimeInterval(-day)
        store.existing.append(HealthWorkoutInfo(id: UUID(), start: start, end: start.addingTimeInterval(3_000), isCenit: false,
                                                activeKilocalories: 300, bundleIdentifier: "com.apple.workout"))
        let session = logged(context, start: start)
        _ = await PastSession.sendToHealth(session, context: context, health: health)
        #expect(await PastSession.removalPlan(of: session, health: health, watch: channel) == .otherAppStays)
        #expect(PastSession.deleteConfirm(.otherAppStays) == inRunLanguage("Borrar la sesión", en: "Delete session"))
        PastSession.delete(session, context: context, plan: .otherAppStays, health: health, watch: channel)
        #expect(store.deleted.isEmpty && channel.sent.isEmpty)
        #expect(store.existing.count == 1)
    }

    @Test("BS2: cambiar la hora de una sesión del reloj se le pide al reloj; su respuesta liga la sesión al nuevo")
    func retimeAsksTheWatch() async throws {
        let context = try makeContext()
        let store = FakeHealthStore()
        let health = HealthKitHealthSource(store: store)
        let channel = FakeWatchHealthChannel()
        let requests = WatchHealthRequests(defaults: nil)
        let start = canvasToday.addingTimeInterval(-day)
        let info = watchWorkout(store, start: start)
        let session = logged(context, start: start)
        let later = start.addingTimeInterval(3_600)
        let before = try #require(PastSession.setTime(of: session, start: later, end: later.addingTimeInterval(40 * 60), context: context))
        await PastSession.updateHealthTime(of: session, from: before, context: context, health: health, watch: channel, requests: requests)
        #expect(store.drafts.isEmpty, "El iPhone no guarda otro")
        let request = try #require(channel.sent.first)
        #expect(request.action == .retime(start: later, end: later.addingTimeInterval(40 * 60)))
        #expect(session.healthWorkoutID == info.id.uuidString)
        let moved = UUID()
        requests.receive(WatchHealthResult(requestID: request.id, workoutUUID: info.id, outcome: .retimed(moved)), context: context)
        #expect(session.healthWorkoutID == moved.uuidString)
        #expect(requests.notices.isEmpty)
    }
}

extension SaludIntegracionTests {
    @Test func unlinkedSessionCannotMoveAnotherSessionsWatchWorkout() async throws {
        let context = try makeContext(), store = FakeHealthStore(), channel = FakeWatchHealthChannel()
        let health = HealthKitHealthSource(store: store), start = canvasToday.addingTimeInterval(-day)
        let info = watchWorkout(store, start: start)
        let original = logged(context, start: start)
        original.healthWorkoutID = info.id.uuidString
        try context.save()
        let other = logged(context, start: start.addingTimeInterval(60))
        let later = start.addingTimeInterval(3600)
        let old = try #require(PastSession.setTime(of: other, start: later, end: later.addingTimeInterval(1800), context: context))
        await PastSession.updateHealthTime(of: other, from: old, context: context, health: health,
                                           watch: channel, requests: WatchHealthRequests(defaults: nil))
        #expect(channel.sent.isEmpty && other.healthWorkoutID == nil)
        #expect(original.healthWorkoutID == info.id.uuidString)
    }

    @Test(arguments: [false, true])
    func deletedWhileRegistering(duringSave: Bool) async throws {
        let context = try makeContext(), store = FakeHealthStore()
        let health = HealthKitHealthSource(store: store)
        let row = logged(context, start: canvasToday.addingTimeInterval(-day))
        let remove: @MainActor @Sendable () -> Void = {
            #expect(PastSession.delete(row, context: context, health: health, watch: nil))
        }
        if duringSave { store.duringSave = remove } else { store.duringReport = remove }
        defer { store.duringSave = nil; store.duringReport = nil }
        #expect(await PastSession.sendToHealth(row, context: context, health: health) == .notSaved)
        #expect(store.existing.isEmpty)
        #expect(store.drafts.count == (duringSave ? 1 : 0))
        #expect(store.deleted.count == store.drafts.count)
    }

    @Test func sharedWatchWorkoutIsNeverRemoved() async throws {
        let context = try makeContext(), store = FakeHealthStore(), channel = FakeWatchHealthChannel()
        let health = HealthKitHealthSource(store: store), start = canvasToday.addingTimeInterval(-day)
        let info = watchWorkout(store, start: start, minutes: 60)
        let original = logged(context, start: start, minutes: 60)
        await PastSession.sendToHealth(original, context: context, health: health)
        let plan = await PastSession.removalPlan(of: original, health: health, watch: channel)
        let copy = logged(context, start: start.addingTimeInterval(600), minutes: 60)
        await PastSession.sendToHealth(copy, context: context, health: health)
        let reopened = ModelContext(context.container)
        let rows = try reopened.fetch(FetchDescriptor<Workout>()).filter { $0.healthWorkoutID == info.id.uuidString }
        #expect(rows.count == 2)
        let duplicate = try #require(rows.first { $0.startedAt != start })
        #expect(await PastSession.removalPlan(of: duplicate, health: health, watch: channel) == .shared)
        // La otra referencia apareció después de abrir la confirmación.
        let first = try #require(rows.first { $0.startedAt == start })
        #expect(PastSession.delete(first, context: reopened, plan: plan, health: health, watch: channel))
        await HealthBackfill.catchUp(context: reopened, health: health, now: canvasToday)
        let reader = ModelContext(context.container)
        let remaining = try reader.fetch(FetchDescriptor<Workout>()).filter { $0.healthWorkoutID == info.id.uuidString }
        #expect(remaining.count == 1 && remaining.first?.startedAt == duplicate.startedAt)
        #expect(store.deleted.isEmpty && store.existing == [info] && channel.sent.isEmpty)
    }

    @Test func manualSessionsRetryIndependently() async throws {
        let context = try makeContext(), store = FakeHealthStore()
        let health = HealthKitHealthSource(store: store), start = canvasToday.addingTimeInterval(-day)
        var ids: Set<PersistentIdentifier> = []
        for minutes in [60, 30] {
            let row = logged(context, start: start, minutes: minutes)
            ids.insert(row.persistentModelID)
            await PastSession.sendToHealth(row, context: context, health: health)
            row.healthWorkoutID = nil // La app se cerró antes de guardar el enlace.
            try context.save()
        }
        let keys = Set(store.drafts.map(\.syncIdentifier))
        #expect(keys.count == 2 && store.replaced == 0)
        let retry = ModelContext(context.container)
        #expect(await HealthBackfill.run(context: retry, health: health, now: canvasToday) == 2)
        let reopened = ModelContext(context.container)
        let rows = try reopened.fetch(FetchDescriptor<Workout>()).filter { ids.contains($0.persistentModelID) }
        #expect(Set(rows.compactMap(\.healthWorkoutID)).count == 2)
        for row in rows {
            let match = try #require(store.existing.first { $0.id.uuidString == row.healthWorkoutID })
            #expect(match.end == row.endedAt)
        }
        #expect(Set(store.drafts.map(\.syncIdentifier)) == keys && store.replaced == 0)
        let moved = try #require(rows.first)
        let later = start.addingTimeInterval(7200)
        let old = try #require(PastSession.setTime(of: moved, start: later, end: later.addingTimeInterval(1800), context: reopened))
        await PastSession.updateHealthTime(of: moved, from: old, context: reopened, health: health, watch: nil)
        #expect(Set(store.drafts.map(\.syncIdentifier)) == keys && store.replaced == 1)
        let reader = ModelContext(context.container)
        let final = try #require(try reader.fetch(FetchDescriptor<Workout>()).first { $0.persistentModelID == moved.persistentModelID })
        #expect(store.existing.first { $0.start == later }?.id.uuidString == final.healthWorkoutID)
    }

    @Test func restoredManualSessionFindsItsOwnWorkout() async throws {
        let source = try makeFreshContext(), store = FakeHealthStore()
        let health = HealthKitHealthSource(store: store)
        let row = logged(source, start: canvasToday.addingTimeInterval(-day))
        let plan = PastSession.healthRange(of: row)
        let outcome = await health.save(plan, report: nil, effort: nil)
        guard case .saved(let id) = outcome else { Issue.record("Falló el alta"); return }
        // El respaldo todavía no tiene el enlace a Salud.
        let backup = try CenitBackup.read(try BackupExport.make(from: source, now: canvasToday).encoded())
        let restored = try makeFreshContext()
        try BackupRestore.apply(backup, to: restored)
        #expect(await HealthBackfill.run(context: restored, health: health, now: canvasToday) == 1)
        let saved = try #require(try restored.fetch(FetchDescriptor<Workout>()).first)
        #expect(saved.healthWorkoutID == id.uuidString && store.existing.count == 1)
        #expect(store.replaced == 0)
    }

    @Test func pendingDeleteCannotOutliveItsAuthorization() async throws {
        let context = try makeContext(), store = FakeHealthStore()
        let health = HealthKitHealthSource(store: store), start = canvasToday.addingTimeInterval(-day)
        let row = logged(context, start: start)
        await PastSession.sendToHealth(row, context: context, health: health)
        let id = try #require(store.existing.first?.id)
        let file = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: file) }
        // Cierre tras guardar el pendiente y antes del borrado local.
        let item = HealthDeletionQueue.Item(session: row.persistentModelID, id: id, start: start, end: try #require(row.endedAt))
        #expect(HealthDeletionQueue(file: file).enqueue(item))
        await HealthDeletionQueue(file: file).retry(in: ModelContext(context.container), health: health)
        #expect(store.deleted.isEmpty)
        // Otra sesión toma el enlace después del borrado local y antes del reintento.
        let plan = await PastSession.removalPlan(of: row, health: health, watch: nil)
        let queue = HealthDeletionQueue(file: file)
        store.isAvailable = false
        #expect(PastSession.delete(row, context: context, plan: plan, health: health, watch: nil, queue: queue))
        await eventually { queue.failed }
        let replacement = logged(context, start: start)
        replacement.healthWorkoutID = id.uuidString.lowercased()
        try context.save()
        store.isAvailable = true
        await HealthDeletionQueue(file: file).retry(in: ModelContext(context.container), health: health)
        #expect(store.deleted.isEmpty && store.existing.first?.id == id)
    }

    @Test func failedHealthDeleteSurvivesRestart() async throws {
        let context = try makeContext(), store = FakeHealthStore()
        let health = HealthKitHealthSource(store: store), start = canvasToday.addingTimeInterval(-day)
        let row = logged(context, start: start)
        await PastSession.sendToHealth(row, context: context, health: health)
        let id = try #require(store.existing.first?.id)
        let plan = await PastSession.removalPlan(of: row, health: health, watch: nil)
        store.failsDeleting = true
        let file = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: file) }
        let queue = HealthDeletionQueue(file: file)
        #expect(PastSession.delete(row, context: context, plan: plan, health: health, watch: nil, queue: queue))
        let reopened = ModelContext(context.container)
        #expect(try !reopened.fetch(FetchDescriptor<Workout>()).contains { $0.healthWorkoutID == id.uuidString })
        await eventually { queue.failed }
        #expect(store.deleted.isEmpty && queue.failed)
        store.failsDeleting = false
        let resumed = HealthDeletionQueue(file: file)
        await resumed.retry(in: reopened, health: health)
        await HealthDeletionQueue(file: file).retry(in: reopened, health: health)
        #expect(store.deleted == [id] && store.existing.isEmpty)
    }

    @Test func suggestedStrengthKeepsItsIdentity() async throws {
        let context = try makeContext(), store = FakeHealthStore(), health = HealthKitHealthSource(store: store)
        let start = canvasToday.addingTimeInterval(-4_000)
        let strength = HealthWorkoutInfo(id: UUID(), start: start, end: start.addingTimeInterval(3220), isCenit: false, activeKilocalories: 300)
        let cardio = HealthWorkoutInfo(id: UUID(), start: start, end: start.addingTimeInterval(3180), isCenit: false, activeKilocalories: 120, isStrength: false)
        store.existing = [cardio, strength]
        let chosen = try #require(HealthForeignWorkouts.suggestion(store.existing, sessions: [], linked: [], now: canvasToday))
        let selected = try #require(await PastSession.verifiedSuggestion(chosen, health: health))
        let row = PastSession.insertForgotten(routine: nil, start: start, minutes: LogForgottenSheet.suggestedMinutes(chosen),
                                              now: canvasToday, context: context, reviewed: [], suggestion: selected)
        try context.save()
        #expect(await PastSession.sendToHealth(row, context: context, health: health, suggestion: selected.id) == .associated(strength.id))
        let reopened = ModelContext(context.container)
        await HealthBackfill.catchUp(context: reopened, health: health, now: canvasToday)
        let reader = ModelContext(context.container)
        let saved = try #require(try reader.fetch(FetchDescriptor<Workout>()).first { $0.persistentModelID == row.persistentModelID })
        #expect(saved.healthWorkoutID == strength.id.uuidString && saved.activeKilocalories == 300)
        #expect(await health.report(for: PastSession.healthRange(of: saved)).watchWorkoutID == strength.id)
        #expect(store.drafts.isEmpty)
        store.existing = [cardio]
        #expect(await PastSession.verifiedSuggestion(chosen, health: health) == nil)
    }
}

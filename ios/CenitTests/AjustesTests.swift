import Testing
import Foundation
import SwiftData
import CenitCore
import CenitDesign
@testable import Cenit

/// Ajustes: lo que dice cada parte sale de lo guardado y de las reglas de verdad.
@MainActor
@Suite("Ajustes · Señálalo")
struct AjustesTests {
    @Test("Salud solo ofrece solicitar acceso cuando aún se puede pedir")
    func healthRequest() {
        #expect(HealthStatus.notConnected.canRequestAccess)
        #expect(HealthStatus.partial.canRequestAccess)
        #expect(!HealthStatus.denied.canRequestAccess)
        #expect(!HealthStatus.connected.canRequestAccess)
        #expect(!HealthStatus.unavailable.canRequestAccess)
        #expect(WatchCountingGroup.families(of: []).isEmpty)
    }

    @Test("Sin sesiones el CSV conserva la cabecera")
    func emptyCSV() {
        #expect(DataExport.csv([]) == DataExport.header + "\n")
    }

    // MARK: Descanso

    @Test("La próxima serie dice el descanso que le va a tocar")
    func sampleFollowsRestRules() {
        #expect(RestSample.of(.warmup(20, reps: 10)) == .warmup)
        #expect(RestSample.of(SetSpec(weight: 100, reps: 5)) == .heavy)
        #expect(RestSample.of(SetSpec(weight: 60, reps: 8)) == .work)
        #expect(RestSample.of(SetSpec(weight: 20, reps: 12)) == .long)
        // Los números del dibujo son los de la sesión.
        for spec in [SetSpec.warmup(20, reps: 10), SetSpec(weight: 100, reps: 5), SetSpec(weight: 60, reps: 8), SetSpec(weight: 20, reps: 12)] {
            let category = RestCategory.of(kind: spec.kind, reps: spec.reps, rpe: nil)
            #expect(RestSample.of(spec).seconds == RestDurations.standard.automaticSeconds(category, reps: spec.reps))
        }
        #expect(RestSample.long.matches(.heavy))
        #expect(!RestSample.long.matches(.work))
    }

    @Test("Quieto, cada manera dice lo suyo; corriendo, llega a cero o a su meta")
    func readings() {
        #expect(RestReading.still(.automatic, sample: .heavy).number == "3:00")
        #expect(RestReading.still(.automatic, sample: .heavy).progress == 1)
        #expect(RestReading.still(.fixed(seconds: 90), sample: .work).number == "1:30")
        #expect(RestReading.still(.defaultRecovery, sample: .work).number.contains("30"))
        #expect(RestReading.still(.defaultRecovery, sample: .work).number.hasPrefix("−"))
        #expect(RestReading.still(.heartRateBelow(bpm: 110), sample: .work).number == "110")
        #expect(RestReading.exampleGoal == 112)
        #expect(RestReading.at(120, of: 120, setting: .automatic, sample: .work).progress == 0)
        #expect(RestReading.at(120, of: 120, setting: .automatic, sample: .work).number == "0:00")
        #expect(RestReading.at(65, of: 90, setting: .manual, sample: .work).number == "1:05")
        // Al mínimo de 2:00 el pulso del ejemplo ya pasó su meta: la curva y la frase no se contradicen.
        #expect(RestDialGeometry.pulse(at: Double(RestReading.minimum)) <= Double(RestReading.exampleGoal) + 1)
    }

    @Test("La frase de Descanso dice las reglas que antes se callaban, con los números de verdad")
    func helpSaysTheRules() {
        let clock = SettingsText.clock
        let automatic = RestHelp.text(.automatic, hasPulse: true)
        #expect(automatic.contains(clock(RestDurations.longSetSeconds)) && automatic.contains(clock(RestDurations.longHeavySetSeconds)))
        #expect(automatic.contains(RestDurations.longSetReps.formatted()))
        let pulse = RestHelp.text(.defaultRecovery, hasPulse: true), times = RestDurations.standard
        for seconds in [times.minimumSeconds(.work), times.minimumSeconds(.warmup), times.maximumSeconds(.work), times.maximumSeconds(.heavy)] {
            #expect(pulse.contains(clock(seconds)))
        }
        #expect(times.minimumSeconds(.work) == times.minimumSeconds(.heavy))
        #expect(RestHelp.text(.defaultRecovery, hasPulse: false) != pulse)
    }

    @Test("Lo último que se toca gana, y al parar se queda en lo elegido")
    func exampleIsInterruptible() async throws {
        let example = RestExample(setting: .automatic, sample: .heavy)
        example.play()
        example.show(.warmup, reduceMotion: false)
        #expect(example.sample == .warmup && example.elapsed == nil)
        example.choose(.fixed(seconds: 90), reduceMotion: false)
        #expect(example.mode == .fixed)
        example.choose(.manual, reduceMotion: true)
        try await Task.sleep(for: .milliseconds(200))
        // Con Reducir movimiento no arranca nada solo.
        #expect(example.elapsed == nil && !example.isReady)
        #expect(example.reading == .still(.manual, sample: .heavy))
        example.choose(.defaultRecovery, reduceMotion: false)
        example.stop()
        try await Task.sleep(for: .milliseconds(800))
        #expect(example.elapsed == nil, "al salir de la pantalla no arranca lo que esperaba")
    }

    @Test("El ejemplo corre de verdad: avanza cuadro a cuadro y termina quieto")
    func examplePlays() async throws {
        let example = RestExample(setting: .fixed(seconds: 15), sample: .work)
        example.play()
        try await Task.sleep(for: .seconds(RestExample.leadIn + 0.5))
        let first = try #require(example.elapsed)
        try await Task.sleep(for: .milliseconds(300))
        let second = try #require(example.elapsed)
        #expect(first > 0 && second > first && second < 15)
        try await Task.sleep(for: .seconds(2.5))
        #expect(example.elapsed == nil && !example.isReady)
        #expect(example.reading == .still(.fixed(seconds: 15), sample: .work))
    }

    @Test("Repetirlo a media vuelta empieza de cero: la vuelta de antes ya no escribe")
    func examplePlaysAgain() async throws {
        let example = RestExample(setting: .fixed(seconds: 90), sample: .work)
        example.play()
        try await Task.sleep(for: .seconds(RestExample.leadIn + 0.8))
        #expect(try #require(example.elapsed) > 10)
        example.play()
        for _ in 0..<5 {
            try await Task.sleep(for: .milliseconds(40))
            #expect(example.elapsed == 0, "La vuelta de antes sigue corriendo")
        }
        example.stop()
        try await Task.sleep(for: .milliseconds(100))
        #expect(example.elapsed == nil)
    }

    @Test("Probar termina en Listo, avisa una vez y regresa")
    func testAlerts() async throws {
        let example = RestExample(setting: .fixed(seconds: 90), sample: .work)
        var ended = 0
        example.finish(shakes: true, reduceMotion: true) { ended += 1 }
        try await Task.sleep(for: .milliseconds(200))
        #expect(ended == 1 && example.isReady && example.shakes == 1)
        try await Task.sleep(for: .seconds(RestExample.finishPause + 0.3))
        #expect(!example.isReady && ended == 1)
    }

    // MARK: Al terminar

    @Test("Al terminar dice lo que de verdad pasa")
    func alerts() {
        func alerts(_ sound: Bool, _ vibration: Bool, _ locked: Bool, _ permission: AlertPermission, manual: Bool = false) -> RestEndAlerts {
            RestEndAlerts(sound: sound, vibration: vibration, locked: locked, permission: permission, isManual: manual)
        }
        #expect(!alerts(true, true, true, .allowed).needsPermission)
        #expect(alerts(true, true, true, .denied).needsPermission)
        #expect(!alerts(true, true, false, .denied).needsPermission)
        #expect(!alerts(true, true, true, .denied, manual: true).needsPermission)
        #expect(!alerts(false, false, true, .unknown).arrivesLocked)
        #expect(!alerts(false, false, true, .allowed, manual: true).arrivesLocked)
        #expect(alerts(false, false, true, .allowed).arrivesLocked)
        // Sin permiso no promete el aviso con el iPhone bloqueado.
        #expect(alerts(true, true, true, .denied).summary == alerts(true, true, false, .allowed).summary)
        #expect(alerts(false, false, true, .denied).short == alerts(false, false, false, .allowed).short)
        #expect(alerts(true, true, true, .allowed, manual: true).short == alerts(false, false, false, .allowed).short)
        for sound in [true, false] {
            for vibration in [true, false] {
                // Con sonido o vibración los interruptores ya lo dicen: la frase sale solo cuando el aviso es lo único que llega.
                #expect((alerts(sound, vibration, true, .allowed).summary != nil) == (!sound && !vibration))
                #expect(alerts(sound, vibration, false, .allowed).summary == nil)
                #expect(alerts(sound, vibration, true, .denied).summary == nil)
                #expect(alerts(sound, vibration, true, .allowed, manual: true).summary == nil)
            }
        }
    }

    // MARK: Tu próxima serie

    @Test("Tu próxima serie sigue la sesión abierta y desaparece sin entrenamiento")
    func liveSet() throws {
        #expect(NextSet.live(nil) == nil)
        let context = try makeContext()
        let model = SessionModel(routine: try pushRoutine(context), context: context, clock: TestClock(canvasToday))
        let current = try #require(NextSet.live(model))
        let ref = try #require(model.current)
        #expect(current.exercise == model.currentExercise?.name)
        #expect(current.weight == model.currentSpec?.weight)
        #expect(current.number == model.session.number(of: ref)?.number)
        #expect(current.total == model.session.number(of: ref)?.count)
        #expect(current.isWarmup == (model.currentSpec?.kind == .warmup))
        model.setWeight(65)
        model.setReps(10)
        let edited = try #require(NextSet.live(model))
        #expect(edited.weight == 65)
        #expect(edited.reps == 10)
        model.complete()
        let log = try #require(model.session.logs.last)
        #expect(log.performance.weight == edited.weight)
        #expect(log.performance.reps == edited.reps)
    }

    @Test func exampleOnlyLoadsOnDemandAndOncePerRevision() {
        var cache = NextSet.Cache()
        var reads = 0
        func load() -> NextSet { reads += 1; return .example }
        let key = NextSet.Key(day: canvasToday, revision: 1)
        _ = cache.value(for: nil, load: load)
        #expect(reads == 0)
        _ = cache.value(for: key, load: load)
        _ = cache.value(for: nil, load: load)
        _ = cache.value(for: key, load: load)
        #expect(reads == 1)
        _ = cache.value(for: .init(day: canvasToday, revision: 2), load: load)
        #expect(reads == 2)
    }

    @Test("La gráfica usa el plan y, sin rutinas, una serie de ejemplo")
    func nextSet() throws {
        let context = try makeContext()
        let next = NextSet.load(in: context, now: canvasToday)
        #expect(next.routine != nil)
        #expect(next.weight > 0 && next.number == 1 && next.total > 0)
        let empty = ModelContext(try CenitSchema.makeContainer(inMemory: true))
        #expect(NextSet.load(in: empty, now: canvasToday) == .example)
        #expect(NextSet.example.routine == nil)
    }

    // MARK: Por atender

    private func attention(health: HealthStatus = .connected, recovery: HealthRecoveryModel.Entry = .none,
                           phase: HealthRecoveryModel.Phase = .ready, workouts: Int = 50, daysAgo: Int? = 3, since: Int = 2,
                           planFailed: Bool = false, syncs: Bool = false) -> [SettingsAttention] {
        SettingsAttention.list(health: health, recovery: recovery, recoveryPhase: phase, workouts: workouts,
                               lastBackup: daysAgo.flatMap { Calendar.current.date(byAdding: .day, value: -$0, to: canvasToday) },
                               sinceBackup: since, planBackupFailed: planFailed, syncs: syncs, now: canvasToday)
    }

    @Test("Por atender solo dice lo que falta de verdad")
    func attentionList() {
        #expect(attention().isEmpty)
        #expect(attention(recovery: .missing(12)) == [.missingWorkouts(12)])
        #expect(attention(recovery: .missing(nil), phase: .unreadable) == [.healthUnreadable])
        #expect(attention(recovery: .missing(nil), phase: .blind) == [.healthBlind])
        #expect(attention(health: .partial) == [.healthPermissions])
        // Negado: primero el permiso; agregar entrenamientos todavía no se puede.
        #expect(attention(health: .denied, recovery: .missing(nil), phase: .unreadable) == [.healthDenied])
        #expect(attention(health: .notConnected) == [])
        #expect(attention(health: .notConnected, workouts: 0) == [.connectHealth])
        #expect(attention(daysAgo: 47, since: 21) == [.oldBackup(days: 47, workouts: 21)])
        #expect(attention(daysAgo: 47, since: 0).isEmpty, "un respaldo viejo con todo adentro no falta")
        #expect(attention(daysAgo: 29, since: 21).isEmpty)
        #expect(attention(workouts: 9, daysAgo: nil).isEmpty)
        #expect(attention(workouts: 10, daysAgo: nil) == [.noBackup(workouts: 10)])
        #expect(attention(workouts: 10, daysAgo: nil, syncs: true).isEmpty)
        #expect(attention(planFailed: true) == [.planBackupFailed])
        let everything = attention(health: .partial, recovery: .missing(3), daysAgo: 47, since: 21, planFailed: true)
        #expect(Set(everything.map(\.id)).count == everything.count)
        #expect(everything.allSatisfy { !$0.title.isEmpty && !$0.detail.isEmpty && !$0.action.isEmpty })
    }

    @Test("Un entrenamiento se dice en singular")
    func singular() {
        #expect(SettingsAttention.missingWorkouts(1).detail == inRunLanguage("1 entrenamiento", en: "1 workout"))
        #expect(SettingsAttention.oldBackup(days: 47, workouts: 1).detail == inRunLanguage("1 entrenamiento sin copia", en: "1 workout not backed up"))
    }

    // MARK: Ninguno se pierde

    /// Los ajustes que había antes del rediseño, y dónde se guardan o qué abren hoy. Si uno se va, esto falla.
    @Test("Ningún ajuste de antes se perdió")
    func nothingIsLost() throws {
        let folder = URL(filePath: #filePath).deletingLastPathComponent().deletingLastPathComponent().appending(path: "Cenit/Features/Ajustes")
        let source = try ["SettingsView", "SettingsControl", "SettingsStatus", "SettingsNextSet"]
            .map { try String(contentsOf: folder.appending(path: "\($0).swift"), encoding: .utf8) }.joined()
        for piece in ["massUnit = unit", "restSetting = setting", "suggestedWarmup = on", "\\.restEndSound", "\\.restEndVibration", "\\.keepScreenOn",
                      "RestAlerts.enabledKey", "reminderEnabled = on", "reminderMinutes = ", "\"Probar\"", "sheet = .health", "sheet = .watch", "sheet = .assistants",
                      "sheet = .backup", "sheet = .icloud", "sheet = .export", "account.push(.hiddenExercises)", "confirmsErase = true", "PrivacyPage.url",
                      "youtube.com/t/terms", "No es consejo médico"] {
            #expect(source.contains(piece), "falta \(piece)")
        }
    }
}

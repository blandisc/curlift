import Testing
import Foundation
import SwiftData
import CenitCore
import CenitDesign
@testable import Cenit

/// Un reloj que la prueba mueve a mano.
final class TestClock: SessionClock, @unchecked Sendable {
    var now: Date
    init(_ now: Date) { self.now = now }
    func advance(_ seconds: TimeInterval) { now.addTimeInterval(seconds) }
}

/// Jueves 22 de octubre de 2026 a las 9:41, como el diseño.
let canvasToday: Date = WeekPlan.calendar.date(from: DateComponents(year: 2026, month: 10, day: 22, hour: 9, minute: 41))!

@MainActor
func makeContext() throws -> ModelContext {
    let container = try CenitSchema.makeContainer(inMemory: true)
    let context = ModelContext(container)
    try Seed.run(in: context, now: canvasToday)
    return context
}

@MainActor
func pushRoutine(_ context: ModelContext) throws -> Routine {
    let key = Seed.pushKey
    return try #require(try context.fetch(FetchDescriptor<Routine>(predicate: #Predicate { $0.key == key })).first)
}

/// La vuelta en inglés dice en qué idioma espera la app (`scripts/pruebas-en-ingles.sh`). El pasaron 112 pruebas «en inglés»
/// que en realidad corrieron en español: el esquema trae el español fijo e ignora `-testLanguage`.
@Suite("Idioma de la corrida")
struct RunLanguageTests {
    @Test("La app está en el idioma que la corrida pidió")
    func appSpeaksTheRequestedLanguage() {
        let wanted = ProcessInfo.processInfo.environment["CENIT_IDIOMA"] ?? "es"
        #expect(Bundle.main.preferredLocalizations.first == wanted)
        #expect(String(localized: "Los cuenta") == (wanted == "en" ? "It counts these" : "Los cuenta"))
    }
}

/// El texto que toca según el idioma de la corrida. Los dos se escriben a mano: pedírselo al catálogo compararía la app
/// contra sí misma.
func inRunLanguage(_ spanish: String, en english: String) -> String {
    Bundle.main.preferredLocalizations.first == "en" ? english : spanish
}

@MainActor
@Suite("Datos sembrados")
struct SeedTests {
    @Test func seedIsIdempotent() throws {
        let context = try makeContext()
        try Seed.run(in: context, now: canvasToday)
        #expect(try context.fetchCount(FetchDescriptor<Routine>()) == 5)
        #expect(try context.fetchCount(FetchDescriptor<Exercise>()) == 33)
        let push = try pushRoutine(context)
        #expect(push.workingSetCount == 19)
        #expect(push.blockCount == 5)
        #expect(push.sortedItems.flatMap(\.specs).count == 21)
    }

    @Test func exercisesHaveBothLanguages() throws {
        let context = try makeContext()
        for exercise in try context.fetch(FetchDescriptor<Exercise>()) {
            #expect(!exercise.name.isEmpty)
            #expect(!exercise.nameEN.isEmpty, "Falta el nombre en inglés de \(exercise.key)")
            #expect(!exercise.equipmentEN.isEmpty || exercise.equipment.isEmpty)
        }
    }

    @Test("Las dominadas dicen su equipo, la barra fija; los fondos siguen con lastre")
    func pullUpEquipmentIsTheBar() throws {
        let context = try makeContext()
        let all = try context.fetch(FetchDescriptor<Exercise>())
        let pullUp = try #require(all.first { $0.key == "pull-up" })
        #expect(pullUp.equipment == "Barra fija" && pullUp.equipmentEN == "Pull-up bar")
        let dips = try #require(all.first { $0.key == "dips" })
        #expect(dips.equipment == "Con lastre" && dips.equipmentEN == "Weighted")
    }

    @Test func weekNumberAndDays() throws {
        let context = try makeContext()
        let data = HoyData(now: canvasToday, routines: try context.fetch(FetchDescriptor<Routine>()),
                           workouts: try context.fetch(FetchDescriptor<Workout>()))
        #expect(data.weekNumber == 6)
        #expect(data.days.map(\.kind) == [.done, .done, .done, .today, .rest, .planned, .rest])
        #expect(data.days[0].type == .pierna && data.days[1].type == .tiron && data.days[2].type == .full)
    }
}

@MainActor
@Suite("Progresión desde el historial")
struct PlannerTests {
    @Test func canvasTargets() throws {
        let context = try makeContext()
        let plan = Planner.plan(for: try pushRoutine(context), history: TrainingHistory(context: context, before: canvasToday), now: canvasToday)
        let incline = try #require(plan.info["incline-db-press"])
        #expect(incline.lastTime == SetPerformance(weight: 32, reps: 10))
        #expect(incline.proposal?.change == .increase)
        #expect(incline.proposal?.delta == 2)
        #expect(plan.info["bench-press"]?.proposal?.weight == 100)
        #expect(plan.info["lateral-raise"]?.proposal?.change == .hold)
        #expect(plan.info["face-pull"]?.proposal?.change == .hold)
        #expect(plan.info["dips"]?.proposal?.weight == 10)
        let bench = try #require(plan.exercises.first)
        #expect(bench.sets.map(\.weight) == [60, 80, 100, 100, 100, 100])
        let hint = String(SessionText.hint(incline).characters)
        #expect(hint.contains("2× 32 kg · 10 reps"))
    }
}

@MainActor
@Suite("La sesión del canvas de punta a punta")
struct SessionFlowTests {
    @Test func fullSession() throws {
        let context = try makeContext()
        let clock = TestClock(canvasToday)
        let model = SessionModel(routine: try pushRoutine(context), context: context, clock: clock)
        #expect(model.progress.total == 21)
        #expect(SessionText.primary(model: model) == String(localized: "Hecho el calentamiento"))

        // Calentamiento: descanso por pulso; termina cuando baja el pulso y pasa el mínimo.
        model.primaryAction()
        #expect(model.isResting)
        #expect(model.effortPrompt == nil)
        clock.advance(60); model.tick()
        #expect(model.isResting)
        clock.advance(60); model.tick()
        #expect(!model.isResting)
        #expect(model.readyCount == 1)

        // Segundo calentamiento y primera serie de trabajo: 100 × 6 es récord (antes 97.5 × 6).
        model.primaryAction(); model.endRest(ready: false)
        #expect(model.currentSpec?.kind == .normal)
        #expect(model.draftWeight == 100 && model.draftReps == 6)
        model.primaryAction()
        #expect(model.recordCount == 1)
        #expect(model.effortPrompt == SetRef(slot: "bench-press", index: 2))
        #expect(model.undo != nil)

        // Qué tan dura fue: se guarda como RPE.
        model.setEffort(.veryHard, for: SetRef(slot: "bench-press", index: 2))
        #expect(model.session.log(SetRef(slot: "bench-press", index: 2))?.rpe == 9)

        // Deshacer y volver a marcar.
        model.undoLast()
        #expect(model.progress.done == 2)
        #expect(!model.isResting)
        model.primaryAction()
        #expect(model.progress.done == 3)

        // Hasta la superserie: de laterales a face pull sin descanso.
        while model.currentExercise?.exerciseID != "lateral-raise" {
            if model.isResting { model.endRest(ready: false) } else { model.primaryAction() }
        }
        #expect(model.session.position?.isSuperset == true)
        if model.isResting { model.endRest(ready: false) }
        model.primaryAction()
        #expect(!model.isResting)
        #expect(model.noRestCount == 1)
        #expect(model.currentExercise?.exerciseID == "face-pull")
        #expect(SessionText.next(model.nextStep).contains("2:00"))

        // Terminar antes: lo pendiente queda como no hecho y el resumen se guarda.
        model.finish()
        let summary = try #require(model.summary)
        #expect(summary.endedEarly)
        #expect(summary.highlights.map(\.exerciseID) == ["bench-press", "incline-db-press"])
        #expect(summary.health?.activeKilocalories != nil)
        model.setSessionEffort(.hard)
        model.save()
        let saved = try #require(try context.fetch(FetchDescriptor<Workout>(predicate: #Predicate { $0.endedAt != nil },
                                                                                 sortBy: [SortDescriptor(\.startedAt, order: .reverse)])).first)
        #expect(saved.endedEarly)
        #expect(saved.effort == .hard)
        #expect(saved.sortedSets.count == model.session.logs.count)
        #expect(saved.sortedSets.first { $0.slot == "bench-press" && $0.setIndex == 2 }?.rpe == nil)
    }

    @Test func completeSessionSummary() throws {
        let context = try makeContext()
        let clock = TestClock(canvasToday)
        let model = SessionModel(routine: try pushRoutine(context), context: context, clock: clock)
        var guardCount = 0
        while !model.isFinished, guardCount < 100 {
            if model.isResting { model.endRest(ready: false) } else { model.primaryAction() }
            clock.advance(90)
            guardCount += 1
        }
        let summary = try #require(model.summary)
        #expect(!summary.endedEarly)
        #expect(summary.workingSetsDone == 19)
        #expect(summary.highlights.count == 2)
        #expect(summary.highlights.first?.previous == SetPerformance(weight: 97.5, reps: 6))
        // El drop del tríceps se registró con sus dos tramos.
        let drop = try #require(model.session.logs.first { $0.kind == .drop })
        #expect(drop.dropSegments == [SetPerformance(weight: 15, reps: 12)])
    }

    @Test func resumesOpenSession() throws {
        let context = try makeContext()
        let clock = TestClock(canvasToday)
        let first = SessionModel(routine: try pushRoutine(context), context: context, clock: clock)
        first.primaryAction(); first.endRest(ready: false)
        first.primaryAction(); first.endRest(ready: false)
        first.primaryAction()
        let open = try #require(try context.fetch(FetchDescriptor<Workout>(predicate: #Predicate { $0.endedAt == nil })).first)
        let resumed = try #require(SessionModel(resuming: open, context: context, clock: clock))
        #expect(resumed.progress.done == 3)
        #expect(resumed.current == SetRef(slot: "bench-press", index: 3))
        #expect(resumed.info(for: try #require(resumed.currentExercise))?.lastTime == SetPerformance(weight: 97.5, reps: 6))
    }

    @Test func editorsChangeTheDraft() throws {
        let context = try makeContext()
        let model = SessionModel(routine: try pushRoutine(context), context: context, clock: TestClock(canvasToday))
        model.toggle(.keypad)
        model.key(.digit(6), decimalSeparator: ".")
        model.key(.digit(2), decimalSeparator: ".")
        model.key(.decimal, decimalSeparator: ".")
        model.key(.digit(5), decimalSeparator: ".")
        #expect(model.draftWeight == 62.5)
        model.nudgeWeight(by: -2.5)
        #expect(model.draftWeight == 60)
        #expect(model.rulerValues(step: 2.5).count == 13)
        model.setReps(8)
        #expect(model.draftReps == 8)
        #expect(SessionText.primary(model: model) == String(localized: "Hecho el calentamiento"))
    }

    @Test func demoStatesBuild() throws {
        for demo in DemoScreen.allCases where demo != .galeria && demo != .liveDemo {
            let context = try makeContext()
            let app = AppModel(clock: FixedClock(now: canvasToday))
            demo.prepare(app: app, context: context, today: canvasToday)
            // Novedades sale sobre el Inicio, sin entrenamiento abierto (d5825fc4).
            if demo == .hoy || demo == .novedades { #expect(app.session == nil); continue }
            if demo.importStep != nil { #expect(app.session == nil); continue }
            // Antes de empezar y Primer día: sin sesión (ver `InicioTests`).
            if demo.isFirstRun { #expect(app.session == nil); continue }
            // Biblioteca y Ficha abren su pestaña, Tu progreso abre Entrenar con la ruta empujada; las fichas desde la
            // sesión traen la sesión del diseño (LibraryDemo).
            if demo.isLibrary || demo.isProgreso { continue }
            // Tú, Metas, Gimnasios y Ajustes: sin sesión, en la pestaña Tú (ver `TuTests`).
            if demo.isTu {
                #expect(app.session == nil)
                #expect(app.showsTu)
                continue
            }
            if demo.isProgram {
                // Programa, Explorar y Entrenar con programa: sin sesión, en la pila de Entrenar; el programa activo salvo en Explorar.
                #expect(app.session == nil)
                #expect(app.tab == .entrenar)
                #expect((ProgramStore.active(in: context) != nil) == (demo != .explorar))
                continue
            }
            if demo.isEntrenar {
                // Entrenar, Rutinas y programas, el detalle y el editor: sin sesión, en Entrenar; Esta semana con su métrica, en
                // Tu progreso (empujado en Entrenar).
                #expect(app.session == nil)
                #expect(app.tab == .entrenar)
                #expect(WeeklyGoals.current(in: context).metric == demo.metric)
                let data = TrainingWeekData(now: canvasToday, routines: try context.fetch(FetchDescriptor<Routine>()),
                                        workouts: try context.fetch(FetchDescriptor<Workout>()), goals: .init())
                // La constancia del diseño: la semana 10 vacía y, la semana pasada, Empuje B el domingo 18.
                #expect(data.consistency.columns[9].allSatisfy { $0.cell == .rest })
                #expect(data.consistency.columns[15][6].cell == .done(.empuje))
                #expect(data.progress(.minutes).done == 155)
                continue
            }
            let model = try #require(app.session, "La demo \(demo.rawValue) no armó la sesión")
            switch demo {
            case .fin: #expect(model.summary?.endedEarly == false)
            case .finAntes: #expect(model.summary?.workingSetsDone == 14)
            case .sesDescansoFC: #expect(model.restStatus?.targetHeartRate == 112)
            case .sesTipos: #expect(model.session.position?.blockCount == 7)
            case .sesSuperserie: #expect(model.currentExercise?.exerciseID == "face-pull")
            // La última es el drop de tríceps: va tramo por tramo (T3-B) y después del drop completo, terminas.
            case .sesUltima:
                #expect(SessionText.next(model.nextStep) == SessionText.next(.dropNoRest(weight: 15)))
                #expect(model.session.nextStepAfterSet == .finish)
            default: break
            }
        }
    }
}

@MainActor
@Suite("Localización")
struct LocalizationTests {
    /// Cada clave del catálogo tiene inglés (texto o plurales).
    @Test(arguments: ["Cenit/Resources/Localizable.xcstrings",
                      "Packages/CenitDesign/Sources/CenitDesign/Resources/Localizable.xcstrings"])
    func everyKeyHasEnglish(_ path: String) throws {
        let url = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().appending(path: path)
        let json = try #require(try JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? [String: Any])
        #expect(json["sourceLanguage"] as? String == "es")
        let strings = try #require(json["strings"] as? [String: [String: Any]])
        #expect(!strings.isEmpty)
        var missing: [String] = []
        for (key, entry) in strings {
            if entry["shouldTranslate"] as? Bool == false { continue }
            let en = (entry["localizations"] as? [String: Any])?["en"] as? [String: Any]
            let value = (en?["stringUnit"] as? [String: Any])?["value"] as? String
            if value?.isEmpty != false { missing.append(key) }
        }
        #expect(missing.isEmpty, "Sin inglés: \(missing.sorted())")
    }

    /// El contador compara con lo que anotas; no aprende. La hoja del reloj no promete otra cosa.
    @Test func watchSheetDoesNotPromiseLearning() throws {
        let app = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().appending(path: "Cenit")
        let source = try String(contentsOf: app.appending(path: "Features/Ajustes/SettingsSheets.swift"), encoding: .utf8)
        let start = try #require(source.range(of: "struct WatchSheet"))
        let end = try #require(source.range(of: "\n}\n", range: start.upperBound..<source.endIndex))
        let sheet = source[start.lowerBound..<end.lowerBound]
        #expect(!sheet.localizedCaseInsensitiveContains("aprend"))
        let english = try #require(Bundle.main.path(forResource: "en", ofType: "lproj").flatMap(Bundle.init(path:)))
        for key in ["Tu reloj marca la serie al soltar la pesa. Puede equivocarse: lo más seguro es marcarlas tú con «Hecha».",
                    "Guarda cómo se mueve tu muñeca en cada serie, con las reps que anotas. Sirve para revisar el conteo si la compartes."] {
            #expect(sheet.contains(key))
            let value = english.localizedString(forKey: key, value: key, table: nil)
            #expect(value != key && !value.localizedCaseInsensitiveContains("learn"))
        }
    }

    @Test func pluralsUseCatalogRules() throws {
        let locale = Locale(identifier: inRunLanguage("es_MX", en: "en_US"))
        #expect(String(localized: "Hecho · \(1) récords", locale: locale) == inRunLanguage("Hecho · 1 récord", en: "Done · 1 record"))
        #expect(String(localized: "Hecho · \(2) récords", locale: locale) == inRunLanguage("Hecho · 2 récords", en: "Done · 2 records"))
        #expect(String(localized: "¿Borrar \(1) grabaciones?", locale: locale) == inRunLanguage("¿Borrar 1 grabación?", en: "Delete 1 recording?"))
        #expect(String(localized: "¿Borrar \(36) grabaciones?", locale: locale)
            == inRunLanguage("¿Borrar 36 grabaciones?", en: "Delete 36 recordings?"))
    }

    @Test func dayInitialsFollowTheLanguage() {
        let calendar = WeekPlan.calendar
        let week = WeekPlan.week(containing: canvasToday)
        #expect(week.map { HoyData.dayInitial($0) }.joined() == inRunLanguage("LMXJVSD", en: "MTWTFSS"))
        #expect(calendar.component(.day, from: week[3]) == 22)
    }
}

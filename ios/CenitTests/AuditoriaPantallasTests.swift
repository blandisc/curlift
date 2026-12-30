import Testing
import Foundation
import SwiftData
import SwiftUI
import CenitCore
import CenitDesign
@testable import Cenit

/// La parte B de la auditoría (pantallas).
@MainActor
@Suite("Auditoría · pantallas")
struct AuditoriaPantallasTests {
    @Test func sessionTimeUsesAppClockAndKeepsDraftOnFailure() throws {
        let view = try source("Cenit/Features/Historial/PastSessionView.swift")
        #expect(view.contains("range: Date.distantPast...app.clock.now"))
        #expect(view.contains("range: shownStart...max(shownStart, app.clock.now)"))
        #expect(view.contains("min(moved.addingTimeInterval(duration), max(moved, app.clock.now))"))
        #expect(view.contains(".interactiveDismissDisabled(timeChanged)"))
        #expect(view.contains("guard let before else { return }\n        start = nil\n        end = nil"))
    }

    @Test func emptyWeightCannotReusePreviousValue() throws {
        let body = try source("Cenit/Features/Hoy/HoyBodyTile.swift")
        #expect(body.contains("TextField(value: $shown"))
        #expect(body.contains("let valid = value != nil"))
        #expect(body.contains(".disabled(!valid || pendingSave != nil)"))
        #expect(body.contains(".interactiveDismissDisabled(changed || pendingSave != nil)"))
        #expect(body.contains("if initialWeight == nil, let kilograms {"))
    }

    @Test func cancelledPanClosesWithoutRemoving() throws {
        let swipe = try source("Cenit/Features/Entrenar/SwipeToRemove.swift")
        #expect(swipe.contains("HorizontalPan(onChange: changed, onEnd: ended, onCancel: close)"))
        #expect(swipe.contains("case .cancelled, .failed:\n            if let onCancel { onCancel() } else"))
    }

    @Test func onlyCurrentPhotoCanFinishBeforeSave() throws {
        let form = try source("Cenit/Features/NuevoEjercicio/ExerciseFormView.swift")
        let read = try #require(form.range(of: "await item.loadTransferable"))
        let check = try #require(form.range(of: "guard !Task.isCancelled, item == photo else { return }"))
        let write = try #require(form.range(of: "draft.photoData = image"))
        #expect(read.upperBound < check.lowerBound && check.upperBound < write.lowerBound)
        #expect(form.contains("draft.photoData = nil; photo = nil"))
        #expect(form.contains("guard draft.canSave, !duplicate, photo == nil else { return }"))
    }

    @Test func longRecordGrowsAtLargeType() {
        func height(_ name: String) -> CGFloat {
            let record = HoyReachableRecord(exerciseID: "test", line: "\(name) 999 kg × 10", exerciseName: name)
            let view = RoutineRecordLine(record: record).dynamicTypeSize(.xxxLarge)
            return UIHostingController(rootView: view).sizeThatFits(in: CGSize(width: 334, height: 1000)).height
        }
        let short = height("Press")
        #expect(short > 0)
        #expect(height("Press militar alternado con mancuernas sentado en banco inclinado") > short)
    }

    private func routine(_ key: String, _ context: ModelContext) throws -> Routine {
        try #require(try context.fetch(FetchDescriptor<Routine>(predicate: #Predicate { $0.key == key })).first)
    }

    /// El texto de un archivo de la app, desde la carpeta `ios/`.
    private func source(_ path: String) throws -> String {
        let url = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().appending(path: path)
        return try String(contentsOf: url, encoding: .utf8)
    }

    // MARK: -

    @Test("PE-A: cada ejercicio del Detalle dice en un renglón cuántas series tocan")
    func detailSaysTheSets() throws {
        let context = try makeContext()
        let push = try routine(Seed.pushKey, context)
        let data = RoutineDetailData(routine: push, routines: [push], workouts: [], now: canvasToday)
        let rows = data.rows
        #expect(!rows.isEmpty)
        for row in rows {
            #expect(row.detail.hasPrefix("\(row.sets) ×"), "Sin sus series en \(row.name)")
        }
        #expect(RoutineDetailData.dotKind(.drop) == .drop)
        #expect(RoutineDetailData.dotKind(.amrap) == .failure)
    }

    @Test("H5: el Detalle, la ficha y su historial ya no pintan puntos llenos a mano")
    func noHandMadeDots() throws {
        let detail = try source("Cenit/Features/Entrenar/RoutineDetailView.swift")
        #expect(!detail.contains("dotGap"))
        let ficha = try source("Cenit/Features/Ficha/FichaView.swift")
        #expect(!ficha.contains("historyDot"))
        // La ficha compacta ya usa el resumen de series y el recuento si faltan series.
        #expect(ficha.contains("Text(row.summary)"))
        #expect(ficha.contains("if row.pending > 0"))
        #expect(ficha.contains("row.done + row.pending"))
    }

    // MARK: -

    @Test("H6: borrar y descartar usan la hoja de Cénit, no el diálogo del sistema", arguments: [
        "Cenit/Features/Entrenar/RoutineEditorView.swift",
        "Cenit/Features/Entrenar/RoutineDetailView.swift",
        "Cenit/Features/Entrenar/RoutinesView.swift",
        "Cenit/Features/NuevoEjercicio/ExerciseFormView.swift",
        "Cenit/Features/Programa/ProgramView.swift",
        "Cenit/Features/Tu/GymView.swift",
        "Cenit/Features/Ajustes/SettingsView.swift",
        "Cenit/Features/Asistente/AssistantView.swift",
    ])
    func confirmationsUseCenitSheet(_ path: String) throws {
        let text = try source(path)
        #expect(!text.contains(".confirmationDialog("), "\(path) todavía usa confirmationDialog")
        #expect(text.contains(".cenitConfirm("))
    }

    @Test("H6: borrar una rutina ofrece \"Conservar la rutina\" (con su inglés)")
    func keepRoutineCopy() throws {
        let editor = try source("Cenit/Features/Entrenar/RoutineEditorView.swift")
        #expect(editor.contains("cancel: Text(\"Conservar la rutina\")"))
        #expect(editor.contains("cancel: Text(\"Seguir editando\")"))
        #expect(String(localized: "Conservar la rutina", locale: Locale(identifier: "es_MX")) == "Conservar la rutina")
    }

    // MARK: -

    @Test("U5: una sola fuente para el récord posible: Entrenar lo toma de HoyReachableRecord y el Detalle usa su frase")
    func reachableRecordPhrase() throws {
        #expect(HoyReachableRecord.phrase("Press banca 100 kg · 6 reps") == "Récord posible · Press banca 100 kg · 6 reps")
        let hero = try source("Cenit/Features/Hoy/InicioArriba.swift")
        let detail = try source("Cenit/Features/Entrenar/RoutineDetailView.swift")
        #expect(hero.contains("WrappedRecordText(record: reachable)"))
        #expect(detail.contains("WrappedRecordText(record: record)"))
        #expect(!hero.contains("Hoy puedes romper tu récord"))
        #expect(hero.contains("HoyReachableRecord.phrase(reachable.line)"))
        #expect(!hero.contains("Récord posible ·"), "La frase con el punto medio vive solo en HoyReachableRecord.phrase")
        #expect(detail.contains("HoyReachableRecord.phrase("))
        #expect(!detail.contains("\"Récord posible ·"))
    }

    @Test("Los datos que cambian de línea usan el mismo tratamiento de unidades y separadores")
    func sharedTrainingSummaries() throws {
        for (screen, expression) in [
            ("Entrenar/RoutinesView", "data.schedule("),
            ("Entrenar/RoutineEditorView", "RoutineDraft.planLine("),
            ("Entrenar/RoutineDetailView", "row.detail"),
            ("Importar/ImportReviewView", "ImportText.planLine("),
            ("Importar/ImportFlowView", "ImportText.fileSummary("),
            ("Tu/GymView", "String(localized: \"En "),
            ("Ficha/FichaView", "\"\\(String(localized: \"\\(row.sets) series")
        ] {
            let code = try source("Cenit/Features/\(screen).swift")
            #expect(code.contains("TrainingSummaryText(" + expression), "\(screen)")
        }
    }

    @Test("Todos tus récords cierra la hoja de Tus marcas antes de empujar su pantalla")
    func allRecordsClosesTheSheetFirst() throws {
        #expect(try source("Cenit/Features/Hoy/InicioContenido.swift").contains("stage.finish { stage.actions.push(.records(.threeMonths)) }"))
    }

    // MARK: -

    @Test("U7: la sesión abierta va en el accesorio del dock (iOS 26.1 o más)")
    func sessionInTabAccessory() throws {
        #expect(SessionAccessorySupport.isAvailable)
        let app = try source("Cenit/App/RootView.swift") // la raíz se mudó de CenitApp a RootView
        #expect(app.contains("tabViewBottomAccessory(isEnabled:"))
    }

    @Test("MB-A: la sesión minimizada es una sola barra (MiniBar) en el dock, sobre las pestañas y en la rutina del día")
    func oneMinimizedSessionBar() throws {
        let app = try source("Cenit/App/RootView.swift") // la raíz se mudó de CenitApp a RootView
        let detail = try source("Cenit/Features/Entrenar/RoutineDetailView.swift")
        // El dock no se encoge al bajar: la barra se ve siempre completa.
        #expect(!app.contains("tabBarMinimizeBehavior"))
        #expect(!app.contains("tabViewBottomAccessoryPlacement"))
        // Los tres lugares usan SessionBar, que es la única que arma MiniBar.
        #expect(app.contains("SessionBar(model: session, background: .system)"))
        #expect(app.contains("SessionBar(model: session) { app.presentSession() }"))
        #expect(detail.contains("SessionBar(model: session)"))
        #expect(!detail.contains("\"Seguir entrenando\""))
        #expect(app.components(separatedBy: "MiniBar(").count == 2, "Solo SessionBar arma la mini barra")
    }

    // MARK: -

    @Test("H20: las casillas de los días miden 18 × 24 (antes 14 × 18)")
    func dayBoxesAreBigger() {
        #expect(CenitWeekBoxes.size.width >= 18)
        #expect(CenitWeekBoxes.size.height >= 24)
    }

    // MARK: -

    @Test("M5: la sesión se abre con zoom desde la tarjeta de hoy y Empezar vibra")
    func sessionZoomFromToday() throws {
        let app = try source("Cenit/App/RootView.swift") // la raíz se mudó de CenitApp a RootView
        #expect(app.contains(".navigationTransition(.zoom(sourceID: SessionZoom.sourceID, in: sessionZoom))"))
        let hero = try source("Cenit/Features/Hoy/InicioArriba.swift")
        #expect(hero.contains("zooms: week.isToday"))
        #expect(try source("Cenit/Features/Hoy/InicioMazo.swift").contains(".sessionZoomSource("))
        #expect(hero.contains(".sensoryFeedback(.impact(weight: .medium), trigger: starts)"))
    }

    // MARK: -

    @Test("X4: unir en superserie con el botón entre dos ejercicios une el de arriba con el de abajo")
    func joinButtonJoinsNeighbours() throws {
        let context = try makeContext()
        var draft = RoutineDraft(routine: try routine(Seed.pushKey, context))
        let first = try #require(draft.items.first)
        #expect(first.supersetGroup == nil)
        draft.joinWithNext(first.id)
        #expect(draft.items[0].supersetGroup != nil)
        #expect(draft.items[0].supersetGroup == draft.items[1].supersetGroup)
        draft.remove(draft.items[1].id)
        #expect(draft.items[0].supersetGroup == nil, "Al quitar uno, el otro deja de ser superserie")
    }

    @Test("X4: sin párrafo de gestos; el tipo de serie lleva su flecha y la fila se quita deslizando")
    func editorWithoutSecrets() throws {
        let editor = try source("Cenit/Features/Entrenar/RoutineEditorView.swift")
        #expect(!editor.contains("Mantén presionado un ejercicio"))
        #expect(editor.contains("Unir en superserie"))
        #expect(editor.contains(".cenitSwipeToRemove"))
    }
}

extension AuditoriaPantallasTests {
    @Test("S07 · S19: corregir el lado invierte el aviso y borrar la serie restaura el pendiente")
    func pendingSideFollowsEdits() throws {
        let context = try makeContext()
        let model = SessionModel(routine: try pushRoutine(context), context: context, clock: TestClock(canvasToday))
        model.setSuggestedWarmup(false)
        let ref = try #require(model.current)
        model.setKind(.unilateral, for: ref)
        let initial = model.pendingWorkCount
        model.setSide(.right)
        model.primaryAction()
        let log = try #require(model.session.log(ref))
        #expect(model.pendingSide(in: ref.slot) == .left)
        #expect(model.pendingWorkCount == initial - 1)
        model.editDoneSet(ref, DoneSetChange(weight: log.performance.weight, reps: log.performance.reps,
                                             effort: nil, seconds: nil, side: .left))
        #expect(model.pendingSide(in: ref.slot) == .right)
        #expect(model.pendingWorkCount == initial - 1)
        model.deleteDoneSet(ref)
        #expect(model.pendingSide(in: ref.slot) == nil)
        #expect(model.pendingWorkCount == initial)
    }

    @Test("S13 · S16: ir a otro ejercicio y guardar una nota conserva la propuesta y el trabajo pendiente")
    func proposalSurvivesSwitchAndNote() throws {
        let context = try makeContext()
        let model = SessionModel(routine: try pushRoutine(context), context: context, clock: TestClock(canvasToday))
        let first = try #require(model.current)
        let slot = "incline-db-press"
        let initial = model.pendingWorkCount
        let before = try #require(model.progressionInsight(for: slot))
        model.doNow(slot, undoable: true)
        #expect(model.current?.slot == slot)
        model.saveNote(slot: slot, pinned: "Banco a 30 grados", today: nil, free: "Sin molestias")
        model.doNow(first.slot)
        #expect(model.current == first)
        #expect(model.pendingWorkCount == initial)
        #expect(model.todayNote(slot: slot) == "Sin molestias")
        #expect(model.todayNote(slot: first.slot) == nil)
        let after = try #require(model.progressionInsight(for: slot))
        #expect(after.proposal.weight == 34)
        #expect(after.proposal.delta == before.proposal.delta)
        #expect(model.insights.progressionTemplate(after).text == model.insights.progressionTemplate(before).text)
    }

    @Test("S17: la creación rápida por tiempo en una libre conserva la medición y actualiza el catálogo")
    func quickTimedExerciseInFreeSession() throws {
        let context = try makeContext()
        let model = SessionModel(freeWith: context, clock: TestClock(canvasToday), heartRate: SimulatedHeartRate(), health: SimulatedHealth())
        var draft = AddExerciseSheet.draft(name: "Plancha lateral elevada", muscle: .back, equipment: .bodyweight)
        draft.measure = .time
        let slot = try #require(model.createExercise(draft))
        let added = try #require(model.session.exercise(slot))
        #expect(added.sets.count == 3)
        #expect(added.sets.allSatisfy { $0.kind.isTimed })
        #expect(model.pendingWorkCount == 3)
        #expect(model.catalog().filter { $0.key == added.exerciseID }.count == 1)
        #expect(model.progressionInsight(for: slot) == nil)
    }

    @Test("F06: al cruzar medianoche, el conflicto conserva la hora original y la única serie hecha")
    func conflictAfterMidnight() throws {
        let context = try makeContext()
        let start = WeekPlan.calendar.startOfDay(for: canvasToday).addingTimeInterval(-60)
        let clock = TestClock(start)
        let app = AppModel(clock: clock)
        app.start(try pushRoutine(context), context: context)
        let original = try #require(app.session)
        original.primaryAction()
        app.minimize()
        clock.advance(120)
        app.start(try routine(Seed.pullKey, context), context: context)
        let conflict = try #require(app.startConflict)
        #expect(conflict.openDetail.contains(start.formatted(date: .abbreviated, time: .shortened)))
        #expect(conflict.openDetail.contains(String(localized: "Una serie registrada")))
        app.resolve(conflict, .continueOpen)
        #expect(app.session === original)
        #expect(original.session.logs.count == 1)
    }

    @Test("F03 · F04: la nota privada nunca sale al compartir y el esfuerzo global no modifica las series")
    func privateNoteAndSessionEffort() throws {
        let context = try makeContext()
        let model = SessionModel(routine: try pushRoutine(context), context: context, clock: TestClock(canvasToday),
                                 heartRate: SimulatedHeartRate(), health: SimulatedHealth())
        model.setSuggestedWarmup(false)
        model.primaryAction()
        model.finish()
        let before = try #require(model.summary)
        let ratings = model.session.logs.map(\.rpe)
        model.setNote("Nota privada de entrenamiento")
        #expect(model.effort == before.effort)
        model.setSessionEffort(.veryHard)
        model.save()
        let after = try #require(model.summary)
        #expect(after.effort == .veryHard)
        #expect(model.session.logs.map(\.rpe) == ratings)
        let workout = try #require(try context.fetch(FetchDescriptor<Workout>()).first { $0.startedAt == canvasToday })
        #expect(workout.effort == .veryHard)
        #expect(workout.notes == "Nota privada de entrenamiento")
        let text = WorkoutMessage(after, comparison: "Buen trabajo", pairIDs: model.pairIDs).text
        #expect(text.hasSuffix("\nBuen trabajo\n\nHecho con Curlift"))
        #expect(!text.contains("Nota privada"))
    }

    @Test("F05 · P08 · P10: repetir usa la carga corregida del par y rechaza una segunda edición tras borrar")
    func repeatCorrectedPair() throws {
        let context = try makeContext()
        let workout = PastSession.logForgotten(routine: nil, start: canvasToday.addingTimeInterval(-3600),
                                              minutes: 30, now: canvasToday, context: context)
        let key = "incline-db-press"
        let ref = try #require(PastSession.addExercise(key: key, to: workout, context: context))
        let change = DoneSetChange(weight: 26, reps: 7, effort: nil, seconds: nil)
        let saved = PastSession.editSet(ref, of: workout, change, context: context)
        #expect(saved)
        #expect(PastSession.pairIDs(of: workout) == [key])
        let summary = PastSession.summary(of: workout, all: [workout], routines: [])
        let exercise = try #require(summary.exercises.first)
        #expect(FinText.best(exercise, bodyweight: false, pair: true) ==
                SessionText.load(weight: 26, reps: 7, pair: true, bodyweight: false))
        let repeated = SessionModel(repeating: workout, context: context, clock: TestClock(canvasToday))
        let spec = try #require(repeated.session.exercises.first?.sets.first)
        #expect(spec.weight == 26 && spec.reps == 7)
        #expect(repeated.session.logs.isEmpty)
        PastSession.deleteExercise(ref.slot, of: workout, context: context)
        let stale = PastSession.editSet(ref, of: workout, change, context: context)
        #expect(!stale)
        #expect(PastSession.pairIDs(of: workout).isEmpty)
        #expect(PastSession.isEmpty(workout))
    }
}

extension AuditoriaPantallasTests {
    @Test("P01 · P02: dos sesiones en un día suman dos sesiones y un único día entrenado")
    func sessionsAndDaysHaveDistinctCounts() throws {
        let context = try makeContext()
        let open = Workout(startedAt: canvasToday.addingTimeInterval(-60), routineName: "Libre", routineKey: "", type: .full)
        context.insert(open)
        let empty = HoyProgress(now: canvasToday, routines: [], workouts: [open], goal: 2)
        #expect(empty.progreso.sessionCount == 0)
        #expect(empty.latestRecord == nil)
        let first = PastSession.logForgotten(routine: nil, start: canvasToday.addingTimeInterval(-7200),
                                             minutes: 20, now: canvasToday, context: context)
        let second = PastSession.logForgotten(routine: nil, start: canvasToday.addingTimeInterval(-3600),
                                              minutes: 20, now: canvasToday, context: context)
        let workouts = [first, second, open]
        let today = HoyData(now: canvasToday, routines: [], workouts: workouts)
        let progress = HoyProgress(now: canvasToday, routines: [], workouts: workouts, goal: 2)
        #expect(today.days.filter { $0.kind == .done }.count == 1)
        #expect(today.days[today.todayIndex].workoutID == second.persistentModelID)
        #expect(progress.progreso.sessionCount == 2)
        #expect(progress.streaks.counts.last == 2)
    }

    @Test("P03: la referencia de fuerza retrocede al corregir una serie que supera el límite de repeticiones")
    func strengthLinkTracksCorrections() throws {
        let context = try makeContext()
        let recent = PastSession.logForgotten(routine: nil, start: canvasToday.addingTimeInterval(-3600),
                                              minutes: 20, now: canvasToday, context: context)
        let ref = try #require(PastSession.addExercise(key: "bench-press", to: recent, context: context))
        let workouts = try context.fetch(FetchDescriptor<Workout>())
        let id = recent.persistentModelID
        PastSession.editSet(ref, of: recent, weight: 100, reps: 6, effort: nil, context: context)
        let before = ProgresoData(now: canvasToday, period: .threeMonths, workouts: workouts, goal: 10)
        let evidence = HoyHowYouDo.strengthEvidence(workouts, data: before, now: canvasToday)
        #expect(evidence.last?.id == id)
        PastSession.editSet(ref, of: recent, weight: 100, reps: StrengthTrend.maxReps + 1, effort: nil, context: context)
        let after = ProgresoData(now: canvasToday, period: .threeMonths, workouts: workouts, goal: 10)
        let updated = HoyHowYouDo.strengthEvidence(workouts, data: after, now: canvasToday)
        #expect(!updated.isEmpty)
        #expect(updated.map(\.id) == evidence.dropLast().map(\.id))
    }

    @Test("P04: una lectura anterior al periodo conserva fecha y origen sin inventar un cambio de peso")
    func weightOriginOutsidePeriod() {
        let old = BodyMassReading(date: canvasToday.addingTimeInterval(-60 * 86400), kilograms: 70, fromCenit: true)
        let future = BodyMassReading(date: canvasToday.addingTimeInterval(60), kilograms: 75)
        let data = BodyWeightData(readings: [future, old], period: .month, now: canvasToday, strengthChange: nil)
        #expect(data.latest == old)
        #expect(data.inPeriod.isEmpty)
        #expect(data.change == nil)
        let health = BodyMassReading(date: canvasToday, kilograms: 72)
        let updated = BodyWeightData(readings: [future, health, old], period: .month, now: canvasToday, strengthChange: nil)
        #expect(updated.latest == health)
        #expect(updated.inPeriod == [health])
        #expect(updated.change == nil)
    }
}

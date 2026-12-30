import Testing
import Foundation
import SwiftUI
import SwiftData
import CenitCore
import CenitDesign
import CenitImport
import CenitTools
@testable import Cenit

/// Importar plan v3: revisar y guardar en SwiftData. El dominio (cenit-1, CSV, mapeo) se prueba en `CenitImport`.
@MainActor
@Suite("Importar plan")
struct ImportarTests {
    private struct DelayedReader: PlanReader {
        let kind = PlanReaderKind.localModel
        let plan: ImportedPlan
        let leave: @MainActor @Sendable () -> Void

        func read(_ text: String) async throws(PlanReadError) -> ImportedPlan {
            await leave()
            return plan
        }
    }

    @Test func backIgnoresLatePlan() async throws {
        weak var current: ImportModel?
        let reader = DelayedReader(plan: try Cenit1.read(ImportDemo.cenit1Answer)) { current?.back() }
        let model = ImportModel(step: .ai, importer: PlanImporter(freeText: reader), library: { [] })
        current = model
        await model.read("Lunes, press de banca, tres series de diez")
        #expect(model.step == .origin)
        #expect(!model.isReading)
        #expect(model.review == nil)
    }

    private func review(_ text: String = ImportDemo.cenit1Answer, context: ModelContext) throws -> ImportReview {
        ImportReview(plan: try Cenit1.read(text), library: LibraryExercise.all(in: context))
    }

    private func count<T: PersistentModel>(_ type: T.Type, _ context: ModelContext) throws -> Int {
        try context.fetchCount(FetchDescriptor<T>())
    }

    @Test("El motivo de Guardar apagado dice la verdad: cuántas faltan, o que ya no quedan ejercicios")
    func saveBlockerTellsWhy() throws {
        var review = try review(context: makeContext())
        let pending = review.days.flatMap(\.items).filter { $0.needsDecision || $0.hasProblem }.count
        try #require(pending > 0)
        #expect(ImportText.saveBlocker(review) == "Te falta contestar \(pending) para guardar")
        for item in review.days.flatMap(\.items) { review.remove(item.id) }
        #expect(!review.canSave)
        #expect(ImportText.saveBlocker(review) == "No queda ningún ejercicio para guardar")
        #expect(ImportText.pendingSummary(review).isEmpty, "Sin ejercicios no está «Todo listo»")
    }

    @Test func reviewMatchesTheSeededLibrary() throws {
        let context = try makeContext()
        let review = try review(context: context)
        #expect(review.days.count == 3)
        #expect(review.exerciseCount == 10)
        let push = review.days[0].items
        #expect(push[0].resolution == .library("bench-press"))
        #expect(push[1].state == .confirm, "“Press inclinado manc.” pide confirmar")
        #expect(push[1].suggestedKey == "incline-db-press")
        let pull = review.days[1].items
        #expect(pull[2].state == .new, "Remo Kroc no está en la biblioteca")
        #expect(review.pendingCount == 3)
        #expect(!review.canSave)
    }

    @Test func nothingIsSavedWithoutReview() async throws {
        let context = try makeContext()
        let routines = try count(Routine.self, context), exercises = try count(Exercise.self, context)
        let model = ImportModel(importer: PlanImporter(freeText: nil), library: { LibraryExercise.all(in: context) })
        await model.read(ImportDemo.cenit1Answer)
        #expect(model.step == .review)
        // Leer no guarda nada.
        #expect(try count(Routine.self, context) == routines)
        #expect(try count(Exercise.self, context) == exercises)
        // Con lo pendiente sin confirmar, "Guardar" no hace nada.
        let result = try model.save(context: context, programSink: PendingProgramSink(), asProgram: true, now: canvasToday)
        #expect(result == nil)
        #expect(try count(Routine.self, context) == routines)
    }

    @Test func backToSameTextKeepsDecisions() async throws {
        let context = try makeContext()
        let model = ImportModel(step: .ai, importer: PlanImporter(freeText: nil), library: { LibraryExercise.all(in: context) })
        await model.read(ImportDemo.cenit1Answer)
        let day = try #require(model.review?.days.first)
        let item = try #require(day.items.first)
        model.review?.create(item.id, name: "Press propio")
        model.review?.rename(day.id, "Lunes")
        model.review?.applyEditor(item.id, count: 2, reps: 9, seconds: 45, weight: 61)
        let edited = try #require(model.review)
        #expect(edited.days[0].items[0].resolution == .create("Press propio"))
        #expect(edited.days[0].items[0].exercise.workingSets.count == 2)
        model.back()
        #expect(model.step == .ai && model.pastedText == ImportDemo.cenit1Answer)
        await model.read(model.pastedText)
        #expect(model.step == .review && model.review == edited)
    }

    @Test func historySwitchOnlyChangesSessions() throws {
        let model = ImportModel(step: .file, importer: PlanImporter(freeText: nil), library: { [] })
        model.pick(fileNamed: "strong.csv", contents: ImportDemo.strongCSV(), unit: .kilograms)
        model.reviewFile()
        let day = try #require(model.review?.days.first)
        let item = try #require(day.items.first)
        model.review?.rename(day.id, "Espalda")
        model.review?.create(item.id, name: "Remo propio")
        let edited = try #require(model.review)
        #expect(edited.plan.history.count == 214)
        for enabled in [false, true] {
            model.back()
            #expect(model.step == .file)
            model.bringHistory = enabled
            model.reviewFile()
            let current = try #require(model.review)
            #expect(model.step == .review && current.days == edited.days)
            #expect(current.plan.history == (enabled ? edited.plan.history : []))
        }
    }

    @Test func cancellingExerciseDiscardsIdentityAndSets() throws {
        let model = ImportModel(step: .review, importer: PlanImporter(freeText: nil), library: { [] })
        let original = try review(context: makeContext())
        model.review = original
        let item = try #require(original.days.first?.items.first)
        // Igual que la hoja, se edita una copia y se cierra sin pulsar Listo.
        var draft = try #require(model.review)
        draft.create(item.id, name: "Sin guardar")
        draft.applyEditor(item.id, count: 1, reps: 12, seconds: 45, weight: 22)
        #expect(draft.days[0].items[0].exercise.workingSets.count == 1)
        #expect(draft.days[0].items[0].resolution == .create("Sin guardar"))
        #expect(model.review == original)
    }

    @Test func emptyDayDoesNotShiftProgramKeys() throws {
        let context = try makeContext()
        var plan = try Cenit1.read(ImportDemo.cenit1Answer)
        try #require(plan.routines.count == 3)
        plan.program?.dayIDs = plan.routines.reversed().map(\.id)
        var edited = ImportReview(plan: plan, library: LibraryExercise.all(in: context))
        for item in edited.days[1].items { edited.remove(item.id) }
        for item in edited.days.flatMap(\.items) where item.needsDecision { edited.accept(item.id) }
        try #require(edited.canSave)
        let sink = PendingProgramSink()
        let saved = try ImportSaver(context: context, programSink: sink, now: canvasToday)
            .save(edited, options: ImportSaveOptions(routines: true, history: false, program: true))
        #expect(saved.routines.map(\.name) == [edited.days[0].displayName, edited.days[2].displayName])
        #expect(sink.received.count == 1)
        #expect(sink.received.first?.routineKeys == saved.routines.reversed().map(\.key))
    }

    @Test func importedPlanWithWeeksBecomesTheActiveProgram() throws {
        let context = try makeContext()
        var review = try review(context: context)
        for item in review.days.flatMap(\.items) where item.needsDecision { review.accept(item.id) }
        let result = try ImportSaver(context: context, programSink: EnrollingProgramSink(now: canvasToday), now: canvasToday)
            .save(review, options: ImportSaveOptions(routines: true, history: false, program: true))
        let enrolled = try #require(ProgramStore.active(in: context))
        let program = try #require(enrolled.program)
        #expect(program.source == .imported)
        #expect(program.weeksCount == 12)
        #expect(program.deloadWeeks == [8])
        #expect(program.days.map(\.routineKey) == result.routines.map(\.key))
        #expect(program.days.first?.exercises.first?.exerciseKey == "bench-press")
    }

    @Test func savingCreatesRoutinesAndNewExercises() throws {
        let context = try makeContext()
        let routines = try count(Routine.self, context), exercises = try count(Exercise.self, context)
        var review = try review(context: context)
        for item in review.days.flatMap(\.items) where item.needsDecision { review.accept(item.id) }
        #expect(review.canSave)
        #expect(review.newExerciseNames == ["Remo Kroc"])

        let sink = PendingProgramSink()
        let result = try ImportSaver(context: context, programSink: sink, now: canvasToday)
            .save(review, options: ImportSaveOptions(routines: true, history: false, program: true))
        #expect(result.routines.count == 3)
        #expect(result.createdExercises.map(\.name) == ["Remo Kroc"])
        #expect(try count(Routine.self, context) == routines + 3)
        #expect(try count(Exercise.self, context) == exercises + 1)

        let push = result.routines[0]
        #expect(push.name == "Empuje")
        #expect(push.trainingType == .empuje)
        let bench = try #require(push.sortedItems.first)
        #expect(bench.exercise?.key == "bench-press")
        #expect(bench.specs == Array(repeating: .work(100, reps: 6), count: 4))
        #expect(bench.progression == .linear(increment: 2.5))
        let incline = push.sortedItems[1]
        #expect(incline.exercise?.key == "incline-db-press")
        #expect(incline.repRange == 8...10)
        #expect(incline.progression == .doubleProgression(minReps: 8, maxReps: 10, increment: 2.5))
        #expect(incline.specs.allSatisfy { $0.weight == 0 && $0.reps == 8 }, "Sin peso inventado")

        let kroc = try #require(result.routines[1].sortedItems.last?.exercise)
        #expect(kroc.name == "Remo Kroc")
        #expect(kroc.muscle == .back, "El músculo sale del tipo del día")

        // El programa va al sink, con las rutinas en orden. TODO(Programa): el sink real lo guarda.
        #expect(sink.received.count == 1)
        #expect(sink.received.first?.program.weeks == 12)
        #expect(sink.received.first?.program.deloadWeeks == [8])
        #expect(sink.received.first?.routineKeys == result.routines.map(\.key))
        #expect(result.agentChange == nil, "cenit-1 no es un cambio de agente")
    }

    @Test func changeAndCreateWithAnotherName() throws {
        let context = try makeContext()
        var review = try review(context: context)
        let incline = review.days[0].items[1]
        review.choose(incline.id, key: "incline-barbell-press")
        let kroc = review.days[1].items[2]
        review.create(kroc.id, name: "Remo Kroc con mancuerna")
        let rdl = review.days[2].items[1]
        review.create(rdl.id, name: "Peso muerto rumano")
        review.edit(review.days[2].items[2].id, sets: 3, reps: 15, seconds: nil, weight: 60)
        #expect(review.canSave)
        let result = try ImportSaver(context: context, now: canvasToday)
            .save(review, options: ImportSaveOptions(routines: true, history: false, program: false))
        #expect(result.routines[0].sortedItems[1].exercise?.key == "incline-barbell-press")
        #expect(Set(result.createdExercises.map(\.name)) == ["Remo Kroc con mancuerna", "Peso muerto rumano"])
        #expect(result.createdExercises.first { $0.name == "Remo Kroc con mancuerna" }?.loadKind == .dumbbells)
        #expect(result.routines[2].sortedItems[2].specs == Array(repeating: .work(60, reps: 15), count: 3))
    }

    @Test func missingRepsBlockSavingUntilEdited() throws {
        let context = try makeContext()
        let text = """
        {"formato": "cenit-1", "nombre": "Corto", "semanas": 1,
         "dias": [{"nombre": "Pierna", "tipo": "pierna", "ejercicios": [{"nombre": "Sentadilla", "series": 3}]}]}
        """
        var review = try review(text, context: context)
        #expect(review.problemCount == 1)
        #expect(!review.canSave)
        let squat = review.days[0].items[0]
        review.edit(squat.id, sets: 3, reps: 5, seconds: nil, weight: 100)
        #expect(review.canSave)
    }

    @Test func replacingPickedFileChangesScrollTarget() {
        let model = ImportModel(step: .file, importer: PlanImporter(freeText: nil), library: { [] })
        #expect(model.fileResult == nil)
        for name in ["strong.csv", "otro.csv"] {
            model.pick(fileNamed: name, contents: ImportDemo.strongCSV(), unit: .kilograms)
            #expect(model.fileResult == .picked(name))
        }
        model.pick(fileNamed: "incorrecto.csv", contents: "archivo ilegible")
        #expect(model.fileResult != nil && model.file == nil)
    }

    @Test func csvSourceAndSelectionStayConsistent() {
        let model = ImportModel(step: .file, importer: PlanImporter(freeText: nil), library: { [] })
        model.fromApp = .hevy
        model.pick(fileNamed: "workouts.csv", contents: ImportDemo.strongCSV(), unit: .kilograms)
        #expect(model.expectedApp == .hevy)
        #expect(model.fromApp == .strong)
        #expect(model.canReviewFile)
        model.bringHistory = false
        model.bringRoutines = false
        model.reviewFile()
        #expect(model.step == .file)
        #expect(model.review == nil)
        model.fromApp = .hevy
        #expect(model.file == nil)
        #expect(model.expectedApp == nil)
        model.pick(fileNamed: "incorrecto.csv", contents: "archivo ilegible")
        #expect(model.fileError != nil)
        #expect(!model.canReviewFile)
    }

    @Test("Renombrar un ejercicio nuevo en la revisión no deja su historial sin ejercicio")
    func renamedExerciseKeepsItsHistory() throws {
        let context = try makeContext()
        let model = ImportModel(step: .file, importer: PlanImporter(freeText: nil), library: { LibraryExercise.all(in: context) })
        let rows = (1...3).map { "2026-0\($0)-05 08:00:00,Rara,Zumbido lunar,1,40,8" }
        model.pick(fileNamed: "strong.csv", contents: (["Date,Workout Name,Exercise Name,Set Order,Weight,Reps"] + rows).joined(separator: "\n"), unit: .kilograms)
        model.reviewFile()
        var review = try #require(model.review)
        for item in review.days.flatMap(\.items) { review.create(item.id, name: "Zumbido con mancuerna") }
        for item in review.days.flatMap(\.items) where item.needsDecision { review.accept(item.id) }
        try #require(review.canSave)
        let result = try ImportSaver(context: context, now: canvasToday).save(review, options: ImportSaveOptions())
        #expect(result.workouts.count == 3)
        #expect(result.workouts.flatMap { $0.sets ?? [] }.allSatisfy { $0.exercise != nil })
    }

    @Test func csvSavesHistoryAsImported() throws {
        let context = try makeContext()
        let workouts = try count(Workout.self, context)
        let model = ImportModel(step: .file, importer: PlanImporter(freeText: nil), library: { LibraryExercise.all(in: context) })
        model.pick(fileNamed: "strong_workouts.csv", contents: ImportDemo.strongCSV(), unit: .kilograms)
        let file = try #require(model.file)
        #expect(file.summary.workouts == 214)
        #expect(file.summary.exercises == 38)
        #expect(ImportText.fileSummary(file.summary).hasPrefix("214 sesiones · 38 ejercicios · desde marzo"))
        model.bringRoutines = false
        model.reviewFile()
        var review = try #require(model.review)
        #expect(review.days.isEmpty)
        for item in review.days.flatMap(\.items) where item.needsDecision { review.accept(item.id) }
        let result = try ImportSaver(context: context, now: canvasToday)
            .save(review, options: ImportSaveOptions(routines: false, history: true, program: false))
        #expect(result.workouts.count == 214)
        #expect(try count(Workout.self, context) == workouts + 214)
        let sets = result.workouts.flatMap { $0.sets ?? [] }
        #expect(!sets.isEmpty)
        #expect(sets.allSatisfy { $0.repSource == .imported })
        // Lo reconocido usa la biblioteca; lo demás se crea una sola vez.
        let bench = sets.filter { $0.exercise?.key == "bench-press" }
        #expect(!bench.isEmpty)
        #expect(Set(result.createdExercises.map(\.name)).count == result.createdExercises.count)
    }

    @Test func freeTextIsRecordedAsAgentChange() async throws {
        let context = try makeContext()
        let plan = ImportedPlan(name: "Libre", origin: .freeText(reader: .localModel), routines: [
            ImportedRoutine(name: "Pierna", type: .pierna, exercises: [
                ImportedExercise(name: "Sentadilla", sets: Array(repeating: ImportedSet(reps: 5, weight: 100), count: 3)),
            ]),
        ])
        let log = PersistentAgentChangeLog(context: context)
        let model = ImportModel(importer: PlanImporter(freeText: FixedPlanReader(.success(plan), kind: .localModel)),
                                library: { LibraryExercise.all(in: context) })
        await model.read("Lunes: sentadilla 3x5 con 100 kg")
        let review = try #require(model.review)
        #expect(review.canSave)
        let result = try ImportSaver(context: context, agentLog: log, now: canvasToday)
            .save(review, options: ImportSaveOptions(routines: true, history: false, program: false))
        let change = try #require(result.agentChange)
        #expect(change.actor == .localModel(name: FoundationModelsReader.modelName))
        #expect(change.status == .applied)
        #expect(change.edits.first?.entity == EntityRef(kind: "routine", id: result.routines[0].key))
        #expect(log.all() == [change])
        #expect(log.agentChanges() == [change])
    }

    @Test("La foto del cambio trae las series: deshacer borra la rutina importada y rehacer la recrea igual")
    func importUndoAndRedoRecreatesTheRoutine() async throws {
        let context = try makeContext()
        let plan = ImportedPlan(name: "Libre", origin: .freeText(reader: .localModel), routines: [
            ImportedRoutine(name: "Pierna IA", type: .pierna, exercises: [
                ImportedExercise(name: "Sentadilla", sets: Array(repeating: ImportedSet(reps: 5, weight: 100), count: 3)),
                ImportedExercise(name: "Prensa", sets: Array(repeating: ImportedSet(reps: 12, weight: 180), count: 2)),
            ]),
        ])
        let log = PersistentAgentChangeLog(context: context)
        let model = ImportModel(importer: PlanImporter(freeText: FixedPlanReader(.success(plan), kind: .localModel)),
                                library: { LibraryExercise.all(in: context) })
        await model.read("Lunes: sentadilla 3x5 con 100 kg y prensa 2x12 con 180")
        let review = try #require(model.review)
        let result = try ImportSaver(context: context, agentLog: log, now: canvasToday)
            .save(review, options: ImportSaveOptions(routines: true, history: false, program: false))
        let change = try #require(result.agentChange)
        let key = try #require(result.routines.first?.key)
        let before = try #require(result.routines.first).toolSnapshot
        #expect(before.ejercicios.map(\.series.count) == [3, 2])
        // La foto es la rutina completa (como la de las herramientas), no solo el nombre.
        guard case .create(_, let snapshot) = try #require(change.edits.first) else { Issue.record("Se esperaba create"); return }
        #expect(ToolCodec.value(ToolRoutine.self, from: snapshot) == before)

        try log.undo(change.id, now: canvasToday)
        #expect(try context.fetchCount(FetchDescriptor<Routine>(predicate: #Predicate { $0.key == key })) == 0)
        try log.redo(change.id, now: canvasToday)
        let again = try #require(try context.fetch(FetchDescriptor<Routine>(predicate: #Predicate { $0.key == key })).first)
        #expect(again.toolSnapshot == before)
        #expect(again.workingSetCount == 5)
        #expect(log.all().first?.status == .applied)
    }

    @Test func freeTextWithoutModelOffersThePrompt() async throws {
        let context = try makeContext()
        let model = ImportModel(step: .ai, importer: PlanImporter(freeText: FixedPlanReader(.failure(.modelFailed),
                                                                                             availability: .unavailable(.deviceNotEligible))),
                                library: { LibraryExercise.all(in: context) })
        await model.read("Lunes: sentadilla 5x5")
        #expect(model.readState == .failed(.modelUnavailable(.deviceNotEligible)))
        #expect(model.step == .ai)
        #expect(ImportText.readError(.modelUnavailable(.deviceNotEligible)).contains(inRunLanguage("formato de Curlift", en: "Curlift’s format")))
        #expect(model.prompt.contains("\"formato\": \"cenit-1\""))
    }

    @Test func brokenBlockSaysTheLine() async throws {
        let context = try makeContext()
        let model = ImportModel(step: .ai, importer: PlanImporter(freeText: nil), library: { LibraryExercise.all(in: context) })
        await model.read("Aquí va:\n{\n  \"formato\": \"cenit-1\"\n  \"dias\": []\n}")
        guard case .failed(.syntax(let error)) = model.readState else {
            Issue.record("Se esperaba el error con línea")
            return
        }
        #expect(error.line == 3)
        #expect(ImportText.readError(.syntax(error)) == "Línea 3 del bloque: falta una coma.")
    }

    @Test func spanishTextsAndPlurals() throws {
        let context = try makeContext()
        let review = try review(context: context)
        #expect(ImportText.readSummary(review) == "Leímos 3 días y 10 ejercicios.")
        #expect(ImportText.pendingSummary(review) == "Confirma 3.")
        #expect(ImportText.planLine(review) == "«Empuje, tirón, pierna» · 12 semanas · 3 días · descarga en la 8 · 10 ejercicios")
        #expect(ImportText.setsLine(review.days[0].items[0].exercise) == "4 × 6 · 100 kg")
        #expect(ImportText.setsLine(review.days[0].items[1].exercise) == "3 × 8 a 10")
        #expect(ImportText.question(review.days[0].items[1], origin: .cenit1) == "¿Es este? Tu IA escribió «Press inclinado manc.».")
        #expect(ImportText.progressionSummary(review) == "Leímos «8-10»: doble progresión")
        let es = Locale(identifier: "es_MX")
        #expect(String(localized: "Leímos \(1) días y \(1) ejercicios.", locale: es) == "Leímos 1 día y 1 ejercicio.")
        #expect(String(localized: "Confirma \(1).", locale: es) == "Confirma 1.")
    }

    @Test func englishCatalogHasTheImportTexts() throws {
        let bundle = try #require(Bundle.main.path(forResource: "en", ofType: "lproj").flatMap(Bundle.init(path:)))
        func en(_ key: String) -> String { bundle.localizedString(forKey: key, value: "∅", table: nil) }
        #expect(en("Revisa tu historial") == "Review your history")
        #expect(en("Programa, rutinas o historial") == "Program, routines or history")
        #expect(en("Revisa tu plan") == "Review your plan")
        #expect(en("Importar plan") == "Import plan")
        #expect(en("Copiar instrucciones") == "Copy instructions")
        #expect(en("Guardar como programa") == "Save as a program")
        #expect(en("Pegar la respuesta") == "Paste the answer")
    }

    @Test func demoStatesExist() {
        for raw in ["importar-origen", "importar-ia", "importar-archivo", "importar-archivo-elegido", "importar-revision"] {
            #expect(DemoScreen(rawValue: raw)?.importStep != nil, "\(raw)")
        }
    }
}

/// Los cuatro pasos a 820 pt en tamaño regular (camino a iPhone Duo) y en AX3 a 402 pt, en claro y oscuro.
/// Con `TEST_RUNNER_CENIT_CAPTURE_DIR` se guardan como `regular-importar-*.png`.
@MainActor
@Suite("Importar plan en tamaño regular y AX3", .serialized)
struct ImportarLayoutTests {
    @Test(arguments: [DemoScreen.importarOrigen, .importarIA, .importarArchivoElegido, .importarRevision])
    func regularAndAX3(_ demo: DemoScreen) throws {
        let context = try makeContext()
        let renderer = RegularWidthTests()
        let flow = { ImportFlowView(model: demo.makeImportModel(context: context)).modelContainer(context.container) }
        let wide = try renderer.render(flow(), name: demo.rawValue)
        #expect(wide.size == RegularWidthTests.size)
        if demo == .importarArchivoElegido {
            let empty = DemoScreen.importarArchivo.makeImportModel(context: context)
            empty.pick(fileNamed: "strong_workouts.csv", contents: "Date,Workout Name,Exercise Name,Set Order,Weight,Reps")
            let notice = try renderer.render(ImportFlowView(model: empty).modelContainer(context.container), name: "importar-sin-datos")
            let pixels = try #require(wide.cgImage?.dataProvider?.data)
            let emptyPixels = try #require(notice.cgImage?.dataProvider?.data)
            #expect(!CFEqual(pixels, emptyPixels))
        }
        _ = try renderer.render(flow(), name: "\(demo.rawValue)-oscuro", style: .dark)
        let ax3 = try renderer.render(flow().dynamicTypeSize(.accessibility3), name: "\(demo.rawValue)-ax3",
                                      size: CGSize(width: 402, height: 1600), regular: false)
        #expect(ax3.size.width == 402)
    }
}

/// Foundation Models de verdad, solo si el simulador (o el teléfono) tiene Apple Intelligence. Las demás pruebas no
/// dependen del modelo; esta se salta si no está disponible.
@MainActor
@Suite("Importar plan con Foundation Models")
struct ImportarFoundationModelsTests {
    @Test(.enabled(if: FoundationModelsReader().availability().isAvailable), .timeLimit(.minutes(3)))
    func readsFreeTextOnDevice() async throws {
        let text = """
        Plan de 3 días que me pasó mi entrenador:
        Lunes (empuje): press banca 4x6 con 100 kg, press inclinado con mancuernas 3x8-10, fondos 3x8.
        Miércoles (tirón): dominadas 4x6, remo con barra 4x8 con 70 kg.
        Viernes (pierna): sentadilla 5x5 con 110 kg, peso muerto rumano 3x8.
        """
        let plan: ImportedPlan
        do {
            plan = try await FoundationModelsReader().read(text)
        } catch {
            // En el simulador adelgazado (sin la categoría siri de simslim) `availability` dice que sí, pero el servicio del
            // modelo no existe y la lectura falla. No es del código: con la categoría encendida o en un iPhone corre.
            #if targetEnvironment(simulator)
            try Test.cancel("No revisada: este simulador no trae el modelo de Apple Intelligence. Se revisa en un iPhone.")
            #else
            throw error
            #endif
        }
        let lines = plan.routines.map { routine in
            "\(routine.name) [\(routine.type.rawValue)]: " + routine.exercises.map { "\($0.name) \($0.sets.count)×\($0.sets.first?.reps ?? 0)" }
                .joined(separator: ", ")
        }
        print("Foundation Models leyó:", lines)
        #expect(plan.origin == .freeText(reader: .localModel))
        #expect(plan.routines.count >= 2)
        #expect(plan.exerciseCount >= 5)
        #expect(plan.routines.flatMap(\.exercises).flatMap(\.sets).allSatisfy { $0.source == .imported })
    }
}

/// Importar el mismo archivo dos veces (o uno más nuevo que se traslapa) no duplica sesiones.
@MainActor
@Suite("Importar sin repetir")
struct ImportarSinRepetirTests {
    static let hevy = #"""
    "title","start_time","end_time","description","exercise_title","superset_id","exercise_notes","set_index","set_type","weight_kg","reps","distance_km","duration_seconds","rpe"
    "Pull Day","26 Oct 2024, 18:03","26 Oct 2024, 19:01","","Pull Up","","",0,"warmup",,5,,,
    "Pull Day","26 Oct 2024, 18:03","26 Oct 2024, 19:01","","Pull Up","","",1,"normal",5,6,,,8
    "Pull Day","26 Oct 2024, 18:03","26 Oct 2024, 19:01","","Lat Pulldown (Cable)","0","",0,"normal",55,10,,,
    "Core","27 Oct 2024, 08:00","27 Oct 2024, 08:20","","Plank","","",0,"normal",,,,"60",
    """#

    /// La línea de Hevy de otra sesión, más nueva.
    static let hevyNewer = hevy + "\n" + #"""
    "Legs","29 Oct 2024, 18:00","29 Oct 2024, 19:00","","Squat (Barbell)","","",0,"normal",100,5,,,
    """#

    private func importHistory(_ csv: String, context: ModelContext) throws -> ImportSaveResult {
        let model = ImportModel(step: .file, importer: PlanImporter(freeText: nil), library: { LibraryExercise.all(in: context) })
        model.pick(fileNamed: "export.csv", contents: csv, unit: .kilograms)
        model.bringRoutines = false
        model.reviewFile()
        var review = try #require(model.review)
        for item in review.days.flatMap(\.items) where item.needsDecision { review.accept(item.id) }
        return try ImportSaver(context: context, now: canvasToday)
            .save(review, options: ImportSaveOptions(routines: false, history: true, program: false))
    }

    private func workouts(_ context: ModelContext) throws -> Int { try context.fetchCount(FetchDescriptor<Workout>()) }

    @Test("El mismo CSV de Strong dos veces no cambia el conteo")
    func strongTwice() throws {
        let context = try makeContext()
        let first = try importHistory(ImportDemo.strongCSV(), context: context)
        #expect(first.workouts.count == 214)
        #expect(first.skippedWorkouts == 0)
        let count = try workouts(context)
        let second = try importHistory(ImportDemo.strongCSV(), context: context)
        #expect(second.workouts.isEmpty)
        #expect(second.skippedWorkouts == 214)
        #expect(try workouts(context) == count)
    }

    @Test("El mismo CSV de Hevy dos veces no cambia el conteo; uno más nuevo agrega solo lo nuevo")
    func hevyTwiceAndNewer() throws {
        let context = try makeContext()
        let before = try workouts(context)
        #expect(try importHistory(Self.hevy, context: context).workouts.count == 2)
        #expect(try importHistory(Self.hevy, context: context).skippedWorkouts == 2)
        #expect(try workouts(context) == before + 2)
        let newer = try importHistory(Self.hevyNewer, context: context)
        #expect(newer.workouts.count == 1)
        #expect(newer.skippedWorkouts == 2)
        #expect(try workouts(context) == before + 3)
    }

    @Test("La revisión dice cuántas son nuevas y cuántas ya estaban")
    func reviewSaysHowMany() throws {
        let context = try makeContext()
        _ = try importHistory(Self.hevy, context: context)
        let plan = try CSVImport.read(Self.hevyNewer)
        let split = try ImportDuplicates.split(plan.history, in: context)
        #expect(split.new == 1)
        #expect(split.existing == 2)
        #expect(ImportText.duplicates(new: 1, existing: 2) == "1 sesión nueva · 2 ya estaban en Curlift y no se repiten")
        #expect(ImportText.duplicates(new: 0, existing: 214) == "Las 214 sesiones ya estaban en Curlift: no se repiten.")
        #expect(ImportText.duplicates(new: 5, existing: 0) == nil)
    }

    @Test("Exportar de Cénit y volver a importar no duplica lo registrado en Cénit")
    func ownExportRoundTrip() throws {
        let context = try makeContext()
        let finished = try context.fetch(FetchDescriptor<Workout>(predicate: #Predicate { $0.endedAt != nil }))
        let count = try workouts(context)
        let result = try importHistory(DataExport.csv(finished, unit: .kilograms), context: context)
        #expect(result.workouts.isEmpty)
        #expect(result.skippedWorkouts == finished.count)
        #expect(try workouts(context) == count)
    }

    @Test("Una sesión con ayuda de la máquina (peso en negativo) también se reconoce; en otro iPhone entra con su ayuda",
          arguments: [MassUnit.kilograms, .pounds])
    func assistedRoundTrip(unit: MassUnit) throws {
        let context = try makeContext()
        LibraryCatalog.ensure(in: context)
        let dips = try #require(try context.fetch(FetchDescriptor<Exercise>(predicate: #Predicate { $0.key == "assisted-dip" })).first)
        let workout = Workout(startedAt: canvasToday, routineName: "Fondos", routineKey: "", type: .empuje)
        workout.endedAt = canvasToday.addingTimeInterval(1_800)
        context.insert(workout)
        for (n, weight) in [-25.0, -20].enumerated() {
            let set = WorkoutSet()
            set.order = n
            set.setIndex = n
            set.weight = weight
            set.reps = 8
            context.insert(set)
            set.exercise = dips
            set.workout = workout
        }
        try context.save()
        let csv = DataExport.csv([workout], unit: unit)
        let again = try importHistory(csv, context: context)
        #expect(again.workouts.isEmpty)
        #expect(again.skippedWorkouts == 1)

        let other = try makeContext()
        LibraryCatalog.ensure(in: other)
        let saved = try #require(try importHistory(csv, context: other).workouts.first)
        #expect(saved.sortedSets.map { $0.weight.rounded() } == [-25, -20])
        #expect(saved.sortedSets.allSatisfy { $0.exercise?.key == "assisted-dip" })
    }
}

/// Pegar sin aviso: la app lee lo copiado solo con el botón de pegar de Apple. Leer el portapapeles por código pide
/// "¿Permitir pegar?" y, si se niega, la importación decía "No encontramos un plan" con el plan copiado.
struct PasteWithoutPromptTests {
    @Test func noScreenReadsTheClipboardByCode() throws {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
        let files = FileManager.default.enumerator(at: root.appending(path: "Cenit"), includingPropertiesForKeys: nil)!
        for case let url as URL in files where url.pathExtension == "swift" {
            let source = try String(contentsOf: url, encoding: .utf8)
            for line in source.split(separator: "\n") where line.contains("UIPasteboard.general.string") {
                #expect(line.contains("UIPasteboard.general.string ="), "\(url.lastPathComponent) lee el portapapeles: \(line)")
            }
        }
    }
}

/// Lo que la IA pide se respeta al guardar: "60" en una plancha son 60 segundos, y la intensidad se ve.
@MainActor struct ImportTimedAndIntensityTests {
    @Test func repsOnATimedExerciseBecomeSeconds() {
        let sets = ImportSaver.timedIfNeeded([ImportedSet(reps: 60)], measure: .time)
        #expect(sets.first?.kind == .timed)
        #expect(sets.first?.seconds == 60)
        #expect(ImportSaver.timedIfNeeded([ImportedSet(reps: 10)], measure: .weightAndReps).first?.reps == 10)
    }

    @Test func reviewShowsTheIntensity() {
        let exercise = ImportedExercise(name: "Press", sets: [ImportedSet(reps: 8, rpe: 8)])
        #expect(ImportText.setsLine(exercise).contains("RPE 8"))
    }
}

extension ImportarTests {
    @Test func attentionMovesToTheNextUnresolvedExercise() throws {
        let context = try makeContext()
        var plan = try review(context: context)
        let first = try #require(ImportReviewStep.pendingItems(plan).first)
        #expect(first.suggestedKey == "incline-db-press")
        plan.accept(first.id)
        let next = try #require(ImportReviewStep.pendingItems(plan).first)
        #expect(next.id != first.id)
    }

    @Test func importActionCountsOnlyNewSessionsAndKeepsRoutines() {
        #expect(ImportReviewStep.historyAction(new: 0, includesRoutines: false) == String(localized: "Cerrar"))
        #expect(ImportReviewStep.historyAction(new: 0, includesRoutines: true) == String(localized: "Guardar las rutinas"))
        #expect(ImportReviewStep.historyAction(new: 1, includesRoutines: false) == String(localized: "Guardar 1 sesión"))
        #expect(ImportReviewStep.historyAction(new: 1, includesRoutines: true) == String(localized: "Guardar rutinas y 1 sesión"))
        #expect(ImportReviewStep.historyAction(new: 64, includesRoutines: false).contains("64"))
        #expect(ImportReviewStep.historyAction(new: 64, includesRoutines: true).contains("64"))
    }
}

extension ImportarTests {
    @Test func fillOnlyMissingRepsInPyramid() throws {
        let context = try makeContext()
        var plan = try review(context: context)
        let id = plan.days[0].items[0].id
        plan.days[0].items[0].exercise.sets = [
            ImportedSet(reps: 12, weight: 40), ImportedSet(reps: nil, weight: 50), ImportedSet(reps: 6, weight: 60)
        ]
        #expect(plan.days[0].items[0].hasProblem)
        plan.applyEditor(id, count: 3, reps: 12, seconds: 45, weight: 40)
        let sets = plan.days[0].items[0].exercise.sets
        #expect(sets.map(\.reps) == [12, 12, 6])
        #expect(sets.map(\.weight) == [40, 50, 60])
        #expect(!plan.days[0].items[0].hasProblem)
        plan.days[0].items[0].exercise.sets[1].reps = nil
        plan.days[0].items[0].exercise.repRange = .init(min: 6, max: 12)
        var outside = plan
        outside.applyEditor(id, count: 3, reps: 13, seconds: 45, weight: 40)
        #expect(outside.days[0].items[0].exercise.repRange == nil)
        plan.applyEditor(id, count: 3, reps: 8, seconds: 45, weight: 40)
        #expect(plan.days[0].items[0].exercise.repRange?.max == 12)
        #expect(plan.days[0].items[0].exercise.sets.map(\.reps) == [12, 8, 6])
        #expect(plan.days[0].items[0].exercise.sets.map(\.weight) == [40, 50, 60])
    }

    @Test func missingRepsAfterTimedSet() throws {
        let context = try makeContext()
        var plan = try review(context: context)
        let id = plan.days[0].items[0].id
        plan.days[0].items[0].exercise.sets = [
            ImportedSet(kind: .timed, reps: nil, weight: 40, seconds: 30),
            ImportedSet(reps: nil, weight: 50), ImportedSet(reps: 6, weight: 60)
        ]
        #expect(plan.days[0].items[0].missingReps)
        plan.applyEditor(id, count: 3, reps: 8, seconds: 30, weight: 40)
        let sets = plan.days[0].items[0].exercise.sets
        #expect(sets.map(\.reps) == [nil, 8, 6])
        #expect(sets.first?.seconds == 30)
        #expect(sets.map(\.weight) == [40, 50, 60])
        #expect(!plan.days[0].items[0].hasProblem)
    }
}

extension ImportarSinRepetirTests {
    @Test func historyReadFailureAndStaleCountStopBeforeWriting() throws {
        let context = try makeContext()
        let parsed = try CSVImport.read(Self.hevy)
        var plan = ImportReview(plan: parsed, library: LibraryExercise.all(in: context))
        for item in plan.days.flatMap(\.items) where item.needsDecision { plan.accept(item.id) }
        try #require(plan.canSave)
        let options = ImportSaveOptions(routines: false, history: true, reviewedNewSessions: 2)
        let before = try workouts(context)
        let broken = ImportSaver(context: context, fetchHistory: { _ in throw CocoaError(.fileReadUnknown) })
        do {
            _ = try broken.save(plan, options: options)
            Issue.record("Se importó sin poder leer el historial")
        } catch ImportDuplicates.ValidationError.unavailable {}
        #expect(try workouts(context) == before)
        _ = try importHistory(Self.hevy, context: context)
        do {
            _ = try ImportSaver(context: context).save(plan, options: options)
            Issue.record("El recuento cambió sin pedir otra revisión")
        } catch ImportDuplicates.ValidationError.historyChanged {}
        #expect(try workouts(context) == before + 2)
    }
}

extension ImportarTests {
    private static let dayA = """
    {"formato":"cenit-1","nombre":"Plan A","semanas":4,"dias":[{"nombre":"A","ejercicios":[
    {"nombre":"Plancha","series":3,"segundos":45},{"nombre":"Press banca","series":4,"peso_kg":60,"reps":6},
    {"nombre":"Sentadilla","detalle":[{"reps":6,"peso_kg":40},{"reps":4,"peso_kg":50}]}]}]}
    """

    private func programReview(_ context: ModelContext) throws -> ImportReview {
        var plan = try review(Self.dayA, context: context)
        for (item, key) in zip(plan.days[0].items, ["plank", "bench-press", "squat"]) {
            try #require(plan.entry(key) != nil)
            plan.choose(item.id, key: key)
        }
        return plan
    }

    @Test(arguments: [false, true])
    func replacingProgramRequiresTheCurrentRun(paused: Bool) throws {
        let context = try makeFreshContext()
        let catalog = try #require(ProgramCatalog.program("fuerza-3"))
        let active = ProgramStore.start(catalog, context: context, now: firstDayToday)
        if paused { ProgramStore.setPaused(true, active, context: context, now: firstDayToday) }
        let plan = try programReview(context)
        let saver = ImportSaver(context: context, programSink: EnrollingProgramSink(now: firstDayToday))
        let before = try count(Routine.self, context)
        let options = ImportSaveOptions(program: true)
        do {
            _ = try saver.save(plan, options: options)
            Issue.record("Se sustituyó el programa sin preguntar")
        } catch let warning as ProgramReplacement {
            #expect(warning.runID == active.runID)
            #expect(warning.name == catalog.name.resolved(english: AppLanguage.isEnglish))
        }
        #expect(!context.hasChanges)
        let reopened = ModelContext(context.container)
        #expect(try count(Routine.self, reopened) == before)
        #expect(ProgramStore.active(in: reopened)?.runID == active.runID)
        _ = try saver.save(plan, options: ImportSaveOptions(program: false))
        let routinesOnly = ModelContext(context.container)
        #expect(try count(Routine.self, routinesOnly) == before + 1)
        #expect(ProgramStore.active(in: routinesOnly)?.runID == active.runID)
        let other = ProgramStore.start(catalog, context: context, now: firstDayToday)
        var confirmed = options
        confirmed.replacingRunID = active.runID
        #expect(throws: ProgramReplacement.self) { try saver.save(plan, options: confirmed) }
        confirmed.replacingRunID = other.runID
        let result = try saver.save(plan, options: confirmed)
        let after = ModelContext(context.container)
        #expect(try count(Routine.self, after) == before + 2)
        #expect(ProgramStore.active(in: after)?.runID == result.programKey)
        #expect(try after.fetch(FetchDescriptor<Routine>()).filter { $0.key.hasPrefix("fuerza-3-") }.allSatisfy { $0.weekdays.isEmpty })
    }

    @Test func firstImportedSessionKeepsReviewedSets() throws {
        let context = try makeFreshContext()
        let result = try ImportSaver(context: context, programSink: EnrollingProgramSink(now: firstDayToday))
            .save(programReview(context), options: ImportSaveOptions(program: true))
        let opened = ModelContext(context.container)
        let routine = try #require(try opened.fetch(FetchDescriptor<Routine>()).first)
        #expect(routine.key == result.routines.first?.key)
        let plan = try #require(ProgramStore.sessionPlan(for: routine, now: firstDayToday))
        #expect(plan.week == 1)
        #expect(plan.day.exercises.first?.seconds == 45)
        #expect(plan.day.exercises[1].startWeight == 60)
        let model = ActiveGym.$scope.withValue(ActiveGym.Box(.standard(for: .kilograms))) {
            SessionModel(routine: routine, context: opened, clock: FixedClock(now: firstDayToday))
        }
        let sets = model.session.exercises.map { $0.sets.filter(\.kind.isWorking) }
        #expect(sets == [Array(repeating: .timed(seconds: 45), count: 3), Array(repeating: .work(60, reps: 6), count: 4),
                         [.work(40, reps: 6), .work(50, reps: 4)]])
    }

    @Test func mixedProgramKeepsTimedLoadAfterTraining() throws {
        let context = try makeFreshContext()
        var review = try review("""
        {"formato":"cenit-1","nombre":"Mixto","semanas":4,"dias":[{"nombre":"A","ejercicios":[
        {"nombre":"Press banca","detalle":[{"segundos":30,"peso_kg":20},{"reps":6,"peso_kg":40}]}]}]}
        """, context: context)
        review.choose(review.days[0].items[0].id, key: "bench-press")
        let result = try ImportSaver(context: context, programSink: EnrollingProgramSink(now: firstDayToday))
            .save(review, options: ImportSaveOptions(program: true))
        let routine = try #require(result.routines.first)
        let later = firstDayToday.addingTimeInterval(86400)
        let done = PastSession.logForgotten(routine: routine, start: firstDayToday, minutes: 30, now: later, context: context)
        let plan = Planner.plan(for: routine, history: TrainingHistory(workouts: [done]), now: later)
        let sets = try #require(plan.exercises.first?.sets)
        #expect(sets.map(\.kind) == [.timed, .normal])
        #expect(sets.first == .timed(seconds: 30, weight: 20))
    }

    private static let header = "Date,Workout Name,Exercise Name,Set Order,Weight,Reps"
    private static let push = "\n2026-11-02 20:00:00,Push,Bench Press,1,100,6"

    @Test(arguments: [false, true])
    func strongPoundsAreIndependentOfDisplayUnit(blankColumn: Bool) async throws {
        let container = try makeFreshContext().container
        let csv = Self.header + (blankColumn ? ",Weight Unit" : "") + Self.push + (blankColumn ? "," : "")
        for display in [MassUnit.kilograms, .pounds] {
            try await WeightDisplay.$scope.withValue(WeightDisplay.Box(display)) {
                let context = ModelContext(container)
                let model = ImportModel(step: .file, library: { LibraryExercise.all(in: context) })
                model.pick(fileNamed: "strong.csv", contents: csv)
                #expect(!model.canReviewFile && model.file == nil)
                model.chooseFileUnit(.pounds)
                await model.fileTask?.value
                model.bringRoutines = false
                model.reviewFile()
                let history = try #require(model.review?.plan.history)
                let split = try ImportDuplicates.split(history, in: context)
                #expect(split.new == (display == .kilograms ? 1 : 0))
                let result = try #require(try model.save(context: context, programSink: PendingProgramSink(), asProgram: false,
                                                         now: canvasToday, reviewedNewSessions: split.new))
                #expect(result.workouts.count == split.new)
                let reopened = ModelContext(container)
                #expect(try count(Workout.self, reopened) == 1)
                let kg = try #require(try reopened.fetch(FetchDescriptor<Workout>()).first?.sortedSets.first?.weight)
                #expect(abs(kg - 45.359237) < 0.000001)
            }
        }
    }

    @Test func leavingFileStepIgnoresLateCSV() async throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: url) }
        try (Self.header + Self.push).write(to: url, atomically: true, encoding: .utf8)
        let model = ImportModel(step: .file, library: { [] })
        model.pick(url)
        let first = try #require(model.fileTask)
        model.back()
        await first.value
        #expect(model.fileResult == nil && model.step == .origin)
        model.go(.file)
        model.pick(url)
        await model.fileTask?.value
        #expect(model.needsFileUnit)
        model.chooseFileUnit(.pounds)
        let second = try #require(model.fileTask)
        model.fromApp = .hevy
        await second.value
        #expect(model.fromApp == .hevy && model.fileResult == nil)
    }

    @Test func emptyThenValidFileResetsChoicesOnlyOnPick() throws {
        let context = try makeFreshContext()
        let model = ImportModel(step: .file, library: { LibraryExercise.all(in: context) })
        model.pick(fileNamed: "a.csv", contents: Self.header)
        #expect(model.fileError != nil && !model.canReviewFile)
        let csv = Self.header + ",Weight Unit" + Self.push + ",kg"
        model.pick(fileNamed: "a.csv", contents: csv)
        #expect(model.fileError == nil && model.canReviewFile && model.bringHistory && model.bringRoutines)
        model.bringRoutines = false
        model.reviewFile()
        model.back()
        #expect(!model.bringRoutines && model.bringHistory)
        model.reviewFile()
        _ = try model.save(context: context, programSink: PendingProgramSink(), asProgram: false, now: canvasToday)
        let reopened = ModelContext(context.container)
        #expect(try count(Workout.self, reopened) == 1)
        #expect(try count(Routine.self, reopened) == 0)
    }

    @Test func closingAfterDetailedCreationOffersTheSavedExercise() throws {
        let context = try makeFreshContext()
        let model = ImportModel(step: .review, library: { LibraryExercise.all(in: context) })
        model.review = try review("""
        {"formato":"cenit-1","nombre":"Plan","dias":[{"nombre":"A","ejercicios":[{"nombre":"Zyxwv 987","series":3,"reps":6}]}]}
        """, context: context)
        let id = try #require(model.review?.days.first?.items.first?.id)
        var form = ExerciseDraft()
        form.name = "Zyxwv 987"
        let created = form.insert(in: context)
        try context.save()
        model.review?.include(created.libraryValue, for: id)
        let question = try #require(model.review?.days.first?.items.first)
        #expect(question.needsDecision && question.suggestedKey == created.key)
        model.review?.accept(id)
        #expect(model.review?.newExerciseNames == [])
        model.review?.create(id, name: " ZYXWV 987 ")
        #expect(model.review?.resolution(forName: form.name) == .library(created.key))
        _ = try model.save(context: context, programSink: PendingProgramSink(), asProgram: false, now: canvasToday)
        let reopened = ModelContext(context.container)
        #expect(try reopened.fetch(FetchDescriptor<Exercise>()).filter { ExerciseDraft.matches(form.name, exercise: $0) }.count == 1)
        let item = try #require(try reopened.fetch(FetchDescriptor<Routine>()).first?.sortedItems.first)
        #expect(item.exercise?.key == created.key)
        #expect(item.specs.map(\.reps) == [6, 6, 6])
    }
}

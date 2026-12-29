import Foundation
import SwiftData
import CenitCore
import CenitDesign
import CenitImport

/// El flujo de Importar plan v3: de dónde viene → con tu IA o desde otra app → revisa tu plan.
@MainActor
@Observable
final class ImportModel {
    enum Step: Hashable {
        case origin, ai, file, review
    }

    /// Qué pasó al leer lo pegado.
    enum ReadState: Equatable {
        case idle
        case reading(PlanReaderKind)
        case failed(PlanReadError)
    }

    /// El archivo elegido en "Desde otra app".
    struct PickedFile: Equatable {
        var name: String
        var plan: ImportedPlan
        var summary: CSVSummary
    }

    var step: Step
    /// De dónde se llegó a la revisión (para "Atrás").
    private(set) var reviewSource: Step = .ai
    private var readingID: UUID?
    private(set) var expectedApp: CSVApp?
    var fromApp: CSVApp = .strong {
        didSet {
            guard oldValue != fromApp else { return }
            file = nil
            fileError = nil
            expectedApp = nil
        }
    }
    var pastedText = ""
    var readState: ReadState = .idle
    var file: PickedFile?
    var fileError: PlanReadError?
    var bringHistory = true
    var bringRoutines = true
    var review: ImportReview?
    var promptCopied = false

    let importer: PlanImporter
    private let library: () -> [LibraryExercise]

    init(step: Step = .origin, importer: PlanImporter = ConnectorServices.importer(),
         library: @escaping () -> [LibraryExercise]) {
        self.step = step
        self.importer = importer
        self.library = library
    }

    /// CR: una rutina que pasó otra persona: directo a revisar, y de ahí se cierra (no hay paso anterior).
    init(shared plan: ImportedPlan, library: @escaping () -> [LibraryExercise]) {
        step = .review
        importer = ConnectorServices.importer()
        self.library = library
        review = ImportReview(plan: plan, library: library())
    }

    var isShared: Bool { review?.plan.origin == .shared }

    /// El paso de la barra de arriba (0 traer, 1 revisar).
    var progressIndex: Int { step == .review ? 1 : 0 }

    var freeTextAvailability: PlanReaderAvailability { importer.freeTextAvailability }

    // MARK: Navegar

    func go(_ step: Step) {
        readingID = nil
        if isReading { readState = .idle }
        if step == .review { reviewSource = self.step == .review ? reviewSource : self.step }
        self.step = step
    }

    /// "Atrás": de la revisión al paso de donde vino; de IA o archivo al origen.
    func back() {
        readingID = nil
        if isReading { readState = .idle }
        switch step {
        case .review: step = reviewSource
        case .ai, .file: step = .origin
        case .origin: break
        }
    }

    // MARK: Con tu IA

    var prompt: String { Cenit1Prompt.text(english: AppLanguage.isEnglish) }

    /// Lee lo pegado: primero el bloque cenit-1 y si no hay, texto libre con Foundation Models.
    func read(_ text: String) async {
        let id = UUID()
        readingID = id
        pastedText = text
        let isBlock = PlanImporter.hasCenit1Block(text)
        readState = .reading(isBlock ? .cenit1 : (importer.freeText?.kind ?? .localModel))
        let outcome = await importer.read(text)
        guard readingID == id else { return }
        readingID = nil
        switch outcome {
        case .plan(let plan):
            readState = .idle
            review = ImportReview(plan: plan, library: library())
            go(.review)
        case .failed(let error):
            readState = .failed(error)
        }
    }

    var isReading: Bool { if case .reading = readState { true } else { false } }

    // MARK: Desde otra app

    func pick(fileNamed name: String, contents text: String) {
        do {
            // Strong no siempre dice la unidad: sin columna, es la que la persona usa en Cénit.
            let plan = try CSVImport.read(text, unitIsPounds: WeightDisplay.unit == .pounds, library: library())
            guard let summary = CSVImport.summary(of: plan) else { throw PlanReadError.unknownCSV }
            let expected = fromApp
            fromApp = summary.app
            expectedApp = expected == summary.app ? nil : expected
            file = PickedFile(name: name, plan: plan, summary: summary)
            fileError = nil
        } catch {
            file = nil
            fileError = (error as? PlanReadError) ?? .unknownCSV
        }
    }

    var canReviewFile: Bool {
        guard let file else { return false }
        return (bringHistory && !file.plan.history.isEmpty) || (bringRoutines && !file.plan.routines.isEmpty)
    }

    /// "Revisar": lo que se eligió traer del archivo.
    func reviewFile() {
        guard canReviewFile, let file else { return }
        var plan = file.plan
        if !bringRoutines { plan.routines = [] }
        if !bringHistory { plan.history = [] }
        review = ImportReview(plan: plan, library: library())
        go(.review)
    }

    // MARK: Guardar

    func save(context: ModelContext, programSink: any ProgramSink, asProgram: Bool, now: Date, reviewedNewSessions: Int? = nil) throws -> ImportSaveResult? {
        guard let review, review.canSave else { return nil }
        let options = ImportSaveOptions(routines: !review.days.isEmpty, history: !review.plan.history.isEmpty, program: asProgram, reviewedNewSessions: reviewedNewSessions)
        return try ImportSaver(context: context, programSink: programSink, now: now).save(review, options: options)
    }
}

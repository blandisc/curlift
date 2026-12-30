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
            cancelFileRead()
            pendingFile = nil
            file = nil
            fileError = nil
            expectedApp = nil
        }
    }
    var focusEditor = false
    var pastedText = ""
    private var reviewedText: String?
    var readState: ReadState = .idle
    var file: PickedFile?
    var fileError: PlanReadError?
    private var pendingFile: (name: String, contents: String)?
    private(set) var fileTask: Task<Void, Never>?
    var needsFileUnit: Bool { pendingFile != nil }

    enum FileResult: Equatable {
        case needsUnit(String)
        case picked(String)
        case failed(PlanReadError)
    }

    var fileResult: FileResult? {
        if let pendingFile { return .needsUnit(pendingFile.name) }
        if let file { return .picked(file.name) }
        return fileError.map(FileResult.failed)
    }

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
        cancelFileRead()
        readingID = nil
        if isReading { readState = .idle }
        if step == .review { reviewSource = self.step == .review ? reviewSource : self.step }
        self.step = step
    }

    /// "Atrás": de la revisión al paso de donde vino; de IA o archivo al origen.
    func back() {
        cancelFileRead()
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
        if text == reviewedText, reviewSource == .ai, let previous = review {
            if previous.exerciseCount == 0 {
                review = ImportReview(plan: previous.plan, library: previous.library)
            }
            readState = .idle
            pastedText = text
            go(.review)
            return
        }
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
            reviewedText = text
            readState = .idle
            review = ImportReview(plan: plan, library: library())
            go(.review)
        case .failed(let error):
            readState = .failed(error)
        }
    }

    var isReading: Bool { if case .reading = readState { true } else { false } }

    // MARK: Desde otra app

    private func cancelFileRead() {
        fileTask?.cancel()
        fileTask = nil
    }

    func pick(_ url: URL) {
        readFile {
            let scoped = url.startAccessingSecurityScopedResource()
            defer { if scoped { url.stopAccessingSecurityScopedResource() } }
            let text = (try? String(contentsOf: url, encoding: .utf8)) ?? (try? String(contentsOf: url, encoding: .isoLatin1)) ?? ""
            return (url.lastPathComponent, text)
        }
    }

    func chooseFileUnit(_ unit: MassUnit?) {
        guard let pendingFile else { return }
        guard let unit else { self.pendingFile = nil; return }
        readFile(unit: unit) { pendingFile }
    }

    /// SwiftData se consulta aquí. Leer el archivo y analizarlo, incluso al confirmar la unidad, va fuera de la pantalla.
    private func readFile(unit: MassUnit? = nil, load: @escaping @Sendable () -> (String, String)) {
        cancelFileRead()
        let entries = library()
        fileTask = Task {
            let (name, text, result) = await Task.detached {
                let (name, text) = load()
                return (name, text, Self.parse(name, text, unit: unit, library: entries))
            }.value
            guard !Task.isCancelled else { return }
            fileTask = nil
            apply(result, name: name, contents: text)
        }
    }

    /// Los ejemplos y las pruebas ya tienen el contenido en memoria.
    func pick(fileNamed name: String, contents text: String, unit: MassUnit? = nil) {
        cancelFileRead()
        apply(Self.parse(name, text, unit: unit, library: library()), name: name, contents: text)
    }

    nonisolated private static func parse(_ name: String, _ text: String, unit: MassUnit?,
                                          library: [LibraryExercise]) -> Result<PickedFile, PlanReadError> {
        do {
            let plan = try CSVImport.read(text, unitIsPounds: unit.map { $0 == .pounds }, library: library)
            guard let summary = CSVImport.summary(of: plan) else { return .failure(.unknownCSV) }
            guard !plan.history.isEmpty || !plan.routines.isEmpty else { return .failure(.emptyCSV) }
            return .success(PickedFile(name: name, plan: plan, summary: summary))
        } catch {
            return .failure(error)
        }
    }

    private func apply(_ result: Result<PickedFile, PlanReadError>, name: String, contents text: String) {
        pendingFile = nil
        file = nil
        fileError = nil
        expectedApp = nil
        bringHistory = false
        bringRoutines = false
        switch result {
        case .success(let picked):
            let expected = fromApp
            fromApp = picked.summary.app
            expectedApp = expected == fromApp ? nil : expected
            bringHistory = !picked.plan.history.isEmpty
            bringRoutines = !picked.plan.routines.isEmpty
            file = picked
        case .failure(.missingWeightUnit):
            pendingFile = (name, text)
        case .failure(let error):
            fileError = error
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
        if reviewSource == .file, review?.plan.routines == plan.routines, (review?.exerciseCount ?? 0) > 0 {
            review?.updateHistory(plan.history)
        } else {
            reviewedText = nil
            review = ImportReview(plan: plan, library: library())
        }
        go(.review)
    }

    // MARK: Guardar

    func save(context: ModelContext, programSink: any ProgramSink, asProgram: Bool, now: Date, reviewedNewSessions: Int? = nil,
              replacingRunID: String? = nil) throws -> ImportSaveResult? {
        guard let review, review.canSave else { return nil }
        let options = ImportSaveOptions(routines: !review.days.isEmpty, history: !review.plan.history.isEmpty, program: asProgram,
                                        reviewedNewSessions: reviewedNewSessions, replacingRunID: replacingRunID)
        return try ImportSaver(context: context, programSink: programSink, now: now).save(review, options: options)
    }
}

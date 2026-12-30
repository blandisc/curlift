import Foundation
import SwiftData
import CenitCore
import CenitDesign
import CenitImport

/// "Revisa tu plan" como valor: el plan leído, el empate de cada ejercicio con la biblioteca y lo que la persona
/// decide (confirmar, cambiar, crear, editar series, cambiar el tipo del día). `ImportSaver` lo guarda.
struct ImportReview: Equatable {
    /// Qué ejercicio de la biblioteca es (o si se crea).
    enum Resolution: Hashable {
        /// Falta decidir: "¿Es este?" o "No está en la biblioteca".
        case pending
        case library(String)
        /// Se crea con este nombre.
        case create(String)
    }

    /// Cómo se ve en la lista.
    enum State: Equatable { case ok, confirm, new }

    struct Item: Identifiable, Equatable {
        var exercise: ImportedExercise
        var match: ExerciseMatch
        var resolution: Resolution

        var id: UUID { exercise.id }

        var state: State {
            switch resolution {
            case .pending: if case .confirm = match { .confirm } else { .new }
            case .library: .ok
            case .create: .new
            }
        }

        /// La sugerencia ("¿Es este?").
        var suggestedKey: String? { match.key }

        var artworkKey: String? {
            switch resolution {
            case .library(let key): key
            case .create: nil
            case .pending: suggestedKey
            }
        }

        /// Falta lo obligatorio: series, o reps en una serie que no es por tiempo.
        var missingSets: Bool { exercise.workingSets.isEmpty }
        var missingReps: Bool { exercise.workingSets.contains { !$0.kind.isTimed && $0.kind != .amrap && ($0.reps ?? 0) == 0 } }
        var hasProblem: Bool { missingSets || missingReps }
        var needsDecision: Bool { resolution == .pending }
    }

    struct Day: Identifiable, Equatable {
        var id: UUID
        var number: Int
        var name: String
        var type: ImportedTrainingType
        var typeNeedsConfirmation: Bool
        var items: [Item]

        /// El nombre con que se guarda la rutina: el del día, o "Día 1".
        var displayName: String {
            let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
            return trimmed.isEmpty ? String(localized: "Día \(number)") : trimmed
        }
    }

    private(set) var plan: ImportedPlan
    var days: [Day]
    private(set) var library: [LibraryExercise]
    private(set) var matcher: ExerciseMatcher

    init(plan: ImportedPlan, library: [LibraryExercise]) {
        self.plan = plan
        self.library = library
        matcher = ExerciseMatcher(library: library)
        let matcher = self.matcher
        days = plan.routines.enumerated().map { n, routine in
            Day(id: routine.id, number: n + 1, name: routine.name, type: routine.type, typeNeedsConfirmation: routine.typeNeedsConfirmation,
                items: routine.exercises.map { exercise in
                    let known = exercise.libraryKey.flatMap { key in library.contains { $0.key == key } ? key : nil }
                    let match = known.map { ExerciseMatch.recognized(key: $0) } ?? matcher.match(exercise.name)
                    let resolution: Resolution = if case .recognized(let key) = match { .library(key) } else { .pending }
                    return Item(exercise: exercise, match: match, resolution: resolution)
                })
        }
    }

    static func == (lhs: ImportReview, rhs: ImportReview) -> Bool { lhs.plan == rhs.plan && lhs.days == rhs.days }

    /// Cambiar solo el interruptor de historial conserva las rutinas corregidas.
    mutating func updateHistory(_ history: [ImportedWorkout]) { plan.history = history }

    // MARK: Cuentas

    var exerciseCount: Int { days.reduce(0) { $0 + $1.items.count } }
    /// Lo que falta confirmar o crear.
    var pendingCount: Int { days.reduce(0) { $0 + $1.items.filter(\.needsDecision).count } }
    var problemCount: Int { days.reduce(0) { $0 + $1.items.filter(\.hasProblem).count } }
    /// Se puede guardar: todo decidido, sin faltantes y con al menos un ejercicio (o historial).
    var canSave: Bool { pendingCount == 0 && problemCount == 0 && (exerciseCount > 0 || !plan.history.isEmpty) }

    var newExerciseNames: [String] {
        var seen = Set<String>()
        return days.flatMap(\.items).compactMap { item -> String? in
            guard case .create(let name) = item.resolution, seen.insert(ExerciseMatcher.normalize(name)).inserted else { return nil }
            return name
        }
    }

    func entry(_ key: String?) -> LibraryExercise? { key.flatMap { k in library.first { $0.key == k } } }

    /// El nombre en la biblioteca (en el idioma de la app) o el escrito.
    func displayName(_ item: Item) -> String {
        switch item.resolution {
        case .library(let key): entry(key).map { AppLanguage.pick(es: $0.name, en: $0.nameEN) } ?? item.exercise.name
        case .create(let name): name
        case .pending: entry(item.suggestedKey).map { AppLanguage.pick(es: $0.name, en: $0.nameEN) } ?? item.exercise.name
        }
    }

    /// Lo que se decidió para un nombre escrito (para el historial del CSV).
    func resolution(forName name: String) -> Resolution? {
        let folded = ExerciseMatcher.normalize(name)
        return days.flatMap(\.items).first { ExerciseMatcher.normalize($0.exercise.name) == folded }?.resolution
    }

    // MARK: Decidir

    private mutating func update(_ id: UUID, _ change: (inout Item) -> Void) {
        for d in days.indices {
            if let i = days[d].items.firstIndex(where: { $0.id == id }) { change(&days[d].items[i]) }
        }
    }

    /// "Sí" (es el sugerido) o "Crear" (el nuevo con el nombre escrito). Lo mismo para el mismo nombre en otros días.
    mutating func accept(_ id: UUID) {
        guard let item = days.flatMap(\.items).first(where: { $0.id == id }) else { return }
        if case .confirm(let key, _) = item.match { choose(id, key: key) }
        else { create(id, name: item.exercise.name) }
    }

    /// "Cambiar": otro de la biblioteca.
    mutating func choose(_ id: UUID, key: String) {
        guard let item = days.flatMap(\.items).first(where: { $0.id == id }) else { return }
        resolveAll(like: item, with: .library(key))
    }

    /// "Crear con detalles": el ejercicio ya se creó con Nuevo ejercicio; entra a la biblioteca de la revisión y se elige.
    mutating func adopt(_ exercise: LibraryExercise, for id: UUID) {
        include(exercise, for: id)
        choose(id, key: exercise.key)
    }

    /// El alta ya se guardó. Si cierras la hoja, queda como sugerencia sin aplicar las ediciones.
    mutating func include(_ exercise: LibraryExercise, for id: UUID) {
        if !library.contains(where: { $0.key == exercise.key }) {
            library.append(exercise)
            matcher = ExerciseMatcher(library: library)
        }
        for d in days.indices {
            for i in days[d].items.indices {
                let item = days[d].items[i]
                if item.needsDecision, item.id == id || ExerciseDraft.sameName(item.exercise.name, exercise.name) {
                    days[d].items[i].match = .confirm(key: exercise.key, score: 1)
                }
                if case .create(let name) = item.resolution, ExerciseDraft.sameName(name, exercise.name) {
                    days[d].items[i].resolution = .library(exercise.key)
                }
            }
        }
    }

    func existingExercise(named name: String) -> LibraryExercise? {
        library.first { ExerciseDraft.sameName(name, $0.name) || (!$0.nameEN.isEmpty && ExerciseDraft.sameName(name, $0.nameEN)) }
    }

    /// "Cambiar": crear uno nuevo con otro nombre.
    mutating func create(_ id: UUID, name: String) {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, let item = days.flatMap(\.items).first(where: { $0.id == id }) else { return }
        if let existing = existingExercise(named: trimmed) { choose(id, key: existing.key) }
        else { resolveAll(like: item, with: .create(trimmed)) }
    }

    private mutating func resolveAll(like item: Item, with resolution: Resolution) {
        let folded = ExerciseMatcher.normalize(item.exercise.name)
        for d in days.indices {
            for i in days[d].items.indices where days[d].items[i].id == item.id
                || (ExerciseMatcher.normalize(days[d].items[i].exercise.name) == folded && days[d].items[i].resolution == .pending) {
                days[d].items[i].resolution = resolution
            }
        }
    }

    /// Editar antes de guardar: series, reps y peso de trabajo (los calentamientos se quedan).
    mutating func edit(_ id: UUID, sets count: Int, reps: Int?, seconds: Int?, weight: Double?) {
        update(id) { item in
            let warmups = item.exercise.sets.filter { $0.kind == .warmup }
            var template = item.exercise.workingSets.first ?? ImportedSet(reps: reps)
            if let seconds, template.kind.isTimed { template.seconds = seconds } else { template.reps = reps }
            template.weight = weight
            let count = max(0, count)
            var working = item.exercise.workingSets
            if working.count > count { working = Array(working.prefix(count)) }
            while working.count < count { working.append(template) }
            working = working.map { set in
                var set = set
                if set.kind.isTimed { set.seconds = seconds ?? set.seconds } else { set.reps = reps }
                set.weight = weight
                return set
            }
            item.exercise.sets = warmups + working
            if let reps, let range = item.exercise.repRange, !(range.min...range.max).contains(reps) { item.exercise.repRange = nil }
        }
    }

    /// El editor enseña la primera serie como referencia. Solo propaga campos modificados.
    /// Una repetición faltante se completa sin reemplazar las demás ni tocar los pesos.
    mutating func applyEditor(_ id: UUID, count: Int, reps: Int, seconds: Int, weight: Double) {
        guard let item = days.flatMap(\.items).first(where: { $0.id == id }) else { return }
        guard let first = item.exercise.workingSets.first else {
            edit(id, sets: count, reps: reps, seconds: nil, weight: weight > 0 ? weight : nil)
            return
        }
        let changedReps = !item.missingReps && !first.kind.isTimed && reps != (first.reps ?? item.exercise.repRange?.min ?? 10)
        let changedTime = first.kind.isTimed && seconds != (first.seconds ?? 45)
        let changedWeight = weight != (first.weight ?? 0)
        update(id) { current in
            var seen = 0
            var result = current.exercise.sets.filter { set in
                guard set.kind.isWorking else { return true }
                seen += 1
                return seen <= count
            }
            if count > seen { result.append(contentsOf: repeatElement(first, count: count - seen)) }
            var assignedReps = false
            for i in result.indices where result[i].kind.isWorking {
                if changedWeight { result[i].weight = weight > 0 ? weight : nil }
                if result[i].kind.isTimed {
                    if changedTime { result[i].seconds = seconds }
                } else if changedReps || (result[i].kind != .amrap && (result[i].reps ?? 0) == 0) {
                    result[i].reps = max(1, reps)
                    assignedReps = true
                }
            }
            current.exercise.sets = result
            if assignedReps, let range = current.exercise.repRange,
               max(1, reps) < range.min || max(1, reps) > range.max {
                current.exercise.repRange = nil
            }
        }
    }

    mutating func remove(_ id: UUID) {
        for d in days.indices { days[d].items.removeAll { $0.id == id } }
    }

    mutating func setType(_ dayID: UUID, _ type: ImportedTrainingType) {
        guard let d = days.firstIndex(where: { $0.id == dayID }) else { return }
        days[d].type = type
        days[d].typeNeedsConfirmation = false
    }

    mutating func rename(_ dayID: UUID, _ name: String) {
        guard let d = days.firstIndex(where: { $0.id == dayID }) else { return }
        days[d].name = name
    }
}

extension LibraryExercise {
    /// La biblioteca de SwiftData como valores para el empate.
    @MainActor
    static func all(in context: ModelContext) -> [LibraryExercise] {
        ((try? context.fetch(FetchDescriptor<Exercise>(sortBy: [SortDescriptor(\.name)]))) ?? []).map {
            LibraryExercise(key: $0.key, name: $0.name, nameEN: $0.nameEN, load: $0.loadKindRaw)
        }
    }
}

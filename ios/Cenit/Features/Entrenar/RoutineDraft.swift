import Foundation
import SwiftData
import CenitCore
import CenitDesign

/// Qué se abre en Editar rutina: una rutina guardada o una nueva ("+" y "Nueva rutina").
enum RoutineEditorTarget: Hashable, Identifiable {
    case edit(String)
    case new
    case newWithExercise(String)

    @MainActor
    func newDraft(context: ModelContext, now: Date) -> RoutineDraft {
        var draft = RoutineDraft()
        if case .newWithExercise(let key) = self, let exercise = LibraryActions.exercise(key, in: context) {
            let history = TrainingHistory(context: context, before: now)
            draft.add(exercise, last: history.lastTop(of: key))
        }
        return draft
    }

    @MainActor
    func commit(_ draft: RoutineDraft, into existing: Routine?, context: ModelContext, now: Date,
                target: (any SaveTarget)? = nil) -> Bool {
        if case .edit(let key) = self {
            guard let existing, existing.key == key, draft.canUpdate(existing) else { return false }
        }
        // Aislar cambios previos para que la reversión solo afecte al editor.
        guard !context.hasChanges || context.saveOrReport() else { return false }
        let result = draft.save(into: existing, context: context, now: now, persists: false)
        guard result.sortedItems.count == draft.items.count else {
            context.rollback()
            return false
        }
        return SaveProblems.current.saveDraft(target ?? context, revert: { context.rollback() })
    }

    var id: String {
        switch self {
        case .edit(let key): key
        case .new: "nueva"
        case .newWithExercise(let key): "nueva-\(key)"
        }
    }
}

/// Una rutina mientras se edita (valor, sin SwiftData). "Listo" la guarda (`save`); "Cancelar" la tira.
struct RoutineDraft: Equatable {
    struct DraftSet: Identifiable, Equatable {
        var id = UUID()
        var kind: SetKind = .normal
        var side: SetSide = .both
        var weight: Double = 0
        var reps: Int = 10
        var seconds: Int = 45
        var targetRPE: Double?
        var dropWeights: [Double] = []

        init(spec: SetSpec) {
            kind = spec.kind
            side = spec.side
            weight = spec.weight
            reps = spec.reps ?? 0
            seconds = max(Self.minimumSeconds, spec.seconds ?? 45)
            targetRPE = spec.targetRPE
            dropWeights = spec.dropWeights
        }

        /// Una serie por tiempo dura al menos 5 s (T1-B: el editor no acepta 0 s).
        static let minimumSeconds = 5

        var spec: SetSpec {
            SetSpec(kind: kind, weight: weight, reps: kind.isTimed ? nil : reps, side: side,
                    seconds: kind.isTimed ? max(Self.minimumSeconds, seconds) : nil,
                    targetRPE: targetRPE, dropWeights: kind == .drop ? dropWeights : [])
        }
    }

    struct DraftItem: Identifiable, Equatable {
        var id = UUID()
        /// El ejercicio de la rutina que se está editando (nil si se agregó ahora).
        var source: PersistentIdentifier?
        var exerciseKey: String
        var name: String
        var muscle: MuscleGroup
        var loadKind: LoadKind
        var isBodyweight: Bool
        var measure: ExerciseMeasure = .weightAndReps
        var supersetGroup: Int?
        /// Al cambiar el peso de un drop, sus tramos lo siguen en la misma proporción (T2-C): nunca se quedan en 0 kg ni más
        /// pesados que la serie.
        var sets: [DraftSet] {
            didSet {
                for i in sets.indices where sets[i].kind == .drop {
                    guard let old = oldValue.first(where: { $0.id == sets[i].id }), abs(old.weight - sets[i].weight) > 1e-9 else { continue }
                    sets[i].dropWeights = SetSpec.followingDrops(sets[i].dropWeights, from: old.weight, to: sets[i].weight,
                                                                 equipment: loadKind.equipment).map(Weight.clean)
                }
            }
        }
        var note: String = ""
        var originalNote: String = ""
        var progression: ProgressionRule?
        var repRange: ClosedRange<Int>?
        /// El descanso del ejercicio (`Exercise.restSetting`). Nil: el general.
        var restSetting: RestSetting?
        /// "Tú decides" en Cómo sube: sin regla.
        var isManualProgression = false
        /// El Training Max elegido para "% del Training Max". Nil: se estima del historial.
        var trainingMax: Double?

        var workingSets: [DraftSet] { sets.filter { $0.kind.isWorking } }
    }

    /// La clave de la rutina guardada; nil si es nueva.
    var key: String?
    var name: String
    var type: TrainingType
    /// Días en que toca (1 = lunes … 7 = domingo).
    var weekdays: Set<Int>
    var items: [DraftItem]
    private var originalRows: Set<PersistentIdentifier> = []
    private(set) var brokenRow: Int?

    /// Minutos y series de la rutina antes de editar (para ajustar su estimado).
    var originalMinutes: Int?
    var originalEstimate: Int?

    /// Una fila que no llegó al editor o cambió mientras estaba abierto nunca equivale a «Quitar».
    func canUpdate(_ routine: Routine) -> Bool {
        let current = routine.items ?? []
        return key == routine.key && brokenRow == nil && current.allSatisfy { $0.exercise != nil }
            && originalRows == Set(current.map(\.persistentModelID))
    }

    /// Una rutina nueva y vacía.
    init(type: TrainingType = .empuje) {
        name = ""
        self.type = type
        weekdays = []
        items = []
    }

    init(routine: Routine) {
        key = routine.key
        name = routine.localizedName
        type = routine.trainingType
        weekdays = routine.weekdays
        let rows = routine.sortedItems
        originalRows = Set(rows.map(\.persistentModelID))
        brokenRow = rows.firstIndex { $0.exercise == nil }.map { $0 + 1 }
        items = rows.compactMap { item in
            guard let exercise = item.exercise else { return nil }
            let note = item.localizedNote ?? ""
            return DraftItem(source: item.persistentModelID, exerciseKey: exercise.key, name: exercise.localizedName, muscle: exercise.muscle,
                             loadKind: exercise.loadKind, isBodyweight: exercise.isBodyweight, measure: exercise.measure, supersetGroup: item.supersetGroup,
                             sets: item.specs.map(DraftSet.init(spec:)), note: note, originalNote: note, progression: item.progression,
                             repRange: item.repRange, restSetting: exercise.restSetting, isManualProgression: item.isManualProgression,
                             trainingMax: item.trainingMax)
        }
        originalMinutes = routine.estimatedMinutes
        originalEstimate = Self.estimate(items)
    }

    /// Una copia para "Duplicar": otro nombre, sin días. Si ya hay una copia, "(copia 2)", "(copia 3)"…
    func copy(existing: [String] = []) -> RoutineDraft {
        var copy = self
        copy.key = nil
        copy.originalRows = []
        copy.brokenRow = nil
        copy.name = Self.copyName(name, existing: existing)
        copy.weekdays = []
        copy.items = items.map { item in
            var new = item
            new.id = UUID()
            new.source = nil
            return new
        }
        return copy
    }

    /// "Duplicar": la copia ya guardada, con lo escrito sobre la rutina.
    @discardableResult
    @MainActor
    static func duplicate(_ routine: Routine, existing: [String], context: ModelContext, now: Date) -> Routine {
        let copy = RoutineDraft(routine: routine).copy(existing: existing).save(into: nil, context: context, now: now, persists: false)
        RoutineNotes.copy(from: routine.key, to: copy.key, in: context, now: now)
        context.saveOrReport()
        return copy
    }

    /// "Empuje B (copia)" o, si ya existe, "Empuje B (copia 2)", "(copia 3)"…
    static func copyName(_ name: String, existing: [String]) -> String {
        let taken = Set(existing.map(normalized))
        let first = String(localized: "\(name) (copia)")
        guard taken.contains(normalized(first)) else { return first }
        var number = 2
        while taken.contains(normalized(String(localized: "\(name) (copia \(number))"))) { number += 1 }
        return String(localized: "\(name) (copia \(number))")
    }

    /// El nombre para comparar: sin espacios a los lados y sin distinguir mayúsculas ni acentos.
    static func normalized(_ name: String) -> String {
        name.trimmingCharacters(in: .whitespacesAndNewlines).folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil)
    }

    var isNew: Bool { key == nil }
    var trimmedName: String { name.trimmingCharacters(in: .whitespacesAndNewlines) }
    var canSave: Bool { !trimmedName.isEmpty && brokenRow == nil }
    var workingSetCount: Int { items.reduce(0) { $0 + $1.workingSets.count } }

    // MARK: Minutos

    /// Segundos por serie, con su descanso automático: trabajo (40 s + 2:00) y calentamiento (30 s + 1:00).
    static let secondsPerWorkingSet = 160
    static let secondsPerWarmup = 90

    static func estimate(_ items: [DraftItem]) -> Int {
        let seconds = items.reduce(0) { total, item in
            total + item.sets.reduce(0) { $0 + ($1.kind.isWorking ? secondsPerWorkingSet : secondsPerWarmup) }
        }
        return seconds / 60
    }

    /// Los minutos estimados: si la rutina ya existía, se ajusta su número con lo que cambió; si es nueva, se estima.
    /// Se redondea a 5 (como "55 min").
    var estimatedMinutes: Int {
        let raw: Int
        if let originalMinutes, let originalEstimate {
            raw = originalMinutes + Self.estimate(items) - originalEstimate
        } else {
            raw = Self.estimate(items)
        }
        guard !items.isEmpty else { return 0 }
        return max(5, Int((Double(raw) / 5).rounded()) * 5)
    }

    // MARK: Ejercicios

    mutating func move(_ id: UUID, to target: UUID) {
        guard let from = items.firstIndex(where: { $0.id == id }), let to = items.firstIndex(where: { $0.id == target }), from != to else { return }
        let item = items.remove(at: from)
        items.insert(item, at: to)
        normalizeSupersets()
    }

    mutating func move(_ id: UUID, by offset: Int) {
        guard let from = items.firstIndex(where: { $0.id == id }) else { return }
        let to = from + offset
        guard items.indices.contains(to) else { return }
        items.swapAt(from, to)
        normalizeSupersets()
    }

    mutating func remove(_ id: UUID) {
        items.removeAll { $0.id == id }
        normalizeSupersets()
    }

    /// "Unir en superserie con el siguiente".
    mutating func joinWithNext(_ id: UUID) {
        guard let index = items.firstIndex(where: { $0.id == id }), items.indices.contains(index + 1) else { return }
        let group = items[index].supersetGroup ?? (items.compactMap(\.supersetGroup).max() ?? 0) + 1
        let other = items[index + 1].supersetGroup
        for i in items.indices where i == index || i == index + 1 || (other != nil && items[i].supersetGroup == other) {
            items[i].supersetGroup = group
        }
        normalizeSupersets()
    }

    /// "Separar" una superserie.
    mutating func separate(group: Int) {
        for i in items.indices where items[i].supersetGroup == group { items[i].supersetGroup = nil }
    }

    /// Una superserie es una racha de ejercicios seguidos con el mismo grupo. Lo que quede suelto deja de serlo y un grupo
    /// partido en dos se vuelve dos grupos.
    mutating func normalizeSupersets() {
        var next = (items.compactMap(\.supersetGroup).max() ?? 0) + 1
        var seen: Set<Int> = []
        var i = 0
        while i < items.count {
            guard let group = items[i].supersetGroup else { i += 1; continue }
            var j = i
            while j + 1 < items.count, items[j + 1].supersetGroup == group { j += 1 }
            if i == j {
                items[i].supersetGroup = nil
            } else if seen.contains(group) {
                for k in i...j { items[k].supersetGroup = next }
                seen.insert(next)
                next += 1
            } else {
                seen.insert(group)
            }
            i = j + 1
        }
    }

    /// ¿Es parte de una superserie y no el último? (No descansa: pasa al siguiente.)
    func restsInSuperset(_ id: UUID) -> Bool {
        guard let index = items.firstIndex(where: { $0.id == id }), let group = items[index].supersetGroup else { return false }
        return items.indices.contains(index + 1) && items[index + 1].supersetGroup == group
    }

    /// Agrega un ejercicio de la biblioteca al final: 3 series como la última vez (o 3 × 10 sin peso).
    mutating func add(_ exercise: Exercise, last: SetPerformance?) {
        let spec = exercise.defaultSpec(last: last, seconds: nil)
        items.append(DraftItem(exerciseKey: exercise.key, name: exercise.localizedName, muscle: exercise.muscle,
                               loadKind: exercise.loadKind, isBodyweight: exercise.isBodyweight, measure: exercise.measure,
                               sets: Array(repeating: DraftSet(spec: spec), count: 3).map { var s = $0; s.id = UUID(); return s },
                               restSetting: exercise.restSetting))
    }

    /// "Agregar serie": copia la última (como serie normal si la última era de calentamiento).
    mutating func addSet(to id: UUID) {
        guard let index = items.firstIndex(where: { $0.id == id }) else { return }
        var set = items[index].sets.last ?? DraftSet(spec: .work(0, reps: 10))
        if items[index].sets.isEmpty, items[index].measure.isTimed { set.kind = .timed }
        set.id = UUID()
        if set.kind == .warmup { set.kind = .normal }
        items[index].sets.append(set)
    }

    /// Cambia el tipo de una serie. Un drop nace con un tramo al 60 % del peso, redondeado a lo que existe; sin peso
    /// todavía, el tramo llega cuando se escribe el peso (antes quedaba en 0 kg).
    mutating func setKind(_ kind: SetKind, item id: UUID, set setID: UUID) {
        guard let i = items.firstIndex(where: { $0.id == id }), let j = items[i].sets.firstIndex(where: { $0.id == setID }) else { return }
        items[i].sets[j].kind = kind
        let set = items[i].sets[j]
        if kind == .drop, set.dropWeights.isEmpty || !SetSpec.isValidDrop(set.weight, set.dropWeights) {
            items[i].sets[j].dropWeights = SetSpec.followingDrops([], from: 0, to: set.weight, equipment: items[i].loadKind.equipment)
                .map(Weight.clean)
        }
    }

    // MARK: Guardar

    /// Guarda en SwiftData: cambia la rutina (o crea una) con su nombre, tipo, días, ejercicios, series y descansos.
    /// Un día es de una sola rutina: si se eligió un día de otra, pasa a esta.
    @discardableResult
    @MainActor
    /// - Parameter persists: en falso, quien llama guarda todo junto al final (importar: o entra completo o no entra).
    func save(into existing: Routine?, context: ModelContext, now: Date = .now, persists: Bool = true) -> Routine {
        let name = trimmedName.isEmpty ? String(localized: "Rutina nueva") : trimmedName
        let routine: Routine
        if let existing {
            guard canUpdate(existing) else { return existing }
            routine = existing
            if AppLanguage.isEnglish { routine.nameEN = name } else { routine.name = name }
        } else {
            routine = Routine(key: UUID().uuidString, name: name, nameEN: name, type: type, estimatedMinutes: 0)
            routine.createdAt = now
            context.insert(routine)
        }
        routine.toneRaw = type.rawValue
        routine.estimatedMinutes = estimatedMinutes
        if !weekdays.isEmpty {
            let others = (try? context.fetch(FetchDescriptor<Routine>())) ?? []
            for other in others where other.key != routine.key && !other.weekdays.isDisjoint(with: weekdays) {
                other.weekdays = other.weekdays.subtracting(weekdays)
            }
        }
        routine.weekdays = weekdays

        let current = routine.items ?? []
        let kept = Set(items.compactMap(\.source))
        let removed = originalRows.subtracting(kept)
        for item in current where removed.contains(item.persistentModelID) { context.delete(item) }
        var result: [RoutineExercise] = []
        for (order, draft) in items.enumerated() {
            let key = draft.exerciseKey
            guard let exercise = try? context.fetch(FetchDescriptor<Exercise>(predicate: #Predicate { $0.key == key })).first else { continue }
            let entry: RoutineExercise
            if let source = draft.source, let found = current.first(where: { $0.persistentModelID == source }) {
                entry = found
                entry.exercise = exercise
                for set in entry.sets ?? [] { context.delete(set) }
                entry.sets = []
            } else {
                entry = RoutineExercise(order: order, exercise: exercise, progression: draft.progression, repRange: draft.repRange)
                context.insert(entry)
            }
            entry.order = order
            entry.supersetGroup = draft.supersetGroup
            // Cómo sube: la regla (o "Tú decides"), su rango y el Training Max.
            entry.setProgression(draft.progression, manual: draft.isManualProgression)
            if case .doubleProgression(let minReps, let maxReps, _)? = draft.progression, !draft.isManualProgression {
                entry.minReps = minReps
                entry.maxReps = maxReps
            } else {
                entry.minReps = draft.repRange?.lowerBound
                entry.maxReps = draft.repRange?.upperBound
            }
            entry.trainingMax = draft.trainingMax
            if draft.source == nil || draft.note != draft.originalNote {
                let note = draft.note.trimmingCharacters(in: .whitespacesAndNewlines)
                if AppLanguage.isEnglish { entry.pinnedNoteEN = note.isEmpty ? nil : note } else { entry.pinnedNote = note.isEmpty ? nil : note }
            }
            var sets: [RoutineSet] = []
            for (n, set) in draft.sets.enumerated() {
                let made = RoutineSet(order: n, spec: set.spec)
                context.insert(made)
                sets.append(made)
            }
            entry.sets = sets
            if exercise.restSetting != draft.restSetting { exercise.restSetting = draft.restSetting }
            result.append(entry)
        }
        routine.items = result
        if persists { context.saveOrReport() }
        return routine
    }

    // MARK: Textos

    static func kindName(_ kind: SetKind) -> String {
        switch kind {
        case .warmup: String(localized: "Calentamiento")
        case .failure: String(localized: "Al fallo")
        case .amrap: String(localized: "AMRAP")
        case .drop: String(localized: "Drop")
        case .unilateral: String(localized: "Por lado")
        case .timed: String(localized: "Por tiempo")
        default: String(localized: "Normal", comment: "Serie normal")
        }
    }

    /// Los tipos de serie que se eligen al editar. AMRAP con su nombre (T6-B): antes se veía "Al fallo" y al tocarlo se
    /// volvía al fallo. Rest-pause, myo-reps, cluster y EMOM siguen escondidos.
    static let editableKinds: [SetKind] = [.warmup, .normal, .failure, .amrap, .drop, .unilateral, .timed]

    /// "Lineal · +2.5 kg", "Doble progresión · 8 a 10" o "Tú decides".
    static func progressionName(_ rule: ProgressionRule?, loadKind: LoadKind, manual: Bool = false) -> String {
        if manual { return String(localized: "Tú decides") }
        switch rule ?? .linear(increment: loadKind.step) {
        case .linear(let increment, _, _):
            return String(localized: "Lineal · \(MassText.increment(increment))", comment: "Regla lineal con su incremento: Lineal · +2.5 kg")
        case .doubleProgression(let minReps, let maxReps, _):
            return String(localized: "Doble progresión · \(minReps) a \(maxReps)")
        case .percentOfTrainingMax(_, let increment, _):
            return String(localized: "Porcentajes · \(MassText.increment(increment)) por ciclo", comment: "Con su incremento: +2.5 kg")
        case .reserve(_, let rir, _):
            return String(localized: "Por reserva · deja \(CenitFormat.number(rir)) en reserva")
        }
    }

    /// Una misma duración puede llevar pesos distintos. Conservar el orden de los cambios.
    static func timedLine(_ sets: [SetSpec], bodyweight: Bool, pair: Bool, target: Bool = false) -> String {
        var groups: [(spec: SetSpec, count: Int)] = []
        for set in sets {
            if groups.last?.spec == set {
                groups[groups.count - 1].count += 1
            } else {
                groups.append((set, 1))
            }
        }
        return groups.map { spec, count in
            let text = spec.kind.isTimed ? SessionText.timed(spec.seconds ?? 0, weight: spec.weight)
                : SessionText.load(weight: spec.weight, reps: spec.reps ?? 0, pair: pair, bodyweight: bodyweight)
            if target && groups.count == 1 { return text }
            return String(localized: "\(count) × \(text)")
        }.joined(separator: " · ")
    }

    /// "4 × 6 · 100 kg"; sin peso todavía, «4 × 6»: lo que no se ha anotado no es cero.
    static func planLine(_ item: DraftItem) -> String {
        let working = item.workingSets
        guard let first = working.first else { return String(localized: "Sin series") }
        if working.contains(where: \.kind.isTimed) {
            return timedLine(working.map(\.spec), bodyweight: item.isBodyweight, pair: PairedLoad.factor(item.exerciseKey) == 2)
        }
        if first.weight == 0, !item.isBodyweight { return String(localized: "\(working.count) × \(first.reps)") }
        // Con dos mancuernas, igual que en la rutina y la sesión: «2× 34 kg».
        let isPair = first.weight > 0 && PairedLoad.factor(item.exerciseKey) == 2 && PairedDumbbells.shows(in: first.kind, key: item.exerciseKey)
        let mass = isPair ? SessionText.pairMass(first.weight) : SessionText.mass(first.weight, bodyweight: item.isBodyweight)
        return String(localized: "\(working.count) × \(first.reps) · \(mass)")
    }

    /// "6 ejercicios · 19 series · 55 min".
    var summary: String {
        // Los ejercicios ya se cuentan en la lista: el resumen dice series y minutos.
        String(localized: "\(workingSetCount) series · \(estimatedMinutes) min")
    }
}

import Foundation
import SwiftData
import CenitCore
import CenitDesign

/// Nuevo ejercicio v1 como valor mientras se edita: nombre, foto, equipo, cómo se mide, músculo principal y secundarios, por
/// lado, cómo sube y descanso. "Crear" o "Guardar" lo pasa a SwiftData.
struct ExerciseDraft: Equatable {
    /// El equipo del control segmentado. Define el tipo de carga (paso de la regla y redondeo).
    enum Equipment: String, CaseIterable, Hashable {
        case barbell, dumbbell, machine, bodyweight, other

        init(_ load: LoadKind) {
            switch load {
            case .barbell: self = .barbell
            case .dumbbells: self = .dumbbell
            case .machine: self = .machine
            case .bodyweight: self = .bodyweight
            case .cable: self = .other
            }
        }

        var title: String {
            switch self {
            case .barbell: String(localized: "Barra")
            case .dumbbell: String(localized: "Mancuernas")
            case .machine: String(localized: "Máquina")
            case .bodyweight: String(localized: "Con tu peso", comment: "Equipo de un ejercicio propio: con tu peso, con ayuda de la máquina o con lastre")
            case .other: String(localized: "Otro")
            }
        }

        /// "Otro" (polea, bandas, kettlebell) sube como una pila de placas: de 2.5 en 2.5.
        var load: LoadKind {
            switch self {
            case .barbell: .barbell
            case .dumbbell: .dumbbells
            case .machine: .machine
            case .bodyweight: .bodyweight
            case .other: .cable
            }
        }
    }

    /// "Cómo sube": las reglas que ofrece el formulario.
    enum Progression: Hashable, CaseIterable {
        case double(Int, Int)
        case linear

        static let allCases: [Progression] = [.double(6, 8), .double(8, 10), .double(8, 12), .double(10, 15), .double(12, 15), .linear]

        func rule(step: Double) -> ProgressionRule {
            switch self {
            case .double(let a, let b): .doubleProgression(minReps: a, maxReps: b, increment: step)
            case .linear: .linear(increment: step)
            }
        }

        init?(_ rule: ProgressionRule?) {
            switch rule {
            case .doubleProgression(let a, let b, _): self = .double(a, b)
            case .linear: self = .linear
            default: return nil
            }
        }
    }

    /// "Descanso": automático, un tiempo fijo o manual.
    static let restChoices: [RestSetting] = [.automatic, .fixed(seconds: 60), .fixed(seconds: 90), .fixed(seconds: 120),
                                             .fixed(seconds: 150), .fixed(seconds: 180), .manual]

    var name = ""
    var equipment: Equipment = .dumbbell
    var measure: ExerciseMeasure = .weightAndReps
    var primary: MuscleGroup = .chest
    var secondary: [MuscleGroup] = []
    var unilateral = false
    var progression: Progression = .double(8, 12)
    var rest: RestSetting = .automatic
    var photoData: Data?

    static func sameName(_ lhs: String, _ rhs: String) -> Bool {
        func normalized(_ value: String) -> String {
            value.split(whereSeparator: { $0.isWhitespace }).joined(separator: " ")
        }
        return normalized(lhs).compare(normalized(rhs), options: [.caseInsensitive, .diacriticInsensitive]) == .orderedSame
    }

    static func matches(_ name: String, exercise: Exercise) -> Bool {
        sameName(name, exercise.name) || (!exercise.nameEN.isEmpty && sameName(name, exercise.nameEN))
    }

    var trimmedName: String { name.trimmingCharacters(in: .whitespacesAndNewlines) }
    var canSave: Bool { !trimmedName.isEmpty }

    /// El tipo de carga: sin peso (solo reps o tiempo) es peso corporal.
    var load: LoadKind { measure.carriesWeight ? equipment.load : .bodyweight }

    /// Con tu peso: solo reps, o «Con tu peso» con peso (ayuda o lastre).
    var isBodyweight: Bool { measure == .reps || (equipment == .bodyweight && measure.carriesWeight) }

    init() {}

    /// El ejemplo del diseño: "Remo Kroc" con mancuerna, espalda y bíceps, por lado, doble progresión de 10 a 15 y 1:30.
    static var canvasExample: ExerciseDraft {
        var draft = ExerciseDraft()
        draft.name = "Remo Kroc"
        draft.equipment = .dumbbell
        draft.primary = .back
        draft.secondary = [.biceps]
        draft.unilateral = true
        draft.progression = .double(10, 15)
        draft.rest = .fixed(seconds: 90)
        return draft
    }

    /// Para editar uno que existe.
    init(_ exercise: Exercise) {
        name = exercise.localizedName
        measure = exercise.measure
        equipment = Equipment(exercise.loadKind)
        primary = exercise.muscle
        secondary = exercise.secondaryMuscles
        unilateral = exercise.isUnilateral
        progression = Progression(exercise.progression) ?? .linear
        rest = exercise.restSetting ?? .automatic
        photoData = exercise.photoData
    }

    // MARK: Guardar

    /// Crea el ejercicio propio, con su nombre en el idioma en que se escribió.
    @MainActor
    func create(in context: ModelContext, now: Date = .now) -> Exercise {
        let exercise = insert(in: context, now: now)
        context.saveOrReport()
        return exercise
    }

    @MainActor
    func insert(in context: ModelContext, now: Date = .now) -> Exercise {
        let english = AppLanguage.isEnglish
        let exercise = Exercise(key: "propio-\(UUID().uuidString)", name: trimmedName, nameEN: english ? trimmedName : "",
                                muscle: primary, load: load, isBodyweight: isBodyweight)
        exercise.isCustom = true
        exercise.nameLanguage = english ? "en" : "es"
        exercise.createdAt = now
        context.insert(exercise)
        apply(to: exercise, renaming: false)
        return exercise
    }

    /// El borrador presenta valores por defecto. Una reversión debe recuperar incluso los campos sin configurar.
    @MainActor
    static func restorePoint(for exercise: Exercise) -> () -> Void {
        let names = (exercise.name, exercise.nameEN, exercise.equipment, exercise.equipmentEN)
        let load = (exercise.loadKindRaw, exercise.isBodyweight, exercise.measureRaw, exercise.isUnilateral)
        let muscles = (exercise.muscleRaw, exercise.secondaryMusclesRaw)
        let data = (exercise.progressionData, exercise.restSettingData, exercise.photoData)
        let sets = routineSets(of: exercise).map { ($0, $0.kindRaw, $0.sideRaw, $0.weight, $0.reps, $0.seconds, $0.dropWeightsData) }
        return {
            for (set, kind, side, weight, reps, seconds, drops) in sets {
                (set.kindRaw, set.sideRaw, set.weight, set.reps, set.seconds, set.dropWeightsData) = (kind, side, weight, reps, seconds, drops)
            }
            (exercise.name, exercise.nameEN, exercise.equipment, exercise.equipmentEN) = names
            (exercise.loadKindRaw, exercise.isBodyweight, exercise.measureRaw, exercise.isUnilateral) = load
            (exercise.muscleRaw, exercise.secondaryMusclesRaw) = muscles
            (exercise.progressionData, exercise.restSettingData, exercise.photoData) = data
        }
    }

    /// Las series de este ejercicio en todas tus rutinas.
    @MainActor
    private static func routineSets(of exercise: Exercise) -> [RoutineSet] {
        guard let context = exercise.modelContext else { return [] }
        let key = exercise.key
        let items = (try? context.fetch(FetchDescriptor<RoutineExercise>(predicate: #Predicate { $0.exercise?.key == key }))) ?? []
        return items.flatMap { $0.sets ?? [] }
    }

    /// Cambió cómo se mide: las rutinas que ya lo tienen piden lo mismo que la ficha (segundos, reps o peso). Se conserva
    /// cuántas series son; el calentamiento no cambia de tipo.
    @MainActor
    private func convertRoutineSets(of exercise: Exercise) {
        for set in Self.routineSets(of: exercise) {
            if measure.isTimed, !set.kind.isTimed, set.kind.isWorking {
                (set.kindRaw, set.sideRaw, set.reps, set.seconds, set.dropWeightsData) = (SetKind.timed.rawValue, SetSide.both.rawValue, 0, 45, nil)
            } else if !measure.isTimed, set.kind.isTimed {
                (set.kindRaw, set.reps, set.seconds) = ((unilateral ? SetKind.unilateral : .normal).rawValue, set.item?.minReps ?? 10, nil)
            }
            guard !measure.carriesWeight else { continue }
            if set.kind == .drop { set.kindRaw = SetKind.normal.rawValue }
            (set.weight, set.dropWeightsData) = (0, nil)
        }
    }

    /// Pasa lo editado al ejercicio. El nombre cambia en el idioma de la app (los sembrados traen los dos).
    @MainActor
    func apply(to exercise: Exercise, renaming: Bool = true) {
        if renaming, trimmedName != exercise.localizedName {
            if AppLanguage.isEnglish { exercise.nameEN = trimmedName } else { exercise.name = trimmedName }
        }
        // Una caminadora se mide por tiempo y sigue siendo máquina: si no cambió la medida, su equipo tampoco.
        let keepsLoad = !exercise.isCustom && !measure.carriesWeight && measure == exercise.measure
        let newLoad = keepsLoad ? exercise.loadKind : load
        if measure != exercise.measure { convertRoutineSets(of: exercise) }
        if exercise.loadKind != newLoad || exercise.isCustom {
            // El equipo como texto: el de la estación se queda si no cambió el tipo de carga.
            exercise.equipment = equipment == .other && measure.carriesWeight ? "Otro" : LibraryText.equipment(newLoad, language: "es")
            exercise.equipmentEN = equipment == .other && measure.carriesWeight ? "Other" : LibraryText.equipment(newLoad, language: "en")
        }
        exercise.loadKindRaw = newLoad.rawValue
        if !keepsLoad { exercise.isBodyweight = isBodyweight }
        exercise.measure = measure
        exercise.muscleRaw = primary.rawValue
        exercise.secondaryMuscles = secondary.filter { $0 != primary }
        exercise.isUnilateral = unilateral
        exercise.progression = progression.rule(step: newLoad.step)
        exercise.restSetting = rest == .automatic ? nil : rest
        exercise.photoData = photoData
    }
}

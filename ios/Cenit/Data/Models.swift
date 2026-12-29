import Foundation
import SwiftData
import CenitCore
import CenitDesign

// Modelos de SwiftData. Toda propiedad tiene valor por defecto y toda relación es opcional,
// para que el esquema pase a CloudKit después sin migrar de forma.
//
// Los valores del dominio (`SetKind`, `SetSide`, `RepSource`, `EffortLevel`, `RestSetting`, `ProgressionRule`)
// se guardan como su valor crudo o como JSON: es el esquema estable de `CenitCore`.

/// Qué carga un ejercicio. Define el paso de la regla de peso y el redondeo de la progresión.
enum LoadKind: String, CaseIterable, Sendable {
    case barbell, dumbbells, cable, machine, bodyweight

    /// Lo que existe en el gimnasio activo para este tipo de carga (`ActiveGym`, ver `GymModels.swift`).
    var equipment: LoadEquipment { ActiveGym.setup.equipment(for: self) }

    /// Paso de la regla de peso, según el gimnasio activo.
    var step: Double { ActiveGym.setup.step(for: self) }
}

@Model
final class Exercise {
    /// Identificador estable de los ejercicios sembrados y del catálogo.
    var key: String = ""
    /// Nombre en español (idioma base).
    var name: String = ""
    /// Nombre en inglés. Los ejercicios son datos sembrados: cada idioma tiene su campo.
    var nameEN: String = ""
    /// Equipo o estación, en los dos idiomas ("Mancuernas", "Banca 2").
    var equipment: String = ""
    var equipmentEN: String = ""
    var muscleRaw: String = MuscleGroup.chest.rawValue
    var loadKindRaw: String = LoadKind.barbell.rawValue
    /// El peso es lastre sobre el peso corporal (fondos, dominadas).
    var isBodyweight: Bool = false
    /// Modo de descanso elegido para este ejercicio (`RestSetting` en JSON). Nil: el general.
    var restSettingData: Data?

    // Biblioteca v4, Ficha v6 y Nuevo ejercicio v1 (ver `Features/Biblioteca/LibraryModel.swift`).
    /// Lo creó la persona (Nuevo ejercicio o Importar). Solo lo ve ella.
    var isCustom: Bool = false
    /// Oculto de la biblioteca: no aparece al buscar ni en las listas; su historial se queda.
    var isHidden: Bool = false
    /// Idioma en que se escribió el nombre ("es" o "en"). Vacío en los sembrados, que traen los dos.
    var nameLanguage: String = ""
    /// Imagen del ejercicio en el catálogo de assets, para cuando se decida la dirección de imagen. Nil: el pictograma
    /// provisional.
    var imageName: String?
    /// La foto propia de un ejercicio creado por la persona ("Foto o video corto · opcional").
    @Attribute(.externalStorage) var photoData: Data?
    /// Músculos secundarios (`MuscleGroup` separados por coma): cuentan como media serie.
    var secondaryMusclesRaw: String = ""
    /// Cómo se mide (`ExerciseMeasure`): peso y reps, solo reps o tiempo.
    var measureRaw: String = ExerciseMeasure.weightAndReps.rawValue
    /// Cada serie se hace con un lado y luego con el otro.
    var isUnilateral: Bool = false
    /// "Cómo sube" del ejercicio (`ProgressionRule` en JSON): la regla cuando la rutina no trae una.
    var progressionData: Data?
    /// Nota del ejercicio cuando no está en ninguna rutina (la de la rutina vive en `RoutineExercise`).
    var note: String?
    var createdAt: Date?

    @Relationship(deleteRule: .nullify, inverse: \RoutineExercise.exercise) var routineItems: [RoutineExercise]? = []
    @Relationship(deleteRule: .nullify, inverse: \WorkoutSet.exercise) var sets: [WorkoutSet]? = []

    init(key: String, name: String, nameEN: String, equipment: String = "", equipmentEN: String = "",
         muscle: MuscleGroup, load: LoadKind, isBodyweight: Bool = false) {
        self.key = key
        self.name = name
        self.nameEN = nameEN
        self.equipment = equipment
        self.equipmentEN = equipmentEN
        self.muscleRaw = muscle.rawValue
        self.loadKindRaw = load.rawValue
        self.isBodyweight = isBodyweight
    }

    var muscle: MuscleGroup { MuscleGroup(rawValue: muscleRaw) ?? .chest }
    var loadKind: LoadKind { LoadKind(rawValue: loadKindRaw) ?? .barbell }
    /// Nombre en el idioma de la app.
    var localizedName: String { AppLanguage.pick(es: name, en: nameEN) }
    var localizedEquipment: String { AppLanguage.pick(es: equipment, en: equipmentEN) }

    var restSetting: RestSetting? {
        get { restSettingData.flatMap { try? JSONDecoder().decode(RestSetting.self, from: $0) } }
        set { restSettingData = newValue.flatMap { try? JSONEncoder().encode($0) } }
    }

    var secondaryMuscles: [MuscleGroup] {
        get { secondaryMusclesRaw.split(separator: ",").compactMap { MuscleGroup(rawValue: String($0)) } }
        set { secondaryMusclesRaw = newValue.map(\.rawValue).joined(separator: ",") }
    }

    var measure: ExerciseMeasure {
        get { ExerciseMeasure(rawValue: measureRaw) ?? .weightAndReps }
        set { measureRaw = newValue.rawValue }
    }

    var progression: ProgressionRule? {
        get { progressionData.flatMap { try? JSONDecoder().decode(ProgressionRule.self, from: $0) } }
        set { progressionData = newValue.flatMap { try? JSONEncoder().encode($0) } }
    }
}

extension Exercise {
    /// La serie con que llega un ejercicio a una rutina o a media sesión: por tiempo si se mide en segundos (con su peso si
    /// es "peso y tiempo"), por lado si se hace de un lado a la vez, y si no peso × reps. La biblioteca ya marca las
    /// planchas por tiempo. Una edición explícita tiene prioridad.
    func defaultSpec(last: SetPerformance?, seconds: Int?, reps: Int? = nil) -> SetSpec {
        if measure.isTimed {
            return .timed(seconds: seconds ?? 45, weight: measure == .weightAndTime ? last?.weight ?? 0 : 0)
        }
        return SetSpec(kind: isUnilateral ? .unilateral : .normal, weight: last?.weight ?? 0, reps: reps ?? last?.reps ?? 10)
    }
}

/// La nota de una sesión, la que se escribe en el Fin o en la sesión pasada. Va en el respaldo y en el CSV.
enum WorkoutNote {
    /// Sin espacios de sobra; vacía es nil (no se guarda una nota en blanco).
    static func clean(_ text: String) -> String? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }
}

/// Cómo se mide un ejercicio (Nuevo ejercicio v1).
enum ExerciseMeasure: String, CaseIterable, Sendable {
    /// Cada serie guarda kilos y repeticiones.
    case weightAndReps
    /// Peso corporal: lagartijas, dominadas.
    case reps
    /// Planchas o isométricos: cada serie guarda segundos.
    case time
    /// Paseo del granjero, trineo o plancha con lastre. Cada serie guarda el peso y los segundos. Se guarda como texto
    /// (`measureRaw`): no cambia el esquema.
    case weightAndTime

    /// Sus series van por tiempo.
    var isTimed: Bool { self == .time || self == .weightAndTime }
    /// Lleva peso (la placa lo pide).
    var carriesWeight: Bool { self == .weightAndReps || self == .weightAndTime }
}

@Model
final class Routine {
    var key: String = ""
    var name: String = ""
    var nameEN: String = ""
    /// Tipo de entrenamiento (lenguaje v3: el color es el tipo). Guarda el `rawValue` de `TrainingType`.
    var toneRaw: String = TrainingType.empuje.rawValue
    var estimatedMinutes: Int = 0
    var createdAt: Date = Date.now
    /// Imagen de la rutina en el catálogo de assets. Provisional; nil muestra un relleno neutro.
    var imageName: String?
    /// Días de la semana en que toca, desde el lunes (1 = lunes … 7 = domingo), separados por coma ("2,6").
    /// De aquí sale el plan de la semana (Hoy, Entrenar y las etiquetas "Hoy", "Sáb").
    var weekdaysRaw: String = ""
    /// El lugar en Rutinas y programas (arrastrar para ordenar). 0: sin acomodar (va al final, por fecha de creación).
    var sortOrder: Int = 0

    @Relationship(deleteRule: .cascade, inverse: \RoutineExercise.routine) var items: [RoutineExercise]? = []

    init(key: String, name: String, nameEN: String, type: TrainingType, estimatedMinutes: Int) {
        self.key = key
        self.name = name
        self.nameEN = nameEN
        self.toneRaw = type.rawValue
        self.estimatedMinutes = estimatedMinutes
    }

    var trainingType: TrainingType { TrainingType(rawValue: toneRaw) ?? .empuje }
    /// La imagen de la rutina: la suya o, sin ella, la abstracta de su tipo.
    ///
    /// Estelas de luz en el color del tipo, 12 temas × 2 variantes (`hero-<tema>-<n>` vertical, para la portada de Hoy, el
    /// detalle y la miniatura; `tarjeta-<tema>-<n>` horizontal, para Tus rutinas).
    var coverImage: String { imageName ?? RoutineArt.hero(theme: RoutineArt.theme(name: name, type: trainingType), key: key) }
    /// La imagen horizontal de su tarjeta en Tus rutinas.
    var cardImage: String { imageName ?? RoutineArt.card(theme: RoutineArt.theme(name: name, type: trainingType), key: key) }
    var localizedName: String { AppLanguage.pick(es: name, en: nameEN) }

    /// Los días en que toca (1 = lunes … 7 = domingo).
    var weekdays: Set<Int> {
        get { Set(weekdaysRaw.split(separator: ",").compactMap { Int($0) }.filter { (1...7).contains($0) }) }
        set { weekdaysRaw = newValue.filter { (1...7).contains($0) }.sorted().map(String.init).joined(separator: ",") }
    }

    var sortedItems: [RoutineExercise] { (items ?? []).sorted { $0.order < $1.order } }

    /// Las rutinas en el orden de Rutinas y programas: las acomodadas por su lugar y después las demás por fecha.
    static func ordered(_ routines: [Routine]) -> [Routine] {
        routines.sorted { a, b in
            let (oa, ob) = (a.sortOrder > 0 ? a.sortOrder : Int.max, b.sortOrder > 0 ? b.sortOrder : Int.max)
            return oa != ob ? oa < ob : a.createdAt < b.createdAt
        }
    }

    /// Guarda el orden nuevo: cada rutina toma su lugar (desde 1).
    @MainActor
    static func saveOrder(_ routines: [Routine], context: ModelContext) {
        for (index, routine) in routines.enumerated() { routine.sortOrder = index + 1 }
        context.saveOrReport()
    }
    var workingSetCount: Int { sortedItems.reduce(0) { $0 + $1.workingSetCount } }

    /// Bloques: un ejercicio suelto o una superserie cuentan como uno ("Ejercicio 2 de 5").
    var blockCount: Int {
        var count = 0
        var last: Int?
        for item in sortedItems {
            if let group = item.supersetGroup, group == last { continue }
            count += 1
            last = item.supersetGroup
        }
        return count
    }
}

@Model
final class RoutineExercise {
    var order: Int = 0
    var exercise: Exercise?
    var routine: Routine?
    /// Los ejercicios seguidos con el mismo grupo forman una superserie.
    var supersetGroup: Int?
    /// Nota fijada al ejercicio en esta rutina ("banco en la muesca 3").
    var pinnedNote: String?
    var pinnedNoteEN: String?
    /// Regla de progresión (`ProgressionRule` en JSON).
    var progressionData: Data?
    /// Rango de reps objetivo, si la rutina lo trae ("Objetivo 8 a 10").
    var minReps: Int?
    var maxReps: Int?
    /// El Training Max que eligió la persona para "% del Training Max" (Cómo sube). Nil: se estima del historial.
    var trainingMax: Double?

    @Relationship(deleteRule: .cascade, inverse: \RoutineSet.item) var sets: [RoutineSet]? = []

    /// Vacío, para restaurar un respaldo campo por campo (`BackupRestore`).
    init() {}

    init(order: Int, exercise: Exercise, supersetGroup: Int? = nil, note: String? = nil, noteEN: String? = nil,
         progression: ProgressionRule? = nil, repRange: ClosedRange<Int>? = nil) {
        self.order = order
        self.exercise = exercise
        self.supersetGroup = supersetGroup
        self.pinnedNote = note
        self.pinnedNoteEN = noteEN
        self.progressionData = progression.flatMap { try? JSONEncoder().encode($0) }
        self.minReps = repRange?.lowerBound
        self.maxReps = repRange?.upperBound
    }

    var sortedSets: [RoutineSet] { (sets ?? []).sorted { $0.order < $1.order } }
    var specs: [SetSpec] { sortedSets.map(\.spec) }
    var workingSetCount: Int { sortedSets.filter { $0.kind.isWorking }.count }
    var progression: ProgressionRule? { progressionData.flatMap { try? JSONDecoder().decode(ProgressionRule.self, from: $0) } }
    /// "Tú decides" (Cómo sube): sin regla; Cénit solo recuerda la vez pasada. Se guarda en `progressionData` con una marca
    /// que no es una `ProgressionRule` (así lo viejo, que lee la regla, ve "sin regla de la rutina").
    var isManualProgression: Bool { progressionData == Self.manualProgressionData }
    /// Lo que eligió la persona en "Cómo sube": una regla o "Tú decides" (nil). Nil sin "Tú decides" deja la regla del
    /// ejercicio (o lineal).
    func setProgression(_ rule: ProgressionRule?, manual: Bool) {
        progressionData = manual ? Self.manualProgressionData : rule.flatMap { try? JSONEncoder().encode($0) }
    }
    /// La marca de "Tú decides" en `progressionData`.
    static let manualProgressionData = Data(#"{"manual":{}}"#.utf8)
    var repRange: ClosedRange<Int>? {
        guard let minReps, let maxReps, minReps <= maxReps else { return nil }
        return minReps...maxReps
    }
    var localizedNote: String? {
        guard let pinnedNote, !pinnedNote.isEmpty else { return nil }
        return AppLanguage.pick(es: pinnedNote, en: pinnedNoteEN ?? "")
    }
}

/// Una serie planeada de un ejercicio en una rutina.
@Model
final class RoutineSet {
    var order: Int = 0
    var item: RoutineExercise?
    var kindRaw: String = SetKind.normal.rawValue
    var sideRaw: String = SetSide.both.rawValue
    /// En kilos, siempre (también con libras elegidas; ver `WeightUnit`).
    var weight: Double = 0
    /// 0: sin reps (serie por tiempo).
    var reps: Int = 0
    var seconds: Int?
    var targetRPE: Double?
    /// Tramos de un drop después del primero (`[Double]` en JSON).
    var dropWeightsData: Data?

    /// Vacío, para restaurar un respaldo campo por campo (`BackupRestore`).
    init() {}

    init(order: Int, spec: SetSpec) {
        self.order = order
        self.kindRaw = spec.kind.rawValue
        self.sideRaw = spec.side.rawValue
        self.weight = spec.weight
        self.reps = spec.reps ?? 0
        self.seconds = spec.seconds
        self.targetRPE = spec.targetRPE
        self.dropWeightsData = spec.dropWeights.isEmpty ? nil : try? JSONEncoder().encode(spec.dropWeights)
    }

    var kind: SetKind { SetKind(rawValue: kindRaw) ?? .normal }
    var side: SetSide { SetSide(rawValue: sideRaw) ?? .both }
    var dropWeights: [Double] { dropWeightsData.flatMap { try? JSONDecoder().decode([Double].self, from: $0) } ?? [] }

    var spec: SetSpec {
        SetSpec(kind: kind, weight: weight, reps: kind.isTimed ? nil : reps, side: side, seconds: seconds,
                targetRPE: targetRPE, dropWeights: dropWeights)
    }
}

@Model
final class Workout {
    var startedAt: Date = Date.now
    var endedAt: Date?
    var routineName: String = ""
    var routineKey: String = ""
    var typeRaw: String = TrainingType.empuje.rawValue
    /// "¿Qué tan dura fue?" del Fin (`EffortLevel`).
    var effortRaw: String?
    /// Nota de la sesión.
    var notes: String?
    /// Se terminó con series pendientes ("Terminaste antes").
    var endedEarly: Bool = false
    /// La sesión en curso como `WorkoutSession` en JSON, para retomarla tal cual (orden, saltos, reemplazos, descanso).
    var sessionData: Data?
    /// Datos de Salud al terminar (de HealthKit en la app; simulados en las demos).
    var activeKilocalories: Double?
    var averageHeartRate: Double?
    var peakHeartRate: Double?
    /// El esfuerzo que estimó el reloj (1 a 10), para el "Reloj: 7" de la sesión pasada.
    var estimatedEffortScore: Int?
    /// El `HKWorkout` de Salud de esta sesión (`uuidString`): el que guardó Cénit o el del Apple Watch al que se asoció.
    var healthWorkoutID: String?
    /// La sesión se hizo desde el programa: su semana y su día (`ProgramSessionTag` en JSON; ver `ProgramModels.swift`).
    var programTagData: Data?
    /// En qué unidad se registró la sesión (`MassUnit`: kilos o libras). **Los pesos de sus series están siempre en kilos**,
    /// sin redondear (135 lb → 61.23496995 kg); esto solo dice cómo se escribieron. Nil: antes de que existieran las libras.
    var weightUnitRaw: String?

    @Relationship(deleteRule: .cascade, inverse: \WorkoutSet.workout) var sets: [WorkoutSet]? = []

    init(startedAt: Date, routineName: String, routineKey: String, type: TrainingType) {
        self.startedAt = startedAt
        self.routineName = routineName
        self.routineKey = routineKey
        self.typeRaw = type.rawValue
        self.weightUnitRaw = WeightDisplay.unit.rawValue
    }

    /// La unidad en que se registró (kilos si es de antes).
    var weightUnit: MassUnit { weightUnitRaw.flatMap(MassUnit.init(rawValue:)) ?? .kilograms }

    var trainingType: TrainingType { TrainingType(rawValue: typeRaw) ?? .empuje }
    /// Leer el orden de SwiftData una sola vez por serie. La ordenación estable conserva los empates.
    var sortedSets: [WorkoutSet] {
        let rows = sets ?? []
        guard rows.count > 1 else { return rows }
        return rows.map { (order: $0.order, set: $0) }.sorted { $0.order < $1.order }.map(\.set)
    }
    var effort: EffortLevel? {
        get { effortRaw.flatMap(EffortLevel.init(rawValue:)) }
        set { effortRaw = newValue?.rawValue }
    }
    var session: WorkoutSession? {
        sessionData.flatMap { try? JSONDecoder().decode(WorkoutSession.self, from: $0) }
    }
}

@Model
final class WorkoutSet {
    var order: Int = 0
    var exercise: Exercise?
    var workout: Workout?
    /// Lugar del ejercicio en la sesión (`SetRef.slot`) y número de serie (`SetRef.index`).
    var slot: String = ""
    var setIndex: Int = 0
    /// En kilos, siempre (también con libras elegidas; ver `WeightUnit` y `Workout.weightUnitRaw`).
    var weight: Double = 0
    var reps: Int = 0
    var seconds: Int?
    var kindRaw: String = SetKind.normal.rawValue
    var sideRaw: String = SetSide.both.rawValue
    /// RPE de la serie (las reservas son `10 − rpe`).
    var rpe: Double?
    var repSourceRaw: String = RepSource.manual.rawValue
    /// Tramos de un drop después del primero (`[SetPerformance]` en JSON).
    var dropSegmentsData: Data?
    /// Lo que tocaba: sirve para la progresión de la próxima vez.
    var targetWeight: Double = 0
    var targetReps: Int = 0
    var note: String?
    var completedAt: Date = Date.now

    /// Vacío, para restaurar un respaldo campo por campo (`BackupRestore`).
    init() {}

    init(order: Int, exercise: Exercise?, log: SetLog, target: SetSpec?) {
        self.order = order
        self.exercise = exercise
        self.slot = log.ref.slot
        self.setIndex = log.ref.index
        self.weight = log.performance.weight
        self.reps = log.performance.reps
        self.seconds = log.seconds
        self.kindRaw = log.kind.rawValue
        self.sideRaw = log.side.rawValue
        self.rpe = log.rpe
        self.repSourceRaw = log.source.rawValue
        self.dropSegmentsData = log.dropSegments.isEmpty ? nil : try? JSONEncoder().encode(log.dropSegments)
        self.targetWeight = target?.weight ?? log.performance.weight
        self.targetReps = target?.reps ?? log.performance.reps
        self.completedAt = log.completedAt
    }

    var kind: SetKind { SetKind(rawValue: kindRaw) ?? .normal }
    var side: SetSide { SetSide(rawValue: sideRaw) ?? .both }
    var repSource: RepSource { RepSource(rawValue: repSourceRaw) ?? .manual }
    var performance: SetPerformance { SetPerformance(weight: weight, reps: reps) }
    var dropSegments: [SetPerformance] {
        dropSegmentsData.flatMap { try? JSONDecoder().decode([SetPerformance].self, from: $0) } ?? []
    }
}

/// Preferencias de la persona que viven con sus datos (y pasan a CloudKit con ellos). Hay una sola.
@Model
final class Preferences {
    /// Modo de descanso general (alcance "Siempre" de la hoja de descanso; `RestSetting` en JSON). Nil: el recomendado.
    var restSettingData: Data?
    /// "Calentamiento sugerido" del Plan de hoy.
    var suggestedWarmup: Bool = true
    /// "Modo banca": números enormes y contraste máximo en la placa.
    var benchMode: Bool = false

    init() {}

    var restSetting: RestSetting? {
        get { restSettingData.flatMap { try? JSONDecoder().decode(RestSetting.self, from: $0) } }
        set { restSettingData = newValue.flatMap { try? JSONEncoder().encode($0) } }
    }

    /// La única, creada si no existe.
    @MainActor
    static func current(in context: ModelContext) -> Preferences {
        if let found = try? context.fetch(FetchDescriptor<Preferences>()).first { return found }
        let created = Preferences()
        context.insert(created)
        return created
    }
}

/// Las metas de la semana. Hay una sola; los valores por omisión son los del diseño.
@Model
final class WeeklyGoals {
    var workouts: Int = 5
    var minutes: Int = 250
    var kilocalories: Int = 2000
    /// Series por músculo a la semana: el mínimo útil.
    var setsPerMuscle: Int = 10
    /// La métrica elegida en "Tu semana" (`WeekMetric`).
    var metricRaw: String = WeekMetric.minutes.rawValue
    /// Cuándo pusiste tú una meta (nil: siguen las de Cénit). Sin ella, Esta semana te invita a ponerla.
    var setByYouAt: Date?
    /// Las pausas de la racha, en JSON (`StreakPause`): las de antes siguen excusando sus semanas.
    var pausesJSON: String = "[]"
    /// Tu peso meta, en kilos. Nil: sin meta; la ficha Cuerpo sale sin su raya.
    var bodyWeightGoal: Double?

    init() {}

    var metric: WeekMetric {
        get { WeekMetric(rawValue: metricRaw) ?? .minutes }
        set { metricRaw = newValue.rawValue }
    }

    var pauses: [StreakPause] {
        get { (try? JSONDecoder().decode([StreakPause].self, from: Data(pausesJSON.utf8))) ?? [] }
        set { pausesJSON = (try? String(data: JSONEncoder().encode(newValue), encoding: .utf8)) ?? "[]" }
    }

    /// La pausa que sigue hoy, si hay.
    func activePause(now: Date) -> StreakPause? { pauses.last { $0.start <= now && now <= $0.end } }

    func goal(_ metric: WeekMetric) -> Double {
        switch metric {
        case .workouts: Double(workouts)
        case .minutes: Double(minutes)
        case .calories: Double(kilocalories)
        }
    }

    /// La única, creada si no existe.
    @MainActor
    static func current(in context: ModelContext) -> WeeklyGoals {
        if let found = try? context.fetch(FetchDescriptor<WeeklyGoals>()).first { return found }
        let created = WeeklyGoals()
        context.insert(created)
        return created
    }

    /// Guarda tu peso meta. Si todavía no había metas, tu semana conserva la que ya veías: ponerte un peso no la cambia.
    @MainActor
    static func setBodyWeight(_ goal: Double?, now: Date, in context: ModelContext) {
        let isNew = (try? context.fetchCount(FetchDescriptor<WeeklyGoals>())) == 0, goals = current(in: context)
        if isNew {
            let routines = (try? context.fetch(FetchDescriptor<Routine>())) ?? []
            goals.workouts = max(1, WeekPlan.week(containing: now).count { WeekPlan.plannedRoutineKey(on: $0, routines: routines) != nil })
        }
        goals.bodyWeightGoal = goal
    }
}

/// Una pausa de la racha: de qué día a qué día y por qué. Las semanas que toca no rompen la racha ni suman.
struct StreakPause: Codable, Hashable, Sendable {
    enum Reason: String, Codable, CaseIterable, Sendable { case sick, travel, injury }

    var start: Date
    var end: Date
    var reason: Reason

    var range: ClosedRange<Date> { start...max(start, end) }

    /// "De viaje", "Enfermo", "Lesión".
    var reasonText: String {
        switch reason {
        case .sick: String(localized: "Enfermo")
        case .travel: String(localized: "De viaje")
        case .injury: String(localized: "Lesión")
        }
    }
}

enum CenitSchema {
    static let models: [any PersistentModel.Type] = v2Models + RoutineNoteSchema.models

    /// Los modelos de la versión 2 (hasta el 28 dic 2026): los de hoy sin `RoutineNote`.
    static let v2Models: [any PersistentModel.Type] = v1Models + BodyWeightSchema.models

    /// Los modelos de la versión 1 (hasta el 10 nov 2026): los de la 2 sin `BodyWeightEntry`.
    static let v1Models: [any PersistentModel.Type] = [Exercise.self, Routine.self, RoutineExercise.self, RoutineSet.self,
                                                       Workout.self, WorkoutSet.self, Preferences.self, WeeklyGoals.self,
                                                       OnboardingState.self]
        + ProgramSchema.models + AgentChangeSchema.models + GymSchema.models + DaySwapSchema.models

    /// El esquema versionado de hoy (`CenitSchemaV3`): los cambios futuros entran como versiones nuevas, con su etapa en
    /// `CenitMigrationPlan`, para que el almacén de quien ya usa la app migre en lugar de no abrir.
    static var current: Schema { Schema(versionedSchema: CenitSchemaV3.self) }

    /// El almacén. Con iCloud encendido (`CloudSync.isEnabled`) y en disco, SwiftData sincroniza con la base privada de
    /// CloudKit (`iCloud.com.cenit.app`); en memoria (demos y pruebas) nunca. `url` solo en las pruebas de
    /// migración (un almacén en disco aparte).
    @MainActor
    static func makeContainer(inMemory: Bool, iCloud: Bool = CloudSync.isEnabled, url: URL? = nil) throws -> ModelContainer {
        try ModelContainer(for: current, migrationPlan: CenitMigrationPlan.self,
                           configurations: configuration(inMemory: inMemory, iCloud: iCloud, url: url))
    }

    /// Abre el almacén y, si falla, lo reintenta (`attempts` veces en total) antes de rendirse: un fallo pasajero (disco
    /// ocupado, el iPhone recién desbloqueado) no debe dejar a nadie fuera de sus datos.
    @MainActor
    static func openContainer(inMemory: Bool, attempts: Int = 3, pause: TimeInterval = 0.1) -> Result<ModelContainer, any Error> {
        var lastError: any Error = CocoaError(.fileReadUnknown)
        for attempt in 0..<max(1, attempts) {
            do {
                return .success(try makeContainer(inMemory: inMemory))
            } catch {
                lastError = error
                if let wait = retryPause(after: attempt, of: attempts, inMemory: inMemory, pause: pause) {
                    Thread.sleep(forTimeInterval: wait)
                }
            }
        }
        return .failure(lastError)
    }

    /// Cuánto esperar antes del siguiente intento: se abre en el hilo principal al arrancar, así que el segundo intento va
    /// de inmediato y solo antes del tercero se espera un poco; en memoria nunca; tras el último, nada. Nil: sin espera.
    nonisolated static func retryPause(after attempt: Int, of attempts: Int, inMemory: Bool, pause: TimeInterval) -> TimeInterval? {
        guard !inMemory, attempt > 0, attempt < attempts - 1, pause > 0 else { return nil }
        return pause
    }

    static func configuration(inMemory: Bool, iCloud: Bool, url: URL? = nil) -> ModelConfiguration {
        let database: ModelConfiguration.CloudKitDatabase = iCloud && !inMemory ? .private(CloudSync.containerIdentifier) : .none
        if let url, !inMemory {
            return ModelConfiguration(schema: current, url: url, cloudKitDatabase: database)
        }
        return ModelConfiguration(schema: current, isStoredInMemoryOnly: inMemory, cloudKitDatabase: database)
    }

    /// Dónde vive el almacén en disco (para la pantalla de recuperación: exportar una copia o apartarlo).
    static var storeURL: URL { configuration(inMemory: false, iCloud: false).url }
}

/// El esquema versión 1 (hasta el 10 nov 2026). V1 → V2 solo **agregó** un modelo (`BodyWeightEntry`): ninguna clase de V1
/// cambió de forma, así que V1 se congela como la lista de esas mismas clases (`CenitSchema.v1Models`), y `SchemaLockTests`
/// revisa que su huella siga igual a `Fixtures/esquema-v1.txt`. El día que una de esas clases cambie, la prueba truena y
/// entonces sí se copia aquí la clase vieja tal cual.
enum CenitSchemaV1: VersionedSchema {
    static var versionIdentifier: Schema.Version { Schema.Version(1, 0, 0) }
    static var models: [any PersistentModel.Type] { CenitSchema.v1Models }
}

/// El esquema versión 2 (del 10 nov): V1 más tu peso anotado a mano (`BodyWeightEntry`). Congelado igual que V1, como la
/// lista de sus clases: V3 solo agregó otra.
enum CenitSchemaV2: VersionedSchema {
    static var versionIdentifier: Schema.Version { Schema.Version(2, 0, 0) }
    static var models: [any PersistentModel.Type] { CenitSchema.v2Models }
}

/// El esquema de hoy, versión 3: V2 más lo escrito sobre cada rutina (`RoutineNote`). Cuando un modelo cambie de forma, se
/// congela una copia de los modelos viejos, se declara `CenitSchemaV4` con los nuevos y se agrega la etapa V3 → V4 a
/// `CenitMigrationPlan`.
enum CenitSchemaV3: VersionedSchema {
    static var versionIdentifier: Schema.Version { Schema.Version(3, 0, 0) }
    static var models: [any PersistentModel.Type] { CenitSchema.models }
}

/// Las migraciones del almacén, de la más vieja a la más nueva. Las dos son ligeras: cada una solo agrega una tabla.
enum CenitMigrationPlan: SchemaMigrationPlan {
    static var schemas: [any VersionedSchema.Type] { [CenitSchemaV1.self, CenitSchemaV2.self, CenitSchemaV3.self] }
    static var stages: [MigrationStage] {
        [.lightweight(fromVersion: CenitSchemaV1.self, toVersion: CenitSchemaV2.self),
         .lightweight(fromVersion: CenitSchemaV2.self, toVersion: CenitSchemaV3.self)]
    }
}

/// iCloud: SwiftData con CloudKit, listo para encender.
///
/// - El ajuste es `CenitICloudSync` en el Info.plist (`project.yml`). Va en false hasta tener el equipo de firma y el
///   capability de iCloud (comentado en `project.yml` con un TODO): sin ellos el almacén no abre.
/// - Los modelos cumplen las reglas de CloudKit: todo atributo con valor por omisión u opcional, toda relación opcional
///   y sin `@Attribute(.unique)` (`CloudKitSchemaTests` lo revisa).
/// - Ajustes dice el estado real (`status`).
enum CloudSync {
    static let containerIdentifier = "iCloud.com.cenit.app"

    /// El ajuste del Info.plist.
    static var isEnabled: Bool { Bundle.main.object(forInfoDictionaryKey: "CenitICloudSync") as? Bool ?? false }

    enum Status: Equatable {
        /// Apagado: los datos solo viven en este iPhone.
        case localOnly
        /// Encendido y con cuenta de iCloud: se copian a iCloud.
        case syncing
        /// Encendido pero sin cuenta de iCloud en el iPhone.
        case noAccount
    }

    static func status(enabled: Bool = isEnabled, hasAccount: Bool = FileManager.default.ubiquityIdentityToken != nil) -> Status {
        guard enabled else { return .localOnly }
        return hasAccount ? .syncing : .noAccount
    }
}

/// Grupo muscular de un ejercicio. No lleva color: en el lenguaje v3 el color solo es el tipo de entrenamiento.
enum MuscleGroup: String, CaseIterable, Sendable {
    case chest, shoulders, triceps, back, biceps, legs, core, glutes, cardio

    /// El tipo de entrenamiento al que pertenece (el punto de color en "Agregar ejercicio").
    var trainingType: TrainingType {
        switch self {
        case .chest, .shoulders, .triceps: .empuje
        case .back, .biceps: .tiron
        case .legs, .glutes: .pierna
        case .core: .full
        case .cardio: .rapido
        }
    }

    var localizedName: String {
        switch self {
        case .chest: String(localized: "Pecho")
        case .shoulders: String(localized: "Hombro")
        case .triceps: String(localized: "Tríceps")
        case .back: String(localized: "Espalda")
        case .biceps: String(localized: "Bíceps")
        case .legs: String(localized: "Pierna", comment: "Grupo muscular")
        case .core: String(localized: "Abdomen")
        case .glutes: String(localized: "Glúteo")
        case .cardio: String(localized: "Cardio")
        }
    }

    /// Cómo se busca por músculo ("press de pecho", "chest", "brazo"), en español e inglés: el buscador las suma al
    /// nombre de cada ejercicio (`ExerciseMatcher`, tags). No se muestran.
    var searchWords: [String] {
        switch self {
        case .chest: ["pecho", "pectoral", "chest", "pec"]
        case .shoulders: ["hombro", "deltoide", "shoulder", "delt"]
        case .triceps: ["tríceps", "brazo", "triceps", "arm"]
        case .back: ["espalda", "dorsal", "back", "lats"]
        case .biceps: ["bíceps", "brazo", "biceps", "arm"]
        case .legs: ["pierna", "cuádriceps", "femoral", "leg", "quads", "hamstring"]
        case .core: ["abdomen", "abdominal", "core", "abs"]
        case .glutes: ["glúteo", "pierna", "glute", "leg"]
        case .cardio: ["cardio"]
        }
    }

    /// La zona que cuenta en las series por músculo de Entrenar. El cardio no cuenta series por músculo.
    var region: MuscleRegion? {
        switch self {
        case .chest: .chest
        case .back: .back
        case .legs, .glutes: .legs
        case .shoulders: .shoulders
        case .triceps, .biceps: .arms
        case .core: .core
        case .cardio: nil
        }
    }
}

/// Las seis zonas de "Por músculo" en Entrenar.
enum MuscleRegion: String, CaseIterable, Sendable {
    case chest, back, legs, shoulders, arms, core

    var localizedName: String {
        switch self {
        case .chest: String(localized: "Pecho")
        case .back: String(localized: "Espalda")
        case .legs: String(localized: "Piernas")
        case .shoulders: String(localized: "Hombros")
        case .arms: String(localized: "Brazos")
        case .core: String(localized: "Core")
        }
    }
}

/// El idioma en que corre la app (el que eligió el sistema entre los que tiene la app), para los datos sembrados.
enum AppLanguage {
    static var isEnglish: Bool {
        (Bundle.main.preferredLocalizations.first ?? "es").hasPrefix("en")
    }

    static func pick(es: String, en: String) -> String {
        isEnglish && !en.isEmpty ? en : es
    }

    /// El idioma de la app con la región del sistema (fechas y listas en el idioma de la app).
    static var locale: Locale {
        let region = Locale.autoupdatingCurrent.region?.identifier ?? (isEnglish ? "US" : "MX")
        return Locale(identifier: (isEnglish ? "en_" : "es_") + region)
    }
}

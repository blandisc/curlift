import Foundation
import SwiftData
import CenitCore
import CenitDesign
import CenitImport

// La Biblioteca v4 como datos: los siete grupos, cada ejercicio con sus marcas del historial guardado, "Los que más haces",
// la búsqueda en español e inglés con sinónimos y las acciones que cambian la biblioteca (ocultar, mostrar y agregar a una
// rutina).

/// Los siete grupos de "Por músculo". Cada uno lleva el color del tipo que más lo trabaja.
enum LibraryGroup: String, CaseIterable, Hashable, Identifiable, Sendable {
    case chest, back, legs, shoulders, arms, core, cardio

    var id: String { rawValue }

    init(_ muscle: MuscleGroup) {
        switch muscle {
        case .chest: self = .chest
        case .back: self = .back
        case .legs, .glutes: self = .legs
        case .shoulders: self = .shoulders
        case .triceps, .biceps: self = .arms
        case .core: self = .core
        case .cardio: self = .cardio
        }
    }

    var name: String {
        switch self {
        case .chest: String(localized: "Pecho")
        case .back: String(localized: "Espalda")
        case .legs: String(localized: "Piernas")
        case .shoulders: String(localized: "Hombros")
        case .arms: String(localized: "Brazos")
        case .core: String(localized: "Core")
        case .cardio: String(localized: "Cardio")
        }
    }

    /// El color de la tarjeta.
    var type: TrainingType {
        switch self {
        case .chest, .shoulders: .empuje
        case .back, .arms: .tiron
        case .legs: .pierna
        case .core: .full
        case .cardio: .rapido
        }
    }
}

/// El filtro por equipo dentro de un músculo.
enum LibraryEquipmentFilter: String, CaseIterable, Hashable, Sendable {
    case all, barbell, dumbbells, machine

    func matches(_ load: LoadKind) -> Bool {
        switch self {
        case .all: true
        case .barbell: load == .barbell
        case .dumbbells: load == .dumbbells
        case .machine: load == .machine || load == .cable
        }
    }

    var title: String {
        switch self {
        case .all: String(localized: "Todo")
        case .barbell: String(localized: "Barra")
        case .dumbbells: String(localized: "Mancuernas")
        case .machine: String(localized: "Máquina")
        }
    }
}

/// Los filtros de Agregar ejercicio y de la Biblioteca: la zona del cuerpo, el equipo y solo los tuyos (los que ya hiciste o
/// creaste). Los mismos en los dos lados.
struct ExerciseFilter: Hashable, Sendable {
    var zone: LibraryGroup?
    var equipment: LoadKind?
    var onlyMine = false

    var isEmpty: Bool { zone == nil && equipment == nil && !onlyMine }
    /// Cuántos hay puestos (el número de la cápsula "Filtros").
    var count: Int { (zone == nil ? 0 : 1) + (equipment == nil ? 0 : 1) + (onlyMine ? 1 : 0) }

    func matches(muscle: MuscleGroup, load: LoadKind, mine: Bool) -> Bool {
        (zone == nil || LibraryGroup(muscle) == zone) && (equipment == nil || load == equipment) && (!onlyMine || mine)
    }
}

extension LoadKind {
    /// El equipo como se lee en la biblioteca: "Barra", "Mancuernas", "Polea", "Máquina", "Peso corporal".
    var libraryName: String {
        switch self {
        case .barbell: String(localized: "Barra")
        case .dumbbells: String(localized: "Mancuernas")
        case .cable: String(localized: "Polea")
        case .machine: String(localized: "Máquina")
        case .bodyweight: String(localized: "Peso corporal")
        }
    }
}

extension MuscleGroup {
    /// La zona del mapa de músculos de la ficha.
    var zone: MuscleZone? {
        switch self {
        case .chest: .chest
        case .shoulders: .shoulders
        case .triceps: .triceps
        case .back: .back
        case .biceps: .biceps
        case .legs: .legs
        case .core: .core
        case .glutes: .glutes
        case .cardio: nil
        }
    }
}

extension Exercise {
    /// El movimiento del pictograma provisional.
    var pose: ExercisePose { LibraryCatalog.pose(key: key, name: name, muscle: muscle) }

    /// Para el buscador y el empate de Importar.
    var libraryValue: LibraryExercise {
        LibraryExercise(key: key, name: name, nameEN: nameEN, load: loadKind.rawValue, tags: muscle.searchWords)
    }
}

// MARK: - El historial por ejercicio

/// Las sesiones de cada ejercicio, leídas una vez de lo guardado (también la sesión de hoy que sigue abierta).
struct ExerciseHistoryIndex {
    /// Sesiones por clave de ejercicio, de la más vieja a la más nueva.
    private(set) var sessions: [String: [ExerciseSessionLog]] = [:]
    /// El mayor tiempo de una serie por tiempo (planchas), por clave.
    private(set) var bestSeconds: [String: Int] = [:]

    /// `only`: solo las series de esa clave (la Ficha y sus hojas): el mismo resultado para esa clave sin indexar el resto.
    @MainActor
    init(workouts: [Workout], only: String? = nil) {
        let sorted = workouts.sorted(by: { $0.startedAt < $1.startedAt })
        // Las series como valores (`WorkoutDigest`): lo terminado no se vuelve a leer de SwiftData.
        for (workout, value) in zip(sorted, WorkoutDigest.values(of: sorted)) {
            var byKey: [String: [WorkoutDigest.SetValue]] = [:]
            for set in value.sets where set.kind.isWorking {
                guard let key = set.exerciseKey, only == nil || key == only else { continue }
                byKey[key, default: []].append(set)
            }
            let open = workout.endedAt == nil ? workout.session : nil
            for (key, sets) in byKey {
                let timed = sets.compactMap { set -> ExerciseSessionLog.TimedSet? in
                    guard set.kind.isTimed, let seconds = set.seconds, seconds > 0 else { return nil }
                    return .init(seconds: seconds, weight: set.performance.weight)
                }
                if let longest = timed.map(\.seconds).max() { bestSeconds[key] = max(bestSeconds[key] ?? 0, longest) }
                let efforts = sets.filter { !$0.kind.isTimed }.map {
                    EffortSet(weight: $0.performance.weight, reps: $0.performance.reps, rpe: $0.rpe)
                }
                guard !efforts.isEmpty || !timed.isEmpty else { continue }
                let pending = open.map { Self.pendingWork(in: $0, exerciseKey: key) } ?? 0
                sessions[key, default: []].append(ExerciseSessionLog(date: workout.startedAt, sets: efforts, timedSets: timed, pending: pending,
                                                                    loaded: sets.reduce(0) {
                    $0 + SetLog.volume($1.performance, drops: $1.dropSegments, kind: $1.kind, side: $1.side, exerciseID: key)
                }))
            }
        }
    }

    /// Lo que cuentan la Biblioteca y la Ficha: lo terminado y la sesión viva (`liveStart`, la de `app.session`). Nunca otra
    /// abierta (una que quedó sin cerrar): Progreso, Historial y la progresión tampoco la ven.
    static func counted(_ workouts: [Workout], liveStart: Date?) -> [Workout] {
        workouts.filter { $0.endedAt != nil || ($0.startedAt == liveStart && liveStart != nil) }
    }

    /// Series de trabajo que faltan de un ejercicio en una sesión abierta.
    static func pendingWork(in session: WorkoutSession, exerciseKey: String) -> Int {
        session.exercises.filter { $0.exerciseID == exerciseKey }.reduce(0) { total, exercise in
            total + exercise.sets.indices.filter { index in
                exercise.sets[index].kind.isWorking && session.status(of: SetRef(slot: exercise.id, index: index)) != .done
            }.count
        }
    }

    func logs(_ key: String) -> [ExerciseSessionLog] { sessions[key] ?? [] }
}

// MARK: - Un ejercicio en la biblioteca

/// Lo que muestra una fila: nombre, equipo, el mejor y cuándo.
struct LibraryEntry: Identifiable, Hashable {
    var key: String
    var name: String
    var equipment: String
    var muscle: MuscleGroup
    var pose: ExercisePose
    var loadKind: LoadKind
    var isBodyweight: Bool
    var isCustom: Bool
    var marks: ExerciseMarks
    var bestSeconds: Int?

    var id: String { key }
    var group: LibraryGroup { LibraryGroup(muscle) }
    var type: TrainingType { muscle.trainingType }
    var isDone: Bool { marks.sessions > 0 || bestSeconds != nil }
    /// "Tuyos": lo que ya has hecho o creaste.
    var isMine: Bool { isDone || isCustom }
    /// La última vez rompió su récord de peso: halo y la fecha en el color del tipo.
    var isRecent: Bool { marks.lastSessionSetRecord && (marks.heaviest?.value.weight ?? 0) > 0 }
}

/// La biblioteca de una vez: los ejercicios visibles con sus marcas.
@MainActor
struct LibraryData {
    let entries: [LibraryEntry]
    let now: Date

    /// Cuándo se rehace: otro guardado, otros ejercicios o entrenamientos, la sesión viva u otro día. Leerla no recorre el
    /// historial.
    struct Key: Equatable {
        var saves: Int
        var exercises: [PersistentIdentifier]
        var workouts: Int
        var live: WorkoutSession?
        var now: Date
        var locale: String

        init(exercises: [Exercise], workouts: [Workout], live: WorkoutSession?, now: Date) {
            saves = ModelSaves.revision
            self.exercises = exercises.map(\.persistentModelID)
            self.workouts = workouts.count
            self.live = live
            self.now = now
            locale = Locale.current.identifier
        }
    }
    /// Dónde está cada clave en `entries`: `entry(_)` y `list` consultan por clave, sin búsquedas lineales.
    private let positions: [String: Int]
    /// El buscador se arma la primera vez que se busca, no al abrir la Biblioteca.
    private let lazyMatcher: LazyMatcher

    /// Guarda el `ExerciseMatcher` una vez armado (la estructura se copia; la caja no).
    private final class LazyMatcher {
        private let library: [LibraryExercise]
        private var matcher: ExerciseMatcher?
        var isBuilt: Bool { matcher != nil }
        init(library: [LibraryExercise]) { self.library = library }
        func get() -> ExerciseMatcher {
            if let matcher { return matcher }
            let built = ExerciseMatcher(library: library, aliases: LibraryCatalog.allAliases)
            matcher = built
            return built
        }
    }

    /// Si el buscador ya se armó (para la prueba de que no se arma sin buscar).
    var matcherIsBuilt: Bool { lazyMatcher.isBuilt }

    init(exercises: [Exercise], workouts: [Workout], now: Date) {
        self.now = now
        let index = ExerciseHistoryIndex(workouts: workouts)
        let visible = exercises.filter { !$0.isHidden }
        entries = visible.map { exercise in
            LibraryEntry(key: exercise.key, name: exercise.localizedName, equipment: exercise.loadKind.libraryName,
                         muscle: exercise.muscle, pose: exercise.pose, loadKind: exercise.loadKind,
                         isBodyweight: exercise.isBodyweight, isCustom: exercise.isCustom,
                         marks: ExerciseProgress.marks(index.logs(exercise.key)), bestSeconds: index.bestSeconds[exercise.key])
        }
        .sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
        positions = Dictionary(entries.enumerated().map { ($1.key, $0) }, uniquingKeysWith: { first, _ in first })
        lazyMatcher = LazyMatcher(library: visible.map(\.libraryValue))
    }

    func entry(_ key: String) -> LibraryEntry? { positions[key].map { entries[$0] } }

    /// Los que creaste tú ("312 ejercicios · 4 creados por ti"). "Tuyos" en las listas es otra cosa: lo que ya hiciste o
    /// creaste (`isMine`), que va primero; el encabezado decía "tuyos" y contaba eso, y se leía como creados.
    var createdCount: Int { entries.filter(\.isCustom).count }

    /// "Los que más haces": los cuatro con más sesiones (en empate, el más reciente).
    var top: [LibraryEntry] {
        Array(entries.filter(\.isDone).sorted { a, b in
            if a.marks.sessions != b.marks.sessions { return a.marks.sessions > b.marks.sessions }
            let da = a.marks.lastDate ?? .distantPast, db = b.marks.lastDate ?? .distantPast
            if da != db { return da > db }
            return a.name < b.name
        }.prefix(4))
    }

    func entries(in group: LibraryGroup) -> [LibraryEntry] { entries.filter { $0.group == group } }

    /// Los de un músculo con un equipo: los tuyos primero (los más hechos arriba), luego los demás por nombre.
    func list(_ group: LibraryGroup, equipment: LibraryEquipmentFilter = .all, query: String = "") -> [LibraryEntry] {
        var items = entries(in: group).filter { equipment.matches($0.loadKind) }
        if !query.trimmingCharacters(in: .whitespaces).isEmpty {
            let allowed = Set(items.map(\.key))
            items = search(query).filter { allowed.contains($0.key) }
            return items.filter(\.isMine) + items.filter { !$0.isMine }
        }
        let mine = items.filter(\.isMine).sorted { a, b in
            if a.marks.sessions != b.marks.sessions { return a.marks.sessions > b.marks.sessions }
            return a.name.localizedStandardCompare(b.name) == .orderedAscending
        }
        return mine + items.filter { !$0.isMine }
    }

    /// Con filtros: lo que pasa por ellos (y por lo escrito, si hay), los tuyos primero (los más hechos arriba).
    func filtered(_ filter: ExerciseFilter, query: String = "") -> [LibraryEntry] {
        let text = query.trimmingCharacters(in: .whitespaces)
        let base = text.isEmpty ? entries : search(text)
        let items = base.filter { filter.matches(muscle: $0.muscle, load: $0.loadKind, mine: $0.isMine) }
        guard text.isEmpty else { return items.filter(\.isMine) + items.filter { !$0.isMine } }
        let mine = items.filter(\.isMine).sorted { a, b in
            if a.marks.sessions != b.marks.sessions { return a.marks.sessions > b.marks.sessions }
            return a.name.localizedStandardCompare(b.name) == .orderedAscending
        }
        return mine + items.filter { !$0.isMine }
    }

    /// Las tres caras de una tarjeta de músculo: primero lo que más haces.
    func faces(_ group: LibraryGroup) -> [ExercisePose] {
        let items = list(group)
        return Array(items.prefix(3)).map(\.pose)
    }

    /// La figura de cada cara, en el mismo orden.
    func faceArtworks(_ group: LibraryGroup) -> [ExerciseArtwork?] {
        Array(list(group).prefix(3)).map(\.artwork)
    }

    /// Lo que coincide con lo escrito, en español, inglés o por sinónimo, del más parecido al menos.
    func search(_ query: String) -> [LibraryEntry] {
        lazyMatcher.get().search(query).compactMap(entry)
    }

    /// Buscar: los tuyos primero y luego la biblioteca.
    func searchSections(_ query: String, filter: ExerciseFilter = .init()) -> (mine: [LibraryEntry], library: [LibraryEntry]) {
        let found = search(query).filter { filter.matches(muscle: $0.muscle, load: $0.loadKind, mine: $0.isMine) }
        return (found.filter(\.isMine), found.filter { !$0.isMine })
    }
}

// MARK: - Acciones

@MainActor
enum LibraryActions {
    /// Ocultar de la biblioteca: no aparece al buscar; el historial se queda.
    static func setHidden(_ hidden: Bool, key: String, context: ModelContext) {
        guard let exercise = exercise(key, in: context) else { return }
        exercise.isHidden = hidden
        context.saveOrReport()
    }

    static func exercise(_ key: String, in context: ModelContext) -> Exercise? {
        try? context.fetch(FetchDescriptor<Exercise>(predicate: #Predicate { $0.key == key })).first
    }

    /// Los lugares donde puede ir un ejercicio nuevo en una rutina: al principio o después de cada bloque (una
    /// superserie no se parte). El número es el `order` que tendrá.
    static func slots(in routine: Routine) -> [(order: Int, after: String?)] {
        var result: [(Int, String?)] = [(0, nil)]
        let items = routine.sortedItems
        for (index, item) in items.enumerated() {
            let next = items.indices.contains(index + 1) ? items[index + 1] : nil
            if let group = item.supersetGroup, next?.supersetGroup == group { continue }
            var names = [item.exercise?.localizedName ?? ""]
            if let group = item.supersetGroup {
                names = items.prefix(index + 1).reversed().prefix { $0.supersetGroup == group }.reversed()
                    .map { $0.exercise?.localizedName ?? "" }
            }
            result.append((index + 1, names.formatted(.list(type: .and))))
        }
        return result
    }

    /// Agrega un ejercicio a una rutina en el lugar `order`: tres series de trabajo con el peso de la última vez
    /// (o vacío si nunca lo has hecho) y las reps de su "Cómo sube".
    @discardableResult
    static func add(_ exercise: Exercise, to routine: Routine, at order: Int, workouts: [Workout],
                    context: ModelContext, target: (any SaveTarget)? = nil) -> RoutineExercise? {
        // La hoja conserva la posición para reintentar. Aislar los cambios ajenos antes de renumerar.
        guard !context.hasChanges || context.saveOrReport() else { return nil }
        let items = routine.sortedItems
        let position = min(max(0, order), items.count)
        let previous = items.filter { $0.order >= position }.map { ($0, $0.order) }
        for (item, _) in previous { item.order += 1 }
        let index = ExerciseHistoryIndex(workouts: workouts)
        let last = index.logs(exercise.key).last?.top
        let reps: Int = switch exercise.progression {
        case .doubleProgression(let minReps, _, _): minReps
        case .reserve(let reps, _, _): reps
        default: last?.reps ?? 10
        }
        let spec = exercise.defaultSpec(last: last.map { SetPerformance(weight: $0.weight, reps: $0.reps) }, seconds: index.bestSeconds[exercise.key], reps: reps)
        let range: ClosedRange<Int>? = if case .doubleProgression(let a, let b, _) = exercise.progression, a <= b { a...b } else { nil }
        let entry = RoutineExercise(order: position, exercise: exercise, repRange: range)
        context.insert(entry)
        entry.routine = routine
        for n in 0..<3 {
            let set = RoutineSet(order: n, spec: spec)
            context.insert(set)
            set.item = entry
        }
        guard SaveProblems.current.saveDraft(target ?? context, revert: {
            // SwiftData puede dejar la fila insertada en la relación en memoria tras rollback().
            entry.routine = nil
            entry.exercise = nil
            for (item, oldOrder) in previous { item.order = oldOrder }
            context.rollback()
        }) else { return nil }
        return entry
    }

    /// Deshace `add`: quita el ejercicio y cierra el hueco.
    static func undoAdd(_ entry: RoutineExercise, context: ModelContext) {
        guard let routine = entry.routine else { return }
        let order = entry.order
        context.delete(entry)
        for item in routine.sortedItems where item !== entry && item.order > order { item.order -= 1 }
        context.saveOrReport()
    }
}

import Foundation
import SwiftData
import CenitCore
import CenitDesign
import CenitInsights
import CenitMotion

// La Ficha del ejercicio v6 como datos: desde dónde se abrió, tus marcas, la evolución, el historial, la nota y las
// alternativas. Todo sale del historial guardado.

/// Desde dónde se abrió la ficha. Solo cambian la línea de arriba y la primera opción del menú ···.
enum FichaOrigin: Hashable, Sendable {
    /// Desde la sesión: "En Empuje B · ejercicio 2"; el menú empieza con "Reemplazar en esta sesión".
    case session(routine: String, number: Int, routineKey: String? = nil)
    /// Desde el detalle de una rutina: la misma línea; el menú empieza con "Agregar a una rutina".
    case routine(name: String, number: Int, routineKey: String, itemID: PersistentIdentifier)
    /// Desde la Biblioteca: "Biblioteca · Pecho".
    case library(LibraryGroup)

    var line: String {
        switch self {
        case .session(let routine, let number, _), .routine(let routine, let number, _, _):
            String(localized: "En \(routine) · ejercicio \(number)")
        case .library(let group):
            String(localized: "Biblioteca · \(group.name)")
        }
    }

    var isSession: Bool { if case .session = self { true } else { false } }

    /// Los nombres pueden repetirse o cambiar mientras la ficha está abierta.
    @MainActor
    func sourceRoutine(in routines: [Routine]) -> Routine? {
        guard case .routine(_, _, let key, _) = self else { return nil }
        return routines.first { $0.key == key }
    }

    @MainActor
    func sourceRow(in detail: RoutineDetailData, exerciseKey: String) -> RoutineDetailData.Row? {
        guard case .routine(_, _, let key, let id) = self, detail.routine.key == key else { return nil }
        return detail.rows.first { $0.id == id && $0.key == exerciseKey }
    }
}

/// Lo que la sesión hace por la ficha: reemplazar, editar y la nota viven en la sesión (sus hojas ya existen).
struct FichaSessionHooks {
    var replace: () -> Void
    var edit: () -> Void
    var note: () -> Void
}

/// El periodo de la evolución.
enum FichaRange: Int, CaseIterable, Hashable, Sendable {
    case threeMonths, sixMonths, all

    var title: String {
        switch self {
        case .threeMonths: String(localized: "3 meses")
        case .sixMonths: String(localized: "6 meses")
        case .all: String(localized: "Todo")
        }
    }

    func start(now: Date) -> Date? {
        let calendar = WeekPlan.calendar
        switch self {
        case .threeMonths: return calendar.date(byAdding: .month, value: -3, to: now)
        case .sixMonths: return calendar.date(byAdding: .month, value: -6, to: now)
        case .all: return nil
        }
    }
}

/// Una fila del historial: "Hoy ●●○ 34 × 10, 10".
struct FichaHistoryRow: Identifiable, Hashable {
    /// Dos sesiones importadas pueden tener exactamente la misma fecha de inicio.
    var id: Int
    var date: Date
    var label: String
    var done: Int
    var pending: Int
    var summary: String
    /// El peso más alto de la sesión, para marcar tu mejor día y cuánto cambió contra la anterior.
    var top: Double = 0
    var isBest = false
    var change: Double?
}

/// Una alternativa con su peso ("Press inclinado en máquina · Hammer · tu historial · 60 kg").
struct FichaAlternative: Identifiable, Hashable {
    var key: String
    var name: String
    var meta: String
    var load: String
    var id: String { key }
}

/// Las tres pestañas de la ficha. Con el Duo abierto no hay pestañas: dos columnas.
enum FichaTab: String, CaseIterable, Hashable, Sendable {
    case technique = "tecnica", progress = "progreso", history = "historial"

    var title: String {
        switch self {
        case .technique: String(localized: "Técnica", comment: "Pestaña de la ficha: cómo se hace, músculos y alternativas")
        case .progress: String(localized: "Progreso", comment: "Pestaña de la ficha: tus marcas, la evolución y tu nota")
        case .history: String(localized: "Historial", comment: "Pestaña de la ficha: tus sesiones de este ejercicio")
        }
    }

    /// En la sesión se va a ver cómo se hace; desde la Biblioteca o una rutina, cómo vas. Un ejercicio que nunca has hecho
    /// abre en Técnica: Progreso estaría vacío. `-cenitFichaTab tecnica | progreso | historial` la fija para las capturas.
    static func initial(origin: FichaOrigin, everDone: Bool, override: String? = nil) -> FichaTab {
        if let override, let tab = FichaTab(rawValue: override) { return tab }
        if origin.isSession || !everDone { return .technique }
        return .progress
    }
}

/// Si tu reloj cuenta las reps de este ejercicio, y por qué no. Los que sí salen de `RepCountability`, la misma lista que
/// usa el reloj: aquí no hay copia.
enum WatchCounting: Hashable, Sendable {
    case counts
    /// La muñeca se mueve, pero falta probarlo.
    case untested
    /// Se probó y falla mucho.
    case unreliable
    /// La mano va en la agarradera de la máquina.
    case stillWrist
    /// De un brazo: el reloj puede ir en el otro.
    case otherArm

    /// Los que ya se midieron y no alcanzaron.
    private static let measuredShort: Set<String> = ["band-lat-pulldown"]

    /// Nil: no hay reps que contar (tiempo, cardio, estirar) o es un ejercicio tuyo, que nadie ha medido ni medirá.
    @MainActor
    init?(_ exercise: Exercise) {
        self.init(key: exercise.key, muscle: exercise.muscle, load: exercise.loadKind, measure: exercise.measure,
                  unilateral: exercise.isUnilateral, custom: exercise.isCustom)
    }

    init?(key: String, muscle: MuscleGroup, load: LoadKind, measure: ExerciseMeasure, unilateral: Bool, custom: Bool = false) {
        guard !custom, muscle != .cardio, measure == .weightAndReps || measure == .reps else { return nil }
        if RepCountability.counts(key) { self = .counts; return }
        switch muscle {
        case .legs, .glutes:
            // En el Smith las manos bajan con la barra: ahí sí hay movimiento, solo falta probarlo.
            self = load == .machine && !key.hasPrefix("smith-") ? .stillWrist : .untested
        case _ where unilateral && muscle != .core:
            guard load != .bodyweight else { return nil }
            self = .otherArm
        default:
            self = Self.measuredShort.contains(key) ? .unreliable : .untested
        }
    }

    var title: String {
        switch self {
        case .counts: String(localized: "Tu reloj lo cuenta", comment: "Ficha: el Apple Watch cuenta las reps de este ejercicio")
        case .untested, .unreliable: String(localized: "Tu reloj todavía no lo cuenta", comment: "Ficha: el Apple Watch aún no cuenta las reps")
        case .stillWrist, .otherArm: String(localized: "Tu reloj no puede contarlo", comment: "Ficha: el Apple Watch no puede contar las reps")
        }
    }

    var reason: String {
        switch self {
        case .counts: String(localized: "Te dice cuántas cuando acierta", comment: "Ficha, después de «Tu reloj lo cuenta»")
        case .untested: String(localized: "Falta probarlo", comment: "Ficha, después de «Tu reloj todavía no lo cuenta»")
        case .unreliable: String(localized: "Falla mucho", comment: "Ficha, después de «Tu reloj todavía no lo cuenta»")
        case .stillWrist: String(localized: "Tu muñeca no se mueve", comment: "Ficha, después de «Tu reloj no puede contarlo»")
        case .otherArm: String(localized: "Puede ir en el otro brazo", comment: "Ficha, después de «Tu reloj no puede contarlo»")
        }
    }
}

/// La ficha calculada.
@MainActor
struct FichaData {
    /// En el reloj la serie se lee sola, sin la unidad de la tarjeta del iPhone.
    var showLoadUnit = false
    let exercise: Exercise
    let sessions: [ExerciseSessionLog]
    let marks: ExerciseMarks
    let now: Date

    init(exercise: Exercise, workouts: [Workout], now: Date) {
        self.init(exercise: exercise, index: ExerciseHistoryIndex(workouts: workouts, only: exercise.key), now: now)
    }

    init(exercise: Exercise, index: ExerciseHistoryIndex, now: Date) {
        self.exercise = exercise
        self.now = now
        sessions = index.logs(exercise.key)
        marks = ExerciseProgress.marks(sessions)
    }

    var type: TrainingType { exercise.muscle.trainingType }
    var guide: LibraryCatalog.Guide? { LibraryCatalog.guide(exercise.key) }

    /// "Mancuernas · banco a 30° · empuje inclinado", o el equipo y el músculo. «Abdomen · rueda», la etiqueta de color
    /// encima del nombre.
    var eyebrow: String {
        let equipment = exercise.localizedEquipment.isEmpty ? exercise.loadKind.libraryName : exercise.localizedEquipment
        return [exercise.muscle.localizedName, equipment.inSentence].joined(separator: " · ")
    }

    /// El detalle sin lo que ya dice la etiqueta («Mancuernas · banco a 30°» → «Banco a 30°»).
    var detailWithoutEyebrow: String {
        let said = Set(eyebrow.lowercased().components(separatedBy: " · "))
        let parts = detail.components(separatedBy: " · ").filter { !said.contains($0.lowercased()) }
        guard let first = parts.first else { return detail }
        return ([first.prefix(1).uppercased() + first.dropFirst()] + parts.dropFirst()).joined(separator: " · ")
    }

    var detail: String {
        if let guide { return String(localized: guide.detail) }
        return [exercise.localizedEquipment.isEmpty ? exercise.loadKind.libraryName : exercise.localizedEquipment,
                exercise.muscle.localizedName.inSentence]
            .joined(separator: " · ")
    }

    /// "Con mancuernas · pecho" (la cabecera del menú).
    var menuSubtitle: String {
        let equipment = exercise.loadKind.libraryName.inSentence
        let group = LibraryGroup(exercise.muscle).name.inSentence
        let text = String(localized: "Con \(equipment) · \(group)")
        return text.prefix(1).uppercased(with: .autoupdatingCurrent) + text.dropFirst()
    }

    // MARK: Tus marcas

    /// El 1RM redondeado a kilo: "42".
    /// Redondeado a entero en la unidad que se muestra (42 kg o 92 lb, no 92.6), guardado en kilos.
    var oneRepMax: Double? {
        // Con tu peso, el máximo estimado solo contaba el lastre; se dice tu mejor serie.
        guard !exercise.measure.isTimed, !exercise.isBodyweight else { return nil }
        let unit = WeightDisplay.unit
        return marks.oneRepMax.map { unit.kilograms(unit.value($0.central).rounded()) }
    }

    /// Con tu peso, tu mejor serie: «+5 × 6». Sin lastre, las repeticiones ya lo dicen.
    var bestSet: String? {
        guard exercise.isBodyweight, !exercise.measure.isTimed, let best = marks.heaviest?.value, best.weight != 0 else { return nil }
        return LibraryText.performance(best, bodyweight: true)
    }

    /// "Récord hoy · 34 × 10" o "Récord · 32 × 10 · 15 oct".
    var recordLine: String? {
        guard !exercise.measure.isTimed else { return nil }
        // Con tu peso, la serie con menos ayuda (o con tu peso) también es récord.
        guard let heaviest = marks.heaviest, heaviest.value.weight > 0 || exercise.isBodyweight else { return nil }
        let value = LibraryText.performance(heaviest.value, bodyweight: exercise.isBodyweight)
        if isToday(heaviest.date) { return String(localized: "Récord hoy · \(value)") }
        return String(localized: "Récord · \(value) · \(Self.shortDate(heaviest.date))")
    }

    var recordIsToday: Bool {
        let date = exercise.measure.isTimed ? longestSet?.date : marks.heaviest?.date
        return date.map { isToday($0) } ?? false
    }

    /// "28 × 14" y "Más repeticiones · 8 sep".
    var mostReps: (value: String, caption: String)? {
        guard !exercise.measure.isTimed, let best = marks.mostReps else { return nil }
        let weighted = best.value.weight > 0 || (best.value.weight < 0 && exercise.isBodyweight)
        let value = weighted ? LibraryText.performance(best.value, bodyweight: exercise.isBodyweight)
            : String(localized: "\(best.value.reps) reps", comment: "Mejor serie sin peso")
        return (value, String(localized: "Más repeticiones · \(Self.shortDate(best.date))"))
    }

    /// "1,020 kg" y "Mejor volumen · 15 oct".
    var bestVolume: (value: String, caption: String)? {
        guard !exercise.measure.isTimed, let best = marks.bestVolume else { return nil }
        return (MassText.whole(best.value), String(localized: "Mejor volumen · \(Self.shortDate(best.date))"))
    }

    // MARK: La tira de tres datos

    /// Al editar cómo se mide el ejercicio, la carga de cada serie ya guardada se conserva.
    private func timedText(_ set: ExerciseSessionLog.TimedSet) -> String {
        SessionText.timed(set.seconds, weight: set.weight)
    }

    private var longestSet: DatedMark<ExerciseSessionLog.TimedSet>? {
        sessions.compactMap { session in
            session.longest.map { DatedMark($0, date: session.date) }
        }.max { $0.value.seconds < $1.value.seconds }
    }

    /// La serie más pesada o, en ejercicios por tiempo, la más larga con su carga.
    var recordValue: String? {
        if exercise.measure.isTimed {
            return longestSet.map { timedText($0.value) }
        }
        guard let heaviest = marks.heaviest, heaviest.value.weight > 0 || exercise.isBodyweight else { return nil }
        return LibraryText.performance(heaviest.value, bodyweight: exercise.isBodyweight, showUnit: showLoadUnit)
    }

    /// "34 × 10": la mejor serie de tu última sesión.
    var lastValue: String? {
        if exercise.measure.isTimed { return sessions.last(where: { $0.longest != nil })?.longest.map(timedText) }
        guard let top = sessions.last?.top else { return nil }
        return LibraryText.performance(SetPerformance(weight: top.weight, reps: top.reps), bodyweight: exercise.isBodyweight, showUnit: showLoadUnit)
    }

    /// La última sesión igualó tu récord: la tira no repite el número.
    var lastIsRecord: Bool {
        guard !exercise.measure.isTimed, let best = marks.heaviest?.value, let last = sessions.last?.top else { return false }
        return (best.weight > 0 || exercise.isBodyweight) && best.weight == last.weight && best.reps == last.reps
    }

    /// Cuánto cambió tu fuerza estimada (1RM) en 30 días, como fracción (0.05 = +5 %). Nil si no hay con qué comparar:
    /// ninguna sesión de hace más de 30 días o ninguna en los últimos 30.
    var monthChange: Double? {
        guard !exercise.measure.isTimed else { return nil }
        guard let cut = WeekPlan.calendar.date(byAdding: .day, value: -30, to: now) else { return nil }
        let before = sessions.filter { $0.date < cut }
        guard !before.isEmpty, sessions.contains(where: { $0.date >= cut }),
              let then = ExerciseProgress.smoothedOneRepMax(before)?.central, then > 0,
              let current = ExerciseProgress.smoothedOneRepMax(sessions)?.central else { return nil }
        return (current - then) / then
    }

    // MARK: Evolución

    func evolution(_ range: FichaRange) -> ExerciseProgress.Evolution {
        ExerciseProgress.evolution(sessions, since: range.start(now: now))
    }

    /// "+4 kg en 3 meses".
    func change(_ evolution: ExerciseProgress.Evolution, range: FichaRange) -> String {
        let delta = evolution.change
        let amount = MassText.string(delta, sign: true)
        if delta == 0 {
            return switch range {
            case .threeMonths: String(localized: "Igual en 3 meses")
            case .sixMonths: String(localized: "Igual en 6 meses")
            case .all: String(localized: "Igual desde el principio")
            }
        }
        return switch range {
        case .threeMonths: String(localized: "\(amount) en 3 meses", comment: "Cuánto cambió el peso, con su unidad: +4 kg en 3 meses")
        case .sixMonths: String(localized: "\(amount) en 6 meses", comment: "Cuánto cambió el peso, con su unidad")
        case .all: String(localized: "\(amount) desde el principio", comment: "Cuánto cambió el peso, con su unidad")
        }
    }

    /// "Peso de tu mejor serie en cada sesión. La fuerza estimada (1RM) va de 39 a 44 kg en el mismo periodo."
    func evolutionNote(_ evolution: ExerciseProgress.Evolution) -> String {
        guard !exercise.isBodyweight, let range = evolution.oneRepMaxRange else { return String(localized: "Peso de tu mejor serie en cada sesión.") }
        let low = MassText.wholeNumber(range.lowerBound), high = MassText.wholeNumber(range.upperBound)
        if low == high {
            return String(localized: "Peso de tu mejor serie en cada sesión. La fuerza estimada (1RM) es de \(MassText.whole(range.lowerBound)).")
        }
        return String(localized: "Peso de tu mejor serie en cada sesión. La fuerza estimada (1RM) va de \(low) a \(MassText.whole(range.upperBound)) en el mismo periodo.")
    }

    /// Si lleva 3 sesiones sin subir el e1RM ni las reps al mismo peso (`StagnationRule`): la sugerencia va después de la
    /// nota de la evolución.
    var stagnation: StagnationInsightInput? {
        StagnationRule.current(sessions, of: exercise.key, now: now).map {
            StagnationInsightInput(exercise: exercise.localizedName, stagnation: $0, isBodyweight: exercise.isBodyweight)
        }
    }

    /// Para VoiceOver: "Peso de tu mejor serie: de 28 a 34 kilos en 12 sesiones".
    func evolutionAccessibility(_ evolution: ExerciseProgress.Evolution) -> String {
        let values = evolution.points.map(\.value)
        guard let first = values.first, let last = values.last else { return "" }
        return String(localized: "Peso de tu mejor serie: de \(MassText.string(first)) a \(MassText.string(last)) en \(values.count) sesiones")
    }

    // MARK: Historial

    /// De la más nueva a la más vieja.
    var historyRows: [FichaHistoryRow] {
        let ordered = sessions.enumerated().map { index, session in
            let strength = Self.summary(session.sets, bodyweight: exercise.isBodyweight, pair: PairedDumbbells.isPair(exercise), showUnit: showLoadUnit)
            let summary = ([strength] + session.timedSets.map(timedText)).filter { !$0.isEmpty }.joined(separator: ", ")
            return FichaHistoryRow(id: index, date: session.date, label: dayLabel(session.date),
                                   done: session.sets.count + session.timedSets.count, pending: session.pending,
                                   summary: summary, top: session.top?.weight ?? 0)
        }
        // La misma serie que ganó en Progreso, incluso al empatar peso o fecha. El tiempo no es carga.
        let bestIndex = marks.heaviest.flatMap { best in
            sessions.firstIndex { session in
                session.date == best.date && session.top?.weight == best.value.weight && session.top?.reps == best.value.reps
            }
        }
        return ordered.enumerated().map { index, row in
            var row = row
            row.isBest = !exercise.measure.isTimed && index == bestIndex && ordered.count > 1
            if !exercise.measure.isTimed, index > 0, sessions[index].top != nil, sessions[index - 1].top != nil {
                row.change = row.top - ordered[index - 1].top
            }
            return row
        }.reversed()
    }

    /// "34 × 10, 10, 9" (mismo peso) o "32 × 10, 34 × 8"; con dos mancuernas, "2× 34 × 10".
    static func summary(_ sets: [EffortSet], bodyweight: Bool, pair: Bool = false, showUnit: Bool = false) -> String {
        guard let first = sets.first else { return "" }
        if sets.allSatisfy({ $0.weight == first.weight }) {
            let reps = sets.map { $0.reps.formatted() }.joined(separator: ", ")
            let load = showUnit ? SessionText.mass(first.weight, bodyweight: bodyweight) : SessionText.weight(first.weight, bodyweight: bodyweight)
            return String(localized: "\(pair && first.weight > 0 ? SessionText.paired(load) : load) × \(reps)", comment: "Peso por reps de varias series")
        }
        return sets.map {
            let text = LibraryText.performance(SetPerformance(weight: $0.weight, reps: $0.reps), bodyweight: bodyweight, showUnit: showUnit)
            return pair && $0.weight > 0 ? SessionText.paired(text) : text
        }
            .joined(separator: ", ")
    }

    /// "Hoy", "Ayer" o "Jue 15 oct".
    func dayLabel(_ date: Date) -> String {
        let calendar = WeekPlan.calendar
        if calendar.isDate(date, inSameDayAs: now) { return String(localized: "Hoy") }
        if let yesterday = calendar.date(byAdding: .day, value: -1, to: now), calendar.isDate(date, inSameDayAs: yesterday) {
            return String(localized: "Ayer")
        }
        // "jue, 15 oct" o "Thu, Oct 15" con la plantilla del idioma; la fila lo lleva sin coma ni "de".
        let formatter = DateFormatter()
        formatter.locale = .autoupdatingCurrent
        formatter.setLocalizedDateFormatFromTemplate("EEEdMMM")
        let text = formatter.string(from: date).replacingOccurrences(of: ",", with: "")
            .replacingOccurrences(of: " de ", with: " ").replacingOccurrences(of: ".", with: "")
        return text.prefix(1).uppercased(with: .autoupdatingCurrent) + text.dropFirst()
    }

    /// "8 sep".
    static func shortDate(_ date: Date) -> String {
        date.formatted(.dateTime.day().month(.abbreviated))
    }

    private func isToday(_ date: Date) -> Bool { WeekPlan.calendar.isDate(date, inSameDayAs: now) }

    // MARK: Músculos

    var primaryName: String {
        if let focus = guide?.focus { return String(localized: focus) }
        return exercise.muscle.localizedName
    }

    /// "Frente: pecho principal; hombro y tríceps secundarios".
    func mapLabel(front: Bool) -> String {
        let zones: Set<MuscleZone> = front ? [.chest, .shoulders, .biceps, .core, .legs] : [.back, .shoulders, .triceps, .glutes, .legs]
        let primary = [exercise.muscle].filter { $0.zone.map(zones.contains) ?? false }.map(\.localizedName)
        let secondary = exercise.secondaryMuscles.filter { $0.zone.map(zones.contains) ?? false }.map(\.localizedName)
        let side = front ? String(localized: "Frente") : String(localized: "Espalda", comment: "Vista de espalda del cuerpo")
        var parts: [String] = []
        if !primary.isEmpty { parts.append(String(localized: "\(primary.formatted(.list(type: .and))) principal")) }
        if !secondary.isEmpty {
            parts.append(secondary.count == 1 ? String(localized: "\(secondary[0]) secundario")
                         : String(localized: "\(secondary.formatted(.list(type: .and))) secundarios"))
        }
        if parts.isEmpty { parts.append(String(localized: "sin músculos marcados")) }
        return String(localized: "\(side): \(parts.joined(separator: "; "))")
    }

    // MARK: Compartir

    /// El texto de "Compartir": su ficha y tu mejor marca.
    var shareText: String {
        var lines = [exercise.localizedName, detail]
        if let oneRepMax { lines.append(String(localized: "Tu 1RM estimado: \(MassText.whole(oneRepMax))")) }
        if exercise.measure.isTimed {
            if let best = longestSet {
                lines.append(String(localized: "Récord · \(timedText(best.value)) · \(Self.shortDate(best.date))"))
            }
        } else if let heaviest = marks.heaviest, heaviest.value.weight > 0 || exercise.isBodyweight {
            lines.append(String(localized: "Peso máximo: \(LibraryText.performance(heaviest.value, bodyweight: exercise.isBodyweight)) · \(Self.shortDate(heaviest.date))"))
        }
        if let mostReps { lines.append("\(mostReps.caption): \(mostReps.value)") }
        if let bestVolume { lines.append("\(bestVolume.caption): \(bestVolume.value)") }
        lines.append(String(localized: "Desde Curlift"))
        return lines.joined(separator: "\n")
    }

    // MARK: Alternativas

    /// Tres sustitutos del mismo músculo con su peso (`CatalogAlternatives`, motivo "está ocupada").
    func alternatives(context: ModelContext, workouts: [Workout]) -> [FichaAlternative] {
        let history = TrainingHistory(workouts: workouts.filter { $0.endedAt != nil })
        return alternatives(catalog: SessionStore.catalog(in: context, history: history), available: GymStore.setup(in: context).availableLoads)
    }

    func alternatives(catalog: [CatalogEntry], available: Set<LoadKind>) -> [FichaAlternative] {
        Self.replacements(for: exercise.key, catalog: catalog, available: available, excluding: []).map { alternative in
            let source = ReplaceSheet.source(alternative)
            let meta = [alternative.equipment, source].compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: " · ")
            return FichaAlternative(key: alternative.key, name: alternative.name, meta: meta, load: ReplaceSheet.load(alternative))
        }
    }

    /// Los sustitutos con su peso propuesto.
    static func replacements(for key: String, catalog: [CatalogEntry], available: Set<LoadKind>, excluding today: Set<String>) -> [Alternative] {
        guard let original = catalog.first(where: { $0.key == key }) else { return [] }
        let top = original.lastTop
        let request = AlternativesRequest(original: original, originalWeight: top?.weight ?? 0, targetReps: top?.reps ?? 10,
                                          reason: .busy, excluded: today.union([key]), available: available)
        return CatalogAlternatives().alternatives(for: request, catalog: catalog)
    }

    // MARK: Nota

    /// Solo se muestra una nota de rutina si se identifica su fila. Sin origen inequívoco queda la nota general.
    func noteItem(routines: [Routine], origin: FichaOrigin) -> RoutineExercise? {
        switch origin {
        case .routine(_, _, _, let id):
            return origin.sourceRoutine(in: routines)?.sortedItems.first { $0.persistentModelID == id && $0.exercise === exercise }
        case .session(_, _, let key):
            guard let key, !key.isEmpty else { return nil }
            return routines.first { $0.key == key }?.uniqueItem(for: exercise.key)
        case .library:
            return nil
        }
    }

    func note(routines: [Routine], origin: FichaOrigin) -> String? {
        if let item = noteItem(routines: routines, origin: origin), let note = item.localizedNote { return note }
        guard let note = exercise.note, !note.isEmpty else { return nil }
        return note
    }
}

import Foundation
import Observation
import SwiftData
import CenitCore
import CenitDesign

/// El recorrido inicial: en qué pantalla vas, qué necesitas, qué programa sale y en qué días. Lo que eliges se guarda de verdad
/// solo al terminar (el programa, los días y la meta de la semana); mientras tanto queda apuntado en el teléfono para retomarlo
/// donde ibas si cierras la app.
@MainActor
@Observable
final class RecorridoModel {
    enum Step: String, Codable, Sendable {
        /// La portada.
        case cover
        /// ¿Qué necesitas?
        case needs
        /// El programa de lo que escogiste, con sus alternativas.
        case program
        /// Empezar a tu modo.
        case ownWay
        /// La serie de práctica, su descanso, cuándo subir y el récord.
        case set, rest, raise, record
        /// La IA opcional (`RecorridoSwitch.connectsAI`).
        case ai
        /// Tu primer día, o la pantalla vacía de quien no escogió programa.
        case day, empty
        /// Tu primera serie de verdad.
        case first
    }

    /// Cómo se sale del recorrido.
    enum Exit: Equatable {
        /// A Entrenar.
        case home
        case library
        /// La sesión ya está abierta.
        case session
        /// A armar tu rutina.
        case routineEditor
    }

    private(set) var step: Step = .cover
    /// De dónde se llegó, para saber cómo entra la pantalla.
    private(set) var previous: Step = .cover
    private(set) var door: RecorridoDoor?
    private(set) var need: RecorridoNeed?
    /// Los días que escogiste (1 = lunes … 7 = domingo).
    private(set) var weekdays: [Int] = [1, 3, 5]
    /// «Aún no uso barra» cambia el programa de fuerza por el de empezar.
    private(set) var usesBarbell = true
    private(set) var empty: RecorridoEmpty = .nothing
    /// La tarjeta del programa, abierta.
    var isSheetOpen = false
    /// Se abrió para leer por qué funciona.
    private(set) var opensAtScience = false

    // La práctica: vive aquí y en ningún otro lado.
    private(set) var weight: Double = 0
    private(set) var reps = 0
    var restsByPulse = false

    /// Cada toque de «Hoy no» tiene su propia espera. Editar los días invalida la anterior.
    private(set) var readyID: UUID?
    var isReady: Bool { readyID != nil }
    private(set) var hasSaved = false
    /// La rutina de tu primer día, ya guardada: el Inicio busca su tarjeta.
    private(set) var firstRoutineKey: String?
    /// Camino al Inicio: la figura ya se fue.
    var isLeaving = false
    /// El hilo de tu primer día ya se tejió.
    var threadDrawn = false

    private(set) var program: Program?
    private(set) var example: RecorridoExample?

    /// Desde Ajustes, solo para volver a verlo: se escoge y se practica igual, pero nada se guarda ni se retoma.
    let isReplay: Bool

    private let context: ModelContext
    private let defaults: UserDefaults
    private let now: () -> Date

    init(context: ModelContext, defaults: UserDefaults = .standard, now: @escaping () -> Date = { .now }, isReplay: Bool = false) {
        self.isReplay = isReplay
        self.context = context
        self.defaults = defaults
        self.now = now
        if !isReplay { resume() }
    }

    // MARK: Ir y regresar

    func go(_ next: Step) {
        guard next != step, !hasSaved || next == .first else { return }
        readyID = nil
        previous = step
        step = next
        isSheetOpen = false
        save()
    }

    /// La pantalla a la que regresa el botón o deslizar.
    var back: Step? {
        switch step {
        case .program, .ownWay: .needs
        case .set: .program
        case .rest, .raise: .set
        case .record: .raise
        case .ai: .record
        case .empty: empty == .free || empty == .routine || (isReplay && empty == .plan) ? .ownWay : .needs
        case .cover, .needs, .day, .first: nil
        }
    }

    /// La que sigue después de practicar.
    var next: Step? {
        switch step {
        case .rest: .raise
        case .raise: .record
        case .record: RecorridoSwitch.connectsAI ? .ai : .day
        case .ai: .day
        default: nil
        }
    }

    func open(_ door: RecorridoDoor) {
        self.door = door
        if need?.door != door, let first = door.needs.first { choose(first) }
        go(.program)
    }

    /// «Saltar intro»: a tu primer día si ya hay programa; si no, a donde se elige.
    func skip() {
        guard need == nil else { return go(.day) }
        empty = .nothing
        go(.empty)
    }

    func finish(without destination: RecorridoEmpty) {
        empty = destination
        go(.empty)
    }

    /// «Cambiar»: otra vez a escoger.
    func change() {
        guard !hasSaved else { return }
        readyID = nil
        threadDrawn = false
        go(.needs)
    }

    func openSheet(atScience: Bool) {
        opensAtScience = atScience
        isSheetOpen = true
    }

    // MARK: Elegir

    func choose(_ need: RecorridoNeed) {
        guard !hasSaved, self.need?.id != need.id else { return }
        self.need = need
        door = need.door
        usesBarbell = true
        readyID = nil
        threadDrawn = false
        weekdays = Self.usual(count: ProgramGuide.guide(need.programID)?.daysPerWeek.max() ?? weekdays.count)
        resolve()
        save()
    }

    /// Los días que se proponen, con descanso entre ellos cuando caben.
    static func usual(count: Int) -> [Int] {
        switch count {
        case ...2: [1, 4]
        case 3: [1, 3, 5]
        case 4: [1, 2, 4, 5]
        case 5: [1, 2, 3, 4, 5]
        default: [1, 2, 3, 4, 5, 6]
        }
    }

    /// Un día se prende o se apaga. Siempre queda al menos uno y un día libre.
    func toggle(_ weekday: Int) {
        guard !hasSaved else { return }
        let next = weekdays.contains(weekday) ? weekdays.filter { $0 != weekday } : (weekdays + [weekday]).sorted()
        guard (1...6).contains(next.count) else { return }
        readyID = nil
        weekdays = next
        resolve()
        save()
    }

    func toggleBarbell() {
        guard !hasSaved else { return }
        readyID = nil
        usesBarbell.toggle()
        resolve()
        save()
    }

    /// El programa de cada necesidad. Fuerza y músculo cambian con los días que tengas.
    static func programID(need: RecorridoNeed, days: Int, usesBarbell: Bool) -> String {
        switch need.id {
        case RecorridoNeed.strength: !usesBarbell || days < 3 ? "empezar" : days < 4 ? "fuerza-3" : "fuerza-4"
        case RecorridoNeed.muscle: days < 3 ? "empezar" : days < 4 ? "musculo-3" : days < 6 ? "torso-pierna-4" : "musculo-6"
        default: need.programID
        }
    }

    private func resolve() {
        guard let need else { program = nil; example = nil; return }
        let id = Self.programID(need: need, days: weekdays.count, usesBarbell: usesBarbell)
        let changed = program?.id != id
        program = ProgramCatalog.program(id)
        guard changed else { return }
        example = program.flatMap { RecorridoExample(program: $0) }
        weight = example?.base ?? 0
        reps = example?.startReps ?? 0
    }

    // MARK: Los días

    /// Con cuántos días se puede hacer.
    var daysRange: ClosedRange<Int> {
        let counts = program.flatMap { ProgramGuide.guide($0.id)?.daysPerWeek } ?? []
        let low = counts.min() ?? program?.days.count ?? 1
        return low...max(low, counts.max() ?? low)
    }

    /// Los días que usa el programa, de los que tienes, lo más separados que se pueda.
    var usedWeekdays: [Int] { Self.spread(weekdays, count: min(weekdays.count, daysRange.upperBound)) }

    static func spread(_ weekdays: [Int], count: Int) -> [Int] {
        guard count < weekdays.count else { return weekdays }
        guard count > 1 else { return Array(weekdays.prefix(1)) }
        let last = Double(weekdays.count - 1)
        return (0..<count).map { weekdays[Int((Double($0) * last / Double(count - 1)).rounded())] }
    }

    /// El programa con tus días. Si diste menos de los que pide, se completan con los suyos.
    var scheduled: Program? {
        guard let program else { return nil }
        var days = usedWeekdays
        for weekday in program.days.compactMap(\.preferredWeekday) + Array(1...7) where days.count < daysRange.lowerBound && !days.contains(weekday) {
            days.append(weekday)
        }
        days.sort()
        guard var scheduled = ProgramCatalog.program(program.id, daysPerWeek: days.count) else { return program }
        for index in scheduled.days.indices { scheduled.days[index].preferredWeekday = days[index] }
        return scheduled
    }

    // MARK: La práctica

    @ObservationIgnored private var names: [String: String] = [:]

    /// El nombre de un ejercicio, en el idioma de la app.
    func name(_ key: String) -> String {
        if let known = names[key] { return known }
        let found = (try? context.fetch(FetchDescriptor<Exercise>(predicate: #Predicate { $0.key == key })))?.first?.localizedName ?? ""
        names[key] = found
        return found
    }

    func nudgeWeight(_ steps: Int) {
        guard let example else { return }
        weight = example.weight(weight, by: steps)
        save()
    }

    func nudgeReps(_ steps: Int) {
        reps = RecorridoExample.reps(reps, by: steps)
        save()
    }

    // MARK: Terminar

    /// Guarda tu programa con tus días y da por terminada la bienvenida. Devuelve la rutina de tu primer día.
    @discardableResult
    func saveProgram(target: (any SaveTarget)? = nil) -> Routine? {
        guard !isReplay else { return nil }
        if hasSaved { return firstRoutineKey.flatMap { routine(key: $0) } }
        guard let scheduled else { complete(); return nil }
        guard prepareSave() else { return nil }
        let enrolled: EnrolledProgram
        if let active = ProgramStore.active(in: context), active.program?.withoutRoutines == scheduled.withoutRoutines { enrolled = active } else {
            // Se guarda una sola vez, abajo y completo: si la app se cierra antes, no queda nada a medias.
            enrolled = ProgramStore.start(scheduled, context: context, now: now(), saves: false)
        }
        let state = OnboardingState.current(in: context), used = scheduled.days.compactMap(\.preferredWeekday)
        state.daysPerWeek = used.count
        state.plannedWeekdays = Set(used)
        WeeklyGoals.current(in: context).workouts = used.count
        if let goal = scheduled.goal { UserProfile.current(in: context).focus = TrainingFocus(goal) }
        guard persist(target: target) else { return nil }
        firstRoutineKey = enrolled.sortedDays.first?.routineKey
        return firstRoutineKey.flatMap { routine(key: $0) }
    }

    private func routine(key: String) -> Routine? {
        try? context.fetch(FetchDescriptor<Routine>(predicate: #Predicate { $0.key == key })).first
    }

    /// «Listo para cuando quieras». Guardar toma un momento: primero cambian las palabras y luego `saveReady`.
    func keepReady() {
        guard !isReplay, !hasSaved else { return }
        readyID = UUID()
    }

    @discardableResult
    func saveReady(_ id: UUID, target: (any SaveTarget)? = nil) -> Bool {
        guard readyID == id, !hasSaved else { return false }
        saveProgram(target: target)
        return hasSaved
    }

    /// Los ejercicios de tu programa, ya leídos: guardarlo no va por ellos uno a uno.
    @ObservationIgnored private var exercises: [Exercise] = []
    func readExercises() {
        let keys = Set(program?.days.flatMap(\.exercises).map(\.exerciseKey) ?? [])
        exercises = (try? context.fetch(FetchDescriptor<Exercise>(predicate: #Predicate { keys.contains($0.key) }))) ?? []
    }

    /// Ya no vuelve a salir.
    @discardableResult
    func complete() -> Bool {
        guard !isReplay else { return false }
        if hasSaved { return true }
        readyID = nil
        return prepareSave() && persist(target: nil)
    }

    /// Aísla cambios previos para que una reversión solo deshaga este intento.
    private func prepareSave() -> Bool {
        guard !context.hasChanges || context.saveOrReport() else {
            readyID = nil
            return false
        }
        return true
    }

    private func persist(target: (any SaveTarget)?) -> Bool {
        OnboardingState.current(in: context).completedAt = now()
        guard SaveProblems.current.saveDraft(target ?? context, revert: { context.rollback() }) else {
            readyID = nil
            return false
        }
        hasSaved = true
        Self.forget(defaults)
        return true
    }

    // MARK: Retomar donde ibas

    /// Lo que se apunta en el teléfono. No va en el almacén: es de esta instalación y se borra al terminar.
    private struct Progress: Codable {
        var step: Step
        var need: String?
        var weekdays: [Int]
        var usesBarbell: Bool
        var empty: RecorridoEmpty
        var weight: Double
        var reps: Int
    }

    /// Mientras lees aún no hemos escrito nada. Una rutina que aparezca ahora viene de fuera.
    var yieldsToData: Bool { !isReplay && step != .first && !hasSaved }

    func shouldYield(hasData: Bool, importing: Bool) -> Bool {
        hasData && !importing && yieldsToData
    }

    static let progressKey = "recorrido.avance"
    static func forget(_ defaults: UserDefaults = .standard) { defaults.removeObject(forKey: progressKey) }

    private func save() {
        guard !isReplay, !hasSaved else { return }
        let progress = Progress(step: step, need: need?.id, weekdays: weekdays, usesBarbell: usesBarbell, empty: empty, weight: weight, reps: reps)
        defaults.set(try? JSONEncoder().encode(progress), forKey: Self.progressKey)
    }

    private func resume() {
        guard let data = defaults.data(forKey: Self.progressKey), let saved = try? JSONDecoder().decode(Progress.self, from: data) else { return }
        if let need = RecorridoNeed.need(saved.need) {
            choose(need)
            weekdays = saved.weekdays.filter { (1...7).contains($0) }.sorted()
            if weekdays.isEmpty { weekdays = Self.usual(count: daysRange.upperBound) }
            usesBarbell = saved.usesBarbell
            resolve()
            if let example, !example.isWeightless, saved.weight >= example.step { weight = saved.weight }
            if RecorridoExample.reps.contains(saved.reps) { reps = saved.reps }
        }
        empty = saved.empty
        // El descanso del ejemplo no se retoma a la mitad: empieza desde su serie. Sin programa, solo valen las pantallas que no lo usan.
        let step: Step = saved.step == .rest ? .set : saved.step == .first ? .day : saved.step
        let needsProgram: Set<Step> = [.program, .set, .raise, .record, .ai, .day]
        self.step = needsProgram.contains(step) && program == nil ? .needs : step
        previous = self.step
        if self.step != .cover { save() }
    }

    #if DEBUG
    /// `-cenitRecorrido`: la pantalla ya puesta, para las capturas y las pruebas.
    func jump(to step: Step, need: String? = nil, empty: RecorridoEmpty? = nil) {
        if let need = RecorridoNeed.need(need) { choose(need) }
        if let empty { self.empty = empty }
        previous = step
        self.step = step
    }
    #endif
}

extension TrainingFocus {
    /// Lo que buscas, según el programa que escogiste.
    init(_ goal: ProgramGoal) {
        self = switch goal {
        case .strength: .strength
        case .hypertrophy: .muscle
        case .general: .health
        }
    }
}

private extension Program {
    /// Lo mismo sin las rutinas que ya se le ligaron: así se sabe si el que está en curso es el que escogiste.
    var withoutRoutines: Program {
        var program = self
        for index in program.days.indices { program.days[index].routineKey = nil }
        for index in program.rotation?.indices ?? 0..<0 { program.rotation?[index].routineKey = nil }
        return program
    }
}

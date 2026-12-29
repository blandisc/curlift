import Foundation
import SwiftData
import CenitCore

/// Lo que "Antes de empezar" guarda además del objetivo: cuántos días por semana, qué días propone Cénit, si quiere avisos,
/// cuándo se pidió Apple Salud y cuándo terminó la bienvenida. Hay uno solo. El objetivo ("¿Qué buscas?") vive en
/// `UserProfile.focus`, el mismo que edita Tú.
@Model
final class OnboardingState {
    /// Días por semana (2 a 6). 0: no lo eligió.
    var daysPerWeek: Int = 0
    /// Los días propuestos para el primer entrenamiento (1 = lunes … 7 = domingo), separados por coma.
    var plannedWeekdaysRaw: String = ""
    /// "Avisos": fin del descanso y el día que toca.
    var remindersEnabled: Bool = true
    /// Cuándo se pidió el permiso de Apple Salud (nil: "Ahora no").
    var healthRequestedAt: Date?
    /// Cuándo terminó "Antes de empezar". Nil: todavía no.
    var completedAt: Date?

    init() {}

    var plannedWeekdays: Set<Int> {
        get { Set(plannedWeekdaysRaw.split(separator: ",").compactMap { Int($0) }.filter { (1...7).contains($0) }) }
        set { plannedWeekdaysRaw = newValue.filter { (1...7).contains($0) }.sorted().map(String.init).joined(separator: ",") }
    }

    /// El único, si existe.
    @MainActor
    static func existing(in context: ModelContext) -> OnboardingState? {
        try? context.fetch(FetchDescriptor<OnboardingState>()).first
    }

    /// El único, creado si no existe.
    @MainActor
    static func current(in context: ModelContext) -> OnboardingState {
        if let found = existing(in: context) { return found }
        let created = OnboardingState()
        context.insert(created)
        return created
    }
}

// MARK: - El objetivo en Antes de empezar y Explorar

extension TrainingFocus {
    /// El objetivo de los programas del catálogo (Explorar).
    var programGoal: ProgramGoal {
        switch self {
        case .strength: .strength
        case .muscle: .hypertrophy
        case .health: .general
        }
    }

    /// Lo que va después de "buscas" en "Para ti · entrenas 3 días y buscas fuerza".
    var sought: String {
        switch self {
        case .strength: String(localized: "fuerza", comment: "Para ti · entrenas 3 días y buscas fuerza")
        case .muscle: String(localized: "músculo", comment: "Para ti · entrenas 3 días y buscas músculo")
        case .health: String(localized: "salud y constancia", comment: "Para ti · entrenas 3 días y buscas salud y constancia")
        }
    }

    /// Las cuatro barras del icono de "¿Qué buscas?".
    var glyph: [Double] {
        switch self {
        case .strength: [14, 22, 30, 40]
        case .muscle: [30, 34, 30, 34]
        case .health: [22, 22, 22, 22]
        }
    }
}

/// ¿Toca "Antes de empezar"? Solo en una instalación sin datos: sin bienvenida terminada, sin rutinas y sin
/// entrenamientos. Las instalaciones que ya tienen datos no la ven. Después de "Borrar todos mis datos" el almacén vuelve
/// a estar vacío y la bienvenida aparece en el siguiente arranque (sin el ejemplo: ver `CenitApp`).
enum FirstRun {
    @MainActor
    static func needsOnboarding(in context: ModelContext) -> Bool {
        if OnboardingState.existing(in: context)?.completedAt != nil { return false }
        let routines = (try? context.fetchCount(FetchDescriptor<Routine>())) ?? 0
        let workouts = (try? context.fetchCount(FetchDescriptor<Workout>())) ?? 0
        return routines == 0 && workouts == 0
    }

    /// Los días que se proponen para `count` entrenamientos por semana, empezando hoy y con descanso entre ellos
    /// cuando caben (3 desde el lunes: lunes, miércoles y viernes).
    static func proposedWeekdays(count: Int, from date: Date) -> Set<Int> {
        let offsets: [Int] = switch count {
        case ...1: [0]
        case 2: [0, 3]
        case 3: [0, 2, 4]
        case 4: [0, 1, 3, 4]
        case 5: [0, 1, 2, 4, 5]
        default: [0, 1, 2, 3, 4, 5]
        }
        let today = WeekPlan.mondayBasedWeekday(date)
        return Set(offsets.map { (today - 1 + $0) % 7 + 1 })
    }
}

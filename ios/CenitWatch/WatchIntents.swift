import AppIntents

/// El tipo de entrenamiento que ofrece Cénit al botón de acción (Apple Watch Ultra). Uno solo: la rutina de hoy. El reloj
/// empieza la que enseña (la de hoy o la siguiente); el iPhone abre esa misma (`WatchMessage.startRequested`).
enum CenitWorkoutStyle: String, AppEnum {
    case today

    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Entrenamiento"
    static let caseDisplayRepresentations: [CenitWorkoutStyle: DisplayRepresentation] = [
        .today: DisplayRepresentation(title: "Rutina de hoy", subtitle: "Fuerza"),
    ]
}

/// Empezar desde el botón de acción. `StartWorkoutIntent` pide un `workoutStyle` (un `AppEnum` o una `AppEntity`): encaja
/// con un solo caso, "Rutina de hoy". Debe vivir en la app del reloj (no en una extensión) y abrir la sesión en menos de 30
/// s.
struct StartTodayWorkoutIntent: StartWorkoutIntent {
    static let title: LocalizedStringResource = "Empezar la rutina de hoy"
    static let suggestedWorkouts: [StartTodayWorkoutIntent] = [StartTodayWorkoutIntent()]

    @Parameter(title: "Entrenamiento")
    var workoutStyle: CenitWorkoutStyle

    init() { workoutStyle = .today }

    var displayRepresentation: DisplayRepresentation {
        CenitWorkoutStyle.caseDisplayRepresentations[workoutStyle] ?? DisplayRepresentation(title: "Rutina de hoy")
    }

    @MainActor
    func perform() async throws -> some IntentResult {
        // A media sesión el botón de Acción toca el botón blanco («Hecha», «Saltar», «Listo»); nunca termina el
        // entrenamiento, como pide Apple. Hace lo del botón principal que se ve; en un final o una pregunta no hace nada (o
        // confirma «Listo»).
        let manager = WorkoutManager.shared
        if manager.phase != .idle || manager.finishedSummary != nil || manager.outcome != nil || manager.askShort != nil || manager.leftover != nil {
            manager.actionButton()
            return .result()
        }
        // m2: el permiso de Salud (si ya se dio, vuelve en seguida); después la sesión (el sistema da 30 s). Sin rutina,
        // Libre con los básicos.
        await manager.startFromWatch()
        return .result()
    }
}

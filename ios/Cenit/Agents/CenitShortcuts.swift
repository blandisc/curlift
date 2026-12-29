import AppIntents

/// Las frases de Siri, Atajos y Spotlight (App Shortcuts). Van en español (el idioma base) y su inglés vive en
/// `Resources/AppShortcuts.xcstrings`; cada frase lleva el nombre de la app. Como mucho 10 atajos por app.
struct CenitShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(intent: StartTodayIntent(), phrases: [
            "Empezar la sesión de hoy en \(.applicationName)",
            "Empezar la rutina de hoy en \(.applicationName)",
            "Entrenar hoy con \(.applicationName)",
        ], shortTitle: "Empezar la de hoy", systemImageName: "play.fill")
        AppShortcut(intent: StartRoutineIntent(), phrases: [
            "Empezar \(\.$routine) en \(.applicationName)",
            "Entrenar \(\.$routine) con \(.applicationName)",
            "Empezar una rutina en \(.applicationName)",
        ], shortTitle: "Empezar una rutina", systemImageName: "figure.strengthtraining.traditional")
        AppShortcut(intent: CompleteSetIntent(), phrases: [
            "Marcar la serie hecha en \(.applicationName)",
            "Serie hecha en \(.applicationName)",
        ], shortTitle: "Serie hecha", systemImageName: "checkmark.circle")
        AppShortcut(intent: LogSetIntent(), phrases: [
            "Anotar la serie en \(.applicationName)",
            "Marcar la serie con peso y reps en \(.applicationName)",
        ], shortTitle: "Anotar la serie", systemImageName: "scalemass")
        AppShortcut(intent: SkipRestIntent(), phrases: [
            "Saltar el descanso en \(.applicationName)",
        ], shortTitle: "Saltar el descanso", systemImageName: "forward.fill")
        AppShortcut(intent: TodayPlanIntent(), phrases: [
            "Qué me toca hoy en \(.applicationName)",
            "Qué entreno hoy en \(.applicationName)",
        ], shortTitle: "Qué me toca hoy", systemImageName: "calendar")
        AppShortcut(intent: ExerciseRecordIntent(), phrases: [
            "Mi récord de \(\.$exercise) en \(.applicationName)",
            "Mi récord en \(.applicationName)",
        ], shortTitle: "Mi récord", systemImageName: "trophy")
        AppShortcut(intent: WeekSummaryIntent(), phrases: [
            "Cuánto entrené esta semana en \(.applicationName)",
            "Mi semana en \(.applicationName)",
        ], shortTitle: "Mi semana", systemImageName: "chart.bar")
        AppShortcut(intent: LogSessionIntent(), phrases: [
            "Registrar una sesión en \(.applicationName)",
            "Registrar \(\.$routine) en \(.applicationName)",
        ], shortTitle: "Registrar una sesión", systemImageName: "square.and.pencil")
        AppShortcut(intent: MoveTodayIntent(), phrases: [
            "Mover la rutina de hoy en \(.applicationName)",
            "Mover hoy al \(\.$day) en \(.applicationName)",
        ], shortTitle: "Mover la de hoy", systemImageName: "calendar.badge.clock")
    }
}

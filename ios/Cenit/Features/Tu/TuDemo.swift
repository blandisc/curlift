import Foundation
import SwiftData
import CenitCore

// Solo en compilaciones de demostración (Debug, o "Cénit muestra" con MUESTRA/VACIA); fuera de la app real.
#if DEBUG || MUESTRA || VACIA
/// `-cenitScreen tu | metas | gimnasio | ajustes` con los datos del diseño: el historial de Progreso (214 sesiones desde
/// marzo de 2024), la semana del programa, los gimnasios "Del centro" (activo) y "Casa", el programa Empuje,
/// tirón, pierna y el objetivo Fuerza. El nombre queda vacío ("Tu nombre", como el diseño). Con `-cenitToday 2026-10-22`.
@MainActor
enum TuDemo {
    static func prepare(app: AppModel, context: ModelContext, today: Date) {
        ProgresoDemo.prepare(app: app, context: context, today: today)
        ProgramDemo.prepare(context: context, today: today)
        GymStore.seedCanvas(in: context, now: today, publish: false, unit: MassUnit.launchOverride ?? .kilograms)
        UserProfile.current(in: context).focus = .strength
        AppSettings.current(in: context).massUnit = MassUnit.launchOverride ?? .kilograms
        try? context.save()
        // Tu asistente y Días por semana: contra el reloj de la demo (Progreso lo deja al final de la sesión).
        if [.tu, .tuDias, .asistente, .asistenteConectar, .chatVacio, .chatConversacion].contains(DemoScreen.fromLaunchArguments()) {
            AssistantDemo.prepare(context: context, today: app.now)
        }
        // Solo la muestra del mosaico. La prueba del editor conserva su semana L, X y V.
        if [.tu, .tuAjustes].contains(DemoScreen.fromLaunchArguments() ?? .tu),
           let program = ProgramStore.active(in: context) {
            let workouts = (try? context.fetch(FetchDescriptor<Workout>(sortBy: [SortDescriptor(\.startedAt)]))) ?? []
            let swaps = (try? context.fetch(FetchDescriptor<DaySwap>(sortBy: [SortDescriptor(\.createdAt)]))) ?? []
            let days = Set(TuProgramWeek.plan(program, workouts: workouts.filter { $0.endedAt != nil },
                                               swaps: swaps, now: app.now).keys)
            if !days.isEmpty {
                let state = OnboardingState.current(in: context)
                state.plannedWeekdays = days
                state.daysPerWeek = days.count
                WeeklyGoals.current(in: context).workouts = days.count
                try? context.save()
            }
        }
        app.tab = .entrenar
        app.showsTu = true
        switch DemoScreen.fromLaunchArguments() {
        case .asistenteRevisar, .claudeAjustes:
            AssistantDemo.prepareConnected(context: context, today: app.now)
        case .claudeConectar:
            AssistantDemo.prepareConnected(context: context, today: app.now)
            app.showsTu = false
            app.assistantRequest = AssistantRequestID(id: "demo")
        default: break
        }
    }
}
#endif

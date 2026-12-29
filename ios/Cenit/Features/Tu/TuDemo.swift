import Foundation
import SwiftData
import CenitCore

// Solo en compilaciones de demostración (Debug, o "Cénit muestra" con MUESTRA/VACIA); fuera de la app real.
#if DEBUG || MUESTRA || VACIA
/// `-cenitScreen tu | metas | gimnasio | ajustes` con los datos del diseño: el historial de Progreso (214 sesiones desde
/// marzo de 2024), las metas por omisión (5 · 250 min), los gimnasios "Del centro" (activo) y "Casa", el programa Empuje,
/// tirón, pierna y el objetivo Fuerza. El nombre queda vacío ("Tu nombre", como el diseño). Con `-cenitToday 2026-10-22`.
@MainActor
enum TuDemo {
    static func prepare(app: AppModel, context: ModelContext, today: Date) {
        ProgresoDemo.prepare(app: app, context: context, today: today)
        ProgramDemo.prepare(context: context, today: today)
        GymStore.seedCanvas(in: context, now: today, publish: false, unit: MassUnit.launchOverride ?? .kilograms)
        UserProfile.current(in: context).focus = .strength
        _ = WeeklyGoals.current(in: context)
        AppSettings.current(in: context).massUnit = MassUnit.launchOverride ?? .kilograms
        try? context.save()
        // Tu asistente y Días por semana: contra el reloj de la demo (Progreso lo deja al final de la sesión).
        if [.tu, .tuDias, .asistente, .asistenteConectar, .chatVacio, .chatConversacion].contains(DemoScreen.fromLaunchArguments()) {
            AssistantDemo.prepare(context: context, today: app.now)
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

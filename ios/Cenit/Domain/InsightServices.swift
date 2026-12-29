import Foundation
import SwiftUI
import CenitCore
import CenitDesign
import CenitInsights
import CenitConnect

/// La única fábrica que decide quién redacta los textos de ayuda.
///
/// - La app real (sin `-cenitScreen`, fuera de las pruebas) usa Foundation Models si Apple Intelligence está listo.
/// - Las demos y las pruebas, solo plantillas: las capturas no cambian. `-cenitModelo real` fuerza el modelo en una demo
///   (para probarlo en el simulador con la categoría siri de simslim encendida).
/// - Sin modelo, todo dice lo de la plantilla, que ya es útil. Nunca bloquea: primero se pinta la plantilla.
@MainActor
enum InsightServices {
    private(set) static var shared = Insights(writer: nil, context: context)

    private static var launch = (demo: true, testing: true, forced: false)

    static func configure(demo: Bool, testing: Bool, arguments: [String] = ProcessInfo.processInfo.arguments) {
        let forced = LaunchFlags.argument("-cenitModelo", in: arguments) == "real"
        launch = (demo, testing, forced)
        let insights = Insights(writer: nil, context: context)
        shared = insights
        guard (!demo && !testing) || forced else { return }
        // Preguntar por Apple Intelligence puede tardar segundos: nunca detiene la primera pantalla. La app abre con sus
        // plantillas y el modelo entra en cuanto contesta.
        Task.detached(priority: .utility) {
            _ = FoundationModelsInsights.isAvailable
            await MainActor.run {
                if shared === insights { insights.arrive(writer()) }
            }
        }
    }

    /// Vuelve a elegir quién redacta (al mover "El del iPhone" o conectar un modelo externo en Tu asistente).
    static func reconfigure() {
        shared = Insights(writer: writer(), context: context)
    }

    /// El modelo del iPhone si está encendido y listo; si no, el externo si la persona lo pidió para esto y dio permiso
    /// de historial; si no, solo plantillas. Las demos y las pruebas, solo plantillas.
    static func writer() -> (any InsightsProvider)? {
        guard (!launch.demo && !launch.testing) || launch.forced else { return nil }
        if ConnectorServices.usesOnDeviceModel, FoundationModelsInsights.isAvailable { return FoundationModelsInsights() }
        return ConnectorServices.externalEnabled ? ConnectorServices.settings.insights() : nil
    }

    /// Para las pruebas: otro redactor (el de prueba o el modelo de verdad).
    static func use(_ insights: Insights) { shared = insights }

    /// El de siempre, con el idioma y la unidad de ahora (la unidad cambia en Ajustes).
    static var current: Insights {
        let now = context
        if shared.context != now { shared.context = now }
        return shared
    }

    /// El idioma de la app (no el del sistema: la app puede ir en español con el iPhone en inglés) y la unidad que se muestra.
    static var context: InsightContext {
        let language = Bundle.main.preferredLocalizations.first ?? "es"
        let region = Locale.autoupdatingCurrent.region?.identifier ?? (language == "en" ? "US" : "MX")
        return InsightContext(locale: Locale(identifier: "\(language)_\(region)"), unit: WeightDisplay.unit)
    }
}

extension LoadKind {
    var insightEquipment: InsightEquipment {
        switch self {
        case .barbell: .barbell
        case .dumbbells: .dumbbells
        case .cable: .cable
        case .machine: .machine
        case .bodyweight: .bodyweight
        }
    }
}

extension MuscleGroup {
    /// La articulación que suele quejarse con este músculo (la nota rápida "Me molestó el hombro").
    var insightJoint: InsightJoint? {
        switch self {
        case .chest, .shoulders: .shoulder
        case .triceps, .biceps: .elbow
        case .back, .core: .lowerBack
        case .legs: .knee
        case .glutes: .hip
        case .cardio: nil
        }
    }
}

/// Cómo entra el texto del modelo cuando reemplaza a la plantilla: un fundido; con Reduce Motion, el de 150 ms de la sesión.
enum InsightMotion {
    static func reveal(reduceMotion: Bool) -> Animation {
        CenitMotion.animation(CenitMotion.settle, reduceMotion: reduceMotion)
    }
}

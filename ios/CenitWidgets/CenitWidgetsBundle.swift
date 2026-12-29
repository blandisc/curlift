import AppIntents
import CenitActivity
import SwiftUI
import WidgetKit

/// La extensión de widgets de Cénit: la Live Activity de la sesión y los controles "Marcar serie" y "Empezar la de hoy" y el
/// widget de hoy (WG).
@main
struct CenitWidgetsBundle: WidgetBundle {
    var body: some Widget {
        TodayWidget()
        SessionLiveActivity()
        MarkSetControl()
        StartTodayControl()
    }
}

/// Registra en la extensión los intents del paquete `CenitActivity` (los botones de la Live Activity).
struct CenitWidgetsIntentsPackage: AppIntentsPackage {
    static var includedPackages: [any AppIntentsPackage.Type] { [CenitActivityIntents.self] }
}

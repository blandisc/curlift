import AppIntents
import CenitActivity
import SwiftUI
import WidgetKit

/// "Empezar la de hoy" en el Centro de control, la pantalla bloqueada y el botón de Acción: abre Cénit en la sesión de lo
/// que toca hoy (o en la que ya está abierta). Usa `CenitStartTodayIntent`, del paquete compartido, que abre la app y corre
/// ahí: no necesita App Group.
struct StartTodayControl: ControlWidget {
    static let kind = "com.cenit.app.widgets.empezar-hoy"

    var body: some ControlWidgetConfiguration {
        StaticControlConfiguration(kind: Self.kind) {
            ControlWidgetButton(action: CenitStartTodayIntent()) {
                Label("Empezar la de hoy", systemImage: "play.fill")
            }
        }
        .displayName("Empezar la de hoy")
        .description("Abre Curlift en la sesión de lo que toca hoy.")
    }
}

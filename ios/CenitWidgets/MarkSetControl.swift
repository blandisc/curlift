import AppIntents
import CenitActivity
import SwiftUI
import WidgetKit

/// Marca la serie que toca sin sacar el teléfono del bolsillo, con el mismo golpe en la mano. El botón usa el intent de la
/// Live Activity (`CenitActivityActionIntent`, un `LiveActivityIntent`): corre dentro de la app, igual que "Hecha" en la
/// pantalla bloqueada. Sin sesión abierta no hace nada. El botón de Acción también puede usar el atajo "Serie hecha"
/// (`CompleteSetIntent`, en `CenitShortcuts`).
struct MarkSetControl: ControlWidget {
    static let kind = "com.cenit.app.widgets.marcar-serie"

    var body: some ControlWidgetConfiguration {
        StaticControlConfiguration(kind: Self.kind) {
            ControlWidgetButton(action: CenitActivityActionIntent(.completeSet)) {
                Label("Marcar serie", systemImage: "checkmark.circle")
            }
        }
        .displayName("Marcar serie")
        .description("Marca la serie que toca de tu sesión abierta.")
    }
}

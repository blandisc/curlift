import ActivityKit
import CenitActivity
import CenitActivityUI
import CenitDesign
import SwiftUI
import WidgetKit

/// La Live Activity de la sesión: pantalla bloqueada y Dynamic Island, con las mismas piezas.
///
/// Las vistas viven en `CenitActivityUI` (con sus snapshots); aquí solo se acomodan en las presentaciones del sistema.
struct SessionLiveActivity: Widget {
    /// Al tocar la actividad se abre la sesión.
    static let sessionURL = URL(string: "cenit://sesion")

    var body: some WidgetConfiguration {
        ActivityConfiguration(for: CenitActivityAttributes.self) { context in
            SessionActivityContent(presentation: ActivityPresentation(attributes: context.attributes, state: context.state))
        } dynamicIsland: { context in
            let presentation = ActivityPresentation(attributes: context.attributes, state: context.state)
            return DynamicIsland {
                // A los lados de la cámara: «Serie 2 de 3» o «Descanso», y el tiempo de la sesión.
                DynamicIslandExpandedRegion(.leading) {
                    CenitIslandExpandedLeading(presentation)
                        .padding(.leading, CenitSpacing.xs)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    CenitIslandExpandedTrailing(presentation)
                        .padding(.trailing, CenitSpacing.xs)
                }
                // Abajo: la fila del ejercicio (figura, nombre y número) y la fila de botones, como la pantalla bloqueada.
                DynamicIslandExpandedRegion(.bottom) {
                    CenitIslandExpandedBottom(presentation)
                        .padding(.horizontal, CenitSpacing.xs)
                }
            } compactLeading: {
                CenitIslandCompactLeading(presentation)
            } compactTrailing: {
                CenitIslandCompactTrailing(presentation)
            } minimal: {
                CenitIslandMinimal(presentation)
            }
            // La isla es negra: el borde va en el color oscuro del tipo.
            .keylineTint(Color(darkPlate: context.attributes.trainingType.hex.dark))
            .widgetURL(Self.sessionURL)
        }
        // En el Smart Stack del Apple Watch, la tarjeta del reloj (las mismas piezas que el widget del reloj) en vez de la
        // pantalla bloqueada achicada.
        .supplementalActivityFamilies([.small])
    }
}

/// Pantalla bloqueada (`.medium`) o Smart Stack del reloj (`.small`).
private struct SessionActivityContent: View {
    let presentation: ActivityPresentation
    @Environment(\.activityFamily) private var family

    var body: some View {
        switch family {
        case .small:
            WatchGlanceRectangular(presentation.watchGlance)
                .padding(WatchMetrics.gapS)
                .activityBackgroundTint(Color(watch: WatchMetrics.background))
                .activitySystemActionForegroundColor(Color(watch: WatchMetrics.label))
                .widgetURL(SessionLiveActivity.sessionURL)
        default:
            CenitLockScreenView(presentation)
                .accessibilityElement(children: .contain)
                .accessibilityLabel(Text("Sesión en curso"))
                // El sistema pone la forma de la placa; este es su color de fondo (sólido: en claro el fondo de
                // pantalla no se transparenta) y el de la "x" para cerrarla.
                .activityBackgroundTint(Color(darkPlate: CenitColor.DarkPlate.base))
                .activitySystemActionForegroundColor(Color(darkPlate: CenitColor.DarkPlate.label))
                .widgetURL(SessionLiveActivity.sessionURL)
        }
    }
}

// MARK: - Vistas previas

#Preview("Pantalla bloqueada", as: .content, using: CenitActivityAttributes.sample()) {
    SessionLiveActivity()
} contentStates: {
    CenitActivityAttributes.ContentState.sampleWorking
    CenitActivityAttributes.ContentState.sampleTimeRest()
    CenitActivityAttributes.ContentState.samplePulseRest()
}

#Preview("Isla expandida", as: .dynamicIsland(.expanded), using: CenitActivityAttributes.sample()) {
    SessionLiveActivity()
} contentStates: {
    CenitActivityAttributes.ContentState.sampleWorking
    CenitActivityAttributes.ContentState.sampleTimeRest()
    CenitActivityAttributes.ContentState.samplePulseRest()
}

#Preview("Isla compacta", as: .dynamicIsland(.compact), using: CenitActivityAttributes.sample()) {
    SessionLiveActivity()
} contentStates: {
    CenitActivityAttributes.ContentState.sampleWorking
    CenitActivityAttributes.ContentState.sampleTimeRest()
    CenitActivityAttributes.ContentState.samplePulseRest()
}

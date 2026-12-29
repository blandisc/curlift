import SwiftUI
import SwiftData
import CenitDesign

/// «Avísame al acabar» (onboarding): en el primer descanso, debajo de la placa y justo cuando sirve, una fila con un
/// interruptor como el de iOS. Al encenderlo sale el permiso del sistema; si lo da, el interruptor se queda en menta y la
/// fila dice «Listo, te aviso»; si no, «Sin avisos por ahora». Reemplaza la alerta que antes interrumpía el descanso. Se
/// ofrece una sola vez (`RestAlertPermission`).
struct RestAlertCard: View {
    /// Después de pedir: ya quedó encendido o no.
    @Binding var answer: Bool?
    @Binding var isRequesting: Bool
    var onAnswered: (Bool) -> Void

    @Environment(\.modelContext) private var context
    @Environment(\.notificationAuthorizer) private var notifications
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        HStack(spacing: CenitSpacing.group) {
            Image(systemName: answer == true ? "bell.badge.fill" : "bell")
                .cenitIcon(.inRow)
                .foregroundStyle(answer == true ? CenitColor.Progress.week.color : CenitColor.label)
                .frame(width: CenitButtonHeight.roundInRow, height: CenitButtonHeight.roundInRow)
                .background(answer == true ? AnyShapeStyle(CenitColor.Progress.week.color.opacity(CenitAlpha.tintSelected)) : AnyShapeStyle(CenitColor.fill),
                            in: RoundedRectangle(cornerRadius: CenitRadius.row, style: .continuous))
                .contentTransition(.symbolEffect(.replace))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: CenitSpacing.line) {
                Text(title).cenitFont(.rowTitle)
                Text(detail).cenitFont(.meta).foregroundStyle(CenitColor.secondaryLabel)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .fixedSize(horizontal: false, vertical: true)
            Toggle(isOn: Binding(get: { answer == true }, set: { if $0 { ask() } })) { Text(title) }
                .labelsHidden()
                .tint(CenitColor.Progress.week.color)
                .disabled(isRequesting || answer != nil)
        }
        .padding(.horizontal, CenitSpacing.rowInset)
        .cenitListRow()
        .background(CenitColor.fill, in: RoundedRectangle(cornerRadius: CenitRadius.card, style: .continuous))
        .animation(CenitMotion.animation(CenitMotion.tick, reduceMotion: reduceMotion), value: answer)
        .accessibilityElement(children: .combine)
    }

    private var title: LocalizedStringKey {
        switch answer {
        case true?: "Listo, te aviso"
        case false?: "Sin avisos por ahora"
        case nil: "Avísame al acabar"
        }
    }

    private var detail: LocalizedStringKey {
        switch answer {
        case true?: "Al acabar cada descanso."
        case false?: "Actívalos en Configuración."
        case nil: "Aunque bloquees el iPhone."
        }
    }

    private func ask() {
        guard answer == nil, !isRequesting else { return }
        isRequesting = true
        Task {
            RestAlertPermission.markAsked()
            let granted = await FirstSessionPermissions(context: context).allowRestAlerts(notifications: notifications)
            isRequesting = false
            answer = granted
            onAnswered(granted)
        }
    }
}

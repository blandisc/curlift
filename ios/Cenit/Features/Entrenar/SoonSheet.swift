import SwiftUI
import SwiftData
import CenitCore
import CenitDesign

/// Un filtro o una métrica: cápsula de 36. Lo elegido invierte (negro en claro, blanco en oscuro).
struct FilterChip: View {
    enum OffStyle { case card, fill }

    /// El punto del tipo dentro del chip.
    static let dotSize: CGFloat = 7

    let title: Text
    let type: TrainingType?
    let isOn: Bool
    var offStyle: OffStyle = .card
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: CenitSpacing.inline) {
                if let type {
                    Circle().fill(type.color).frame(width: Self.dotSize, height: Self.dotSize)
                }
                title
                    .cenitFont(.chip)
                    .lineLimit(1)
            }
            .foregroundStyle(isOn ? CenitColor.onPrimaryAction : CenitColor.label)
            .padding(.horizontal, CenitSpacing.controlPadding)
            .frame(minHeight: CenitButtonHeight.filter)
            .background(isOn ? AnyShapeStyle(CenitColor.primaryAction)
                        : offStyle == .card ? AnyShapeStyle(CenitColor.card) : AnyShapeStyle(CenitFill()), in: Capsule())
            .cenitTouchTarget(height: CenitButtonHeight.filter)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }
}

// MARK: - Próximamente

/// Lo que abre una hoja informativa "Próximamente" (hoy, solo la ayuda de Empezar desde el reloj).
enum SoonTopic: String, Identifiable {
    case watchStart

    var id: String { rawValue }

    var title: Text {
        switch self {
        case .watchStart: Text("Empezar desde el reloj")
        }
    }

    var detail: Text {
        switch self {
        case .watchStart: Text("Abre Curlift en tu Apple Watch y toca Empezar: tu iPhone abre la misma sesión. Si tienes otro entrenamiento activo en el reloj, se cierra.")
        }
    }
}

struct SoonSheet: View {
    let topic: SoonTopic
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        CenitSheetScreen(topic.title, subtitle: Text(verbatim: "Apple Watch"),
                         background: CenitColor.background, pinned: true) {
            HoySheetClose { dismiss() }
        } content: {
            topic.detail
                .cenitText(.supporting)
                .fixedSize(horizontal: false, vertical: true)
        } footer: { EmptyView() }
    }
}

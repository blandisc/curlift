import CenitCore
import CenitDesign
import SwiftUI

/// Lo que abre la barra dibujada bajo el peso. La barra en grande, qué va
/// por lado («sin la barra»: el peso son los discos) y los discos que tiene tu gimnasio; se cambian en Ajustes › Gimnasios y discos.
struct PlatesSheet: View {
    let model: SessionModel
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        let gym = ActiveGym.setup
        CenitSheetScreen(Text("Discos por lado"), subtitle: Text(subtitle), background: CenitColor.background) {
            if let loading = model.plateLoading {
                VStack(alignment: .leading, spacing: CenitSpacing.item) {
                    Text(loading.isExact ? "En cada lado" : "Alternativa con tus discos")
                        .cenitText(.rowTitle)
                    BarbellPlates(perSide: loading.perSide, pounds: gym.unit == .pounds, label: { MassText.nativeNumber($0) }).drawingBothSides()
                    Text(SessionText.plates(loading, unit: gym.unit))
                        .cenitText(.bodyText)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            VStack(alignment: .leading, spacing: CenitSpacing.inline) {
                Text("Tus discos")
                    .cenitText(.rowTitle)
                Text(Self.stock(gym))
                    .cenitText(.supporting)
                    .fixedSize(horizontal: false, vertical: true)
                Text("Se cambian en Ajustes › Gimnasios y discos.")
                    .cenitText(.meta)
            }
        } footer: {
            Button { dismiss() } label: { Text("Entendido") }
                .buttonStyle(.cenitCapsule(.primary, size: .primary, fullWidth: true))
        }
    }

    /// La sesión guarda kilos y los discos se leen en la unidad del gimnasio.
    private var subtitle: String {
        Self.loadDescription(kilograms: model.draftWeight, unit: ActiveGym.setup.unit)
    }

    static func loadDescription(kilograms: Double, unit: MassUnit) -> String {
        let total = unit.value(kilograms)
        return String(localized: "\(MassText.native(total / 2, unit: unit)) por lado · \(MassText.native(total, unit: unit)) en discos, sin la barra")
    }

    /// «25, 20, 15, 10, 5, 2.5 y 1.25 kg», del más pesado al más ligero.
    static func stock(_ gym: GymSetup) -> String {
        let weights = gym.plates.map(\.weight).sorted(by: >).map { MassText.nativeNumber($0) }
        guard !weights.isEmpty else { return String(localized: "Sin discos todavía") }
        return String(localized: "\(weights.formatted(.list(type: .and))) \(MassText.symbol(gym.unit))",
                      comment: "Los discos del gimnasio: 25, 20, 15 y 10 kg")
    }
}

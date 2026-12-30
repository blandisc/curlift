import SwiftUI
import HealthKit
import CenitDesign

/// «¿Cuánto pesas?»: el segundo de tres pasos. Se trae de Apple Salud pidiendo el permiso de leer tu peso (no abre Salud);
/// si no llega, se escribe. El peso queda en tu perfil y en Cuerpo, y lo ve la pantalla principal.
struct OnboardingWeightStep: View {
    @Bindable var model: OnboardingModel
    /// Lo que trajo Salud (nil: aún nada).
    @State private var fromHealth: Double?
    /// Ya se intentó traer de Salud y no llegó.
    @State private var notArrived = false
    @State private var asking = false
    @State private var healthRequest = false
    @FocusState private var typing: Bool
    private static let store = HKHealthStore()

    var body: some View {
        VStack(alignment: .leading, spacing: CenitSpacing.stack) {
            OnboardingTitle(step: Text("Paso 2 de 3 · Tu peso"), title: Text("¿Cuánto pesas?"),
                            subtitle: Text("Lo usamos para dominadas, fondos y calorías. Lo cambias cuando quieras."))
            if let fromHealth {
                CapsuleButton("Usar \(MassText.string(fromHealth))", fullWidth: true) { model.useHealthWeight(fromHealth) }
                    .accessibilityHint(Text("De Apple Salud"))
            } else if HealthServices.connection != .unavailable {
                CapsuleButton("Traer de Apple Salud", fullWidth: true) { fetch() }
                    .disabled(asking)
                if notArrived {
                    Text("Puedes escribir tu peso o seguir sin él. Para dar acceso después, abre Salud, tu perfil, Apps y Curlift.")
                        .cenitText(.supporting)
                    Text(HealthWeightFetch.notArrivedLine(tried: true))
                        .cenitText(.supporting)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            VStack(alignment: .leading, spacing: CenitSpacing.item) {
                Text("O escríbelo").cenitText(.meta)
                HStack(alignment: .firstTextBaseline, spacing: CenitSpacing.inline) {
                    TextField(value: $model.typedWeight, format: .number.precision(.fractionLength(0...1)), prompt: Text("Tu peso")) {
                        Text("Tu peso")
                    }
                    .keyboardType(.decimalPad)
                    .focused($typing)
                    .cenitFont(.screenTitle, numeric: true)
                    Text(verbatim: MassText.symbol()).cenitText(.supporting)
                }
                CapsuleButton("Guardar mi peso", role: .secondary, fullWidth: true) {
                    typing = false
                    model.saveWeight(model.typedWeight.map { WeightDisplay.unit.kilograms($0) })
                }
                .disabled(model.typedWeight.flatMap { BodyWeightLog.range.contains(WeightDisplay.unit.kilograms($0)) ? $0 : nil } == nil)
            }
            Button { model.saveWeight(nil) } label: {
                Text("Ahora no").cenitFont(.supporting, weight: .semibold)
                    .frame(maxWidth: .infinity, minHeight: CenitButtonHeight.compact)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
        .scrollDismissesKeyboard(.interactively)
        .healthDataAccessRequest(store: Self.store, shareTypes: [], readTypes: HealthKitAuthorizer.weightReadTypes,
                                 trigger: healthRequest) { _ in
            Task { @MainActor in await read() }
        }
    }

    private func fetch() {
        asking = true
        if HealthServices.mode == .healthKit {
            healthRequest.toggle()
        } else {
            Task { await read() }
        }
    }

    private func read() async {
        let latest = await HealthServices.store?.latestBodyMass()
        fromHealth = latest.map { ($0 * 10).rounded() / 10 }
        notArrived = latest == nil
        asking = false
    }
}

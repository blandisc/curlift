import SwiftUI
import CenitDesign

/// La IA de quien ya usa una. Los nombres van escritos, sin sus logos.
enum RecorridoAssistant: String, CaseIterable, Identifiable {
    case claude, chatGPT

    var id: Self { self }
    /// Marcas: no se traducen.
    var name: String { self == .claude ? "Claude" : "ChatGPT" }
    var plan: LocalizedStringResource { self == .claude ? "Cualquiera, hasta la gratis" : "Depende de cuál tengas" }
    var note: LocalizedStringResource {
        self == .claude ? "Entras con tu cuenta de Claude, desde Ajustes" : "OpenAI lo confirma para Business, Enterprise y Edu"
    }
}

/// «La IA es 100 % opcional». Apagada con `RecorridoSwitch.connectsAI` hasta que se pueda conectar tu cuenta.
struct RecorridoAICard: View {
    let height: CGFloat
    @State private var assistant = RecorridoAssistant.claude

    var body: some View {
        RecorridoPane(height: height) {
            VStack(alignment: .leading, spacing: CenitSpacing.group) {
                Text("Curlift funciona completo sin ella").cenitFont(.cardTitle, weight: .bold).foregroundStyle(CenitColor.label)
                Divider().overlay(CenitColor.separator)
                Text("¿Ya usas una? Trae la tuya").cenitText(.bodyText)
                SegmentedCapsule(selection: $assistant, options: RecorridoAssistant.allCases.map { .init($0, title: Text(verbatim: $0.name)) })
                VStack(spacing: 0) {
                    row("Tu suscripción", assistant.plan)
                    row("API key", "No hace falta")
                    row("Sin conectar tu cuenta", "Copias y pegas")
                }
                Text(assistant.note).cenitText(.supporting)
                Spacer(minLength: 0)
            }
            .padding(CenitSpacing.cardPadding)
        }
    }

    private func row(_ title: LocalizedStringResource, _ value: LocalizedStringResource) -> some View {
        LabeledContent { Text(value).cenitText(.rowTitle).multilineTextAlignment(.trailing) } label: { Text(title).cenitText(.supporting) }
            .cenitListRow()
    }
}

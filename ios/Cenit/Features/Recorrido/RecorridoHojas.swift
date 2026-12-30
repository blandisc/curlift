import SwiftUI
import CenitCore
import CenitDesign
import CenitImport

/// Las hojas del recorrido.
enum RecorridoSheet: Identifiable, Hashable {
    /// Cómo se hace el ejercicio.
    case how(String)
    /// Por qué el peso sube hasta después de las reps.
    case raise
    /// Por qué funciona tu programa.
    case studies
    /// Traer un plan, y traerlo de tu IA.
    case plan, assistant
    /// Traer tu historial.
    case history

    var id: Self { self }
}

/// Lo que se abre al escoger de dónde viene tu plan o tu historial: el importador de siempre, o el respaldo.
enum RecorridoImport: Identifiable, Hashable {
    case text
    /// La respuesta de tu IA, ya pegada.
    case answer(String)
    case strong, hevy

    var id: Self { self }
    /// Dónde acaba quien lo cierra sin guardar nada.
    var empty: RecorridoEmpty {
        switch self {
        case .text, .answer: .plan
        case .strong, .hevy: .history
        }
    }
}

/// «Cómo se hace»: el movimiento y sus pasos.
struct RecorridoHowSheet: View {
    let key: String
    let name: String

    private static let figure: CGFloat = 200
    @ScaledMetric(relativeTo: .body) private var column: CGFloat = 32

    var body: some View {
        HoySheetScreen(title: Text(verbatim: name), subtitle: Text("Cómo se hace")) {
            VStack(alignment: .leading, spacing: CenitSpacing.group) {
                if ManiquiLibrary.pieces[key] != nil { Maniqui(key: key).frame(height: Self.figure) }
                ForEach(Array((LibraryCatalog.guide(key)?.steps ?? []).enumerated()), id: \.offset) { index, step in
                    if index > 0 { Divider().overlay(CenitColor.separator) }
                    HStack(alignment: .firstTextBaseline, spacing: CenitSpacing.group) {
                        RecorridoNumber(number: index + 1, size: column)
                        Text(step).cenitText(.bodyText).frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .accessibilityElement(children: .combine)
                }
            }
        } footer: { EmptyView() }
    }
}

/// El número de un paso.
private struct RecorridoNumber: View {
    let number: Int
    let size: CGFloat

    var body: some View {
        Text(verbatim: number.formatted()).cenitFont(.supporting, weight: .semibold, numeric: true).foregroundStyle(CenitColor.label)
            .frame(width: size, height: size)
            .background(CenitColor.fill, in: Circle())
    }
}

/// «Por qué funciona», desde la gráfica.
struct RecorridoWhySheet: View {
    let reasons: [RecorridoReason]
    let type: TrainingType
    var extra: Text?

    var body: some View {
        HoySheetScreen(title: Text("Por qué funciona"), keepsHeight: true, trailing: { EmptyView() }) {
            RecorridoReasons(reasons: reasons, type: type, extra: extra)
        } footer: { EmptyView() }
    }

    /// Cuánto sube lo decide Curlift, no el estudio, y se dice.
    static func amount(_ example: RecorridoExample, weight: Double) -> Text {
        let (percent, countsBar) = example.increase(from: weight), from = example.mass(weight), to = example.mass(weight + example.step)
        let title = Text("Cuánto subir lo decide Curlift").fontWeight(.semibold)
        let share = countsBar ? String(localized: "\(percent) % contando la barra") : String(localized: "\(percent) %")
        let detail = percent > RecorridoExample.suggestedPercent
            ? Text("De \(from) a \(to) es \(share), más de lo que sugería una guía de 2009 (de 2 a 10 %). Es el paso entre una pesa y la que sigue. Si todavía no te sale, quédate en \(from) y suma reps.")
            : Text("De \(from) a \(to) es \(share). Una guía de 2009 sugería de 2 a 10 %.")
        return Text("\(title). \(detail)")
    }
}

/// «Trae tu plan» y «Tu historial viene contigo».
struct RecorridoBringSheet: View {
    let isHistory: Bool
    let onAssistant: () -> Void
    let onImport: (RecorridoImport) -> Void
    let onBackup: () -> Void

    var body: some View {
        HoySheetScreen(title: Text(isHistory ? "Tu historial viene contigo" : "Trae tu plan"),
                       subtitle: Text(isHistory ? "Series, pesos y rutinas, desde el archivo que exporta tu app" : "Como lo tengas")) {
            VStack(alignment: .leading, spacing: 0) {
                if isHistory {
                    row("tray.and.arrow.down", Text(verbatim: "Hevy"), Text("Con el archivo CSV que exporta")) { onImport(.hevy) }
                    row("tray.and.arrow.down", Text(verbatim: "Strong"), Text("Con el archivo CSV que exporta")) { onImport(.strong) }
                } else {
                    row("text.bubble", Text("De Claude o ChatGPT"), Text("Copias su respuesta y la pegas"), action: onAssistant)
                    row("pencil", Text("Lo escribo aquí"), Text("Tus días, ejercicios y pesos")) { onImport(.text) }
                    row("camera", Text("En papel, foto o PDF"), Text("Tu IA lo convierte y lo pegas"), action: onAssistant)
                }
                row("clock.arrow.circlepath", Text("Un respaldo de Curlift"), Text("Todo regresa como estaba"), action: onBackup)
            }
        } footer: { EmptyView() }
    }

    private func row(_ symbol: String, _ title: Text, _ line: Text, action: @escaping () -> Void) -> some View {
        ActionRow(systemImage: symbol, title: title, subtitle: line, action: action)
    }
}

/// «Trae tu plan de Claude» o de ChatGPT: copias las instrucciones, las pegas allá y pegas aquí su respuesta. No se conecta ninguna cuenta.
struct RecorridoAssistantSheet: View {
    let onAnswer: (String) -> Void
    @State private var assistant = Self.assistants[0]
    @State private var copied = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// Con su nombre y en nuestra letra: sin logos.
    private static let assistants = ["Claude", "ChatGPT"]
    @ScaledMetric(relativeTo: .body) private var column: CGFloat = 32

    var body: some View {
        HoySheetScreen(title: Text("Trae tu plan de \(assistant)"), subtitle: Text("Funciona con cualquier cuenta. No conectas nada.")) {
            VStack(alignment: .leading, spacing: CenitSpacing.group) {
                SegmentedCapsule(selection: $assistant, options: Self.assistants.map { .init($0, title: Text(verbatim: $0)) })
                    .accessibilityLabel(Text("Con tu IA"))
                step(1, Text("Copia las instrucciones"), isNow: !copied)
                step(2, Text("Pégalas en \(assistant)"), isNow: false)
                step(3, Text("Pega aquí su respuesta"), isNow: copied)
                Text("Claude es marca de Anthropic y ChatGPT, de OpenAI. Curlift no está asociado con ellas.").cenitText(.meta)
            }
        } footer: {
            if copied {
                // El botón de Apple pega sin preguntar si se permite.
                PasteButton(payloadType: String.self) { strings in onAnswer(strings.joined(separator: "\n")) }
                    .labelStyle(.titleAndIcon)
                    .buttonBorderShape(.capsule)
                    .controlSize(.large)
                    .tint(CenitColor.primaryAction)
                    .frame(maxWidth: .infinity)
            } else {
                CapsuleButton("Copiar las instrucciones", fullWidth: true) {
                    UIPasteboard.general.string = Cenit1Prompt.text(english: AppLanguage.isEnglish)
                    withAnimation(CenitMotion.animation(CenitMotion.settle, reduceMotion: reduceMotion)) { copied = true }
                }
                .accessibilityIdentifier("recorrido.copiar")
            }
        }
        .sensoryFeedback(.success, trigger: copied)
    }

    private func step(_ number: Int, _ text: Text, isNow: Bool) -> some View {
        HStack(spacing: CenitSpacing.group) {
            RecorridoNumber(number: number, size: column)
            text.cenitText(.rowTitle).frame(maxWidth: .infinity, alignment: .leading)
        }
        .opacity(isNow || !copied ? 1 : CenitAlpha.muted)
        .accessibilityElement(children: .combine)
    }
}

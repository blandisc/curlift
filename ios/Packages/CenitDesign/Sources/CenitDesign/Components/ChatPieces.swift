import SwiftUI

// Piezas del Chat con tu asistente v1: lo que escribes en un globo gris, lo que consultó el modelo como una línea discreta
// con su puntito y el campo "Escribe o dicta" con el botón de enviar. La respuesta del modelo no lleva pieza: es texto
// `.body` limpio, sin globo.

// MARK: - Tu mensaje

/// Lo que escribiste: globo gris a la derecha (radio 18), hasta el 78 % del ancho. VoiceOver lo lee con su rol ("Tú: …").
public struct ChatBubble: View {
    /// El globo ocupa como máximo esta parte del ancho.
    public static let maxWidthFraction: CGFloat = 0.78

    private let text: Text
    private let accessibilityText: Text

    /// - Parameters:
    ///   - text: lo que escribió la persona.
    ///   - accessibilityLabel: lo que lee VoiceOver, con el rol ("Tú: No paso de 100…").
    public init(_ text: Text, accessibilityLabel: Text) {
        self.text = text
        self.accessibilityText = accessibilityLabel
    }

    public var body: some View {
        TrailingFraction(fraction: Self.maxWidthFraction) {
            text
                .cenitFont(.bodyText)
                .foregroundStyle(CenitColor.label)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.vertical, CenitSpacing.s)
                .padding(.horizontal, CenitSpacing.m)
                .background(CenitColor.fill, in: RoundedRectangle(cornerRadius: CenitRadius.row, style: .continuous))
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityText)
    }
}

/// Acomoda la vista a la derecha, con el ancho que necesite hasta una parte del ancho disponible.
private struct TrailingFraction: Layout {
    var fraction: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        guard let child = subviews.first else { return .zero }
        let width = proposal.width
        let size = child.sizeThatFits(ProposedViewSize(width: width.map { $0 * fraction }, height: nil))
        return CGSize(width: width ?? size.width, height: size.height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        guard let child = subviews.first else { return }
        let size = child.sizeThatFits(ProposedViewSize(width: bounds.width * fraction, height: nil))
        child.place(at: CGPoint(x: bounds.maxX - size.width, y: bounds.minY), anchor: .topLeading,
                    proposal: ProposedViewSize(width: size.width, height: size.height))
    }
}

// MARK: - Lo que consultó

/// Una herramienta que usó el modelo, como una línea discreta con su puntito ("Leyó tu historial de press banca y tus
/// récords"). Footnote gris; el puntito en el gris terciario.
public struct ChatToolLine: View {
    /// El puntito.
    public static let dotDiameter: CGFloat = 6

    private let text: Text
    private let accessibilityText: Text?

    /// - Parameter accessibilityLabel: lo que lee VoiceOver, con el rol ("Cénit consultó: …"); nil, el texto.
    public init(_ text: Text, accessibilityLabel: Text? = nil) {
        self.text = text
        self.accessibilityText = accessibilityLabel
    }

    public var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: CenitSpacing.xxs) {
            // El puntito va centrado en la primera línea: una letra invisible da el alto y la línea base.
            Text(verbatim: "x")
                .cenitFont(.meta)
                .hidden()
                .frame(width: Self.dotDiameter)
                .overlay {
                    Circle()
                        .fill(CenitColor.tertiaryLabel)
                        .frame(width: Self.dotDiameter, height: Self.dotDiameter)
                }
            text
                .cenitFont(.meta)
                .foregroundStyle(CenitColor.secondaryLabel)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityText ?? text)
    }
}

// MARK: - El campo

/// "Escribe o dicta": el campo en cápsula gris (40 de alto, de una línea: con letra grande crece con ella) y el botón redondo de enviar (40), sobre la
/// barra del fondo con su línea de arriba. El dictado es el del teclado del sistema.
public struct ChatComposer: View {
    @Binding private var text: String
    private let isSending: Bool
    private let focus: FocusState<Bool>.Binding?
    private let contentWidth: CGFloat?
    private let onSend: () -> Void

    /// El radio del campo: media altura de una línea (40), así de una línea es cápsula y al crecer no se deforma.
    private static let fieldRadius: CGFloat = 20

    /// - Parameters:
    ///   - isSending: mientras el modelo contesta, enviar está apagado.
    ///   - focus: para que la pantalla quite el teclado o lo ponga.
    ///   - contentWidth: en tamaño regular, el campo se centra con este ancho y la barra sigue de borde a borde.
    public init(text: Binding<String>, isSending: Bool = false, focus: FocusState<Bool>.Binding? = nil, contentWidth: CGFloat? = nil,
                onSend: @escaping () -> Void) {
        self._text = text
        self.isSending = isSending
        self.focus = focus
        self.contentWidth = contentWidth
        self.onSend = onSend
    }

    private var canSend: Bool { !isSending && !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }

    public var body: some View {
        HStack(alignment: .bottom, spacing: CenitSpacing.xs) {
            field
                .cenitFont(.bodyText)
                .padding(.horizontal, CenitSpacing.m)
                .padding(.vertical, CenitSpacing.xs)
                .frame(maxWidth: .infinity, minHeight: CenitButtonHeight.round, alignment: .leading)
                .background(CenitColor.fill, in: RoundedRectangle(cornerRadius: Self.fieldRadius, style: .continuous))
            RoundIconButton(Text("Enviar el mensaje", bundle: .module), systemImage: "arrow.up", role: .primary) {
                if canSend { onSend() }
            }
            .disabled(!canSend)
            // El botón mide 40 siempre: su flecha no crece más allá de AX1.
            .dynamicTypeSize(...DynamicTypeSize.accessibility1)
        }
        .frame(maxWidth: contentWidth ?? .infinity)
        .frame(maxWidth: .infinity)
        .padding(.vertical, CenitSpacing.s)
        .padding(.horizontal, CenitSpacing.screenMargin)
        .background(CenitColor.background)
        .overlay(alignment: .top) { CenitSeparator() }
    }

    @ViewBuilder
    private var field: some View {
        let base = TextField(text: $text) {
            Text("Escribe o dicta", bundle: .module).foregroundStyle(Color(dynamic: CenitColor.Hex.secondaryOnFill))
        }
        .submitLabel(.send)
        .onSubmit { if canSend { onSend() } }
        .accessibilityLabel(Text("Tu mensaje", bundle: .module))
        if let focus {
            base.focused(focus)
        } else {
            base
        }
    }
}

// MARK: - Vista previa (galería y snapshots)

struct ChatPiecesPreview: View {
    @State private var empty = ""
    @State private var typed = "¿Qué me toca hoy?"

    var body: some View {
        VStack(alignment: .leading, spacing: CenitSpacing.s) {
            ChatBubble(Text(verbatim: "No paso de 100 en banca. ¿Qué hago?"),
                       accessibilityLabel: Text(verbatim: "Tú: No paso de 100 en banca. ¿Qué hago?"))
            ChatBubble(Text(verbatim: "Sí"), accessibilityLabel: Text(verbatim: "Tú: Sí"))
            ChatToolLine(Text(verbatim: "Leyó tu historial de press banca y tus récords"))
            ChatToolLine(Text(verbatim: "Propuso un cambio en Empuje B"))
            Text(verbatim: "Llevas 3 sesiones en 100 × 6: el motor no te sube porque no llegas a 8 reps.")
                .cenitFont(.bodyText)
                .fixedSize(horizontal: false, vertical: true)
            VStack(spacing: 0) {
                ChatComposer(text: $empty) {}
                ChatComposer(text: $typed) {}
            }
            .padding(.horizontal, -CenitSpacing.screenMargin) // diseño: libre — la vista previa lleva el compositor a la orilla, como en la pantalla
        }
        .foregroundStyle(CenitColor.label)
    }
}

#Preview("Chat · claro") {
    ChatPiecesPreview().padding().cenitScreenBackground()
}

#Preview("Chat · oscuro") {
    ChatPiecesPreview().padding().cenitScreenBackground().preferredColorScheme(.dark)
}

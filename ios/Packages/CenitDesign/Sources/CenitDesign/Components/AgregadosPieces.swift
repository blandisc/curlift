import SwiftUI

// Piezas de los Agregados v1: quién contó la serie y la escalera del Training Max. La frase del Fin no necesita pieza: es
// texto `.body` gris de dos líneas como máximo.

// MARK: - El relojito bajo el punto

/// El glifo del reloj antes del valor de una serie que contó el Apple Watch y todavía no se revisa. Toma la letra y el
/// color de la etiqueta que acompaña (`SetDotColumn` lo pone con `countedByWatch`). Lo dice la etiqueta de VoiceOver de
/// la columna, así que el glifo no se lee solo.
public struct WatchCountedGlyph: View {
    /// Espacio entre el glifo y el valor.
    public static let spacing: CGFloat = 3

    public init() {}

    public var body: some View {
        Image(systemName: "applewatch")
            .accessibilityHidden(true)
    }
}

// MARK: - Revisar la serie del reloj

/// "Eran 10" y "Está bien" en "Editar una serie hecha" cuando la contó el reloj: el atajo de una rep más o menos (gris) y
/// confirmar (el principal, más ancho: diseño 1: 1.4). Con letra de accesibilidad van uno sobre otro.
public struct WatchReviewButtons: View {
    /// Lo ancho de cada botón.
    static let alternativeWeight: Double = 1
    static let confirmWeight: Double = 1.4

    public var alternativeTitle: Text
    public var confirmTitle: Text
    public var onAlternative: () -> Void
    public var onConfirm: () -> Void

    @Environment(\.dynamicTypeSize) private var typeSize

    public init(alternativeTitle: Text, confirmTitle: Text, onAlternative: @escaping () -> Void, onConfirm: @escaping () -> Void) {
        self.alternativeTitle = alternativeTitle
        self.confirmTitle = confirmTitle
        self.onAlternative = onAlternative
        self.onConfirm = onConfirm
    }

    public var body: some View {
        let alternative = Button(action: onAlternative) { alternativeTitle }
            .buttonStyle(.cenitCapsule(.secondary, size: .primary, fullWidth: true))
        let confirm = Button(action: onConfirm) { confirmTitle }
            .buttonStyle(.cenitCapsule(.primary, size: .primary, fullWidth: true))
        if typeSize.isAccessibilitySize {
            VStack(spacing: CenitSpacing.xs) { confirm; alternative }
        } else {
            ProportionalHStack(spacing: CenitSpacing.xs) {
                alternative.layoutWeight(Self.alternativeWeight)
                confirm.layoutWeight(Self.confirmWeight)
            }
        }
    }
}

// MARK: - La escalera del Training Max

/// La escalera de tres escalones que sube: el Training Max subió.
public struct StairGlyph: View {
    /// Lo que ocupa: lo mismo que el punto de récord, para que las filas de Récords queden alineadas.
    public nonisolated static let size: CGFloat = 22

    @Environment(\.trainingType) private var type

    public init() {}

    public var body: some View {
        StairShape()
            .stroke(type.color, style: StrokeStyle(lineWidth: CenitStroke.goal, lineCap: .round, lineJoin: .round))
            .frame(width: Self.size, height: Self.size)
            .accessibilityHidden(true)
    }
}

/// Tres escalones de abajo a la izquierda hasta arriba a la derecha.
struct StairShape: Shape {
    func path(in rect: CGRect) -> Path {
        // El trazo del diseño mide 18 × 16; en 22 × 22 queda a su tamaño, centrado, y escala con el rectángulo.
        let bounds = CGSize(width: 18, height: 16)
        let scale = min(rect.width, rect.height) / StairGlyph.size
        let origin = CGPoint(x: rect.midX - bounds.width * scale / 2, y: rect.midY - bounds.height * scale / 2)
        func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: origin.x + x * scale, y: origin.y + y * scale) }
        var path = Path()
        path.move(to: p(0, 16))
        for point in [p(6, 16), p(6, 10), p(12, 10), p(12, 4), p(18, 4), p(18, 0)] { path.addLine(to: point) }
        return path
    }
}

/// "Sube tu Training Max · Press banca · cerraste el ciclo con 9 reps en la AMRAP · 140 → 145": un récord más en el
/// Fin, con la escalera en lugar del punto. El padding de la fila lo pone la lista (igual que los récords).
public struct TrainingMaxRow: View {
    public var title: Text
    public var detail: Text
    public var change: Text

    public init(title: Text, detail: Text, change: Text) {
        self.title = title
        self.detail = detail
        self.change = change
    }

    @Environment(\.dynamicTypeSize) private var typeSize

    public var body: some View {
        Group {
            if typeSize.isAccessibilitySize {
                // Con letra de accesibilidad: la escalera con el título, y abajo el detalle y el cambio a lo ancho.
                VStack(alignment: .leading, spacing: CenitSpacing.xxs) {
                    HStack(spacing: CenitSpacing.s) {
                        StairGlyph()
                        title.cenitFont(.bodyText).fixedSize(horizontal: false, vertical: true)
                    }
                    detailText
                    changeText
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            } else {
                HStack(spacing: CenitSpacing.s) {
                    StairGlyph()
                    VStack(alignment: .leading, spacing: CenitSpacing.xxxs) {
                        title.cenitFont(.bodyText)
                        detailText
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    changeText
                }
            }
        }
        .accessibilityElement(children: .combine)
    }

    private var detailText: some View {
        detail
            .cenitText(.meta)
            .fixedSize(horizontal: false, vertical: true)
    }

    private var changeText: some View {
        change
            .cenitFont(.rowTitle, numeric: true)
            .foregroundStyle(TypeColor())
            .fixedSize()
    }
}

// MARK: - Vista previa y bloque de la galería

#Preview("Agregados v1 · claro") {
    AgregadosPiecesPreview().padding().cenitScreenBackground()
}

#Preview("Agregados v1 · oscuro") {
    AgregadosPiecesPreview().padding().cenitScreenBackground().preferredColorScheme(.dark)
}

/// Las piezas de los Agregados v1 juntas: la fila de puntos con la serie del reloj, el aviso con "Corregir" y la fila
/// de la escalera. La usan la galería y los snapshots.
struct AgregadosPiecesPreview: View {
    var body: some View {
        VStack(alignment: .leading, spacing: CenitSpacing.l) {
            HStack(spacing: CenitSpacing.xxs) {
                SetDotColumn(SetDot(.done, size: .large), label: Text(verbatim: "34\u{202F}×\u{202F}10"), accessibilityLabel: Text(verbatim: "Serie 1"))
                SetDotColumn(SetDot(.done, size: .large), label: Text(verbatim: "34\u{202F}×\u{202F}9"),
                             accessibilityLabel: Text(verbatim: "Serie 2"), countedByWatch: true)
                SetDotColumn(SetDot(.now, size: .large), label: Text(verbatim: "ahora"), isCurrent: true,
                             accessibilityLabel: Text(verbatim: "Serie 3"))
                AddSetColumn {}
                Spacer(minLength: 0)
            }
            UndoToast(Text(verbatim: "Tu reloj contó la serie 2 · 34\u{00A0}×\u{00A0}9"), actionTitle: Text(verbatim: "Corregir"),
                      prominentAction: true) {}
            WatchReviewButtons(alternativeTitle: Text(verbatim: "Eran 10"), confirmTitle: Text(verbatim: "Está bien"),
                               onAlternative: {}, onConfirm: {})
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: CenitSpacing.s) {
                    SetDot(.done, isRecord: true, size: .small).frame(width: StairGlyph.size)
                    VStack(alignment: .leading, spacing: CenitSpacing.xxxs) {
                        Text(verbatim: "Press banca").cenitFont(.bodyText)
                        Text(verbatim: "Antes 97.5 × 6").cenitText(.meta, numeric: true)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    Text(verbatim: "100 × 6").cenitFont(.rowTitle, numeric: true).foregroundStyle(TypeColor())
                }
                .padding(.vertical, CenitSpacing.s)
                .padding(.horizontal, CenitSpacing.xxs)
                TrainingMaxRow(title: Text(verbatim: "Sube tu Training Max"),
                               detail: Text(verbatim: "Press banca · cerraste el ciclo con 9 reps en la AMRAP"),
                               change: Text(verbatim: "140 → 145"))
                    .padding(.vertical, CenitSpacing.s)
                    .padding(.horizontal, CenitSpacing.xxs)
                    .overlay(alignment: .top) { CenitSeparator() }
            }
        }
        .trainingType(.empuje)
    }
}

#if DEBUG
/// El bloque de los Agregados v1 en la galería (al final, aparte del tablero `Sistema3`).
struct GalleryAgregados: View {
    var body: some View {
        VStack(alignment: .leading, spacing: CenitSpacing.group) {
            VStack(alignment: .leading, spacing: CenitSpacing.xxs) {
                Text(verbatim: "Agregados v1").cenitFont(.sectionTitle).accessibilityAddTraits(.isHeader)
                Text(verbatim: "WatchCountedGlyph · UndoToast(prominentAction) · WatchReviewButtons · StairGlyph · TrainingMaxRow")
                    .cenitText(.meta)
            }
            AgregadosPiecesPreview()
        }
    }
}
#endif

import SwiftUI

// MARK: - Glifos

/// Los glifos de Cénit para empezar ya (inicio rápido): dibujados a la medida, en el lenguaje de la app y no del catálogo de
/// símbolos. Un punto es una serie: Rápido son tres series que pasan de corrido (con su estela); Libre la tarjeta punteada
/// con "+" de "Nueva rutina" (tú la armas). Full body es la barra de lado con sus discos. El trazo, en la caja de 32, mide
/// 2.2: a 40 pt queda del grueso de la letra seminegrita que lo acompaña; a 22, el de una raya de 1.5. El reloj (de frente,
/// con su corona) es el indicador del Apple Watch emparejado.
public struct QuickStartGlyph: View {
    public enum Kind: String, CaseIterable, Sendable { case rapido, full, libre, reloj }

    private let kind: Kind
    private let size: CGFloat

    /// El glifo grande (en su base) y el chico (en una ficha o junto al avatar).
    public static let regular: CGFloat = 44
    public static let small: CGFloat = 24
    /// El de una ficha (C): un poco más que el chico, para que la ficha tenga de qué colgarse.
    public static let card: CGFloat = 30
    /// La caja del dibujo y su trazo, en esa caja.
    static let box: CGFloat = 32
    static let stroke: CGFloat = 2.2

    public init(_ kind: Kind, size: CGFloat = QuickStartGlyph.regular) {
        self.kind = kind
        self.size = size
    }

    public var body: some View {
        Canvas { context, canvas in
            let scale = canvas.width / Self.box
            context.scaleBy(x: scale, y: scale)
            let ink = GraphicsContext.Shading.foreground
            let style = StrokeStyle(lineWidth: Self.stroke, lineCap: .round, lineJoin: .round)
            switch kind {
            case .rapido: Self.rapido(context, ink: ink, style: style)
            case .full: Self.full(context, ink: ink, style: style)
            case .libre: Self.libre(context, ink: ink, style: style)
            case .reloj: Self.reloj(context, ink: ink, style: style)
            }
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }

    /// Tres series llenas, de corrido: cada una más cerca y más firme que la anterior, como una estela que acelera, y
    /// una raya corta de la prisa detrás.
    private static func rapido(_ context: GraphicsContext, ink: GraphicsContext.Shading, style: StrokeStyle) {
        var trail = Path()
        trail.move(to: CGPoint(x: 1.5, y: 16))
        trail.addLine(to: CGPoint(x: 4, y: 16))
        var faded = context
        faded.opacity = 0.35
        faded.stroke(trail, with: ink, style: style)
        for (x, radius, opacity) in [(9.5, 3.0, 0.45), (18.0, 3.7, 0.72), (27.0, 4.5, 1.0)] {
            var dot = context
            dot.opacity = opacity
            dot.fill(Path(ellipseIn: CGRect(x: x - radius, y: 16 - radius, width: radius * 2, height: radius * 2)), with: ink)
        }
    }

    /// La barra de lado: dos discos grandes y dos chicos a cada lado, la barra entre ellos.
    private static func full(_ context: GraphicsContext, ink: GraphicsContext.Shading, style: StrokeStyle) {
        var bar = Path()
        bar.move(to: CGPoint(x: 1.5, y: 16))
        bar.addLine(to: CGPoint(x: 30.5, y: 16))
        context.stroke(bar, with: ink, style: style)
        let plates: [CGRect] = [
            CGRect(x: 5, y: 5.5, width: 4, height: 21), CGRect(x: 10, y: 9.5, width: 2.8, height: 13),
            CGRect(x: 23, y: 5.5, width: 4, height: 21), CGRect(x: 19.2, y: 9.5, width: 2.8, height: 13),
        ]
        for plate in plates {
            context.fill(Path(roundedRect: plate, cornerRadius: plate.width / 2.6, style: .continuous), with: ink)
        }
    }

    /// Una tarjeta punteada con un "+": la misma de "Nueva rutina" en Tus rutinas (lo que todavía no existe lo armas tú).
    private static func libre(_ context: GraphicsContext, ink: GraphicsContext.Shading, style: StrokeStyle) {
        var dashed = style
        dashed.lineWidth = stroke * 0.8
        dashed.dash = [2.6, 3.1]
        // sistema-base: ignora el trazo del símbolo de sesión libre, no es la esquina de un control.
        context.stroke(Path(roundedRect: CGRect(x: 4, y: 4, width: 24, height: 24), cornerRadius: 7, style: .continuous), // diseño: libre — dibujo del glifo en su caja de 32
                       with: ink, style: dashed)
        var plus = Path()
        plus.move(to: CGPoint(x: 11, y: 16))
        plus.addLine(to: CGPoint(x: 21, y: 16))
        plus.move(to: CGPoint(x: 16, y: 11))
        plus.addLine(to: CGPoint(x: 16, y: 21))
        context.stroke(plus, with: ink, style: style)
    }

    /// El reloj de frente, con la correa y la corona.
    private static func reloj(_ context: GraphicsContext, ink: GraphicsContext.Shading, style: StrokeStyle) {
        // sistema-base: ignora la silueta del reloj dentro del icono, no es una superficie de interfaz.
        context.stroke(Path(roundedRect: CGRect(x: 9, y: 8, width: 14, height: 16), cornerRadius: 4.6, style: .continuous), // diseño: libre — dibujo del glifo en su caja de 32
                       with: ink, style: style)
        var bands = Path()
        bands.move(to: CGPoint(x: 12.5, y: 8))
        bands.addLine(to: CGPoint(x: 13.2, y: 3.5))
        bands.addLine(to: CGPoint(x: 18.8, y: 3.5))
        bands.addLine(to: CGPoint(x: 19.5, y: 8))
        bands.move(to: CGPoint(x: 12.5, y: 24))
        bands.addLine(to: CGPoint(x: 13.2, y: 28.5))
        bands.addLine(to: CGPoint(x: 18.8, y: 28.5))
        bands.addLine(to: CGPoint(x: 19.5, y: 24))
        bands.move(to: CGPoint(x: 25.6, y: 14))
        bands.addLine(to: CGPoint(x: 25.6, y: 17.5))
        context.stroke(bands, with: ink, style: style)
    }
}

// MARK: - Lo común

/// El nombre y su línea de apoyo bajo un inicio rápido (A y B): el nombre en seminegrita de 15 con el punto de su tipo
/// (Libre, el aro gris: sin plan) y los minutos en gris. Con letra de accesibilidad bajan a dos renglones, sin cortarse.
struct QuickStartCaption: View {
    let title: String
    let detail: String
    let type: TrainingType?
    var alignment: HorizontalAlignment = .leading

    var body: some View {
        VStack(alignment: alignment, spacing: CenitSpacing.line) {
            HStack(spacing: CenitSpacing.inline) {
                QuickStartTypeDot(type: type)
                Text(verbatim: title).cenitFont(.supporting, weight: .semibold)
                    .lineLimit(2).minimumScaleFactor(QuickStartCaption.shrink)
            }
            Text(verbatim: detail).cenitText(.meta, numeric: true)
                .lineLimit(2).minimumScaleFactor(QuickStartCaption.shrink)
        }
        .fixedSize(horizontal: false, vertical: true)
        .multilineTextAlignment(alignment == .center ? .center : .leading)
    }

    /// Lo más que se encoge un texto antes de bajar de renglón.
    static let shrink: CGFloat = CenitShrink.standard
}

/// El punto del tipo: lleno en el color del tipo; sin tipo (Libre), un aro gris.
struct QuickStartTypeDot: View {
    let type: TrainingType?
    @ScaledMetric(relativeTo: .subheadline) private var side: CGFloat = QuickStartTypeDot.side

    /// El diámetro del punto (crece con la letra).
    static let side: CGFloat = 7

    var body: some View {
        Group {
            if let type {
                Circle().fill(type.color)
            } else {
                Circle().strokeBorder(CenitColor.secondaryLabel, lineWidth: CenitStroke.hairline)
            }
        }
        .frame(width: side, height: side)
        .accessibilityHidden(true)
    }
}

// MARK: - A · Arte propio

/// Inicio rápido A, "arte propio": la portada de la rutina en chico (la misma luz cobre sobre negro que Tus rutinas),
/// recortada desde arriba para que la figura quede entera, en una ventana con filo de luz arriba, cierre abajo y una luz
/// interior tenue. Libre lleva su glifo en la misma ventana. Debajo, el nombre con el punto del tipo y los minutos.
public struct QuickStartArtTile: View {
    private let title: String
    private let detail: String
    private let type: TrainingType?
    private let image: Image?
    private let glyph: QuickStartGlyph.Kind

    /// El alto de la ventana y su curva (concéntrica con la de una tarjeta de rutina en chico).
    public static let artHeight: CGFloat = 92
    static let radius: CGFloat = 18

    /// Con la portada de una rutina.
    public init(title: String, detail: String, type: TrainingType?, image: Image) {
        self.title = title
        self.detail = detail
        self.type = type
        self.image = image
        self.glyph = .libre
    }

    /// Con un glifo dibujado sobre el mismo negro (Libre).
    public init(title: String, detail: String, type: TrainingType?, glyph: QuickStartGlyph.Kind) {
        self.title = title
        self.detail = detail
        self.type = type
        self.image = nil
        self.glyph = glyph
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: CenitSpacing.item) {
            window
            QuickStartCaption(title: title, detail: detail, type: type)
                .padding(.horizontal, CenitSpacing.inline)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(Rectangle())
    }

    private var window: some View {
        let shape = RoundedRectangle(cornerRadius: Self.radius, style: .continuous)
        return Color(dynamic: CenitColor.Art.base)
            .frame(maxWidth: .infinity)
            .frame(height: Self.artHeight)
            .overlay(alignment: .top) {
                if let image {
                    // La figura está arriba de la portada cuadrada: se llena a lo ancho y se recorta desde abajo.
                    image.resizable().scaledToFill()
                        .frame(maxWidth: .infinity)
                        .frame(height: Self.artHeight, alignment: .top)
                } else {
                    QuickStartGlyph(glyph)
                        .foregroundStyle(Color(dynamic: CenitColor.Art.ink))
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }
            .cenitClip(shape)
            .overlay {
                shape.fill(LinearGradient(colors: [Color(dynamic: CenitColor.Art.innerLight), .clear],
                                          startPoint: .top, endPoint: .center))
                    .allowsHitTesting(false)
            }
            .overlay {
                shape.strokeBorder(LinearGradient(colors: [Color(dynamic: CenitColor.Art.edgeTop),
                                                           Color(dynamic: CenitColor.Art.edgeBottom)],
                                                  startPoint: .top, endPoint: .bottom), lineWidth: CenitStroke.separator)
                    .allowsHitTesting(false)
            }
            .background {
                shape.fill(Color(dynamic: CenitColor.Art.base))
                    .cenitRaisedShadow()
            }
            .accessibilityHidden(true)
    }
}

// MARK: - B · Glifos de Cénit

/// Inicio rápido B, "glifos de Cénit": el glifo grande en una tecla neutra (la superficie de una tarjeta, sin tinte), en
/// el color de su tipo; Libre en gris. Debajo, el nombre con su punto y los minutos, al centro.
public struct QuickStartGlyphTile: View {
    private let title: String
    private let detail: String
    private let type: TrainingType?
    private let glyph: QuickStartGlyph.Kind

    /// El alto de la tecla y su curva.
    public static let keyHeight: CGFloat = 68
    static let radius: CGFloat = 20

    public init(title: String, detail: String, type: TrainingType?, glyph: QuickStartGlyph.Kind) {
        self.title = title
        self.detail = detail
        self.type = type
        self.glyph = glyph
    }

    public var body: some View {
        VStack(spacing: CenitSpacing.item) {
            QuickStartGlyph(glyph)
                .foregroundStyle(type.map { AnyShapeStyle($0.color) } ?? AnyShapeStyle(CenitColor.secondaryLabel))
                .frame(maxWidth: .infinity)
                .frame(height: Self.keyHeight)
                .cenitRaisedCard(cornerRadius: Self.radius)
            QuickStartCaption(title: title, detail: detail, type: type, alignment: .center)
        }
        .frame(maxWidth: .infinity)
        .contentShape(Rectangle())
    }
}

// MARK: - C · Fichas

/// Inicio rápido C, "fichas": una tarjeta compacta (es un objeto: una rutina que empiezas) con el glifo chico arriba,
/// el nombre con el punto de su tipo, los minutos y los ejercicios, y una línea útil ("Última vez: hace 3 días").
/// Van en una tira que se desliza y deja asomar la siguiente.
public struct QuickStartCard: View {
    private let title: String
    private let detail: String
    private let note: String?
    private let type: TrainingType?
    private let glyph: QuickStartGlyph.Kind

    public init(title: String, detail: String, note: String?, type: TrainingType?, glyph: QuickStartGlyph.Kind) {
        self.title = title
        self.detail = detail
        self.note = note
        self.type = type
        self.glyph = glyph
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: CenitSpacing.cardGap) {
            QuickStartGlyph(glyph, size: QuickStartGlyph.card)
                .foregroundStyle(type.map { AnyShapeStyle($0.color) } ?? AnyShapeStyle(CenitColor.secondaryLabel))
            VStack(alignment: .leading, spacing: CenitSpacing.line) {
                Text(verbatim: title).cenitFont(.rowTitle).lineLimit(2)
                Text(verbatim: detail).cenitText(.meta, numeric: true).lineLimit(2)
                if let note {
                    Text(verbatim: note).cenitFont(.meta).foregroundStyle(CenitColor.tertiaryLabel).lineLimit(2)
                }
            }
            .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .padding(CenitSpacing.cardPadding)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .cenitRaisedCard()
        .contentShape(RoundedRectangle(cornerRadius: CenitRadius.card, style: .continuous))
    }
}

// MARK: - El reloj emparejado

/// El Apple Watch emparejado, junto al avatar: el reloj chico en gris, sin círculo (es un estado discreto); se toca en
/// 44 y abre lo mismo que el viejo círculo "Reloj" (empezar en el reloj).
public struct QuickStartWatchButton: View {
    private let action: () -> Void

    public init(action: @escaping () -> Void) {
        self.action = action
    }

    public var body: some View {
        Button(action: action) {
            QuickStartGlyph(.reloj, size: QuickStartGlyph.small)
                .foregroundStyle(CenitColor.secondaryLabel)
                .frame(width: CenitButtonHeight.minTapTarget, height: CenitButtonHeight.minTapTarget)
                .contentShape(Rectangle())
        }
        .buttonStyle(.cenitPress)
        .accessibilityLabel(Text("Empezar en el reloj", bundle: .module))
        .accessibilityHint(Text("Tu Apple Watch está emparejado", bundle: .module))
    }
}

// MARK: - Galería

/// Los tres inicios rápidos con datos de muestra (A con la portada si la app la trae; si no, el negro).
struct QuickStartPiecesPreview: View {
    var body: some View {
        VStack(alignment: .leading, spacing: CenitSpacing.stack) {
            HStack(alignment: .top, spacing: CenitSpacing.group) {
                QuickStartArtTile(title: "Rápido", detail: "20 min", type: .rapido, image: Image("tipo-rapido"))
                QuickStartArtTile(title: "Full body", detail: "45 min", type: .full, image: Image("tipo-full"))
                QuickStartArtTile(title: "Libre", detail: "sin plan", type: nil, glyph: .libre)
            }
            HStack(alignment: .top, spacing: CenitSpacing.group) {
                QuickStartGlyphTile(title: "Rápido", detail: "20 min", type: .rapido, glyph: .rapido)
                QuickStartGlyphTile(title: "Full body", detail: "45 min", type: .full, glyph: .full)
                QuickStartGlyphTile(title: "Libre", detail: "sin plan", type: nil, glyph: .libre)
            }
            HStack(alignment: .top, spacing: CenitSpacing.group) {
                QuickStartCard(title: "Rápido", detail: "20 min · 4 ejercicios", note: "Última vez: ayer", type: .rapido,
                               glyph: .rapido)
                QuickStartCard(title: "Full body", detail: "45 min · 5 ejercicios", note: nil, type: .full, glyph: .full)
            }
            .fixedSize(horizontal: false, vertical: true)
            HStack(spacing: CenitSpacing.group) {
                ForEach(QuickStartGlyph.Kind.allCases, id: \.self) { kind in
                    QuickStartGlyph(kind, size: QuickStartGlyph.small)
                }
                QuickStartWatchButton {}
            }
        }
    }
}

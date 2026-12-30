import SwiftUI

// Piezas de "Antes de empezar" y del Primer día: la barra de pasos, la cumbre de la bienvenida, la tarjeta para elegir, la
// fila con punto, la fila de un permiso, la tarjeta que lleva a otro lado y la silueta punteada de "Tu fuerza" sin datos.
// Regla del lenguaje: sin datos todavía, lo que viene va en contorno.

// MARK: - Barra de pasos

/// La barra de pasos de arriba: un tramo de 4 por paso, lleno hasta el actual.
public struct StepBar: View {
    /// Ancho de la barra.
    public static let width: CGFloat = 120
    public static let height: CGFloat = CenitSpacing.xxs
    static let spacing: CGFloat = 3

    private let count: Int
    private let current: Int
    private let label: Text

    /// - Parameters:
    ///   - current: el paso actual, desde 0.
    public init(count: Int, current: Int, accessibilityLabel: Text) {
        self.count = count
        self.current = current
        self.label = accessibilityLabel
    }

    public var body: some View {
        HStack(spacing: Self.spacing) {
            ForEach(0..<count, id: \.self) { index in
                RoundedRectangle(cornerRadius: CenitRadius.tick)
                    .fill(index <= current ? CenitColor.label : CenitColor.Chart.track.color)
                    .frame(height: Self.height)
            }
        }
        .frame(width: Self.width)
        .accessibilityElement()
        .accessibilityLabel(label)
    }
}

// MARK: - La cumbre

/// La cumbre de la bienvenida: nueve columnas de tramos que suben y bajan, cada tramo del color de un tipo y el de más
/// arriba en contorno (lo que sigue). Es decorativa: VoiceOver no la lee.
public struct PeakMark: View {
    /// Tramos por columna.
    static let heights = [1, 1, 2, 2, 3, 5, 3, 2, 1]
    static let order: [TrainingType] = [.pierna, .tiron, .empuje, .full, .rapido]
    /// Alto de un tramo y espacio entre tramos (4) y columnas (6).
    static let block: CGFloat = 22
    static let columnSpacing: CGFloat = 6
    /// Alto de la ilustración.
    public static let height: CGFloat = 240

    public init() {}

    public var body: some View {
        HStack(alignment: .bottom, spacing: Self.columnSpacing) {
            ForEach(Array(Self.heights.enumerated()), id: \.offset) { column, count in
                VStack(spacing: CenitSpacing.xxs) {
                    ForEach(0..<count, id: \.self) { row in
                        let type = Self.order[(column + row) % Self.order.count]
                        let shape = RoundedRectangle(cornerRadius: CenitRadius.tight, style: .continuous)
                        Group {
                            if row == 0 && column == 5 {
                                shape.strokeBorder(type.color, lineWidth: CenitStroke.now)
                            } else {
                                shape.fill(type.color)
                            }
                        }
                        .frame(height: Self.block)
                    }
                }
                .frame(maxWidth: .infinity)
            }
        }
        .padding(.horizontal, CenitSpacing.xs)
        .frame(height: Self.height, alignment: .bottom)
        .accessibilityHidden(true)
    }
}

// MARK: - Tarjeta para elegir

/// Una opción de una lista de elección única ("Fuerza", "Músculo"…): un glifo de cuatro barras en su tecla, título, detalle
/// y el círculo de la casilla. La elegida lleva el ámbar de avance: su borde, su glifo, que crece barra por barra al
/// elegirla, y el círculo lleno con la palomita; las otras, contorno.
public struct OptionCard: View {
    /// Alto de las barras del icono (de 40) y su ancho (8).
    static let glyphHeight: CGFloat = 40
    static let glyphBar: CGFloat = 8
    /// 3: entre las barritas del dibujo del objetivo.
    static let glyphGap: CGFloat = 3
    static let glyphWidth: CGFloat = 56
    static let check: CGFloat = 22
    /// De qué alto parte cada barra al crecer, y cuánto espera cada una tras la anterior.
    static let glyphRise: CGFloat = 0.15
    static let glyphStagger: Double = 0.045
    /// El filo de la opción elegida, en su color: 0.65.
    static let chosenEdge: Double = 0.65

    private let title: Text
    private let detail: Text
    private let bars: [Double]
    private let isSelected: Bool
    private let action: () -> Void

    @ScaledMetric(relativeTo: .body) private var scale: CGFloat = 1
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// Las barras ya crecidas (al elegirla parten bajitas y crecen una tras otra).
    @State private var grown = true

    /// - Parameter bars: el alto de cada barra del icono, de 0 a 40.
    public init(title: Text, detail: Text, bars: [Double], isSelected: Bool, action: @escaping () -> Void) {
        self.title = title
        self.detail = detail
        self.bars = bars
        self.isSelected = isSelected
        self.action = action
    }

    public var body: some View {
        let shape = RoundedRectangle(cornerRadius: CenitRadius.card, style: .continuous)
        let advance = CenitColor.Progress.advance.color
        Button(action: action) {
            HStack(spacing: CenitSpacing.s) {
                CenitAdaptiveRow(stackedSpacing: CenitSpacing.xs) {
                    HStack(alignment: .bottom, spacing: Self.glyphGap) {
                        ForEach(Array(bars.enumerated()), id: \.offset) { index, height in
                            Capsule().fill(isSelected ? advance : CenitColor.label)
                                .frame(width: Self.glyphBar, height: height)
                                .scaleEffect(y: grown ? 1 : Self.glyphRise, anchor: .bottom)
                                .animation(CenitMotion.animation(CenitMotion.tick, reduceMotion: reduceMotion)
                                    .delay(Double(index) * Self.glyphStagger), value: grown)
                        }
                    }
                    .frame(width: Self.glyphWidth, height: Self.glyphHeight, alignment: .bottom)
                    .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: CenitSpacing.xxxs) {
                        title.cenitFont(.rowTitle)
                        detail.cenitFont(.meta).foregroundStyle(CenitColor.secondaryLabel)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .fixedSize(horizontal: false, vertical: true)
                }
                checkmark
            }
            .padding(CenitSpacing.m)
            .background {
                if isSelected {
                    shape.fill(CenitColor.card)
                        .overlay(shape.strokeBorder(advance.opacity(Self.chosenEdge), lineWidth: CenitStroke.hairline))
                        .cenitShadow(.choice)
                } else {
                    shape.strokeBorder(CenitColor.separator, lineWidth: CenitStroke.hairline)
                }
            }
            .contentShape(shape)
        }
        .buttonStyle(.plain)
        .onChange(of: isSelected) { _, selected in
            guard selected, !reduceMotion else { return }
            var instant = Transaction()
            instant.disablesAnimations = true
            withTransaction(instant) { grown = false }
            Task { @MainActor in grown = true }
        }
        .sensoryFeedback(.selection, trigger: isSelected) { _, selected in selected }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
    }

    private var checkmark: some View {
        ZStack {
            if isSelected {
                Circle().fill(CenitColor.Progress.advance.color)
                Image(systemName: "checkmark")
                    .cenitFont(.legend, weight: .heavy)
                    .foregroundStyle(CenitColor.Progress.onAdvance.color)
            } else {
                Circle().strokeBorder(CenitColor.tertiaryLabel, lineWidth: CenitStroke.hairline)
            }
        }
        .frame(width: Self.check * scale, height: Self.check * scale)
        .accessibilityHidden(true)
    }
}

// MARK: - Fila con punto

/// Una fila con un punto de 12 a la izquierda. Lleno: una promesa (bienvenida). Contorno: algo que todavía no hay
/// ("Lo que vas a ver aquí").
public struct BulletRow: View {
    public enum Style: Sendable { case filled, outline }

    static let dot: CGFloat = 12
    static let column: CGFloat = 28

    private let title: Text
    private let detail: Text
    private let style: Style

    @ScaledMetric(relativeTo: .body) private var dotTop: CGFloat = 4

    public init(title: Text, detail: Text, style: Style) {
        self.title = title
        self.detail = detail
        self.style = style
    }

    public var body: some View {
        HStack(alignment: style == .filled ? .center : .top, spacing: CenitSpacing.s) {
            Group {
                if style == .filled {
                    Circle().fill(CenitColor.label)
                } else {
                    Circle().strokeBorder(CenitColor.tertiaryLabel, lineWidth: CenitStroke.hairline)
                }
            }
            .frame(width: Self.dot, height: Self.dot)
            .padding(.top, style == .outline ? dotTop : 0)
            .frame(width: Self.column)
            .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: CenitSpacing.xxxs) {
                title.cenitFont(.bodyText, weight: style == .filled ? .semibold : .regular)
                detail.cenitFont(style == .filled ? .subheadline : .footnote).foregroundStyle(CenitColor.secondaryLabel)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.vertical, CenitSpacing.xs)
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Fila de un permiso

/// Un dato que se pide (Apple Salud): icono en círculo de 40, qué es, para qué y si se lee o se guarda.
public struct PermissionRow: View {
    private let systemImage: String
    private let title: Text
    private let detail: Text
    private let access: Text?
    @Environment(\.dynamicTypeSize) private var typeSize
    /// El círculo crece con la letra.
    @ScaledMetric(relativeTo: .body) private var circle: CGFloat = CenitButtonHeight.round

    public init(systemImage: String, title: Text, detail: Text, access: Text? = nil) {
        self.systemImage = systemImage
        self.title = title
        self.detail = detail
        self.access = access
    }

    public var body: some View {
        HStack(spacing: CenitSpacing.s) {
            if access != nil || !typeSize.isAccessibilitySize {
                Image(systemName: systemImage)
                    .cenitFont(.supporting, weight: .medium)
                    .frame(width: circle, height: circle)
                    .background(CenitColor.fill, in: Circle())
                    .accessibilityHidden(true)
            }
            VStack(alignment: .leading, spacing: CenitSpacing.xxxs) {
                title.cenitFont(.bodyText)
                detail.cenitFont(.meta).foregroundStyle(CenitColor.secondaryLabel)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .fixedSize(horizontal: false, vertical: true)
            access?.cenitFont(.meta).foregroundStyle(CenitColor.secondaryLabel)
        }
        .padding(.vertical, CenitSpacing.s)
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Tarjeta que lleva a otro lado

/// Una tarjeta que se toca y lleva a otro lado: icono en círculo de 44, título, una línea de apoyo y la flecha
/// ("Elige un programa", "Strong o Hevy").
public struct LinkCard: View {
    private let systemImage: String
    private let title: Text
    private let subtitle: Text
    private let verticalPadding: CGFloat
    private let action: () -> Void
    /// El círculo crece con la letra.
    @ScaledMetric(relativeTo: .body) private var circle: CGFloat = CenitButtonHeight.compact

    /// - Parameter verticalPadding: 12 en el Primer día; 16 en "Tu historial".
    public init(systemImage: String, title: Text, subtitle: Text, verticalPadding: CGFloat = CenitSpacing.s,
                action: @escaping () -> Void) {
        self.systemImage = systemImage
        self.title = title
        self.subtitle = subtitle
        self.verticalPadding = verticalPadding
        self.action = action
    }

    public var body: some View {
        Button(action: action) {
            HStack(spacing: CenitSpacing.s) {
                // Con letra de accesibilidad el ícono va arriba: al lado, «Strong» se partía a media palabra.
                CenitAdaptiveRow(stackedSpacing: CenitSpacing.xs) {
                    Image(systemName: systemImage)
                        .cenitFont(.bodyText, weight: .regular)
                        .frame(width: circle, height: circle)
                        .background(CenitColor.fill, in: Circle())
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: CenitSpacing.xxxs) {
                        title.cenitFont(.rowTitle)
                        subtitle.cenitFont(.meta).foregroundStyle(CenitColor.secondaryLabel)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .fixedSize(horizontal: false, vertical: true)
                }
                Image(systemName: "chevron.right")
                    .cenitFont(.supporting, weight: .semibold)
                    .foregroundStyle(CenitColor.tertiaryLabel)
                    .accessibilityHidden(true)
            }
            .padding(.vertical, verticalPadding)
            .padding(.horizontal, CenitSpacing.m)
            .cenitSurface(.card)
            .contentShape(RoundedRectangle(cornerRadius: CenitRadius.card, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
    }
}

// MARK: - Silueta de tu fuerza

/// "Tu fuerza" sin datos: la silueta punteada de la curva que vendrá, con el punto de hoy en contorno. Lo que no ha
/// pasado va punteado (gramática de las gráficas).
public struct GhostCurve: View {
    /// Alto de la curva.
    public static let height: CGFloat = 120
    static let dot: CGFloat = 12
    static let dash: [CGFloat] = [2, 7]
    static let lineWidth: CGFloat = 2.5

    private let leading: Text
    private let trailing: Text
    private let label: Text

    public init(leading: Text, trailing: Text, accessibilityLabel: Text) {
        self.leading = leading
        self.trailing = trailing
        self.label = accessibilityLabel
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: CenitSpacing.xs) {
            GeometryReader { proxy in
                let sx = proxy.size.width / 350
                let sy = proxy.size.height / 120
                let p = { (x: CGFloat, y: CGFloat) in CGPoint(x: x * sx, y: y * sy) }
                ZStack(alignment: .topLeading) {
                    Path { path in
                        path.move(to: p(13, 103))
                        path.addCurve(to: p(170, 70), control1: p(60, 100), control2: p(110, 88))
                        // "S 280 30, 350 16": el primer control refleja el anterior (230, 52).
                        path.addCurve(to: p(350, 16), control1: p(230, 52), control2: p(280, 30))
                    }
                    .stroke(CenitColor.tertiaryLabel,
                            style: StrokeStyle(lineWidth: Self.lineWidth, lineCap: .round, dash: Self.dash))
                    Circle()
                        .strokeBorder(CenitColor.label, lineWidth: CenitStroke.now)
                        .frame(width: Self.dot, height: Self.dot)
                        .position(p(7, 104))
                }
            }
            .frame(height: Self.height)
            HStack {
                leading
                Spacer(minLength: CenitSpacing.xs)
                trailing
            }
            .cenitFont(.chartLabel)
            .foregroundStyle(CenitColor.secondaryLabel)
            .lineLimit(1)
            .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(label)
    }
}

// MARK: - Vista previa

/// Todas las piezas juntas (snapshot `firstRunPieces`).
public struct FirstRunPiecesPreview: View {
    public init() {}

    public var body: some View {
        VStack(alignment: .leading, spacing: CenitSpacing.l) {
            StepBar(count: 4, current: 1, accessibilityLabel: Text(verbatim: "Paso 2 de 4"))
            PeakMark()
            OptionCard(title: Text(verbatim: "Fuerza"), detail: Text(verbatim: "Levantar más en los básicos"),
                       bars: [14, 22, 30, 40], isSelected: true) {}
            OptionCard(title: Text(verbatim: "Músculo"), detail: Text(verbatim: "Más volumen, de 8 a 12 reps"),
                       bars: [30, 34, 30, 34], isSelected: false) {}
            BulletRow(title: Text(verbatim: "Te dice qué toca hoy"), detail: Text(verbatim: "Tu rutina, tus pesos y tu descanso, listos."),
                      style: .filled)
            BulletRow(title: Text(verbatim: "Tus récords"), detail: Text(verbatim: "Cada marca nueva, con su halo"), style: .outline)
            PermissionRow(systemImage: "heart", title: Text(verbatim: "Pulso"),
                          detail: Text(verbatim: "Para el descanso por pulso y tu zona"), access: Text(verbatim: "Lee"))
            LinkCard(systemImage: "chart.bar", title: Text(verbatim: "Elige un programa"),
                     subtitle: Text(verbatim: "Planes listos para empezar")) {}
            GhostCurve(leading: Text(verbatim: "Hoy"), trailing: Text(verbatim: "En 3 meses"),
                       accessibilityLabel: Text(verbatim: "Tu fuerza"))
        }
        .padding(CenitSpacing.m)
        .foregroundStyle(CenitColor.label)
    }
}

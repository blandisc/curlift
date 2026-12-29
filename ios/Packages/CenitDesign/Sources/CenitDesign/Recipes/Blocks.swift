import SwiftUI

// Las recetas de armado dentro de una pantalla: sección, tarjeta, dato, gráfica en tarjeta y estado vacío. Con ellas una
// sección nueva no repite `VStack(spacing:)` ni decide rellenos.

// MARK: - Sección

/// Una sección: su cabecera (`CenitSectionHeader`: título de 22, línea de apoyo opcional, destino o control a la derecha)
/// y, a 12 (`CenitSpacing.group`), su contenido. Cada sección de `CenitTabScreen` o `CenitDetailScreen` es una de estas.
///
/// ```swift
/// CenitSection(Text("Récords"), destination: Text("Todos"), action: { path.append(.records) }) {
///     CenitRowGroup { … }
/// }
/// CenitSection(Text("Por músculo"), subtitle: Text("Esta semana")) { TargetBars(…) }
/// CenitSection(Text("Esta semana")) { … } trailing: { SegmentedCapsule(…) }
/// ```
public struct CenitSection<Trailing: View, Content: View>: View {
    private let title: Text
    private let subtitle: Text?
    private let icon: String?
    private let trailing: Trailing
    private let content: Content
    @Environment(\.cenitSectionRuleHidden) private var ruleHidden

    /// Con un control propio a la derecha del título. Con `icon`, la sección lleva arriba la raya leve y el ícono en un
    /// círculo tenue, el encabezado de Entrenar.
    public init(_ title: Text, subtitle: Text? = nil, icon: String? = nil, @ViewBuilder content: () -> Content,
                @ViewBuilder trailing: () -> Trailing) {
        self.title = title
        self.subtitle = subtitle
        self.icon = icon
        self.trailing = trailing()
        self.content = content()
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: CenitSpacing.group) {
            if let icon {
                VStack(alignment: .leading, spacing: CenitSpacing.stack) {
                    // La raya separa de lo de arriba: la primera sección de una columna no la lleva.
                    if !ruleHidden { CenitSectionRule() }
                    HStack(spacing: CenitSpacing.item) {
                        CenitIconTile(icon)
                        CenitSectionHeader(title, subtitle: subtitle) { trailing }
                    }
                }
            } else {
                CenitSectionHeader(title, subtitle: subtitle) { trailing }
            }
            content
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

public extension EnvironmentValues {
    /// La primera sección de una columna no lleva raya arriba (no hay nada encima que separar).
    @Entry var cenitSectionRuleHidden: Bool = false
}

/// La raya leve de orilla a orilla arriba de una sección con ícono (Entrenar, Cómo vas y `CenitSection(icon)`): una sola
/// pieza.
public struct CenitSectionRule: View {
    /// Lo visible de la raya: 0.9.
    static var lineOpacity: Double { 0.9 }

    public init() {}

    public var body: some View {
        Rectangle().fill(CenitColor.separator.opacity(Self.lineOpacity)).frame(height: CenitStroke.hairline)
            .accessibilityHidden(true)
    }
}

/// El ícono de una sección en un círculo tenue (Entrenar, Cómo vas y `CenitSection(icon)`): una sola pieza. VoiceOver no lo
/// lee: el título ya dice qué es.
public struct CenitIconTile: View {
    private let systemImage: String

    /// Lo que mide el círculo.
    static var size: CGFloat { CenitButtonHeight.roundInRow }

    private let onPage: Bool

    /// - Parameter onPage: directo sobre la página, donde el relleno de las tarjetas no se distingue.
    public init(_ systemImage: String, onPage: Bool = false) { self.systemImage = systemImage; self.onPage = onPage }

    public var body: some View {
        Image(systemName: systemImage)
            .cenitIcon(.inRow)
            .foregroundStyle(CenitColor.secondaryLabel)
            .frame(width: Self.size, height: Self.size)
            .background(onPage ? CenitColor.pageFill : CenitColor.fill, in: Circle())
            // El círculo no crece con la letra: más allá de aquí, el ícono se saldría de él.
            .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
            .accessibilityHidden(true)
    }
}

extension CenitSection where Trailing == EmptyView {
    /// Solo el título (y su línea de apoyo).
    public init(_ title: Text, subtitle: Text? = nil, icon: String? = nil, @ViewBuilder content: () -> Content) {
        self.init(title, subtitle: subtitle, icon: icon, content: content) { EmptyView() }
    }
}

extension CenitSection where Trailing == CenitSectionDestination {
    /// Con su destino a la derecha ("Todos ›").
    public init(_ title: Text, subtitle: Text? = nil, icon: String? = nil, destination: Text, accessibilityLabel: Text? = nil,
                action: @escaping () -> Void = {}, @ViewBuilder content: () -> Content) {
        self.init(title, subtitle: subtitle, icon: icon, content: content) {
            CenitSectionDestination(destination, accessibilityLabel: accessibilityLabel, action: action)
        }
    }
}

// MARK: - Tarjeta

/// Una tarjeta: la superficie con profundidad (`cenitRaisedCard`, que sube un tono sola dentro de una repisa), radio 24 y
/// relleno de 16 por los cuatro lados (`cardPadding`). Lo de adentro va a lo ancho y alineado a la izquierda.
///
/// ```swift
/// CenitCard { CenitStat(label: Text("Récords"), value: Text("3"), caption: Text("este mes"), size: .data) }
/// CenitCard(action: { open() }) { … }            // toda la tarjeta se toca y lleva › arriba a la derecha
/// CenitCard(tinted: true) { … }                  // con el tinte del tipo en la esquina (Por músculo)
/// CenitCard(padding: false) { lista o imagen }   // sin relleno: lo de adentro llega a la orilla
/// ```
public struct CenitCard<Content: View>: View {
    private let action: (() -> Void)?
    private let tinted: Bool
    private let padding: Bool
    private let content: Content

    @Environment(\.trainingType) private var type

    /// - Parameters:
    /// - tinted: un degradado del tinte del tipo (`trainingType`) desde la esquina de arriba.
    ///   - padding: `false` para lo que llega a la orilla de la tarjeta (una imagen, una lista propia).
    ///   - action: toda la tarjeta abre algo; lleva › arriba a la derecha.
    public init(tinted: Bool = false, padding: Bool = true, action: (() -> Void)? = nil,
                @ViewBuilder content: () -> Content) {
        self.action = action
        self.tinted = tinted
        self.padding = padding
        self.content = content()
    }

    public var body: some View {
        if let action {
            Button(action: action) {
                surface(chevron: true).contentShape(RoundedRectangle(cornerRadius: CenitRadius.card, style: .continuous))
            }
            .buttonStyle(.cenitPress)
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isButton)
        } else {
            surface(chevron: false)
        }
    }

    private func surface(chevron: Bool) -> some View {
        HStack(alignment: .top, spacing: CenitSpacing.item) {
            content.frame(maxWidth: .infinity, alignment: .leading)
            if chevron {
                Image(systemName: "chevron.right")
                    .cenitIcon(.chevron)
                    .foregroundStyle(CenitColor.tertiaryLabel)
                    .accessibilityHidden(true)
            }
        }
        .padding(padding ? CenitSpacing.cardPadding : 0)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background {
            if tinted {
                CSSLinearGradient(angle: .degrees(150), stops: [.init(color: type.tint(.selected), location: 0),
                                                                .init(color: .clear, location: 0.6)])
                    .clipShape(RoundedRectangle(cornerRadius: CenitRadius.card, style: .continuous))
            }
        }
        .cenitRaisedCard()
    }
}

// MARK: - Dato

/// Un dato: la etiqueta chica arriba (`.meta`, gris), el número (redondeado) con su unidad a la derecha y la frase que lo
/// explica debajo. El tamaño dice cuánto pesa en la pantalla.
///
/// ```swift
/// CenitStat(label: Text("Tu fuerza · 3 meses"), value: Text("+19%"), caption: Text("desde julio"))
/// CenitStat(label: Text("Constancia"), value: Text("8"), unit: Text("semanas"), size: .data)
/// ```
public struct CenitStat: View {
    /// Cuánto pesa el número.
    public enum Size: Sendable, CaseIterable {
        /// 34 (`heroNumber`): el dato principal de una sección o tarjeta grande. Unidad en 17 y frase en 15.
        case hero
        /// 28 (`dataNumber`): una tarjeta chica o una cifra entre varias (Constancia, Récords, las cifras de Tú).
        /// Unidad en 15 y frase en 13.
        case data
        /// 17 (`rowNumber`): un número dentro de una fila o una lista. Unidad y frase en 13.
        case row

        var number: CenitTextStyle {
            switch self {
            case .hero: .heroNumber
            case .data: .dataNumber
            case .row: .rowNumber
            }
        }

        var unit: CenitTextStyle {
            switch self {
            case .hero: .bodyText
            case .data: .supporting
            case .row: .meta
            }
        }

        var caption: CenitTextStyle {
            switch self {
            case .hero: .supporting
            case .data, .row: .meta
            }
        }
    }

    private let label: Text?
    private let value: Text
    private let unit: Text?
    private let caption: Text?
    private let size: Size
    private let alignment: HorizontalAlignment

    /// `alignment: .center` para un dato dentro de un marco (`SquareRing`); lo normal es a la izquierda.
    public init(label: Text? = nil, value: Text, unit: Text? = nil, caption: Text? = nil, size: Size = .hero,
                alignment: HorizontalAlignment = .leading) {
        self.label = label
        self.value = value
        self.unit = unit
        self.caption = caption
        self.size = size
        self.alignment = alignment
    }

    public var body: some View {
        VStack(alignment: alignment, spacing: CenitSpacing.line) {
            label?.cenitText(.meta)
                .padding(.bottom, CenitSpacing.line)
            if alignment == .center {
                // En un marco (`SquareRing`) el número y su unidad son una sola línea que se encoge junta: «101:05» o «123
                // /150» caben enteros, sin «…» en la unidad.
                Text("\(value.font(size.number.font))\(unitPart)")
                    .foregroundStyle(size.number.defaultColor)
                    .lineLimit(1)
                    .minimumScaleFactor(CenitShrink.number)
            } else {
                HStack(alignment: .firstTextBaseline, spacing: CenitSpacing.inline) {
                    value.cenitText(size.number).lineLimit(1).minimumScaleFactor(CenitShrink.number)
                    unit?.cenitFont(size.unit).foregroundStyle(CenitColor.secondaryLabel)
                }
            }
            caption?.cenitText(size.caption).fixedSize(horizontal: false, vertical: true)
                .multilineTextAlignment(alignment == .center ? .center : .leading)
        }
        .frame(maxWidth: .infinity, alignment: Alignment(horizontal: alignment, vertical: .center))
        .accessibilityElement(children: .combine)
    }

    /// La unidad pegada al número, con un espacio, en su letra y su gris.
    private var unitPart: Text {
        guard let unit else { return Text(verbatim: "") }
        return Text("\(Text(verbatim: " "))\(unit.font(size.unit.font).foregroundStyle(CenitColor.secondaryLabel))")
    }
}

// MARK: - Gráfica con su dato

/// Una gráfica con su dato arriba y su leyenda abajo, dentro de una tarjeta (`inCard`, lo normal) o suelta sobre la página.
/// Entre las partes, 12 (`cardGap`).
///
/// ```swift
/// CenitChartCard(CenitStat(label: Text("Series por semana"), value: Text("46"), caption: Text("promedio")),
///                legend: [(.filled, Text("Hecho")), (.dashed, Text("Planeado"))]) {
///     WeekColumns(…)
/// }
/// ```
public struct CenitChartCard<Chart: View>: View {
    private let stat: CenitStat?
    private let legend: [(mark: ChartLegend.Mark, title: Text)]
    private let inCard: Bool
    private let action: (() -> Void)?
    private let chart: Chart

    public init(_ stat: CenitStat? = nil, legend: [(mark: ChartLegend.Mark, title: Text)] = [], inCard: Bool = true,
                action: (() -> Void)? = nil, @ViewBuilder chart: () -> Chart) {
        self.stat = stat
        self.legend = legend
        self.inCard = inCard
        self.action = action
        self.chart = chart()
    }

    public var body: some View {
        if inCard {
            CenitCard(action: action) { stack }
        } else {
            stack
        }
    }

    private var stack: some View {
        VStack(alignment: .leading, spacing: CenitSpacing.cardGap) {
            stat
            chart
            if !legend.isEmpty { ChartLegend(legend) }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

// MARK: - Estado vacío

/// Lo que se ve cuando no hay nada: un ícono grande opcional (34, terciario), el título (`.rowTitle`), la frase
/// (`.supporting`) y una acción opcional (botón cápsula gris compacto). Centrado, a 12 entre las partes.
///
/// ```swift
/// CenitEmptyState(systemImage: "clock", title: Text("Todavía no hay sesiones"),
///                 message: Text("Cuando termines una, aparece aquí."),
///                 action: Text("Empezar"), onAction: start)
/// ```
public struct CenitEmptyState: View {
    private let systemImage: String?
    private let title: Text
    private let message: Text?
    private let action: Text?
    private let onAction: () -> Void

    public init(systemImage: String? = nil, title: Text, message: Text? = nil, action: Text? = nil,
                onAction: @escaping () -> Void = {}) {
        self.systemImage = systemImage
        self.title = title
        self.message = message
        self.action = action
        self.onAction = onAction
    }

    public var body: some View {
        VStack(spacing: CenitSpacing.group) {
            if let systemImage {
                Image(systemName: systemImage)
                    .cenitIcon(.hero)
                    .foregroundStyle(CenitColor.tertiaryLabel)
                    .accessibilityHidden(true)
            }
            VStack(spacing: CenitSpacing.inline) {
                title.cenitText(.rowTitle)
                message?.cenitText(.supporting)
            }
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
            if let action {
                CapsuleButton(.secondary, size: .compact, action: onAction) { action }
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, CenitSpacing.headerGap)
    }
}

// MARK: - Muestras (galería y snapshots)

/// Las recetas de armado juntas: sección con destino, tarjeta con dato, tarjeta tocable, gráfica en tarjeta y estado vacío.
public struct CenitBlocksSample: View {
    public init() {}

    public var body: some View {
        VStack(alignment: .leading, spacing: CenitSpacing.block) {
            CenitSection(Text(verbatim: "Cómo vas"), destination: Text(verbatim: "Ver todo")) {
                CenitCard(action: {}) {
                    CenitStat(label: Text(verbatim: "Tu fuerza · 3 meses"), value: Text(verbatim: "+19%"),
                              caption: Text(verbatim: "desde julio"))
                }
                HStack(alignment: .top, spacing: CenitSpacing.item) {
                    CenitCard {
                        CenitStat(label: Text(verbatim: "Constancia"), value: Text(verbatim: "8"),
                                  unit: Text(verbatim: "semanas"), caption: Text(verbatim: "tu meta: 5 por semana"), size: .data)
                    }
                    CenitCard {
                        CenitStat(label: Text(verbatim: "Récords"), value: Text(verbatim: "3"),
                                  caption: Text(verbatim: "este mes"), size: .data)
                    }
                }
                .fixedSize(horizontal: false, vertical: true)
            }
            CenitSection(Text(verbatim: "Series por semana"), subtitle: Text(verbatim: "Las últimas 12 semanas")) {
                CenitChartCard(CenitStat(label: Text(verbatim: "Promedio"), value: Text(verbatim: "46"),
                                         unit: Text(verbatim: "series"), size: .data),
                               legend: [(.filled, Text(verbatim: "Hecho")), (.track, Text(verbatim: "Descanso"))]) {
                    StreakBars.sample
                }
            }
            CenitEmptyState(systemImage: "clock", title: Text(verbatim: "Todavía no hay sesiones"),
                            message: Text(verbatim: "Cuando termines una, aparece aquí."),
                            action: Text(verbatim: "Empezar"))
        }
        .trainingType(.empuje)
    }
}

#Preview("Recetas de armado") {
    ScrollView {
        CenitBlocksSample().padding(CenitSpacing.screenMargin)
    }
    .cenitTabPage()
}

// MARK: - Tarjeta con imagen

/// Una tarjeta con foto: la imagen llega a la orilla arriba y a los lados, recortada por las esquinas de la tarjeta, sin
/// marco ni esquinas de otro radio adentro; abajo, el texto con el relleno de la tarjeta. Con `tag`, una pastilla sobre la
/// foto ("Mañana").
///
/// ```swift
/// CenitMediaCard(mediaHeight: 104, tag: Text("Mañana")) { RoutineImage(name: …) } content: {
///     Text("Empuje A"); Text("6 ejercicios · 50 min")
/// }
/// ```
public struct CenitMediaCard<Media: View, Content: View>: View {
    private let mediaHeight: CGFloat
    private let tag: Text?
    private let media: Media
    private let content: Content

    public init(mediaHeight: CGFloat, tag: Text? = nil, @ViewBuilder media: () -> Media,
                @ViewBuilder content: () -> Content) {
        self.mediaHeight = mediaHeight
        self.tag = tag
        self.media = media()
        self.content = content()
    }

    public var body: some View {
        let shape = RoundedRectangle(cornerRadius: CenitRadius.card, style: .continuous)
        VStack(alignment: .leading, spacing: 0) {
            media
                .frame(maxWidth: .infinity)
                .frame(height: mediaHeight)
                .clipped()
                .overlay(alignment: .topLeading) { if let tag { CenitImageTag(tag).padding(CenitSpacing.item) } }
            VStack(alignment: .leading, spacing: CenitSpacing.line) { content }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, CenitSpacing.group)
                .padding(.top, CenitSpacing.item)
                .padding(.bottom, CenitSpacing.group)
        }
        .clipShape(shape)
        .cenitRaisedCard()
        .contentShape(shape)
    }
}

/// Una pastilla sobre una foto: fondo oscuro translúcido (`imageLabel`) y letra blanca, que se lee sobre cualquier imagen.
public struct CenitImageTag: View {
    private let label: Text

    public init(_ label: Text) { self.label = label }

    public var body: some View {
        label
            .cenitFont(.meta, weight: .semibold)
            .foregroundStyle(CenitColor.onImageLabel)
            .lineLimit(1)
            .padding(.horizontal, CenitSpacing.item)
            .padding(.vertical, CenitSpacing.line)
            .background(CenitColor.imageLabel, in: Capsule())
    }
}

// MARK: - Pastilla

/// Una pastilla de estado (al pasar Hoy por el sistema: había cuatro hechas a mano): "✓ Hecho hoy" en menta, "✓ Semana
/// cumplida" en ámbar, "18.4 % grasa" en gris. Con `tint`, la letra va en ese color sobre el mismo color tenue; sin él,
/// letra normal sobre el relleno gris. No es un botón: para tocar, `CapsuleButton(size.filter)`.
public struct CenitPill: View {
    private let label: Text
    private let icon: String?
    private let tint: Color?

    /// Lo tenue del fondo de una pastilla con color.
    static let fill = 0.16

    public init(_ label: Text, icon: String? = nil, tint: Color? = nil) {
        self.label = label
        self.icon = icon
        self.tint = tint
    }

    public var body: some View {
        HStack(spacing: CenitSpacing.line) {
            if let icon { Image(systemName: icon).cenitIcon(.chevron) }
            label.cenitFont(.meta, weight: tint == nil ? .regular : .semibold)
        }
        .foregroundStyle(tint ?? CenitColor.label)
        .lineLimit(1)
        .minimumScaleFactor(CenitShrink.standard)
        .padding(.horizontal, CenitSpacing.item)
        .padding(.vertical, CenitSpacing.line)
        .background { Capsule().fill(tint.map { AnyShapeStyle($0.opacity(Self.fill)) } ?? AnyShapeStyle(CenitFill())) }
    }
}

// MARK: - Ficha

/// Una ficha del bento (Cómo vas): una tarjeta chica que se toca entera para abrir su hoja, con relleno de 12 en lugar de 16
/// (su espacio es la mitad de una tarjeta) y sin › propio: la cabecera (`CenitCardHeader(size.tile)`) lo pone si hace falta.
/// Antes vivía a mano en Hoy.
public struct CenitTile<Content: View>: View {
    private let label: Text
    private let hint: Text
    private let action: () -> Void
    private let content: Content

    public init(_ label: Text, hint: Text, action: @escaping () -> Void, @ViewBuilder content: () -> Content) {
        self.label = label
        self.hint = hint
        self.action = action
        self.content = content()
    }

    public var body: some View {
        let shape = RoundedRectangle(cornerRadius: CenitRadius.card, style: .continuous)
        Button(action: action) {
            content
                .padding(CenitSpacing.group)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                .cenitRaisedCard()
                .foregroundStyle(CenitColor.label)
                .contentShape(shape)
        }
        .buttonStyle(.cenitPress)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(label)
        .accessibilityHint(hint)
    }
}

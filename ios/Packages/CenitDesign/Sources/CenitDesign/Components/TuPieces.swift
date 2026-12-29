import SwiftUI

// Las piezas de Tú v2, Metas de la semana, Gimnasios y discos y Ajustes.

// MARK: - Fila con flecha

/// Una fila que lleva a otro lado: título (y una línea de apoyo), el valor en gris y la flecha. Sin caja: así son las
/// filas de Tú y de Ajustes. "Borrar todos mis datos" va en rojo. Con letra de accesibilidad, el valor baja a otra línea.
public struct DisclosureRow: View {
    public enum Role: Sendable { case normal, destructive }

    private let title: Text
    private let subtitle: Text?
    private let value: Text?
    private let role: Role
    private let action: () -> Void

    public init(_ title: Text, subtitle: Text? = nil, value: Text? = nil, role: Role = .normal, action: @escaping () -> Void) {
        self.title = title
        self.subtitle = subtitle
        self.value = value
        self.role = role
        self.action = action
    }

    public var body: some View {
        Button(action: action) {
            DisclosureRowLabel(title, subtitle: subtitle, value: value, role: role)
        }
        .buttonStyle(.cenitPress)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
    }
}

/// Lo que se ve de una `DisclosureRow`, para usarlo dentro de otro control (`NavigationLink`, `ShareLink`).
public struct DisclosureRowLabel: View {
    /// Alto de la fila del diseño: 14 arriba y abajo.
    private static var verticalPadding: CGFloat { 14 }

    private let title: Text
    private let subtitle: Text?
    private let value: Text?
    private let role: DisclosureRow.Role
    @Environment(\.dynamicTypeSize) private var typeSize

    public init(_ title: Text, subtitle: Text? = nil, value: Text? = nil, role: DisclosureRow.Role = .normal) {
        self.title = title
        self.subtitle = subtitle
        self.value = value
        self.role = role
    }

    public var body: some View {
        HStack(spacing: CenitSpacing.s) {
            if typeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: CenitSpacing.xxxs) {
                    titleBlock
                    valueText.multilineTextAlignment(.leading)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            } else {
                titleBlock
                Spacer(minLength: CenitSpacing.xs)
                valueText.multilineTextAlignment(.trailing)
            }
            Image(systemName: "chevron.right")
                .cenitFont(.meta, weight: .semibold)
                .foregroundStyle(CenitColor.tertiaryLabel)
                .accessibilityHidden(true)
        }
        .padding(.vertical, Self.verticalPadding)
        .contentShape(Rectangle())
    }

    private var titleBlock: some View {
        VStack(alignment: .leading, spacing: CenitSpacing.xxxs) {
            title.cenitFont(.bodyText)
                .foregroundStyle(role == .destructive ? CenitColor.destructive : CenitColor.label)
            subtitle?.cenitFont(.meta).foregroundStyle(CenitColor.secondaryLabel)
        }
        .fixedSize(horizontal: false, vertical: true)
    }

    @ViewBuilder
    private var valueText: some View {
        if let value {
            value.cenitFont(.supporting, numeric: true)
                .foregroundStyle(CenitColor.secondaryLabel)
                .lineLimit(typeSize.isAccessibilitySize ? nil : 2)
        }
    }
}

/// Un grupo de filas con su nombre arriba en gris ("Tu entrenamiento", "Durante la sesión").
///
/// Con `raised` (Sistema v4, como la lista de Rutinas y programas) las filas van en una tarjeta con profundidad
/// (`cenitRaisedCard`), separadas por una línea fina, y el nombre queda 12 pt arriba.
public struct RowGroup<Content: View>: View {
    private let title: Text
    private let raised: Bool
    private let icon: String?
    private let content: Content

    /// Con `icon`, el encabezado es el de las secciones de Entrenar: la raya, el ícono en su círculo y el título (ritmo).
    public init(_ title: Text, raised: Bool = false, icon: String? = nil, @ViewBuilder content: () -> Content) {
        self.title = title
        self.raised = raised
        self.icon = icon
        self.content = content()
    }

    public var body: some View {
        if let icon {
            CenitSection(title, icon: icon) { rows }
        } else {
            VStack(alignment: .leading, spacing: raised ? CenitSpacing.xs : 0) {
                title.cenitFont(.meta)
                    .foregroundStyle(CenitColor.secondaryLabel)
                    .padding(.bottom, CenitSpacing.xxxs)
                    .padding(.horizontal, raised ? CenitSpacing.xxs : 0)
                    .accessibilityAddTraits(.isHeader)
                rows
            }
        }
    }

    @ViewBuilder
    private var rows: some View {
        if raised {
            VStack(alignment: .leading, spacing: 0) {
                Group(subviews: content) { rows in
                    ForEach(Array(rows.enumerated()), id: \.offset) { index, row in
                        row
                        if index < rows.count - 1 {
                            CenitSeparator()
                        }
                    }
                }
            }
            .padding(.horizontal, CenitSpacing.m)
            .cenitRaisedCard()
        } else {
            content
        }
    }
}

// MARK: - Perfil

/// La cara del perfil: la foto o las iniciales en un círculo gris de 72.
public struct InitialsAvatar: View {
    /// Diámetro del diseño.
    public static var diameter: CGFloat { 72 }

    private let initials: String
    private let image: Image?

    public init(initials: String, image: Image? = nil) {
        self.initials = initials
        self.image = image
    }

    public var body: some View {
        ZStack {
            Circle().fill(CenitFill())
            if let image {
                image.resizable().scaledToFill()
            } else if initials.isEmpty {
                // Sin nombre, un avatar neutro (no unas iniciales inventadas).
                Image(systemName: "person.fill")
                    .cenitIcon(.hero)
                    .foregroundStyle(CenitColor.secondaryLabel)
            } else {
                Text(verbatim: initials)
                    .cenitFont(.displayTitle, weight: .semibold)
                    .foregroundStyle(CenitColor.secondaryLabel)
                    .lineLimit(1)
                    .minimumScaleFactor(CenitShrink.last)
                    .padding(CenitSpacing.xs)
            }
        }
        .frame(width: Self.diameter, height: Self.diameter)
        .cenitClip(Circle())
        .accessibilityHidden(true)
    }

    /// "Tu nombre" → "TN"; "Ana" → "A". Como mucho dos letras.
    public static func initials(of name: String) -> String {
        let words = name.split(whereSeparator: \.isWhitespace).prefix(2)
        return words.compactMap(\.first).map { String($0).uppercased() }.joined()
    }
}

/// Una cifra de Tú: el número grande y lo que es abajo ("214 / sesiones").
public struct StatFigure: View {
    private let value: Text
    private let label: Text

    public init(value: Text, label: Text) {
        self.value = value
        self.label = label
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: CenitSpacing.xxxs) {
            value.cenitFont(.dataNumber)
                .lineLimit(1)
                .minimumScaleFactor(CenitShrink.number)
            label.cenitFont(.meta).foregroundStyle(CenitColor.secondaryLabel)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}

/// Las tres cifras de Tú: en fila; con letra de accesibilidad, una debajo de otra.
public struct StatFigureRow<Content: View>: View {
    private let content: Content
    @Environment(\.dynamicTypeSize) private var typeSize

    public init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    public var body: some View {
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: CenitSpacing.s))
            : AnyLayout(HStackLayout(alignment: .top, spacing: CenitSpacing.xs))
        layout { content }
    }
}

// MARK: - Metas

/// La barra de una meta (Metas de la semana): diez tramos, llenos hasta la meta y grises después, y la raya de tu
/// promedio. Lleno es la meta; la raya es lo que de verdad haces.
public struct GoalSegments: View {
    /// Del diseño: 10 tramos de 8 de alto, 3 entre ellos; la raya de 2 sobresale 4 arriba y abajo.
    public static var defaultSegments: Int { 10 }
    private static var height: CGFloat { 8 }
    private static var gap: CGFloat { 3 }
    private static var markerOverhang: CGFloat { 4 }

    private let filled: Double
    private let marker: Double?
    private let segments: Int

    /// - Parameters:
    ///   - filled: la meta sobre la escala (0 a 1).
    ///   - marker: el promedio sobre la escala (0 a 1); nil si no hay.
    ///   - segments: cuántos tramos; donde se cuenta de uno en uno, uno por cada cosa (5 entrenamientos, 5 llenos).
    public init(filled: Double, marker: Double?, segments: Int = defaultSegments) {
        self.segments = max(1, segments)
        self.filled = filled
        self.marker = marker
    }

    /// Cuántos tramos van llenos.
    public static func filledCount(_ fraction: Double, of segments: Int = defaultSegments) -> Int {
        min(segments, max(0, Int((fraction * Double(segments)).rounded())))
    }

    public var body: some View {
        let count = Self.filledCount(filled, of: segments)
        HStack(spacing: Self.gap) {
            ForEach(0..<segments, id: \.self) { index in
                Capsule().fill(index < count ? CenitColor.label : CenitColor.Chart.track.color)
            }
        }
        .frame(height: Self.height)
        .overlay(alignment: .leading) {
            if let marker {
                GeometryReader { proxy in
                    Capsule()
                        .fill(CenitColor.label)
                        .frame(width: CenitStroke.goal, height: Self.height + Self.markerOverhang * 2)
                        .position(x: proxy.size.width * min(1, max(0, marker)), y: proxy.size.height / 2)
                }
            }
        }
        .accessibilityHidden(true)
    }
}

// MARK: - Discos

/// Los discos del gimnasio a escala (Gimnasios y discos): lleno, los hay; contorno, no. Cada uno se toca.
public struct PlateRack: View {
    public struct Item: Identifiable {
        public var id: Double { weight }
        public var weight: Double
        public var label: String
        public var isOn: Bool
        public var accessibilityLabel: Text

        public init(weight: Double, label: String, isOn: Bool, accessibilityLabel: Text) {
            self.weight = weight
            self.label = label
            self.isOn = isOn
            self.accessibilityLabel = accessibilityLabel
        }
    }

    /// Del diseño: el disco más ligero mide 22 y el de 25 kg mide 56 (22 + 34).
    private static var minimumDiameter: CGFloat { 22 }
    private static var growth: CGFloat { 34 }
    /// El agujero del centro.
    private static var hole: CGFloat { 8 }

    private let items: [Item]
    private let onToggle: (Double) -> Void
    @Environment(\.dynamicTypeSize) private var typeSize

    public init(_ items: [Item], onToggle: @escaping (Double) -> Void) {
        self.items = items
        self.onToggle = onToggle
    }

    /// El diámetro de un disco respecto al más pesado.
    public static func diameter(_ weight: Double, heaviest: Double) -> CGFloat {
        guard heaviest > 0 else { return minimumDiameter }
        return (minimumDiameter + CGFloat(weight / heaviest) * growth).rounded()
    }

    public var body: some View {
        let heaviest = items.map(\.weight).max() ?? 0
        if typeSize.isAccessibilitySize {
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), alignment: .bottom), count: 4), spacing: CenitSpacing.m) {
                ForEach(items) { plate(for: $0, heaviest: heaviest) }
            }
        } else {
            HStack(alignment: .bottom, spacing: 0) {
                ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                    if index > 0 { Spacer(minLength: CenitSpacing.xxs) }
                    plate(for: item, heaviest: heaviest)
                }
            }
        }
    }

    private func plate(for item: Item, heaviest: Double) -> some View {
        let size = Self.diameter(item.weight, heaviest: heaviest)
        return Button { onToggle(item.weight) } label: {
            VStack(spacing: CenitSpacing.xs) {
                ZStack {
                    if item.isOn {
                        Circle().fill(CenitColor.label)
                        Circle().fill(CenitColor.background).frame(width: Self.hole, height: Self.hole)
                    } else {
                        Circle().strokeBorder(CenitColor.tertiaryLabel, lineWidth: CenitStroke.hairline)
                    }
                }
                .frame(width: size, height: size)
                Text(verbatim: item.label)
                    .cenitFont(.chartLabel, numeric: true)
                    .foregroundStyle(item.isOn ? CenitColor.label : CenitColor.secondaryLabel)
                    .lineLimit(1)
                    .fixedSize()
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(item.accessibilityLabel)
        .accessibilityAddTraits(item.isOn ? [.isButton, .isSelected] : .isButton)
    }
}

// MARK: - Vista previa

#Preview("Tú · claro") {
    TuPiecesPreview().cenitScreenBackground()
}

#Preview("Tú · oscuro") {
    TuPiecesPreview().cenitScreenBackground().preferredColorScheme(.dark)
}

struct TuPiecesPreview: View {
    private let plates: [(Double, Bool)] = [(25, true), (20, true), (15, true), (10, true), (5, true), (2.5, true), (1.25, false)]

    var body: some View {
        VStack(alignment: .leading, spacing: CenitSpacing.l) {
            HStack(spacing: CenitSpacing.s) {
                InitialsAvatar(initials: InitialsAvatar.initials(of: "Tu nombre"))
                VStack(alignment: .leading, spacing: CenitSpacing.xxxs) {
                    Text(verbatim: "Tu nombre").cenitFont(.sectionTitle)
                    Text(verbatim: "Desde marzo de 2024").cenitFont(.supporting).foregroundStyle(CenitColor.secondaryLabel)
                }
                .fixedSize(horizontal: false, vertical: true)
            }
            StatFigureRow {
                StatFigure(value: Text(verbatim: "214"), label: Text(verbatim: "sesiones"))
                StatFigure(value: Text(verbatim: "186 h"), label: Text(verbatim: "entrenando"))
                StatFigure(value: Text(verbatim: "9 sem."), label: Text(verbatim: "tu mejor racha"))
            }
            RowGroup(Text(verbatim: "Tu entrenamiento")) {
                DisclosureRow(Text(verbatim: "Metas de la semana"), value: Text(verbatim: "5 · 250 min")) {}
                DisclosureRow(Text(verbatim: "Descanso"), subtitle: Text(verbatim: "Tiempo, pulso o manual"),
                              value: Text(verbatim: "Por pulso · mín. 2:00")) {}
                DisclosureRow(Text(verbatim: "Borrar todos mis datos"), role: .destructive) {}
            }
            VStack(alignment: .leading, spacing: CenitSpacing.s) {
                GoalSegments(filled: 5.0 / 7, marker: 4.2 / 7)
                GoalSegments(filled: 250.0 / 400, marker: 210.0 / 400)
            }
            PlateRack(plates.map { weight, on in
                PlateRack.Item(weight: weight, label: weight.formatted(), isOn: on, accessibilityLabel: Text(verbatim: "\(weight)"))
            }) { _ in }
        }
        .padding(CenitSpacing.screenMargin)
        .foregroundStyle(CenitColor.label)
    }
}

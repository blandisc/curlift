import SwiftUI

// Las filas en tarjeta: Tu programa, Por músculo, Historial, Peso corporal, los récords, las filas de Tú y de Ajustes. Cada
// fila dice su conclusión en la segunda línea y, a la derecha, el dato y ›.
//
// Es la receta de toda lista: `CenitRowGroup` (la tarjeta, con un nombre opcional arriba) y adentro `CenitListRow` (con
// destino, con interruptor o solo informativa). `RowGroup` y `DisclosureRow` (Tú) quedan por compatibilidad.

/// La media línea que separa filas y bloques: una sola pieza en toda la app. VoiceOver no la lee.
public struct CenitSeparator: View {
    public init() {}

    public var body: some View {
        Rectangle().fill(CenitColor.separator).frame(height: CenitStroke.separator).accessibilityHidden(true)
    }
}

/// Un nombre y, a su derecha, su control o su dato (− y +, una fecha, "34 kg · 10 reps"). Con letra de accesibilidad van
/// uno debajo del otro: lado a lado, el nombre se quedaba en una columna de dos o tres letras.
public struct CenitAdaptiveRow<Content: View>: View {
    private let alignment: VerticalAlignment
    private let spacing: CGFloat
    private let stackedSpacing: CGFloat
    private let content: Content

    @Environment(\.dynamicTypeSize) private var typeSize

    /// - Parameters:
    ///   - alignment: cómo se alinean lado a lado.
    ///   - spacing: la separación lado a lado.
    ///   - stackedSpacing: la separación cuando van uno debajo del otro.
    public init(alignment: VerticalAlignment = .center, spacing: CGFloat = CenitSpacing.group,
                stackedSpacing: CGFloat = CenitSpacing.inline, @ViewBuilder content: () -> Content) {
        self.alignment = alignment
        self.spacing = spacing
        self.stackedSpacing = stackedSpacing
        self.content = content()
    }

    public var body: some View {
        let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: stackedSpacing))
            : AnyLayout(HStackLayout(alignment: alignment, spacing: spacing))
        layout { content }
    }
}

/// Una tarjeta con filas separadas por media línea (con la sangría del texto). Cada vista de `content` es una fila.
/// Con `title`, el nombre del grupo va arriba en gris (`.meta`), como "Tu entrenamiento" en Tú.
public struct CenitRowGroup<Content: View>: View {
    private let title: Text?
    private let content: Content

    public init(_ title: Text? = nil, @ViewBuilder content: () -> Content) {
        self.title = title
        self.content = content()
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: CenitSpacing.item) {
            if let title {
                title.cenitText(.meta)
                    .padding(.horizontal, CenitSpacing.inline)
                    .accessibilityAddTraits(.isHeader)
            }
            VStack(spacing: 0) {
                Group(subviews: content) { rows in
                    ForEach(rows.indices, id: \.self) { index in
                        rows[index]
                        if index < rows.count - 1 {
                            CenitSeparator()
                                .padding(.leading, CenitSpacing.rowInset)
                        }
                    }
                }
            }
            .frame(maxWidth: .infinity)
            .clipShape(RoundedRectangle(cornerRadius: CenitRadius.card, style: .continuous))
            .cenitRaisedCard()
        }
    }
}

/// Una fila de lista: un punto o un ícono opcional, el título (17), su conclusión (13 gris), a la derecha el dato con una
/// línea opcional debajo y, según la forma, › (abre algo), un interruptor o nada. Alto mínimo 60
/// (`CenitButtonHeight.row`), relleno de 12 arriba y abajo (`rowPadding`) y 16 a los lados (`rowInset`).
///
/// ```swift
/// CenitListRow(Text("Historial"), detail: Text("Última: Tirón A, ayer"), value: Text("214")) { open() }
/// CenitListRow(Text("Sonidos"), icon: "speaker.wave.2", isOn: $sounds)
/// CenitListRow(Text("Borrar mis datos"), role: .destructive) { confirm = true }
/// CenitListRow(Text("Versión"), value: Text("1.4"))      // solo dice algo
/// ```
public struct CenitListRow: View {
    public enum Role: Sendable { case normal, destructive }

    private enum Accessory {
        case navigation(() -> Void)
        case toggle(Binding<Bool>)
        case none
    }

    private let title: Text
    private let detail: Text?
    private let value: Text?
    private let valueDetail: Text?
    private let dot: Color?
    private let icon: String?
    private let role: Role
    private let emphasizesValue: Bool
    private let accessory: Accessory

    @Environment(\.dynamicTypeSize) private var typeSize
    /// El color del ícono y de su círculo (Cómo vas: lila). Sin él, el ícono va en la etiqueta sobre gris.
    @Environment(\.cenitRowIconTint) private var iconTint
    @Environment(\.cenitRowTitle) private var titleStyle

    public static var minHeight: CGFloat { CenitButtonHeight.row }
    static let dotSize: CGFloat = 10

    /// Una fila que abre algo (con ›).
    /// - Parameters:
    ///   - dot: el color de la rutina como identidad (nunca como dato).
    ///   - icon: un SF Symbol en su círculo gris de 32, a la izquierda.
    ///   - role: `.destructive` pone el título en rojo ("Borrar todos mis datos").
    ///   - emphasizesValue: el dato en seminegrita y en el color de la etiqueta (un récord); si no, gris.
    public init(_ title: Text, detail: Text? = nil, value: Text? = nil, valueDetail: Text? = nil, dot: Color? = nil,
                icon: String? = nil, role: Role = .normal, emphasizesValue: Bool = false, action: @escaping () -> Void) {
        self.title = title
        self.detail = detail
        self.value = value
        self.valueDetail = valueDetail
        self.dot = dot
        self.icon = icon
        self.role = role
        self.emphasizesValue = emphasizesValue
        self.accessory = .navigation(action)
    }

    /// Una fila con interruptor (`MonoToggleStyle`): toda la fila lo cambia.
    public init(_ title: Text, detail: Text? = nil, icon: String? = nil, isOn: Binding<Bool>) {
        self.title = title
        self.detail = detail
        self.value = nil
        self.valueDetail = nil
        self.dot = nil
        self.icon = icon
        self.role = .normal
        self.emphasizesValue = false
        self.accessory = .toggle(isOn)
    }

    /// Una fila que solo dice algo (sin › ni acción): "Versión 1.4".
    public init(_ title: Text, detail: Text? = nil, value: Text?, icon: String? = nil) {
        self.title = title
        self.detail = detail
        self.value = value
        self.valueDetail = nil
        self.dot = nil
        self.icon = icon
        self.role = .normal
        self.emphasizesValue = false
        self.accessory = .none
    }

    public var body: some View {
        switch accessory {
        case .navigation(let action):
            Button(action: action) { label(chevron: true) }
                .buttonStyle(.cenitPress)
                .accessibilityElement(children: .combine)
                .accessibilityAddTraits(.isButton)
        case .toggle(let isOn):
            Toggle(isOn: isOn) { leadingAndTitle }
                .toggleStyle(.mono)
                .modifier(RowPadding())
        case .none:
            label(chevron: false).accessibilityElement(children: .combine)
        }
    }

    private func label(chevron: Bool) -> some View {
        let stacked = typeSize.isAccessibilitySize
        return HStack(spacing: CenitSpacing.group) {
            CenitAdaptiveRow {
                leadingAndTitle
                if value != nil || valueDetail != nil {
                    VStack(alignment: stacked ? .leading : .trailing, spacing: CenitSpacing.line) {
                        // El dato en la voz de los números (redondeada), como el resto de las cifras.
                        value?.cenitFont(emphasizesValue ? .rowNumber : .supporting, rounded: true)
                            .foregroundStyle(emphasizesValue ? CenitColor.label : CenitColor.secondaryLabel)
                        valueDetail?.cenitFont(.meta, rounded: true).foregroundStyle(CenitColor.secondaryLabel)
                    }
                    .multilineTextAlignment(stacked ? .leading : .trailing)
                }
            }
            if chevron {
                Image(systemName: "chevron.right")
                    .cenitIcon(.chevron)
                    .foregroundStyle(CenitColor.tertiaryLabel)
                    .accessibilityHidden(true)
            }
        }
        .modifier(RowPadding())
        .contentShape(Rectangle())
    }

    private var leadingAndTitle: some View {
        HStack(spacing: CenitSpacing.group) {
            if let dot {
                Circle().fill(dot).frame(width: Self.dotSize, height: Self.dotSize).accessibilityHidden(true)
            }
            if let icon {
                Image(systemName: icon)
                    .cenitIcon(.inRow)
                    .foregroundStyle(role == .destructive ? CenitColor.destructive : iconTint?.icon ?? CenitColor.label)
                    .frame(width: CenitButtonHeight.roundInRow, height: CenitButtonHeight.roundInRow)
                    .background { Circle().fill(iconTint.map { AnyShapeStyle($0.circle) } ?? AnyShapeStyle(CenitFill())) }
                    .accessibilityHidden(true)
            }
            VStack(alignment: .leading, spacing: CenitSpacing.line) {
                title.cenitFont(titleStyle)
                    .foregroundStyle(role == .destructive ? CenitColor.destructive : CenitColor.label)
                detail?.cenitText(.meta)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    /// 12 arriba y abajo, 16 a los lados, 56 de alto mínimo (`cenitListRow`).
    private struct RowPadding: ViewModifier {
        func body(content: Content) -> some View {
            content
                .padding(.horizontal, CenitSpacing.rowInset)
                .cenitListRow()
        }
    }
}

/// Muestra de filas (galería y snapshots): Por músculo, Historial y un récord.
public struct CenitRowGroupSample: View {
    public init() {}

    public var body: some View {
        CenitRowGroup {
            CenitListRow(Text(verbatim: "Por músculo"), detail: Text(verbatim: "A piernas le faltan 4 series esta semana")) {}
            CenitListRow(Text(verbatim: "Historial"), detail: Text(verbatim: "Última: Tirón A, ayer"), value: Text(verbatim: "214")) {}
            CenitListRow(Text(verbatim: "Press banca"), detail: Text(verbatim: "Hoy"), value: Text(verbatim: "100 × 6"),
                         valueDetail: Text(verbatim: "antes 97.5 × 6"), dot: TrainingType.empuje.color, emphasizesValue: true) {}
        }
    }
}

/// Todas las formas de fila (galería y snapshots): con valor, con subtítulo, con ícono, con interruptor, informativa y
/// destructiva, con el nombre del grupo arriba.
public struct CenitListRowFormsSample: View {
    @State private var sounds = true

    public init() {}

    public var body: some View {
        CenitRowGroup(Text(verbatim: "Ajustes")) {
            CenitListRow(Text(verbatim: "Metas de la semana"), value: Text(verbatim: "5 sesiones")) {}
            CenitListRow(Text(verbatim: "Apple Salud"), detail: Text(verbatim: "Peso, pulso y entrenamientos"),
                         icon: "heart.fill") {}
            CenitListRow(Text(verbatim: "Sonidos del descanso"), detail: Text(verbatim: "Al terminar cada descanso"),
                         icon: "speaker.wave.2.fill", isOn: $sounds)
            CenitListRow(Text(verbatim: "Versión"), value: Text(verbatim: "1.4"))
            CenitListRow(Text(verbatim: "Borrar todos mis datos"), icon: "trash", role: .destructive) {}
        }
    }
}

#Preview("Filas en tarjeta") {
    VStack(spacing: CenitSpacing.block) {
        CenitRowGroupSample()
        CenitListRowFormsSample()
    }
    .padding(CenitSpacing.screenMargin)
    .cenitTabPage()
}

/// El color de los íconos de las filas de adentro (`cenitRowIconTint`).
public struct RowIconTint: Sendable {
    public var icon: Color
    public var circle: Color

    public init(icon: Color, circle: Color) {
        self.icon = icon
        self.circle = circle
    }

    /// Un color de tema (`CenitColor.Topic`): el ícono en su color y el círculo tenue.
    public init(topic: DynamicHex) {
        self.init(icon: Color(dynamic: topic), circle: Color(dynamic: CenitColor.Topic.circle(topic)))
    }

    public static let records = RowIconTint(topic: CenitColor.Topic.records)
    public static let muscles = RowIconTint(topic: CenitColor.Topic.muscles)
    public static let weekly = RowIconTint(topic: CenitColor.Topic.weekly)
    public static let history = RowIconTint(topic: CenitColor.Topic.history)
    public static let body = RowIconTint(topic: CenitColor.Topic.body)
    public static let program = RowIconTint(topic: CenitColor.Topic.program)
}

extension EnvironmentValues {
    @Entry public var cenitRowIconTint: RowIconTint?
    /// El rol del título de las filas (`cenitRowTitle`): normal por omisión; en un grupo donde unas filas se despliegan y
    /// otras empujan (Cómo vas), todas en `.rowTitle` para que pesen igual.
    @Entry public var cenitRowTitle: CenitTextStyle = .bodyText
}

extension View {
    /// Los íconos de las filas de adentro en un color (Cómo vas: lila, como sus secciones).
    public func cenitRowIconTint(_ tint: RowIconTint?) -> some View {
        environment(\.cenitRowIconTint, tint)
    }

    /// El rol del título de las filas de adentro.
    public func cenitRowTitle(_ style: CenitTextStyle) -> some View {
        environment(\.cenitRowTitle, style)
    }
}


extension View {
    /// Una fila de lista con el ritmo de la app: 12 arriba y abajo y nunca menos de 56 de alto. Si el texto crece, la fila
    /// crece.
    public func cenitListRow() -> some View {
        padding(.vertical, CenitSpacing.rowPadding)
            .frame(minHeight: CenitButtonHeight.row, alignment: .leading)
    }
}

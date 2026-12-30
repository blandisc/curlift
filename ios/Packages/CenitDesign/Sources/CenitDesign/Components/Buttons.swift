import SwiftUI

/// Tamaños de botón cápsula.
public enum CapsuleButtonSize: String, CaseIterable, Sendable {
    /// 60: principal de la sesión.
    case session
    /// 52: principal.
    case primary
    /// 44: compacto.
    case compact
    /// 36: filtro y métrica.
    case filter

    public var height: CGFloat {
        switch self {
        case .session: CenitButtonHeight.session
        case .primary: CenitButtonHeight.primary
        case .compact: CenitButtonHeight.compact
        case .filter: CenitButtonHeight.filter
        }
    }

    var textStyle: CenitTextStyle { self == .session || self == .primary ? .headline : .subheadline }

    /// Relleno lateral: casi la mitad del alto. Son medidas con nombre del botón: 28 y 20 no son espacios de pantalla.
    var horizontalPadding: CGFloat {
        switch self {
        case .session: 28
        case .primary: CenitSpacing.l
        case .compact: 20
        case .filter: CenitSpacing.m
        }
    }
}

/// Estilos de botón cápsula. Nunca de color: negro (o blanco en oscuro) para lo principal,
/// gris del sistema para lo demás y rojo solo para quitar o descartar.
public enum CapsuleButtonRole: String, CaseIterable, Sendable {
    /// Negro en claro, blanco en oscuro.
    case primary
    /// Relleno gris del sistema.
    case secondary
    /// Rojo sobre gris: quitar, borrar, descartar.
    case destructive
    /// Contorno de media línea, sin relleno: atajos dentro de la placa ("−2", "+2", "Igual que la anterior").
    case outline
}

extension View {
    /// Un control de menos de 44 se ve de su tamaño pero se toca en 44 (`CenitButtonHeight.minTapTarget`): el área de toque
    /// crece arriba, abajo y a los lados sin mover nada alrededor. Va dentro de la etiqueta del botón.
    public func cenitTouchTarget(_ size: CGFloat) -> some View {
        let inset = CenitButtonHeight.touchInset(size)
        return padding(inset).contentShape(Rectangle()).padding(-inset)
    }

    /// Un botón de solo texto ("Editar", "Cambiar días") se ve como texto y se toca en 44 de alto: crece arriba y abajo lo
    /// que le falta a su renglón, sin mover lo de alrededor.
    public func cenitTouchTarget(text style: CenitTextStyle) -> some View {
        cenitTouchTarget(height: style.lineHeight)
    }

    /// Como `cenitTouchTarget(_:)`, pero solo arriba y abajo: para piezas que van pegadas a los lados (los segmentos de
    /// `SegmentedCapsule`), donde crecer de lado encimaría el toque con el vecino.
    public func cenitTouchTarget(height: CGFloat) -> some View {
        let inset = CenitButtonHeight.touchInset(height)
        return padding(.vertical, inset).contentShape(Rectangle()).padding(.vertical, -inset)
    }
}

/// `ButtonStyle` cápsula: `Button("Empezar") {}.buttonStyle(.cenitCapsule(.primary, size: .primary))`.
public struct CapsuleButtonStyle: ButtonStyle {
    public var role: CapsuleButtonRole
    public var size: CapsuleButtonSize
    public var fullWidth: Bool
    /// Puede usar dos renglones en vez de cortarse con «…» ("Aplicar el cambio").
    public var wraps: Bool

    @Environment(\.isEnabled) private var isEnabled

    public init(_ role: CapsuleButtonRole = .primary, size: CapsuleButtonSize = .primary, fullWidth: Bool = false,
                wraps: Bool = false) {
        self.role = role
        self.size = size
        self.fullWidth = fullWidth
        self.wraps = wraps
    }

    /// Lo que se agranda arriba y abajo el área de toque de un botón más bajo que 44.
    static func touchInset(_ height: CGFloat) -> CGFloat { CenitButtonHeight.touchInset(height) }

    public func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .modifier(CapsuleLook(role: role, size: size, fullWidth: fullWidth, isOff: !isEnabled && role == .primary, wraps: wraps))
            // Se hunde al 97 % (antes solo se aclaraba al 70 %).
            .cenitPressed(configuration.isPressed)
            // El principal apagado se queda gris con su texto legible: al bajarle la opacidad era gris sobre gris y ahí va
            // justo lo que falta hacer («Elige al menos uno»).
            .opacity(isEnabled || role == .primary ? 1 : CenitAlpha.disabled)
    }
}

extension View {
    /// El aspecto del botón cápsula sin ser botón: para la etiqueta dentro de algo que ya se toca entero (el "Anota tu
    /// peso" de la ficha Cuerpo), donde un botón adentro de otro no sirve. Lo demás usa `CapsuleButton`.
    public func cenitCapsuleLook(_ role: CapsuleButtonRole = .primary, size: CapsuleButtonSize = .primary,
                                 fullWidth: Bool = false) -> some View {
        modifier(CapsuleLook(role: role, size: size, fullWidth: fullWidth))
    }
}

private struct CapsuleLook: ViewModifier {
    let role: CapsuleButtonRole
    let size: CapsuleButtonSize
    let fullWidth: Bool
    var isOff = false
    var wraps = false

    func body(content: Content) -> some View {
        content
            .cenitFont(size.textStyle, weight: .semibold, numeric: true)
            .lineLimit(wraps ? 2 : 1)
            .fixedSize(horizontal: false, vertical: wraps)
            .minimumScaleFactor(CenitShrink.standard)
            .multilineTextAlignment(.center)
            .foregroundStyle(foreground)
            .padding(.horizontal, size.horizontalPadding)
            .padding(.vertical, wraps && size == .primary ? CenitSpacing.xxs : 0)
            .frame(maxWidth: fullWidth ? .infinity : nil)
            .frame(minHeight: size.height)
            .background(background, in: Capsule())
            .overlay { if role == .outline { Capsule().strokeBorder(CenitColor.separator, lineWidth: 1) } }
            // Un botón de menos de 44 se ve de su tamaño, pero se toca en 44 (cada pantalla lo parchaba).
            .padding(.vertical, CapsuleButtonStyle.touchInset(size.height))
            .contentShape(Rectangle())
            .padding(.vertical, -CapsuleButtonStyle.touchInset(size.height))
    }

    private var foreground: Color {
        switch role {
        case .primary: isOff ? CenitColor.secondaryLabel : CenitColor.onPrimaryAction
        case .secondary, .outline: CenitColor.label
        case .destructive: CenitColor.destructive
        }
    }

    private var background: AnyShapeStyle {
        switch role {
        case .primary: isOff ? AnyShapeStyle(CenitFill()) : AnyShapeStyle(CenitColor.primaryAction)
        case .secondary, .destructive: AnyShapeStyle(CenitFill())
        case .outline: AnyShapeStyle(Color.clear)
        }
    }
}

extension ButtonStyle where Self == CapsuleButtonStyle {
    /// Botón cápsula del sistema.
    public static func cenitCapsule(_ role: CapsuleButtonRole = .primary, size: CapsuleButtonSize = .primary,
                                    fullWidth: Bool = false, wraps: Bool = false) -> CapsuleButtonStyle {
        CapsuleButtonStyle(role, size: size, fullWidth: fullWidth, wraps: wraps)
    }
}

/// Botón cápsula listo para usar.
public struct CapsuleButton<Label: View>: View {
    private let role: CapsuleButtonRole
    private let size: CapsuleButtonSize
    private let fullWidth: Bool
    private let wraps: Bool
    private let action: () -> Void
    private let label: Label

    public init(_ role: CapsuleButtonRole = .primary, size: CapsuleButtonSize = .primary, fullWidth: Bool = false,
                wraps: Bool = false, action: @escaping () -> Void, @ViewBuilder label: () -> Label) {
        self.role = role
        self.size = size
        self.fullWidth = fullWidth
        self.wraps = wraps
        self.action = action
        self.label = label()
    }

    public var body: some View {
        Button(action: action) { label }
            .buttonStyle(.cenitCapsule(role, size: size, fullWidth: fullWidth, wraps: wraps))
    }
}

extension CapsuleButton where Label == Text {
    public init(_ title: LocalizedStringKey, role: CapsuleButtonRole = .primary, size: CapsuleButtonSize = .primary,
                fullWidth: Bool = false, action: @escaping () -> Void) {
        self.init(role, size: size, fullWidth: fullWidth, action: action) { Text(title) }
    }

    public init(verbatim title: String, role: CapsuleButtonRole = .primary, size: CapsuleButtonSize = .primary,
                fullWidth: Bool = false, action: @escaping () -> Void) {
        self.init(role, size: size, fullWidth: fullWidth, action: action) { Text(verbatim: title) }
    }
}

// MARK: - Redondo con icono

public enum RoundIconButtonSize: String, CaseIterable, Sendable {
    /// 40: redondo con icono.
    case regular
    /// 32: dentro de una fila.
    case inRow
    /// 52: junto al principal (el "···" al lado de "Hecha").
    case large

    public var diameter: CGFloat {
        switch self {
        case .regular: CenitButtonHeight.round
        case .inRow: CenitButtonHeight.roundInRow
        case .large: CenitButtonHeight.primary
        }
    }

    var iconStyle: CenitTextStyle { self == .inRow ? .subheadline : .headline }
}

/// `ButtonStyle` redondo con icono, relleno gris del sistema.
public struct RoundIconButtonStyle: ButtonStyle {
    var sheetClose = false
    public var size: RoundIconButtonSize
    public var role: CapsuleButtonRole

    @Environment(\.isEnabled) private var isEnabled

    public init(size: RoundIconButtonSize = .regular, role: CapsuleButtonRole = .secondary) {
        self.size = size
        self.role = role
    }

    public func makeBody(configuration: Configuration) -> some View {
        let inset = sheetClose ? CenitButtonHeight.selectorInset(size.diameter) : CenitButtonHeight.touchInset(size.diameter)
        configuration.label
            .labelStyle(.iconOnly)
            .cenitFont(size.iconStyle, weight: .semibold)
            .imageScale(.medium)
            .dynamicTypeSize(...DynamicTypeSize.xxLarge) // el círculo no crece: más grande, el ícono se salía
            .foregroundStyle(role == .primary ? CenitColor.onPrimaryAction : role == .destructive ? CenitColor.destructive : CenitColor.label)
            .frame(width: size.diameter, height: size.diameter)
            .background(role == .primary ? AnyShapeStyle(CenitColor.primaryAction) : AnyShapeStyle(CenitFill()), in: Circle())
            // Se ve de 40 o 32, pero se toca en 44 × 44 sin mover nada alrededor (cerrar, pausar la sesión, las opciones de
            // un ejercicio). Lo trae el botón, no la pantalla.
            .padding(inset).contentShape(Rectangle()).padding(-inset)
            .cenitPressed(configuration.isPressed)
            .opacity(isEnabled ? 1 : CenitAlpha.disabled)
    }
}

extension ButtonStyle where Self == RoundIconButtonStyle {
    public static func cenitRound(_ size: RoundIconButtonSize = .regular, role: CapsuleButtonRole = .secondary) -> RoundIconButtonStyle {
        RoundIconButtonStyle(size: size, role: role)
    }
}

/// Botón redondo con icono (SF Symbol). El título se usa para VoiceOver.
public struct RoundIconButton: View {
    private let title: Text
    private let systemImage: String
    private let size: RoundIconButtonSize
    private let role: CapsuleButtonRole
    private let action: () -> Void

    public init(_ title: Text, systemImage: String, size: RoundIconButtonSize = .regular,
                role: CapsuleButtonRole = .secondary, action: @escaping () -> Void) {
        self.title = title
        self.systemImage = systemImage
        self.size = size
        self.role = role
        self.action = action
    }

    public var body: some View {
        var style = RoundIconButtonStyle(size: size, role: role)
        style.sheetClose = systemImage == CenitSymbol.close
        return Button(action: action) {
            Label { title } icon: { Image(systemName: systemImage) }
        }
        .buttonStyle(style)
    }
}

#Preview("Botones · claro") {
    ButtonsPreview().padding().cenitScreenBackground()
}

#Preview("Botones · oscuro") {
    ButtonsPreview().padding().cenitScreenBackground().preferredColorScheme(.dark)
}

private struct ButtonsPreview: View {
    var body: some View {
        VStack(alignment: .leading, spacing: CenitSpacing.s) {
            CapsuleButton(verbatim: "Hecha · 34 × 10", size: .session) {}
            CapsuleButton(verbatim: "Empezar") {}
            CapsuleButton(verbatim: "Ver rutina", role: .secondary, size: .compact) {}
            CapsuleButton(verbatim: "Minutos", role: .secondary, size: .filter) {}
            CapsuleButton(verbatim: "Borrar", role: .destructive, size: .compact) {}
            HStack {
                RoundIconButton(Text(verbatim: "Agregar"), systemImage: "plus") {}
                RoundIconButton(Text(verbatim: "Más"), systemImage: "ellipsis", size: .inRow) {}
            }
        }
    }
}

extension View {
    /// Recorta a la misma figura lo que se ve y lo que se toca. Una foto estirada para llenar (`scaledToFill`) se sale de su
    /// caja: `clipShape`/`clipped` solo esconden lo que sobra, y lo invisible seguía recibiendo toques (en el Pro Max, la
    /// foto de la portada tapaba la fecha que abre la semana). Toda foto que llena usa esto.
    nonisolated public func cenitClip<S: Shape>(_ shape: S) -> some View { clipShape(shape).contentShape(shape) }

    /// `cenitClip` con un rectángulo (lo que antes era `.clipped()`).
    nonisolated public func cenitClipped() -> some View { cenitClip(Rectangle()) }
}

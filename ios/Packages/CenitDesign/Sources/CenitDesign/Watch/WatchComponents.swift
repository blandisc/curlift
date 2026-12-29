import SwiftUI

// Las piezas del reloj. Antes había seis maneras de dibujar un botón (cuatro estilos y dos a mano) con unas 14 apariencias,
// ocho formas de poner un título junto a la hora y dos filas de lista. Ahora:
//
// WatchButtonStyle todo botón en cápsula o círculo, con su papel: principal, secundario o con tinte WatchTileStyle todo lo
// que se toca y no es cápsula: las teclas de Controles, la duda, las filas, «Corregir» WatchLinkStyle todo enlace sin
// cápsula: un solo tamaño, gris; rojo solo si deshace (`destructive`) WatchPrimaryButton la receta del botón principal: la
// marca del doble toque, su plan B, el gesto y el respiro WatchClockHeader el título junto a la hora del sistema, o debajo
// de ella WatchActionBar la franja de abajo: botones y enlace, fijos y dentro del cristal WatchListRow una fila de lista ·
// WatchTag · WatchPulse · WatchHairline · WatchWaitingDots

// MARK: - Hundirse al tocar

extension View {
    /// Todo lo que se toca en el reloj se hunde igual.
    func watchPressed(_ pressed: Bool) -> some View {
        scaleEffect(pressed ? WatchMetrics.pressedScale : 1)
            .opacity(pressed ? WatchMetrics.pressedOpacity : 1)
            .animation(CenitMotion.press, value: pressed)
    }
}

extension EnvironmentValues {
    /// Dentro de un botón (la prueba del riel no cuenta su letra como un texto que se encima con los botones).
    @Entry var watchInButton = false
}

// MARK: - Botones

/// El papel de un botón del reloj (lisos).
public enum WatchButtonRole: Equatable, Sendable {
    /// En el color del tipo, con letra casi negra: lo que toca hacer.
    case primary
    /// Gris liso.
    case secondary
    /// El color suave al 22 % con la palabra en el color entero: «Terminar» (rojo), «Pausar» (el tipo).
    case tinted(Color)
}

/// La forma: cápsula (de ancho completo o repartida) o círculo («−30» · «+30» del trío).
public enum WatchButtonShape: Sendable {
    case capsule, circle
}

/// Todo botón del reloj en cápsula o círculo (lote 3: «Terminar» ya no tiene su propio estilo).
public struct WatchButtonStyle: ButtonStyle {
    public var role: WatchButtonRole
    public var shape: WatchButtonShape
    /// El alto. Nil: el de los botones, con la letra del reloj.
    public var height: CGFloat?
    /// La letra. Nil: la de la lectura de ese reloj (16 · 17 · 18), con Dynamic Type (todos los botones igual).
    public var size: CGFloat?
    /// Con la muñeca abajo: solo el contorno.
    public var reduced: Bool
    /// Lo más que se encoge la palabra. Nil: hasta 15 pt.
    public var minimumScale: CGFloat?
    /// La palabra se revisa con `watchUncut` (también `Button("texto")`). La apaga quien ya revisa su etiqueta
    /// (`WatchPrimaryButton`, que tiene su plan B).
    public var checksFit: Bool
    /// Los de los lados del trío, con el número delgado y en gris.
    public var isTrioSide = false

    public init(_ role: WatchButtonRole = .secondary, shape: WatchButtonShape = .capsule, height: CGFloat? = nil,
                size: CGFloat? = nil, reduced: Bool = false, minimumScale: CGFloat? = nil, checksFit: Bool = true) {
        self.role = role
        self.shape = shape
        self.height = height
        self.size = size
        self.reduced = reduced
        self.minimumScale = minimumScale
        self.checksFit = checksFit
    }

    /// «−30» y «+30», a los lados del trío del descanso.
    static func trioSide(height: CGFloat, reduced: Bool) -> WatchButtonStyle {
        var style = WatchButtonStyle(.secondary, shape: .circle, height: height, reduced: reduced)
        style.isTrioSide = true
        return style
    }

    public func makeBody(configuration: Configuration) -> some View {
        WatchButtonBody(configuration: configuration, style: self)
    }
}

private struct WatchButtonBody: View {
    let configuration: ButtonStyleConfiguration
    let style: WatchButtonStyle
    @Environment(\.watchScreenSize) private var screenSize
    @Environment(\.trainingType) private var type
    @ScaledMetric(relativeTo: .headline) private var readingScale: CGFloat = 100
    @ScaledMetric(relativeTo: .headline) private var buttonHeight = WatchMetrics.buttonHeight

    private var fill: Color {
        if style.reduced { return .clear }
        switch style.role {
        case .primary: return type.plateColor
        case .secondary: return Color(watch: WatchMetrics.buttonFill)
        case .tinted(let color): return color.opacity(WatchMetrics.tintFill)
        }
    }

    private var label: Color {
        if style.reduced { return Color(watch: WatchMetrics.secondary) }
        switch style.role {
        case .primary: return Color(watch: WatchMetrics.primaryButtonLabel)
        case .secondary: return Color(watch: style.isTrioSide ? WatchMetrics.readingColor : WatchMetrics.label)
        case .tinted(let color): return color
        }
    }

    /// El aire a los lados de la palabra: en un círculo, al centro; en el trío (el único con alto propio), el suyo.
    private var air: CGFloat {
        if style.shape == .circle { return WatchMetrics.circleAir }
        return style.height == nil ? WatchMetrics.pillAir(for: screenSize) : WatchMetrics.trioAir(for: screenSize)
    }

    var body: some View {
        let base = style.isTrioSide ? WatchMetrics.trioNumber(for: screenSize) : WatchMetrics.reading(for: screenSize)
        let size = style.size ?? base * readingScale / 100
        let scale = style.minimumScale ?? WatchMetrics.minimumScale(for: size)
        return Group {
            if style.checksFit {
                configuration.label.watchUncut("Un botón", minimumScale: scale)
            } else {
                configuration.label.lineLimit(1).minimumScaleFactor(scale)
            }
        }
        .font(style.isTrioSide ? .watchTrio(size) : .watchReading(size))
        .padding(.horizontal, air)
        .foregroundStyle(label)
        .frame(maxWidth: .infinity)
        .frame(height: style.height ?? buttonHeight)
        .background {
            Capsule().fill(fill)
                .overlay {
                    if style.reduced {
                        Capsule().strokeBorder(Color(watch: WatchMetrics.reducedButtonStroke), lineWidth: CenitStroke.outline)
                    }
                }
        }
        .watchPressed(configuration.isPressed)
        .contentShape(Capsule())
        .watchTouch(visible: style.height)
        .environment(\.watchInButton, true)
        .watchNeverTall("Un botón")
    }
}

extension View {
    /// Lo que se ve más bajo que 44 se toca en 44, sin mover nada: el toque crece arriba y abajo. Nil: ya mide 44.
    @ViewBuilder func watchTouch(visible height: CGFloat?) -> some View {
        let air = height.map(WatchMetrics.touchAir) ?? 0
        if air > 0 {
            padding(.vertical, air).contentShape(Rectangle()).padding(.vertical, -air)
        } else {
            self
        }
    }
}

/// Todo lo que se toca y no es cápsula (lote 3): las teclas de Controles, las opciones de la duda, las filas de una lista y
/// los campos de «Corregir». Crece si su contenido lo pide; nunca lo corta.
public struct WatchTileStyle: ButtonStyle {
    /// Nil: el gris liso de los botones. `.clear`: sin fondo (una fila que no es la de ahora).
    public var fill: Color?
    public var label: Color
    public var minHeight: CGFloat
    public var radius: CGFloat
    public var reduced: Bool

    public init(fill: Color? = nil, label: Color = Color(watch: WatchMetrics.label), minHeight: CGFloat = WatchMetrics.buttonHeight,
                radius: CGFloat = WatchMetrics.tileRadius, reduced: Bool = false) {
        self.fill = fill
        self.label = label
        self.minHeight = minHeight
        self.radius = radius
        self.reduced = reduced
    }

    public func makeBody(configuration: Configuration) -> some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        return configuration.label
            .foregroundStyle(reduced ? Color(watch: WatchMetrics.secondary) : label)
            .frame(maxWidth: .infinity)
            .frame(minHeight: minHeight)
            .background {
                shape.fill(reduced ? .clear : fill ?? Color(watch: WatchMetrics.buttonFill))
                    .overlay {
                        if reduced {
                            shape.strokeBorder(Color(watch: WatchMetrics.reducedButtonStroke), lineWidth: CenitStroke.outline)
                        }
                    }
            }
            .watchPressed(configuration.isPressed)
            .contentShape(shape)
            .environment(\.watchInButton, true)
    }
}

/// Todo enlace del reloj, sin cápsula (lote 3): un solo tamaño (la nota de ese reloj, un paso abajo de los botones: se lee
/// como enlace y no compite con ellos) y gris; en rojo solo lo que deshace (`destructive`: «Descartar», «No guardar», «No
/// fue una serie», «Terminar»). Se ve de 28 y se toca en 44.
public struct WatchLinkStyle: ButtonStyle {
    public var destructive: Bool

    public init(destructive: Bool = false) { self.destructive = destructive }

    /// El color del enlace.
    public var color: HexColor { destructive ? WatchMetrics.destructive : WatchMetrics.secondary }

    public func makeBody(configuration: Configuration) -> some View {
        WatchLinkBody(configuration: configuration, color: color)
    }
}

private struct WatchLinkBody: View {
    let configuration: ButtonStyleConfiguration
    let color: HexColor
    @Environment(\.watchScreenSize) private var screenSize
    @ScaledMetric(relativeTo: .headline) private var readingScale: CGFloat = 100

    var body: some View {
        let size = WatchMetrics.note(for: screenSize) * readingScale / 100
        configuration.label
            .watchUncut("Un enlace", minimumScale: WatchMetrics.minimumScale(for: size))
            .font(.watchReading(size))
            .foregroundStyle(Color(watch: color))
            .frame(maxWidth: .infinity, minHeight: WatchMetrics.linkHeight)
            // Se ve de 28, pero se toca en 44.
            .padding(.top, WatchMetrics.linkTouchAbove)
            .padding(.bottom, WatchMetrics.linkTouchBelow)
            .contentShape(Rectangle())
            .padding(.top, -WatchMetrics.linkTouchAbove)
            .padding(.bottom, -WatchMetrics.linkTouchBelow)
            .watchPressed(configuration.isPressed)
            .environment(\.watchInButton, true)
    }
}

// MARK: - El botón principal

/// El botón principal del reloj (lote 3: la receta vivía copiada en cuatro pantallas): en el color del tipo, con la marca
/// del doble toque si cabe (si no, se va la marca, no la palabra); responde al doble toque de dedos; con la muñeca abajo,
/// sin marca y solo con su contorno; y recién aparecido no acepta toques en `primaryRespite` (dos toques seguidos no
/// empiezan un entrenamiento ni marcan la serie que sigue). `marked`: «✓ Serie 3» sobre el gris liso, con la palomita en el
/// color del tipo: ya no parece un botón por tocar.
public struct WatchPrimaryButton: View {
    public var title: String
    /// `true`: con la marca; `false`: sin ella; nil: la que quepa.
    public var mark: Bool?
    /// La letra fija de una fila de dos (nil: la de los botones).
    public var size: CGFloat?
    /// El alto (el trío); nil: el de los botones.
    public var height: CGFloat?
    public var shape: WatchButtonShape
    public var reduced: Bool
    public var marked: Bool
    /// Sin color (el descanso, donde nada compite con la cuenta).
    public var quiet: Bool
    public var action: () -> Void

    @Environment(\.watchScreenSize) private var screenSize
    @Environment(\.trainingType) private var type
    @ScaledMetric(relativeTo: .headline) private var readingScale: CGFloat = 100
    @State private var shownAt = Date.distantPast

    public init(_ title: String, mark: Bool? = nil, size: CGFloat? = nil, height: CGFloat? = nil,
                shape: WatchButtonShape = .capsule, reduced: Bool = false, marked: Bool = false, quiet: Bool = false,
                action: @escaping () -> Void) {
        self.title = title
        self.mark = mark
        self.size = size
        self.height = height
        self.shape = shape
        self.reduced = reduced
        self.marked = marked
        self.quiet = quiet
        self.action = action
    }

    private var showsMark: Bool { !reduced && !marked && !quiet }
    private var minScale: CGFloat {
        WatchMetrics.minimumScale(for: size ?? WatchMetrics.reading(for: screenSize) * readingScale / 100)
    }

    public var body: some View {
        Button {
            guard Date.now.timeIntervalSince(shownAt) >= WatchMetrics.primaryRespite else { return }
            action()
        } label: {
            label
        }
        .buttonStyle(WatchButtonStyle(marked || quiet ? .secondary : .primary, shape: shape, height: height, size: size,
                                      reduced: reduced, minimumScale: size == nil ? nil : 1, checksFit: false))
        .animation(CenitMotion.tick, value: marked)
        #if os(watchOS)
        .handGestureShortcut(.primaryAction)
        #endif
        .onAppear { shownAt = .now }
    }

    @ViewBuilder private var label: some View {
        if marked {
            // El texto se queda («✓ Serie 3»); la palomita es un símbolo en el color del tipo.
            let text = title.hasPrefix("✓") ? String(title.dropFirst()).trimmingCharacters(in: .whitespaces) : title
            HStack(spacing: WatchMetrics.gapS) {
                Image(systemName: WatchMetrics.markedSymbol)
                    .foregroundStyle(type.plateColor)
                    .transition(.symbolEffect(.appear))
                Text(verbatim: text).watchUncut(title, minimumScale: minScale)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text(verbatim: title))
        } else if size != nil {
            HStack(spacing: WatchMetrics.doubleTapSpacing) {
                Text(verbatim: title).fixedSize()
                if mark == true, showsMark { WatchDoubleTapMark() }
            }
        } else {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: WatchMetrics.doubleTapSpacing) {
                    // Entera y a su tamaño, o esta forma no cabe y `ViewThatFits` pasa a la de abajo.
                    Text(verbatim: title).fixedSize()
                    if mark != false, showsMark { WatchDoubleTapMark() }
                }
                Text(verbatim: title).watchUncut(title, minimumScale: minScale)
            }
        }
    }
}

// MARK: - El título junto a la hora

/// El título de arriba junto a la hora del sistema (lote 3: había ocho formas): en un renglón al lado de la hora si cabe
/// (las formas de `beside`, en orden); si no, debajo de ella, a todo lo ancho (las de `below`), y en el renglón de la hora
/// lo que se lee aparte (`aside`: «2 de 3» y el pulso). Toda la fila de arriba sigue la curva del cristal (`topInset`). Es
/// el único lugar que conoce el lugar de la hora (`systemClockWidth`).
public struct WatchClockHeader<Beside: View, Below: View, Aside: View>: View {
    /// La orilla izquierda de la página (24 con riel, 16 sin él).
    public var leading: CGFloat
    /// En la galería, la hora (o el pulso) dentro de la pantalla; nil: el reloj de verdad, que la pone el sistema.
    public var corner: AnyView?
    @ViewBuilder public var beside: Beside
    @ViewBuilder public var below: Below
    @ViewBuilder public var aside: Aside

    @Environment(\.watchScreenSize) private var screenSize
    @ScaledMetric(relativeTo: .headline) private var readingScale: CGFloat = 100

    public init(leading: CGFloat, corner: AnyView? = nil, @ViewBuilder beside: () -> Beside,
                @ViewBuilder below: () -> Below, @ViewBuilder aside: () -> Aside) {
        self.leading = leading
        self.corner = corner
        self.beside = beside()
        self.below = below()
        self.aside = aside()
    }

    private var inset: CGFloat { WatchMetrics.topInset(for: screenSize, leading: leading) }

    public var body: some View {
        // Lote 6: la línea base de la fila de arriba es la de la hora del sistema (la fila empieza en el relleno de arriba).
        WatchBaselinePin(baseline: WatchMetrics.systemClockBaseline(for: screenSize) - WatchMetrics.padding.top) {
            forms
        }
    }

    private var forms: some View {
        ViewThatFits(in: .horizontal) {
            ForEach(subviews: beside) { form in
                HStack(alignment: .firstTextBaseline, spacing: WatchMetrics.gapS) {
                    form.padding(.leading, inset)
                    Spacer(minLength: 0)
                    clock
                }
            }
            ForEach(subviews: below) { form in
                VStack(alignment: .leading, spacing: 0) {
                    HStack(alignment: .firstTextBaseline, spacing: WatchMetrics.gapS) {
                        // Lo de aparte va si cabe junto a la hora; si no, no va (nunca se corta). Su ancho no cuenta para
                        // elegir la forma: si no cabe entero, no debe tumbar el título a la letra más chica (lote 5). Cada
                        // forma de lo de aparte se prueba en orden (de la más completa a la más corta).
                        ViewThatFits(in: .horizontal) {
                            ForEach(subviews: aside) { form in form.fixedSize() }
                            Color.clear.frame(width: 0, height: 0)
                        }
                        .padding(.leading, inset)
                        .frame(minWidth: 0, idealWidth: 0, maxWidth: .infinity, alignment: .leading)
                        clock
                        // Aunque lo de aparte no quepa, el renglón tiene su línea base (la de la hora).
                        Text(verbatim: " ").font(.watchReading(WatchMetrics.trainingMinimumText * readingScale / 100))
                            .frame(width: 0).hidden().accessibilityHidden(true)
                    }
                    .frame(minHeight: WatchMetrics.trainingMinimumText * readingScale / 100 * WatchMetrics.textLineHeight)
                    form.padding(.leading, inset)
                }
            }
        }
    }

    @ViewBuilder private var clock: some View {
        if let corner {
            corner
                .font(.watchFigure(WatchMetrics.trainingMinimumText * readingScale / 100))
                .foregroundStyle(Color(watch: WatchMetrics.label))
                .fixedSize()
                .padding(.trailing, WatchMetrics.topInsetTrailing(for: screenSize))
        } else {
            // El lugar de la hora del sistema.
            Color.clear.frame(width: WatchMetrics.systemClockWidth, height: CenitStroke.outline).accessibilityHidden(true)
        }
    }
}

/// Pone la primera línea base de su contenido a `baseline` de su orilla de arriba (y mide lo que eso ocupa).
private struct WatchBaselinePin: Layout {
    var baseline: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        guard let view = subviews.first else { return .zero }
        let d = view.dimensions(in: proposal)
        return CGSize(width: d.width, height: max(d.height + baseline - d[VerticalAlignment.firstTextBaseline], 0))
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        guard let view = subviews.first else { return }
        let d = view.dimensions(in: proposal)
        view.place(at: CGPoint(x: bounds.minX, y: bounds.minY + baseline - d[VerticalAlignment.firstTextBaseline]),
                   proposal: proposal)
    }
}

extension WatchClockHeader where Aside == EmptyView {
    public init(leading: CGFloat, corner: AnyView? = nil, @ViewBuilder beside: () -> Beside, @ViewBuilder below: () -> Below) {
        self.init(leading: leading, corner: corner, beside: beside, below: below, aside: { EmptyView() })
    }
}

/// Un título de texto junto a la hora (o debajo, hasta en dos renglones): el de las páginas fuera de la serie.
public struct WatchClockTitle: View {
    public var text: String
    public var role: WatchTextRole
    public var color: Color
    public var leading: CGFloat
    public var lines: Int

    public init(_ text: String, role: WatchTextRole = .title, color: Color = Color(watch: WatchMetrics.label),
                leading: CGFloat, lines: Int = 2) {
        self.text = text
        self.role = role
        self.color = color
        self.leading = leading
        self.lines = lines
    }

    public var body: some View {
        WatchClockHeader(leading: leading) {
            Text(verbatim: text).watchFont(role).foregroundStyle(color).fixedSize()
        } below: {
            Text(verbatim: text).watchFont(role).foregroundStyle(color)
                .watchUncut(text, lines: lines, minimumScale: WatchMetrics.minimumScale(for: WatchMetrics.title(for: WatchMetrics.screen42)))
                .fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }
}

// MARK: - La franja de abajo

/// La franja de abajo de toda pantalla del reloj (lote 3): los botones y su enlace, fijos abajo y dentro de la curva del
/// cristal (`watchActionsInsideGlass`), de ancho completo a 16 de cada lado (el riel termina arriba de ellos y no los
/// empuja), con su aire arriba y el del enlace (`linkTouchAbove`).
public struct WatchActionBar<Buttons: View, Link: View>: View {
    /// La orilla izquierda de la página (24 con riel, 16 sin él): la franja la compensa para quedar a 16.
    public var leading: CGFloat
    /// El alto de los botones (el trío); nil: el de los botones, con la letra del reloj.
    public var height: CGFloat?
    public var hasLink: Bool
    /// Cuántos enlaces van uno debajo de otro («Seguir entrenando» y «Descartar»), cada uno con su aire.
    public var links: Int
    @ViewBuilder public var buttons: Buttons
    @ViewBuilder public var link: Link

    @ScaledMetric(relativeTo: .headline) private var buttonHeight = WatchMetrics.buttonHeight

    public init(leading: CGFloat, height: CGFloat? = nil, hasLink: Bool, links: Int = 1, @ViewBuilder buttons: () -> Buttons,
                @ViewBuilder link: () -> Link) {
        self.leading = leading
        self.height = height
        self.hasLink = hasLink
        self.links = links
        self.buttons = buttons()
        self.link = link()
    }

    public var body: some View {
        VStack(spacing: 0) {
            buttons
                .watchRailStopsAbove()
                .watchMeasured("botones")
            if hasLink {
                link
                    .watchMeasured("enlace")
                    // El toque del enlace crece `linkTouchAbove` hacia arriba; este aire hace que no se encime con el botón.
                    .padding(.top, WatchMetrics.linkTouchAbove)
            }
        }
        .padding(.leading, WatchMetrics.actionsLeading - leading)
        .padding(.top, WatchMetrics.gapM)
        .watchActionsInsideGlass(height: height ?? buttonHeight, links: hasLink ? links : 0)
    }
}

extension WatchActionBar where Link == EmptyView {
    public init(leading: CGFloat, height: CGFloat? = nil, @ViewBuilder buttons: () -> Buttons) {
        self.init(leading: leading, height: height, hasLink: false, buttons: buttons, link: { EmptyView() })
    }
}

// MARK: - Piezas

/// Una fila de lista del reloj (lote 3): una rutina, «Libre», un ejercicio o la rutina en sesión. Va dentro de un botón con
/// `WatchTileStyle`. El punto de color a la izquierda (o su lugar, para alinear); el nombre en la lectura, una etiqueta
/// («Hoy»), lo de abajo en la nota y, a la derecha, lo que la fila necesite (los puntos de sus series).
public struct WatchListRow<Trailing: View>: View {
    public var title: String
    public var detail: String?
    public var tag: String?
    public var dot: Color?
    public var reservesDot: Bool
    /// Lo hecho, en gris.
    public var dimmed: Bool
    @ViewBuilder public var trailing: Trailing

    @Environment(\.trainingType) private var type

    public init(_ title: String, detail: String? = nil, tag: String? = nil, dot: Color? = nil, reservesDot: Bool = false,
                dimmed: Bool = false, @ViewBuilder trailing: () -> Trailing) {
        self.title = title
        self.detail = detail
        self.tag = tag
        self.dot = dot
        self.reservesDot = reservesDot
        self.dimmed = dimmed
        self.trailing = trailing()
    }

    public var body: some View {
        HStack(spacing: WatchMetrics.gapM) {
            if let dot {
                Circle().fill(dot).frame(width: WatchMetrics.rowDot, height: WatchMetrics.rowDot)
            } else if reservesDot {
                // Las que no llevan punto le guardan su lugar: los nombres quedan alineados.
                Color.clear.frame(width: WatchMetrics.rowDot, height: WatchMetrics.rowDot)
            }
            VStack(alignment: .leading, spacing: WatchMetrics.gapXS) {
                HStack(spacing: WatchMetrics.gapS) {
                    Text(verbatim: title)
                        .watchFont(.reading)
                        .foregroundStyle(Color(watch: dimmed ? WatchMetrics.secondary : WatchMetrics.label))
                        .watchUncut(title, lines: 2, minimumScale: CenitShrink.slight)
                        .fixedSize(horizontal: false, vertical: true)
                    if let tag { WatchTag(tag, color: dot ?? type.plateColor) }
                }
                if let detail {
                    Text(verbatim: detail)
                        .watchFont(.note)
                        .foregroundStyle(Color(watch: WatchMetrics.secondary))
                        .watchUncut(detail, minimumScale: CenitShrink.standard)
                }
            }
            // Todo el ancho de la fila para el texto (con un `Spacer` el de 42 mm le dejaba 89 pt y cortaba «· 50 min»).
            .frame(maxWidth: .infinity, alignment: .leading)
            trailing
        }
        .padding(WatchMetrics.rowPadding)
        .accessibilityElement(children: .combine)
    }
}

extension WatchListRow where Trailing == EmptyView {
    public init(_ title: String, detail: String? = nil, tag: String? = nil, dot: Color? = nil, reservesDot: Bool = false,
                dimmed: Bool = false) {
        self.init(title, detail: detail, tag: tag, dot: dot, reservesDot: reservesDot, dimmed: dimmed, trailing: { EmptyView() })
    }
}

/// Una etiqueta en cápsula del color del tipo: «+2 kg», «Hoy». Crece con la letra.
public struct WatchTag: View {
    public var text: String
    public var color: Color?
    @Environment(\.trainingType) private var type
    @ScaledMetric(relativeTo: .footnote) private var size = WatchMetrics.tag

    public init(_ text: String, color: Color? = nil) {
        self.text = text
        self.color = color
    }

    public var body: some View {
        let tint = color ?? type.plateColor
        Text(verbatim: text)
            .font(.watchReading(size))
            .foregroundStyle(tint)
            .watchUncut(text)
            .padding(WatchMetrics.tagPadding)
            .background(Capsule().fill(tint.opacity(WatchMetrics.tagFill)))
    }
}

/// El pulso chico: el corazón en el rojo del pulso (o en el color de su zona) y el número en blanco.
public struct WatchPulse: View {
    /// Nil: el pulso se perdió: el corazón apagado y «–» («Sin pulso» para VoiceOver), nunca un hueco callado.
    public var bpm: Int?
    public var size: CGFloat
    public var zone: Int?
    /// Lo que lee VoiceOver. Nil: «Pulso 128».
    public var accessibility: String?

    public init(_ bpm: Int?, size: CGFloat, zone: Int? = nil, accessibility: String? = nil) {
        self.bpm = bpm
        self.size = size
        self.zone = zone
        self.accessibility = accessibility
    }

    public var body: some View {
        HStack(spacing: WatchMetrics.gapS) {
            Image(systemName: "heart.fill").imageScale(.small)
                .foregroundStyle(Color(watch: bpm == nil ? WatchMetrics.secondary
                                       : zone.map { WatchMetrics.intensity[min(max($0, 1), 5) - 1] } ?? WatchMetrics.pulse))
            Text(verbatim: bpm.map { "\($0)" } ?? WatchText.noPulseMark)
                .foregroundStyle(Color(watch: bpm == nil ? WatchMetrics.secondary : WatchMetrics.label))
        }
        .font(.watchFigure(size))
        .fixedSize()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: accessibility ?? bpm.map(WatchText.heartRate) ?? WatchText.noPulse))
    }
}

/// La línea fina que separa (lo que sigue en el descanso, la lista del inicio).
public struct WatchHairline: View {
    public init() {}
    public var body: some View {
        Rectangle().fill(Color(watch: WatchMetrics.hairline)).frame(height: WatchMetrics.hairlineWidth)
    }
}

extension View {
    /// Respira al ritmo del riel (2.4 s), de entero a `low`; quieto y entero con la muñeca abajo o con Reducir movimiento.
    func watchBreathes(_ active: Bool = true, low: Double = WatchMetrics.pauseBreathLow, delay: TimeInterval = 0) -> some View {
        modifier(WatchBreath(active: active, low: low, delay: delay))
    }
}

private struct WatchBreath: ViewModifier {
    let active: Bool
    let low: Double
    let delay: TimeInterval
    @Environment(\.isLuminanceReduced) private var reduced
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var on = false

    func body(content: Content) -> some View {
        let breathes = active && !reduced && !reduceMotion
        content
            .opacity(breathes && on ? low : 1)
            .animation(breathes ? WatchMetrics.breath.delay(delay) : nil, value: on)
            .onAppear { on = true }
    }
}

/// Los puntos que esperan («Conectando…», «Terminando…»): tres, que respiran uno tras otro al ritmo del riel.
public struct WatchWaitingDots: View {
    @Environment(\.trainingType) private var type
    public init() {}

    public var body: some View {
        HStack(spacing: WatchMetrics.gapS) {
            ForEach(0..<3, id: \.self) { i in
                Circle().fill(type.plateColor)
                    .frame(width: WatchMetrics.waitingDot, height: WatchMetrics.waitingDot)
                    .watchBreathes(low: WatchMetrics.railCurrentLow - WatchMetrics.railCurrentLow / 2,
                                   delay: WatchMetrics.railBreath / 6 * Double(i))
            }
        }
        .accessibilityHidden(true)
    }
}

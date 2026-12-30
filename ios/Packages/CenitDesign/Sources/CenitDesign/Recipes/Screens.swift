import SwiftUI

// Las recetas de pantalla. Una pantalla nueva no decide medidas: elige su receta y le da su contenido.
//
// | Qué es                       | Receta              |
// | ---------------------------- | ------------------- |
// | La raíz de una pestaña       | `CenitTabScreen`    |
// | Una pantalla empujada        | `CenitDetailScreen` |
// | Una hoja                     | `CenitSheetScreen`  |
//
// Las tres dejan lo de adentro a la misma distancia: 24 del encabezado a la primera sección (`headerGap`), 40 entre
// secciones (`block`) y 32 de aire al final (`screenBottom`) en las de página; 24 entre las partes de una hoja (`sheetGap`).

// MARK: - Pantalla empujada

/// Una pantalla empujada (Historial, Tus récords, un músculo, Tu progreso): la página de las raíces
/// (`cenitPushedPage()`, para que al entrar no salte el gris), el encabezado de pantalla empujada (`CenitPushedHeader`)
/// arriba, el margen de 16, 24 a la primera sección, 40 entre secciones, 32 al final, el ancho de lectura en tamaño
/// regular y sin la barra de navegación del sistema (su atrás es el botón redondo).
///
/// ```swift
/// CenitDetailScreen(Text("Historial"), subtitle: Text(totals), backLabel: Text("Atrás"), onBack: onBack) {
///     RoundIconButton(Text("Buscar"), systemImage: "magnifyingglass") { searching.toggle() }
/// } content: {
///     CenitSection(Text("Octubre")) { … }
///     CenitSection(Text("Septiembre")) { … }
/// }
/// ```
///
/// Cada vista de `content` es una sección (`CenitSection`). Lo que modifica el desplazamiento (`defaultScrollAnchor`, el
/// margen de la mini barra) se pone por fuera y llega al `ScrollView` de adentro.
public struct CenitDetailScreen<Header: View, Content: View>: View {
    private let header: Header
    private let content: Content

    /// Con un encabezado propio (casi siempre un `CenitPushedHeader`).
    public init(@ViewBuilder header: () -> Header, @ViewBuilder content: () -> Content) {
        self.header = header()
        self.content = content()
    }

    public var body: some View {
        CenitPageScroll(header: header, content: content)
            .cenitPushedPage()
            #if os(iOS)
            .toolbar(.hidden, for: .navigationBar)
            #endif
    }
}

extension CenitDetailScreen {
    /// Con el encabezado de pantalla empujada y botones a la derecha.
    public init<Trailing: View>(_ title: Text, subtitle: Text? = nil, backLabel: Text, onBack: @escaping () -> Void,
                                @ViewBuilder trailing: () -> Trailing, @ViewBuilder content: () -> Content)
    where Header == CenitPushedHeader<Trailing> {
        self.init(header: {
            CenitPushedHeader(title, subtitle: subtitle, backLabel: backLabel, onBack: onBack, trailing: trailing)
        }, content: content)
    }

    /// Con el encabezado de pantalla empujada (solo el atrás).
    public init(_ title: Text, subtitle: Text? = nil, backLabel: Text, onBack: @escaping () -> Void,
                @ViewBuilder content: () -> Content) where Header == CenitPushedHeader<EmptyView> {
        self.init(header: { CenitPushedHeader(title, subtitle: subtitle, backLabel: backLabel, onBack: onBack) },
                  content: content)
    }
}

/// El desplazamiento que comparten `CenitTabScreen` y `CenitDetailScreen`.
struct CenitPageScroll<Header: View, Content: View>: View {
    @Environment(\.cenitPageMargins) private var margins
    let header: Header?
    let content: Content

    @Environment(\.horizontalSizeClass) private var sizeClass

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                if let header {
                    header.padding(.bottom, CenitSpacing.headerGap)
                }
                VStack(alignment: .leading, spacing: CenitSpacing.block) { content }
            }
            .padding(margins)
            .padding(.bottom, CenitSpacing.screenBottom)
            .frame(maxWidth: sizeClass == .regular ? CenitTabScreen<EmptyView, EmptyView>.readableWidth : .infinity)
            .frame(maxWidth: .infinity)
        }
        .scrollIndicators(.hidden)
        .foregroundStyle(CenitColor.label)
        .cenitBalancedEdges()
    }
}

// MARK: - Tope de una hoja alta

extension View {
    /// El tope limpio de una hoja alta que lleva pantallas que se desplazan (Tú y lo que abre: Metas, Gimnasios, Ajustes, Tu
    /// asistente). Bajo la agarradera va una franja de la misma página, opaca arriba y que se desvanece abajo: lo que sube
    /// pasa por debajo de ella y no se encima con la agarradera ni con el botón de regresar.
    public func cenitSheetTopEdge() -> some View {
        safeAreaInset(edge: .top, spacing: 0) {
            Color.clear
                .frame(height: CenitSpacing.m)
                .cenitTabPage()
                .mask {
                    LinearGradient(stops: [.init(color: .black, location: 0), .init(color: .black, location: SheetTopEdge.solid),
                                           .init(color: .clear, location: 1)],
                                   startPoint: .top, endPoint: .bottom)
                }
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
    }
}

/// Hasta dónde la franja del tope es opaca (el resto se desvanece).
enum SheetTopEdge {
    static let solid = 0.6
}

/// El borde de la lista bajo un título fijo. Al volver al principio se lee la primera fila completa.
public struct CenitSheetFade: ViewModifier {
    public static let height: CGFloat = 36
    let amount: CGFloat
    let bottom: Bool

    public init(amount: CGFloat, bottom: Bool = false) {
        self.amount = amount
        self.bottom = bottom
    }

    public func body(content: Content) -> some View {
        content.mask {
            VStack(spacing: 0) {
                LinearGradient(colors: [.black.opacity(Double(1 - amount)), .black], startPoint: .top, endPoint: .bottom)
                    .frame(height: Self.height)
                Rectangle()
            }
            .scaleEffect(y: bottom ? -1 : 1)
        }
    }
}

// MARK: - Hoja

/// Una hoja: el título de 22 (`.sectionTitle`) con su línea de apoyo y, a la derecha, un control opcional ("Listo"); el
/// contenido; y los botones al pie, a lo ancho, uno debajo de otro. Margen de 24 (`sheetMargin`), 40 de la manija a lo
/// primero (`sheetTop`), 24 entre las partes y abajo (`sheetGap`), radio 38, manija visible, fondo de hoja
/// (`CenitColor.sheet`) y alto a la medida del contenido, sin poder estirarse a pantalla completa (si no cabe, se
/// desplaza). En tamaño regular, `CenitWidth.form` de ancho.
///
/// ```swift
/// .sheet(isPresented: $days) {
///     CenitSheetScreen(Text("Días por semana"), subtitle: Text("Cénit propone tus días.")) {
///         SegmentedCapsule(selection: $count, options: options)
///     } footer: {
///         CapsuleButton("Listo", fullWidth: true) { dismiss() }
///     }
/// }
/// ```
public struct CenitSheetScreen<Trailing: View, Content: View, Footer: View>: View {
    /// Detenciones: a la medida del contenido (y alta), a la medida sin achicarse nunca (una hoja con selector cuyas
    /// opciones miden distinto: el alto no brinca al cambiar), o solo alta (lleva el teclado o una lista larga).
    /// En un menú de ActionRow cada paso mide sus propias filas. La última aporta parte del espacio del pie.
    public enum Fit: Sendable { case content, contentKeepingHeight, actions, large }

    private let title: Text?
    private let subtitle: Text?
    private let fit: Fit
    private let background: Color
    private let showsFooter: Bool
    private let horizontalMargin: CGFloat
    private let pinned: Bool
    private let gap: CGFloat
    @State private var headerHeight: CGFloat = 0
    @State private var fades = SheetFades()

    private struct SheetFades: Equatable {
        var top: CGFloat = 0
        var bottom: CGFloat = 0
    }
    private let tallest: CGFloat
    private let topInset: CGFloat
    private let trailing: Trailing
    private let content: Content
    private let footer: Footer

    @State private var fitted = SheetHeight()
    private var height: CGFloat { fitted.height }
    /// El área segura de abajo (la barra de inicio): ya es aire bajo lo último.
    @State private var bottomInset: CGFloat = 0
    @State private var contentHeight: CGFloat = 0
    @State private var footerHeight: CGFloat = 0
    private var hasFooter: Bool { showsFooter && Footer.self != EmptyView.self }
    @Environment(\.horizontalSizeClass) private var sizeClass
    @Environment(\.dynamicTypeSize) private var typeSize

    /// El ancho de una hoja en tamaño regular (iPad, iPhone Duo abierto).
    public static var regularWidth: CGFloat { CenitWidth.form }

    /// - Parameters:
    ///   - title: el título de la hoja. Sin título, el contenido empieza arriba.
    ///   - background: el fondo; casi siempre el de hoja. La sesión usa `CenitColor.background`.
    ///   - trailing: un control junto al título (un "Listo" `.filter`).
    ///   - footer: los botones al pie (`CapsuleButton(fullWidth: true)`), el principal primero.
    ///   - showsFooter: el pie de una hoja que solo a veces lo lleva.
    ///   - tallest: lo más alta que puede ser una hoja a la medida; lo que no cabe se desplaza adentro.
    public init(_ title: Text? = nil, subtitle: Text? = nil, fit: Fit = .content, background: Color = CenitColor.sheet,
                showsFooter: Bool = true, tallest: CGFloat = .infinity, topInset: CGFloat = CenitSpacing.sheetTop,
                horizontalMargin: CGFloat = CenitSpacing.sheetMargin, pinned: Bool = false, gap: CGFloat = CenitSpacing.sheetGap,
                @ViewBuilder trailing: () -> Trailing, @ViewBuilder content: () -> Content,
                @ViewBuilder footer: () -> Footer) {
        self.title = title
        self.subtitle = subtitle
        self.fit = fit
        self.background = background
        self.showsFooter = showsFooter
        self.horizontalMargin = horizontalMargin
        self.pinned = pinned && title != nil
        self.gap = gap
        self.tallest = tallest
        self.topInset = topInset
        self.trailing = trailing()
        self.content = content()
        self.footer = footer()
    }

    @ViewBuilder private func heading(_ title: Text) -> some View {
        // Con letra de accesibilidad el control baja: a un lado, el título quedaba en una columna angosta.
        if pinned && typeSize.isAccessibilitySize {
            CenitCardHeader(title) { trailing }
        } else if typeSize.isAccessibilitySize, Trailing.self != EmptyView.self {
            VStack(alignment: .leading, spacing: CenitSpacing.item) {
                CenitCardHeader(title, subtitle: subtitle)
                trailing
            }
        } else {
            CenitCardHeader(title, subtitle: subtitle) { trailing }
        }
    }

    private var scrolling: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: gap) {
                if !pinned, let title { heading(title) }
                if pinned, typeSize.isAccessibilitySize, let subtitle {
                    subtitle.cenitText(.supporting).fixedSize(horizontal: false, vertical: true)
                }
                content
            }
            .padding(.horizontal, horizontalMargin)
            .padding(.top, pinned ? gap : topInset)
            // Abajo, solo lo que falte para 24 contando el área segura (la barra de inicio ya da 34): con 24 más quedaba un
            // hueco muerto bajo lo último.
            .padding(.bottom, hasFooter ? 0 : max(0, CenitSpacing.sheetGap - bottomInset)) // diseño: libre — resta el área segura real
            .frame(maxWidth: sizeClass == .regular ? Self.regularWidth : .infinity, alignment: .leading)
            .frame(maxWidth: .infinity)
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { contentHeight = $0; fitToContent() }
            // El área segura se desplaza con la última fila. La altura de presentación ya la suma el sistema.
            .padding(.bottom, pinned && !hasFooter ? bottomInset : 0)
        }
    }

    public var body: some View {
        Group {
            if pinned, let title {
                VStack(spacing: 0) {
                    heading(title)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.horizontal, horizontalMargin)
                        .padding(.top, topInset)
                        .frame(maxWidth: sizeClass == .regular ? Self.regularWidth : .infinity, alignment: .leading)
                        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { headerHeight = $0; fitToContent() }
                    scrolling
                        .onScrollGeometryChange(for: SheetFades.self) {
                            let above = $0.contentOffset.y + $0.contentInsets.top
                            let below = $0.contentSize.height + $0.contentInsets.bottom - $0.contentOffset.y - $0.containerSize.height
                            return SheetFades(top: min(1, max(0, above / CenitSheetFade.height)),
                                              bottom: min(1, max(0, below / CenitSheetFade.height)))
                        } action: { _, share in fades = share }
                        .scrollEdgeEffectHidden(true, for: .vertical)
                        .modifier(CenitSheetFade(amount: fades.top))
                        .modifier(CenitSheetFade(amount: fades.bottom, bottom: true))
                }
                .ignoresSafeArea(.container, edges: hasFooter ? [] : .bottom)
            } else {
                scrolling
                    // Cubre la manija sin cambiar el alto de la hoja ni interceptar el gesto.
                    .overlay(alignment: .top) {
                        LinearGradient(stops: [.init(color: background, location: SheetTopEdge.solid),
                                               .init(color: background.opacity(0), location: 1)],
                                       startPoint: .top, endPoint: .bottom)
                            .frame(height: min(topInset, CenitSpacing.m))
                            .allowsHitTesting(false)
                            .accessibilityHidden(true)
                    }
            }
        }
        // Los botones al pie quedan fijos abajo, fuera de lo que se desplaza. Regla: lo que guarda siempre se ve.
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if hasFooter {
                VStack(spacing: CenitSpacing.item) { footer }
                    .frame(maxWidth: sizeClass == .regular ? Self.regularWidth : .infinity)
                    .padding(.horizontal, horizontalMargin)
                    .padding(.top, fit == .actions ? CenitSpacing.s : gap)
                    .padding(.bottom, max(0, CenitSpacing.sheetGap - bottomInset)) // diseño: libre — resta el área segura real
                    .frame(maxWidth: .infinity)
                    // Si algo queda debajo del pie, se desvanece antes de llegar: se ve que hay más, no un control cortado.
                    .background {
                        VStack(spacing: 0) {
                            LinearGradient(colors: [background.opacity(0), background], startPoint: .top, endPoint: .bottom)
                                .frame(height: CenitSpacing.s)
                            background
                        }
                        .ignoresSafeArea(edges: .bottom)
                    }
                    .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { footerHeight = $0; fitToContent() }
            }
        }
        .onGeometryChange(for: CGFloat.self) { $0.safeAreaInsets.bottom } action: { bottomInset = $0 }
        .onChange(of: tallest) { fitToContent() }
        // El teclado se va al deslizar.
        .scrollDismissesKeyboard(.interactively)
        .scrollBounceBehavior(.basedOnSize)
        .foregroundStyle(CenitColor.label)
        .environment(\.cenitOnPage, false)
        // A la medida y nada más: una hoja a la medida no se estira a pantalla completa. Si el contenido no cabe, la altura
        // llega al tope y se desplaza adentro.
        .presentationDetents(fit == .large && tallest.isInfinite ? [.large] : [.height(min(height, tallest))])
        .presentationDragIndicator(.visible)
        .presentationCornerRadius(CenitRadius.sheet)
        .presentationBackground(background)
    }

    private func fitToContent() {
        fitted.fit(to: min(headerHeight + contentHeight + (hasFooter ? footerHeight : 0), tallest), keeping: fit == .contentKeepingHeight, now: .now)
    }
}

/// El alto de una hoja a la medida: sigue a su contenido, al crecer y al encoger. Solo si el alto va y viene solo, varias
/// veces en un momento (la hoja cambia de ancho con su detención y el texto se reacomoda), se queda con el mayor. Antes
/// bastaba volver una vez a la medida anterior: abrir y cerrar «Más opciones» dejaba la hoja alta y vacía.
struct SheetHeight: Equatable {
    /// Lo que cuenta como un vaivén de la medida y no como un toque de la persona.
    static let cycleWindow: TimeInterval = 1
    static let cycleReturns = 2

    private(set) var height: CGFloat = 420
    private var previous: CGFloat?
    private var changedAt = Date.distantPast
    private var returns = 0

    mutating func fit(to measured: CGFloat, keeping: Bool = false, now: Date) {
        let value = measured.rounded(.up)
        guard abs(value - height) >= 1 else { return }
        if keeping, previous != nil, value < height { return }
        let comesBack = previous.map { abs($0 - value) < 1 } ?? false
        returns = comesBack && now.timeIntervalSince(changedAt) < Self.cycleWindow ? returns + 1 : 0
        changedAt = now
        if returns >= Self.cycleReturns {
            height = max(height, value)
            return
        }
        previous = height
        height = value
    }
}

extension CenitSheetScreen where Trailing == EmptyView {
    /// Título, contenido y botones al pie.
    public init(_ title: Text? = nil, subtitle: Text? = nil, fit: Fit = .content, background: Color = CenitColor.sheet,
                @ViewBuilder content: () -> Content, @ViewBuilder footer: () -> Footer) {
        self.init(title, subtitle: subtitle, fit: fit, background: background, trailing: { EmptyView() },
                  content: content, footer: footer)
    }
}

extension CenitSheetScreen where Footer == EmptyView {
    /// Título (con un control a la derecha) y contenido, sin botones al pie.
    public init(_ title: Text? = nil, subtitle: Text? = nil, fit: Fit = .content, background: Color = CenitColor.sheet,
                @ViewBuilder trailing: () -> Trailing, @ViewBuilder content: () -> Content) {
        self.init(title, subtitle: subtitle, fit: fit, background: background, trailing: trailing,
                  content: content, footer: { EmptyView() })
    }
}

extension CenitSheetScreen where Trailing == EmptyView, Footer == EmptyView {
    /// Título y contenido.
    public init(_ title: Text? = nil, subtitle: Text? = nil, fit: Fit = .content, background: Color = CenitColor.sheet,
                @ViewBuilder content: () -> Content) {
        self.init(title, subtitle: subtitle, fit: fit, background: background, trailing: { EmptyView() },
                  content: content, footer: { EmptyView() })
    }
}

// MARK: - Vistas previas

#Preview("Pantalla empujada") {
    CenitDetailScreen(Text(verbatim: "Historial"), subtitle: Text(verbatim: "214 sesiones · 186 horas"),
                      backLabel: Text(verbatim: "Atrás"), onBack: {}) {
        RoundIconButton(Text(verbatim: "Buscar"), systemImage: "magnifyingglass") {}
    } content: {
        CenitSection(Text(verbatim: "Octubre"), subtitle: Text(verbatim: "14 sesiones · 12 h")) {
            CenitRowGroupSample()
        }
        CenitSection(Text(verbatim: "Septiembre")) {
            CenitRowGroupSample()
        }
    }
}

#Preview("Hoja") {
    Color.clear.sheet(isPresented: .constant(true)) {
        CenitSheetScreen(Text(verbatim: "Días por semana"), subtitle: Text(verbatim: "Curlift propone tus días.")) {
            Text(verbatim: "3 · L, X y V").cenitText(.supporting)
        } footer: {
            CapsuleButton(verbatim: "Listo", fullWidth: true) {}
        }
    }
}

// MARK: - Hoja alta

extension View {
    /// La hoja alta (una pantalla entera que se abre encima: la ficha del ejercicio en la sesión, Tú, la movilidad). Se ve y
    /// se porta como tarjeta: manija visible arriba al centro, radio 38 y fondo de hoja. Con `twoHeights`, dos alturas: abre
    /// alta, se baja a media para ver lo de atrás y se cierra deslizando; desde la media, deslizar el contenido primero sube
    /// la hoja. La hoja a la medida del contenido es `CenitSheetScreen`; ninguna pantalla pone las alturas a mano.
    public func cenitTallSheet(background: Color = CenitColor.sheet, twoHeights: Bool = true) -> some View {
        modifier(CenitTallSheet(background: background, twoHeights: twoHeights))
    }
}

private struct CenitTallSheet: ViewModifier {
    let background: Color
    let twoHeights: Bool
    @State private var detent: PresentationDetent = .large

    func body(content: Content) -> some View {
        content
            .presentationDetents(twoHeights ? [.medium, .large] : [.large], selection: $detent)
            .presentationDragIndicator(.visible)
            .presentationContentInteraction(.resizes)
            .presentationCornerRadius(CenitRadius.sheet)
            .presentationBackground(background)
    }
}

import SwiftUI

// Hoy v11 y Sistema v5: el escenario (bloques y profundidad).

/// El escenario de hoy: lo de hoy (encabezado, semana, tarjeta y Empezar ya) arriba, de orilla a orilla (también detrás de
/// la barra de estado), con 32 pt de relleno abajo. Detrás, el cielo alumbra la página: un degradado vertical de 640 pt de
/// grafito a negro y la luz tenue del sol saliendo del logo. Sin bloque de vidrio desde: la tarjeta de hoy y Empezar ya
/// flotan sobre la luz.
///
/// Va dentro del `ScrollView`, como primer bloque: el contenido respeta el área segura y el fondo sube hasta la orilla.
public struct CenitStage<Content: View>: View {
    private let weekday: Int
    private let content: Content

    /// Las esquinas de abajo.
    public static var radius: CGFloat { 40 }
    /// El relleno de abajo.
    public static var bottomPadding: CGFloat { 32 }
    /// Entre bloques (el escenario, Cómo vas y Tus rutinas): `CenitSpacing.block`.
    public static var blockGap: CGFloat { CenitSpacing.block }

    public init(weekday: Int, @ViewBuilder content: () -> Content) {
        self.weekday = weekday
        self.content = content()
    }

    public var body: some View {
        content
            // El escenario es su propia superficie: el relleno gris de adentro es el normal (`CenitFill`).
            .environment(\.cenitOnPage, false)
            .padding(.bottom, Self.bottomPadding)
            .background(alignment: .top) { StageBackground(weekday: weekday) }
    }
}

/// La página de Hoy: la misma de toda pestaña (`cenitTabPage()`), gris (#ECECF1) en claro y negra en oscuro.
extension View {
    public func cenitStagePage() -> some View {
        cenitTabPage()
    }
}

/// Lo de detrás del escenario: solo el cielo del día. Desde ya no hay bloque de vidrio: la luz del día alumbra el fondo de
/// la página y lo de encima (la tarjeta de hoy, Empezar ya) son tarjetas que flotan sobre esa luz.
private struct StageBackground: View {
    let weekday: Int

    /// Lo que el fondo sube por encima del contenido (la barra de estado y el rebote al jalar hacia abajo).
    private static let overscan: CGFloat = 600
    /// Lo que el fondo sale por los lados: con la hora en una columna lateral (Duo acostado) el contenido mide menos que la
    /// pantalla y se veía la orilla del cielo.
    private static let sideOverscan: CGFloat = 200

    var body: some View {
        GeometryReader { proxy in
            StageSky(weekday: weekday, overscan: Self.overscan, stageHeight: proxy.size.height)
                .frame(width: proxy.size.width + Self.sideOverscan * 2, height: proxy.size.height + Self.overscan, alignment: .top)
                .offset(x: -Self.sideOverscan, y: -Self.overscan)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// El cielo: un degradado vertical de 640 pt desde la orilla de arriba de la pantalla y, donde sale el sol del logo, su luz
/// tenue que alumbra el fondo.
private struct StageSky: View {
    let weekday: Int
    let overscan: CGFloat
    let stageHeight: CGFloat
    @Environment(\.colorScheme) private var scheme

    /// Dónde empieza el cielo respecto al contenido: la orilla de arriba de la pantalla (el área segura de arriba).
    static let screenTop: CGFloat = 62
    /// Hasta dónde llega el resplandor del sol, y dónde está su centro (el sol del logo, al centro desde Pulido v15, 40 debajo
    /// de la orilla de arriba de la pantalla).
    static let glowRadius: CGFloat = 520
    static let glowX: CGFloat = 0.5
    static let glowY: CGFloat = 40
    /// Desde qué parte del cielo empieza a desvanecerse en la página.
    static let fadeStart: CGFloat = 0.3

    var body: some View {
        let sky = CenitColor.Sun.sky(for: weekday, scheme: scheme)
        // Arriba del cielo (el rebote) sigue el primer color.
        let lead = overscan - Self.screenTop
        let total = lead + CenitColor.Sun.skyHeight
        let stops = [Gradient.Stop(color: Color(sky[0].color), location: 0)]
            + sky.map { Gradient.Stop(color: Color($0.color), location: (lead + $0.location * CenitColor.Sun.skyHeight) / total) }
        let glow = CenitColor.Sun.horizon(for: weekday).color
        ZStack(alignment: .top) {
            Rectangle()
                .fill(LinearGradient(stops: stops, startPoint: .top, endPoint: .bottom))
                .frame(height: total)
            // Un círculo que se desvanece hasta su orilla: no deja rayas. Su centro, en el sol del logo.
            GeometryReader { proxy in
                Circle()
                    .fill(RadialGradient(stops: [
                        .init(color: glow.opacity(scheme == .dark ? CenitAlpha.scrim : CenitAlpha.muted), location: 0),
                        .init(color: glow.opacity(0), location: 1),
                    ], center: .center, startRadius: 0, endRadius: Self.glowRadius))
                    .frame(width: Self.glowRadius * 2, height: Self.glowRadius * 2)
                    .position(x: proxy.size.width * Self.glowX, y: lead + Self.glowY)
            }
        }
        .frame(maxWidth: .infinity, alignment: .top)
        // Abajo se desvanece en la página: sin esto quedaba un corte donde acaba el cielo.
        .mask(alignment: .top) {
            LinearGradient(stops: [.init(color: .black, location: 0), .init(color: .black, location: (lead + CenitColor.Sun.skyHeight * Self.fadeStart) / total),
                                   .init(color: .clear, location: 1)], startPoint: .top, endPoint: .bottom)
                .frame(height: total)
        }
    }
}

extension Shape {
    /// La sombra de la forma solo por fuera: para las capas translúciduas (el escenario y las repisas en claro), que si
    /// no dejarían ver su propia sombra.
    func cenitOutsideShadow(color: Color, radius: CGFloat, y: CGFloat) -> some View {
        fill(Color.black) // diseño: libre — solo da la forma a la sombra; el relleno se recorta
            .shadow(color: color, radius: radius, y: y)
            .mask {
                ZStack {
                    Rectangle().padding(-(radius * 3 + abs(y)))
                    self.blendMode(.destinationOut)
                }
                .compositingGroup()
            }
    }
}

// MARK: - Tarjeta con profundidad

extension View {
    /// La tarjeta con profundidad (Sistema v5): en oscuro, un degradado vertical leve (#1A1A1E a #141416) con un filo de
    /// luz de 0.5 pt arriba; en claro, blanca con una sombra doble muy suave. Para las tarjetas sobre el escenario y en los
    /// bloques de abajo de Hoy.
    public func cenitRaisedCard(cornerRadius: CGFloat = CenitRadius.card) -> some View {
        modifier(RaisedCard(shape: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)))
    }

    /// Lo mismo en cápsula (los botones "Crear rutina" e "Importar plan").
    public func cenitRaisedCapsule() -> some View {
        modifier(RaisedCard(shape: Capsule()))
    }
}

private struct RaisedCard<S: InsettableShape>: ViewModifier {
    let shape: S
    /// Dentro de una repisa la tarjeta sube un tono (en oscuro, de #202024 a #18181B).
    @Environment(\.cenitOnShelf) private var onShelf

    func body(content: Content) -> some View {
        let top = onShelf ? CenitColor.Shelf.raisedTop.color : CenitColor.Stage.raisedTop.color
        let bottom = onShelf ? CenitColor.Shelf.raisedBottom.color : CenitColor.Stage.raisedBottom.color
        return content
            // Adentro de la tarjeta, el relleno gris vuelve al normal (`CenitFill`).
            .environment(\.cenitOnPage, false)
            .background {
                shape
                    .fill(LinearGradient(colors: [top, bottom], startPoint: .top, endPoint: .bottom))
                    .cenitRaisedShadow()
            }
            // El filo va encima (también sobre una foto): luz arriba, contorno tenue a los lados y cierre más marcado abajo.
            .overlay {
                shape.strokeBorder(LinearGradient(stops: [
                    .init(color: CenitColor.Stage.raisedEdge.color, location: 0),
                    .init(color: CenitColor.Stage.raisedOutline.color, location: 0.08),
                    .init(color: CenitColor.Stage.raisedOutline.color, location: 0.8),
                    .init(color: CenitColor.Stage.raisedClose.color, location: 1),
                ], startPoint: .top, endPoint: .bottom), lineWidth: 0.5)
                .allowsHitTesting(false)
            }
    }
}

/// Los altos de relleno de la vista previa (no son medidas de diseño).
private enum PreviewSize {
    static let plate: CGFloat = 300
    static let card: CGFloat = 160
}

#Preview("Escenario") {
    ScrollView {
        VStack(spacing: CenitStage<EmptyView>.blockGap) {
            CenitStage(weekday: 4) {
                VStack(alignment: .leading, spacing: CenitScreenHeader<EmptyView>.gap) {
                    CenitScreenHeader(brandWeekday: 4) { CenitAvatarButton(initial: "F", onStage: true) {} }
                    CenitWeekStrip.sample()
                    Color.clear.frame(height: PreviewSize.plate).cenitRaisedCard(cornerRadius: CenitRadius.card)
                }
                .padding(.horizontal, CenitSpacing.screenMargin)
            }
            Color.clear.frame(height: PreviewSize.card).cenitRaisedCard().padding(.horizontal, CenitSpacing.screenMargin)
        }
    }
    .cenitStagePage()
}

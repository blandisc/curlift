import SwiftUI

/// El negro con carácter, el fondo de la app en oscuro: el negro de la isla, una luz blanca arriba, una lila (la fuerza) a
/// la derecha, una menta (la semana) a la izquierda y el grano (`grano`, del catálogo de la app). En claro no pinta nada:
/// queda la página de siempre.
public struct CenitGround: View {
    @Environment(\.colorScheme) private var scheme

    /// Lo que el fondo sube por encima del contenido (la barra de estado y el rebote al jalar hacia abajo).
    static let overscan: CGFloat = 600
    static let topLight: Double = 0.13
    static let topLightRadius: CGFloat = 340
    static let sideLight: Double = 0.07
    static let sideLightRadius: CGFloat = 320
    static let grain: Double = 0.4

    public init() {}

    public var body: some View {
        if scheme == .dark {
            GeometryReader { proxy in
                let width = proxy.size.width
                ZStack(alignment: .top) {
                    Color(darkPlate: CenitColor.DarkPlate.island)
                    RadialGradient(colors: [CenitColor.label.opacity(Self.topLight), .clear], center: UnitPoint(x: 0.5, y: 0),
                                   startRadius: 0, endRadius: Self.topLightRadius)
                        .frame(height: Self.topLightRadius + Self.overscan)
                    Circle()
                        .fill(RadialGradient(colors: [CenitColor.Progress.strong.color.opacity(Self.sideLight), .clear],
                                             center: .center, startRadius: 0, endRadius: Self.sideLightRadius))
                        .frame(width: Self.sideLightRadius * 2, height: Self.sideLightRadius * 2)
                        .position(x: width * 0.9, y: Self.overscan + Self.sideLightRadius)
                    Circle()
                        .fill(RadialGradient(colors: [CenitColor.Progress.week.color.opacity(Self.sideLight), .clear],
                                             center: .center, startRadius: 0, endRadius: Self.sideLightRadius))
                        .frame(width: Self.sideLightRadius * 2, height: Self.sideLightRadius * 2)
                        .position(x: width * 0.1, y: Self.overscan + Self.sideLightRadius * 2.2)
                    Image("grano").resizable(resizingMode: .tile).opacity(Self.grain).blendMode(.plusLighter)
                }
                .frame(width: width, height: proxy.size.height + Self.overscan * 2, alignment: .top)
                .offset(y: -Self.overscan)
            }
            // Siempre hasta las orillas de los lados, aunque vaya dentro de una lista: en el iPhone Duo abierto la hora y las
            // pestañas viven en una franja a un lado (su área segura) y ahí se veía otro negro.
            .ignoresSafeArea(edges: .horizontal)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        }
    }
}

/// La franja de arriba del negro con carácter, para una barra fija (la de la sesión): el mismo negro, la luz de arriba y el
/// grano, sin las luces de los lados (que quedan más abajo). Así la barra y la pantalla son un solo fondo. En claro, el
/// fondo de siempre.
public struct CenitGroundTop: View {
    @Environment(\.colorScheme) private var scheme
    /// La luz blanca de arriba (la barra de abajo va sin ella).
    var light = true
    /// El fondo en claro.
    var lightColor: Color = CenitColor.background

    public init(light: Bool = true, lightColor: Color = CenitColor.background) {
        self.light = light
        self.lightColor = lightColor
    }

    public var body: some View {
        if scheme == .dark {
            // Todo como capas del color de fondo: la franja mide lo que la barra, ni un punto más.
            Color(darkPlate: CenitColor.DarkPlate.island)
                .overlay(alignment: .top) {
                    if light {
                    RadialGradient(colors: [CenitColor.label.opacity(CenitGround.topLight), .clear],
                                   center: UnitPoint(x: 0.5, y: 0), startRadius: 0, endRadius: CenitGround.topLightRadius)
                        .frame(height: CenitGround.topLightRadius)
                    }
                }
                .overlay {
                    Image("grano").resizable(resizingMode: .tile).opacity(CenitGround.grain).blendMode(.plusLighter)
                }
        } else {
            lightColor
        }
    }
}

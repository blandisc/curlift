import SwiftUI

/// Las cinco superficies, del fondo a fuera de la app.
public enum CenitSurface: String, CaseIterable, Sendable {
    /// El fondo de toda pantalla.
    case background
    /// Tarjeta: solo para objetos que se tocan (la portada del día, las rutinas).
    case card
    /// Placa: lo de ahora. Tinte del tipo arriba y sombra suave, radio 28.
    case plate
    /// Hoja: blanco en claro o gris elevado en oscuro, radio 38.
    case sheet
    /// Placa oscura: fuera de la app (mini barra, Live Activity, isla).
    case darkPlate

    public var cornerRadius: CGFloat {
        switch self {
        case .background, .card: CenitRadius.card
        case .plate: CenitRadius.plate
        case .sheet: CenitRadius.sheet
        case .darkPlate: CenitRadius.plate
        }
    }
}

/// Lo que mide el desvanecido de arriba de una barra fija de abajo; lo demás de la barra es opaco.
public enum CenitBottomBar {
    public static let fade: CGFloat = CenitSpacing.item
}

extension View {
    /// Pone una superficie detrás de la vista, con su forma y su sombra.
    /// - Parameter cornerRadius: otro radio del sistema, si hace falta (la mini barra es cápsula, por ejemplo).
    public func cenitSurface(_ surface: CenitSurface, cornerRadius: CGFloat? = nil) -> some View {
        modifier(SurfaceModifier(surface: surface, radius: cornerRadius ?? surface.cornerRadius))
    }

    /// El fondo de pantalla del sistema, de borde a borde.
    /// - Parameter ground: una pantalla de la app que no es hoja (la Ficha, el Editor, Ajustes, Importar…): en oscuro lleva
    ///   el negro con carácter (`CenitGround`). Las hojas se quedan con el fondo liso.
    public func cenitScreenBackground(ground: Bool = false) -> some View {
        background {
            ZStack(alignment: .top) {
                CenitColor.background
                if ground { CenitGround() }
            }
            .ignoresSafeArea()
        }
    }

    /// La página de toda raíz de pestaña (Entrenar, Biblioteca, Progreso y Tú), de borde a borde: #ECECF1 en claro y, en
    /// oscuro, el negro con carácter (`CenitGround`), también en la hoja de Tú. Lo que va encima con relleno gris usa
    /// `CenitFill`, que sobre la página baja un tono. `CenitTabScreen` ya la pone.
    public func cenitTabPage() -> some View {
        background {
            ZStack(alignment: .top) {
                CenitColor.page
                CenitGround()
            }
            .ignoresSafeArea()
        }
        .environment(\.cenitOnPage, true)
    }

    /// La página de una pantalla empujada desde Entrenar o Biblioteca (Tu progreso, Historial, Récords, Metas, Programa,
    /// Explorar, un músculo…): la misma de la raíz (`cenitTabPage()`), para que al entrar no salte el gris. Sus controles
    /// grises usan `CenitFill()`.
    public func cenitPushedPage() -> some View {
        cenitTabPage()
    }

    /// La pantalla de la sesión y el resumen: teñida arriba con el color del tipo.
    /// - Parameter onPage: la Sesión pasada, empujada desde Tu progreso o el Historial: el tinte se desvanece en la página
    ///   de las pestañas (`CenitColor.page`) y no en el fondo de la sesión, para que al entrar no salte el gris; en oscuro,
    ///   sobre el negro con carácter (`CenitGround`).
    public func cenitSessionBackground(_ tint: SessionTint = .session, onPage: Bool = false) -> some View {
        // Un solo fondo en toda la app: en oscuro, la sesión y el Fin también van sobre el negro con carácter
        // (`CenitGround`), igual que las pestañas.
        background(SessionTintBackground(tint: tint, base: onPage ? CenitColor.page : CenitColor.background, ground: true)
            .ignoresSafeArea())
            .environment(\.cenitOnPage, onPage)
    }

    /// El fondo de un botón fijo abajo (la sesión, el Fin): opaco desde donde empieza el botón y, arriba, un desvanecido
    /// corto. Lo que pasa por debajo ya no se ve a medias junto al botón, con cualquier tamaño de letra.
    /// - Parameter extendsAbove: el desvanecido va por encima de la barra (cuando la barra no trae aire arriba); si no,
    ///   ocupa su aire de arriba (`CenitSpacing.stack`).
    public func cenitBottomBarBackground(_ color: Color = CenitColor.background, extendsAbove: Bool = false) -> some View {
        background(alignment: .top) {
            // Con el fondo de siempre, en oscuro es el negro con carácter (abajo se veía otro negro).
            let fill = CenitGroundTop(light: false, lightColor: color)
            VStack(spacing: 0) {
                // El desvanecido es corto (8) y, debajo, todo opaco: lo de la lista se ve entero o no se ve, nunca a medias
                // tras el botón.
                (color == CenitColor.background ? AnyView(fill) : AnyView(color))
                    .mask(LinearGradient(colors: [.clear, .black], startPoint: .top, endPoint: .bottom))
                    .frame(height: CenitBottomBar.fade)
                color == CenitColor.background ? AnyView(fill) : AnyView(color)
            }
            .padding(.top, extendsAbove ? -CenitBottomBar.fade : 0)
            // También a los lados: en el iPhone Duo abierto la franja de la hora y las pestañas quedaba con otro fondo.
            .ignoresSafeArea(edges: [.bottom, .horizontal])
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        }
    }

    /// El fondo de la barra fija de la sesión (la X, el nombre, los tramos y el plan): el mismo tinte de la pantalla,
    /// anclado arriba como el de la pantalla, opaco y que se desvanece solo en su orilla de abajo. Lo que sube al desplazar
    /// pasa por debajo sin verse a través del nombre chico.
    public func cenitSessionBarBackground() -> some View {
        background {
            // El mismo fondo de la pantalla (negro con carácter y tinte), anclado arriba: la barra no se ve como otro negro.
            CenitGroundTop()
                .overlay(alignment: .top) {
                    SessionTintFade(tint: .session).frame(height: SessionTint.session.fadeHeight)
                }
                .clipped()
            .mask {
                LinearGradient(stops: [.init(color: .black, location: 0), .init(color: .black, location: SessionTint.barSolid),
                                       .init(color: .clear, location: 1)],
                               startPoint: .top, endPoint: .bottom)
            }
            .ignoresSafeArea(edges: [.top, .horizontal])
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        }
    }
}

extension EnvironmentValues {
    /// Sobre la página gris de una pestaña (`cenitTabPage()`): `CenitFill()` usa `CenitColor.pageFill`. Las superficies
    /// (tarjeta, hoja, escenario, repisa) lo apagan para lo de adentro.
    @Entry public var cenitOnPage: Bool = false
    /// Sobre un fondo con luz de color, donde el gris se pierde en claro: `CenitFill()` usa el blanco de las tarjetas.
    @Entry public var cenitOnTint: Bool = false
}

/// El relleno gris de los controles (cápsulas, segmentos, botones redondos, pistas de las barras): `CenitColor.fill`, o
/// `CenitColor.pageFill` sobre la página de una pestaña, donde el gris normal casi no se ve.
public struct CenitFill: ShapeStyle {
    public init() {}

    public func resolve(in environment: EnvironmentValues) -> Color.Resolved {
        if environment.cenitOnTint, environment.colorScheme == .light { return CenitColor.card.resolve(in: environment) }
        return (environment.cenitOnPage ? CenitColor.pageFill : CenitColor.fill).resolve(in: environment)
    }
}

/// Qué tanto se tiñe arriba la pantalla en modo sesión.
public enum SessionTint: Sendable {
    /// La sesión: 14 % (20 % en oscuro) que se desvanece en 300 pt.
    case session
    /// El resumen del Fin: 16 % (22 %) que se desvanece en 340 pt.
    case summary

    var tint: CenitTint { self == .session ? .screen : .strong }
    var fadeHeight: CGFloat { self == .session ? 300 : 340 }
    /// Hasta dónde la barra fija de la sesión es opaca (el resto se desvanece).
    static let barSolid = 0.9
}

/// Solo el tinte del tipo que se desvanece hacia abajo (para poner sobre otro fondo).
private struct SessionTintFade: View {
    let tint: SessionTint
    @Environment(\.trainingType) private var type

    var body: some View {
        LinearGradient(colors: [type.tint(tint.tint), type.tint(tint.tint).opacity(0)], startPoint: .top, endPoint: .bottom)
    }
}

private struct SessionTintBackground: View {
    let tint: SessionTint
    var base: Color = CenitColor.background
    var ground = false
    @Environment(\.trainingType) private var type
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        if ground && scheme == .dark {
            // La Sesión pasada en oscuro: el tinte del tipo se desvanece sobre el negro con carácter.
            ZStack(alignment: .top) {
                base
                CenitGround()
                LinearGradient(colors: [type.tint(tint.tint), type.tint(tint.tint).opacity(0)], startPoint: .top, endPoint: .bottom)
                    .frame(height: tint.fadeHeight)
            }
        } else {
            VStack(spacing: 0) {
                LinearGradient(colors: [type.tint(tint.tint), base], startPoint: .top, endPoint: .bottom)
                    .frame(height: tint.fadeHeight)
                base
            }
            .background(base)
        }
    }
}

private struct SurfaceModifier: ViewModifier {
    let surface: CenitSurface
    let radius: CGFloat
    @Environment(\.trainingType) private var type

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        // Adentro de una superficie, el relleno gris vuelve al normal (`CenitFill`).
        let content = content.environment(\.cenitOnPage, false)
        switch surface {
        case .background:
            content.background(CenitColor.background, in: shape)
        case .card:
            content
                .background(CenitColor.card, in: shape)
                .overlay(shape.strokeBorder(CenitColor.cardFrame, lineWidth: 0.5))
        case .plate:
            content
                .background {
                    shape.fill(LinearGradient(stops: [
                        .init(color: type.tint(.plate), location: 0),
                        .init(color: CenitColor.plateBase, location: 0.72),
                    ], startPoint: .top, endPoint: .bottom))
                    .overlay(shape.strokeBorder(CenitColor.cardFrame.opacity(0.6), lineWidth: 0.5))
                    .cenitShadow(.plate)
                }
        case .sheet:
            content.background(CenitColor.sheet, in: shape)
        case .darkPlate:
            content
                .foregroundStyle(Color(darkPlate: CenitColor.DarkPlate.label))
                .background {
                    CSSLinearGradient(angle: .degrees(160), stops: [
                        .init(color: type.color(opacity: .darkPlate), location: 0),
                        .init(color: Color(darkPlate: CenitColor.DarkPlate.base), location: 0.58),
                    ])
                    .clipShape(shape)
                    .cenitShadow(.miniBar)
                }
        }
    }
}

/// Un degradado lineal con ángulo como en CSS (0° hacia arriba, 90° hacia la derecha), que respeta la proporción de la vista.
public struct CSSLinearGradient: View {
    public var angle: Angle
    public var stops: [Gradient.Stop]

    public init(angle: Angle, stops: [Gradient.Stop]) {
        self.angle = angle
        self.stops = stops
    }

    public var body: some View {
        GeometryReader { proxy in
            let w = proxy.size.width, h = proxy.size.height
            let s = sin(angle.radians), c = cos(angle.radians)
            // Largo de la línea del degradado en CSS.
            let length = abs(w * s) + abs(h * c)
            let dx = s * length / 2, dy = -c * length / 2
            let start = UnitPoint(x: w > 0 ? (w / 2 - dx) / w : 0, y: h > 0 ? (h / 2 - dy) / h : 0)
            let end = UnitPoint(x: w > 0 ? (w / 2 + dx) / w : 1, y: h > 0 ? (h / 2 + dy) / h : 1)
            LinearGradient(stops: stops, startPoint: start, endPoint: end)
        }
    }
}

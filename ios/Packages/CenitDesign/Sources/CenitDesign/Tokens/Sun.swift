import SwiftUI

/// El sol (unslop): uno solo, cálido como el amanecer, igual todos los días y en toda la app. Antes cada día tenía su color
/// (el jueves, lila) y teñía el sol, su halo y el cielo; ahora el sol es la única luz cálida de la pantalla y los fondos son
/// neutros. En claro, su tono profundo para que se lea sobre blanco. Nunca se pinta un cuadro ni una pista con el color del
/// sol.
extension CenitColor {
    public enum Sun {
        /// El centro: blanco cálido, igual en claro y oscuro.
        public static let core = HexColor(0xFFF6EA)
        /// El sol en oscuro: ámbar de amanecer.
        public static let dawn = HexColor(0xFFC98A)
        /// El sol en claro: su tono profundo (se lee sobre blanco).
        public static let dawnDeep = HexColor(0xC9771F)

    }

    /// El centro del sol.
    public static let sunCore = Color(Sun.core)

    /// El sol. El día ya no cambia su color (v17); `weekday` queda para quien dibuja según el día.
    public static func sun(for weekday: Int) -> Color { Color(Sun.dawn) }

    /// El tono profundo del sol, para el claro.
    public static func sunDeep(for weekday: Int) -> Color { Color(Sun.dawnDeep) }
}

// MARK: - Cielo del día (fondo A del diseño)

extension CenitColor.Sun {
    /// Una parada del degradado del cielo.
    public struct SkyStop: Sendable, Hashable {
        public let color: HexColor
        public let location: Double
    }

    /// El alto del cielo desde la orilla de arriba de la pantalla.
    public static let skyHeight: CGFloat = 640

    /// El cielo, de arriba hacia abajo: neutro (v17, unslop: el fondo no lleva color, la luz cálida la pone el sol). En
    /// oscuro un grafito apenas cálido que baja a negro; en claro un gris cálido muy claro que baja a la página.
    public static func sky(for weekday: Int, scheme: ColorScheme) -> [SkyStop] {
        if scheme == .dark {
            return [
                SkyStop(color: HexColor(0x1C1A18), location: 0),
                SkyStop(color: HexColor(0x121110), location: 0.30),
                SkyStop(color: HexColor(0x080707), location: 0.62),
                SkyStop(color: HexColor(0x000000), location: 1),
            ]
        }
        return [
            SkyStop(color: HexColor(0xF4EFE9), location: 0),
            SkyStop(color: HexColor(0xF2EEEA), location: 0.28),
            SkyStop(color: HexColor(0xEFEDEC), location: 0.55),
            SkyStop(color: CenitColor.Stage.page.light, location: 0.80),
        ]
    }

    /// La luz que sale del sol del logo y alumbra el fondo: el ámbar del sol, tenue (16 %), en oscuro; blanco al 80 % en
    /// claro.
    public static func horizon(for weekday: Int) -> DynamicHex {
        DynamicHex(light: HexColor(0xFFFFFF, opacity: 0.8), dark: dawn.opacity(0.16))
    }
}

extension CenitColor {
    /// El cielo del día como degradado vertical (de arriba hacia abajo).
    public static func sky(for weekday: Int, scheme: ColorScheme) -> LinearGradient {
        LinearGradient(stops: Sun.sky(for: weekday, scheme: scheme).map { .init(color: Color($0.color), location: $0.location) },
                       startPoint: .top, endPoint: .bottom)
    }
}

extension TrainingType {
    /// Lo que viene (Hoy v10: la pista de un día planeado): el color del tipo al 22 % en claro y al 25 % en oscuro. Es
    /// más fuerte que un tinte de fondo (6–22 %) porque es una marca, no un fondo.
    public var planned: Color {
        Color(dynamic: DynamicHex(light: hex.light.opacity(0.22), dark: hex.dark.opacity(0.25)))
    }
}

extension CenitStroke {
    /// El contorno de la pista de hoy en la semana de Hoy (v10).
    public static let todayPill: CGFloat = 1.75
}

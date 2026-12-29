import SwiftUI

/// Los radios por rol. Los controles (botones, filtros, segmentos, el buscador) son cápsula (`Capsule`), nunca un radio.
/// Ritmo: un solo radio de tarjeta, 24, y lo de adentro concéntrico, 24 − 16 = 8.
public enum CenitRadius {
    /// 2: la punta de una marca delgada (marcas de descanso, regla de peso, una barrita de gráfica de 1.5 a 3 de ancho). Así
    /// la dibuja el diseño; con 8 una marca de 2 a 12 pt de ancho se volvería píldora.
    public static let tick: CGFloat = 2
    /// 8: un tramo, una barra de gráfica, una marca chica (de 4 a 6 en el diseño).
    public static let tight: CGFloat = 8
    /// 8: una fila resaltada, una miniatura, una franja, lo que va dentro de una tarjeta (era 18, casi la curva de la
    /// tarjeta que lo contiene; ahora es concéntrico al relleno de 16).
    public static let row: CGFloat = tight
    /// 24: una tarjeta (`CenitCard`, `CenitRowGroup`).
    public static let card: CGFloat = 24
    /// La placa de lo de ahora: la misma curva de toda tarjeta (era 28).
    public static let plate: CGFloat = card
    /// 38: la hoja (`CenitSheetScreen`).
    public static let sheet: CGFloat = 38

    public static let all: [(name: String, value: CGFloat)] = [
        ("tight", tight), ("row", row), ("card", card), ("plate", plate), ("sheet", sheet),
    ]

    /// Los roles, de menor a mayor, para la galería y el documento.
    public static let roles: [(name: String, value: CGFloat)] = [
        ("tick", tick), ("tight", tight), ("row", row), ("card", card), ("plate", plate), ("sheet", sheet),
    ]
}

/// Espacio: **una sola escala estricta, 2 · 4 · 8 · 12 · 16 · 24 · 32 · 40**, y encima los roles que usan las pantallas.
///
/// Reglas (las vigila `DesignLintTests`):
/// - Una pantalla pide un **rol** (`CenitSpacing.group`), no un número ni un escalón de la escala.
/// - No se suma ni se resta a un token (`CenitSpacing.l + 2`, `-CenitSpacing.xs`). Si hace falta otro valor, es otro rol
///   escrito aquí (o una medida con nombre dentro de su componente, como `CenitShelf.padding`).
/// - Nada fuera de la escala. 14 y 30 ya no existen: la fila usa 12 (`rowPadding`) y el aire final 32 (`screenBottom`).
///
/// Cada receta es la única forma de armar su pieza.
public enum CenitSpacing {
    // MARK: Escala

    /// 2.
    public static let xxxs: CGFloat = 2
    /// 4.
    public static let xxs: CGFloat = 4
    /// 8.
    public static let xs: CGFloat = 8
    /// 12.
    public static let s: CGFloat = 12
    /// 16.
    public static let m: CGFloat = 16
    /// 24.
    public static let l: CGFloat = 24
    /// 32 (antes 30; la escala ya no tiene 30).
    public static let xl: CGFloat = 32
    /// 40 (antes 32).
    public static let xxl: CGFloat = 40

    // MARK: Roles de pantalla

    /// 16: la orilla. Margen lateral de toda pantalla.
    public static let screenMargin: CGFloat = m
    /// 24: del encabezado (`CenitScreenHeader`, `CenitPushedHeader`) a la primera sección.
    public static let headerGap: CGFloat = l
    /// 40: entre secciones de una pantalla (`CenitTabScreen`, `CenitDetailScreen`).
    public static let block: CGFloat = xxl
    /// 24: de lo de arriba de la pantalla a la marca de Entrenar en pantalla compacta. Abierto, la fila va a `group` como en
    /// toda pestaña.
    public static let brandTop: CGFloat = l
    /// 32: el aire al final de una pantalla que se desplaza (antes 30).
    public static let screenBottom: CGFloat = xl

    // MARK: Roles dentro de una sección

    /// 24: entre las partes grandes de una misma sección que no llevan título (el buscador, el filtro y la lista de un
    /// músculo; el campo y su ayuda).
    public static let stack: CGFloat = l
    /// 12: del título de sección (`CenitSectionHeader`) a su contenido (`CenitSection` ya lo pone).
    public static let group: CGFloat = s
    /// 8: entre elementos de una lista o rejilla (tarjetas de Por músculo, récords, filtros, tarjetas en columna).
    public static let item: CGFloat = xs
    /// 4: dentro de un elemento (el número y su unidad, el ícono y su texto, el destino y su ›). También la sangría con la
    /// que el texto de una raíz se alinea con el título de 34 (los encabezados la llevan).
    public static let inline: CGFloat = xxs
    /// 2: un título y su línea de apoyo, pegados ("12 ejercicios" bajo "Pecho").
    public static let line: CGFloat = xxxs
    /// 8: el punto de estado junto a su texto (el reloj mide o sigue solo).
    public static let statusDot: CGFloat = xs

    // MARK: Roles de tarjeta y fila

    /// 16: el relleno de una tarjeta (`CenitCard`), por los cuatro lados.
    public static let cardPadding: CGFloat = m
    /// 12: entre las partes de una tarjeta (la etiqueta y el número, el número y la gráfica).
    public static let cardGap: CGFloat = s
    /// 12: el relleno de arriba y abajo de una fila de lista (`CenitListRow`, antes 14). La fila de una línea no cambia:
    /// manda su alto mínimo de 60.
    public static let rowPadding: CGFloat = s
    /// 16: el relleno lateral de una fila dentro de su tarjeta (`CenitListRow`) y la sangría del separador.
    public static let rowInset: CGFloat = m

    /// 16: el relleno lateral de un control cápsula hecho a mano (el buscador, un botón de buscar). Los botones del
    /// sistema (`CapsuleButton`) ya traen el suyo.
    public static let controlPadding: CGFloat = m

    // MARK: Roles de hoja

    /// 24: el margen lateral de una hoja (`CenitSheetScreen`, antes 20): concéntrico con su radio de 38.
    public static let sheetMargin: CGFloat = l
    /// 40: de la manija a lo primero de la hoja (antes 38).
    public static let sheetTop: CGFloat = xxl
    /// 24: entre las partes de una hoja (título, contenido, botones) y el aire de abajo.
    public static let sheetGap: CGFloat = l

    // MARK: Deprecados

    /// **Deprecado**: era 14. Usa `rowPadding` (12).
    @available(*, deprecated, renamed: "rowPadding", message: "La escala ya no tiene 14: usa rowPadding (12).")
    public static let row: CGFloat = s
    /// **Deprecado**: era 30, del lenguaje v3. Entre secciones es `block` (40); el aire final, `screenBottom` (32).
    @available(*, deprecated, message: "La escala ya no tiene 30: entre secciones usa block (40); al final, screenBottom (32).")
    public static let section: CGFloat = xl

    // MARK: Listas

    /// La escala, para la galería y las pruebas.
    public static let all: [(name: String, value: CGFloat)] = [
        ("xxxs", xxxs), ("xxs", xxs), ("xs", xs), ("s", s), ("m", m), ("l", l), ("xl", xl), ("xxl", xxl),
    ]

    /// Los roles, en orden de mayor a menor, para la galería y el documento.
    public static let roles: [(name: String, value: CGFloat)] = [
        ("block", block), ("sheetTop", sheetTop), ("screenBottom", screenBottom), ("headerGap", headerGap),
        ("sheetMargin", sheetMargin), ("sheetGap", sheetGap), ("stack", stack), ("screenMargin", screenMargin), ("cardPadding", cardPadding),
        ("rowInset", rowInset), ("controlPadding", controlPadding), ("group", group), ("cardGap", cardGap), ("rowPadding", rowPadding), ("item", item),
        ("inline", inline), ("line", line),
    ]

    /// Los valores permitidos.
    public static let scale: [CGFloat] = [2, 4, 8, 12, 16, 24, 32, 40]
}

/// Alturas de control. Todo botón es cápsula.
public enum CenitButtonHeight {
    /// 60: principal de la sesión.
    public static let session: CGFloat = 60
    /// 52: principal.
    public static let primary: CGFloat = 52
    /// 44: compacto, el buscador y el mínimo para tocar algo.
    public static let compact: CGFloat = 44
    /// 40: redondo con icono (y el avatar).
    public static let round: CGFloat = 40
    /// 36: filtro, métrica y control segmentado.
    public static let filter: CGFloat = 36
    /// 32: redondo con icono dentro de una fila.
    public static let roundInRow: CGFloat = 32
    /// 44: lo mínimo que se toca (Apple). Un control más chico se agranda con `contentShape` o relleno.
    public static let minTapTarget: CGFloat = compact
    /// Lo que crece el toque de un control de `height` a cada lado para llegar a 44 (`cenitTouchTarget`). Todo control más
    /// chico que 44 (redondo de 40 o 32, segmentado de 36, stepper de 32) se toca en 44 sin cambiar cómo se ve.
    public static func touchInset(_ height: CGFloat) -> CGFloat { max(0, (minTapTarget - height) / 2) }
    /// 46: el toque de un selector. iOS dibuja las hojas flotantes al 96 % y con 44 quedaban 42 en pantalla (iPhone Air).
    /// Solo el selector: va detrás de sus vecinos y no les quita toque.
    static func selectorInset(_ height: CGFloat) -> CGFloat { max(0, (46 - height) / 2) }
    /// 56: el alto mínimo de toda fila de lista (`CenitListRow`, `cenitListRow`): el toque de 44 y aire (era 60 en unas
    /// listas y unos 44 en otras).
    public static let row: CGFloat = 56
}

/// Una sombra con su valor en claro y en oscuro. `radius` es la mitad del desenfoque del diseño (CSS).
public struct CenitShadow: Sendable, Hashable {
    public let color: DynamicHex
    public let radius: CGFloat
    public let y: CGFloat

    public init(color: DynamicHex, radius: CGFloat, y: CGFloat) {
        self.color = color
        self.radius = radius
        self.y = y
    }

    /// La placa de lo de ahora.
    public static let plate = CenitShadow(color: DynamicHex(light: HexColor(0, opacity: 0.10), dark: HexColor(0, opacity: 0.60)), radius: 20, y: 18)
    /// La miniatura del ejercicio en curso y lo que se levanta al arrastrar.
    public static let elevated = CenitShadow(color: DynamicHex(light: HexColor(0, opacity: 0.14), dark: HexColor(0, opacity: 0.45)), radius: 12, y: 10)
    /// La barra de pestañas flotante.
    public static let tabBar = CenitShadow(color: DynamicHex(light: HexColor(0, opacity: 0.12), dark: HexColor(0, opacity: 0.50)), radius: 15, y: 8)
    /// La mini barra de "sigues entrenando".
    public static let miniBar = CenitShadow(color: DynamicHex(light: HexColor(0, opacity: 0.22), dark: HexColor(0, opacity: 0.60)), radius: 17, y: 14)
    /// La placa oscura de la Live Activity y la isla expandida.
    public static let activity = CenitShadow(color: DynamicHex(light: HexColor(0, opacity: 0.26), dark: HexColor(0, opacity: 0.50)), radius: 22, y: 18)
    /// La hoja (hacia arriba).
    public static let sheet = CenitShadow(color: DynamicHex(light: HexColor(0, opacity: 0.10), dark: HexColor(0, opacity: 0.50)), radius: 15, y: -10)
    /// La opción elegida de una lista ("¿Qué buscas?").
    public static let choice = CenitShadow(color: DynamicHex(light: HexColor(0, opacity: 0.08), dark: HexColor(0, opacity: 0.40)), radius: 15, y: 10)
    /// El segmento elegido de un control segmentado y la pastilla del interruptor.
    public static let segment = CenitShadow(color: DynamicHex(light: HexColor(0, opacity: 0.15), dark: HexColor(0, opacity: 0.30)), radius: 2, y: 1)
    /// La tarjeta levantada del escenario, de cerca (solo en claro).
    public static let raisedNear = CenitShadow(color: CenitColor.Stage.raisedNear, radius: 1, y: 1)
    /// La tarjeta levantada del escenario, de lejos (solo en claro).
    public static let raisedFar = CenitShadow(color: CenitColor.Stage.raisedFar, radius: 9, y: 6)
}

extension View {
    /// Aplica una sombra del sistema.
    public func cenitShadow(_ shadow: CenitShadow) -> some View {
        self.shadow(color: shadow.color.color, radius: shadow.radius, x: 0, y: shadow.y)
    }

    /// Las dos sombras de una tarjeta levantada del escenario (la tarjeta y el arte de Empezar rápido).
    public func cenitRaisedShadow() -> some View {
        cenitShadow(.raisedNear).cenitShadow(.raisedFar)
    }
}

/// Cuánto puede encogerse un texto para caber en su renglón (`minimumScaleFactor`), por rol (al pasar Hoy por el sistema:
/// había cinco números sueltos).
public enum CenitShrink {
    /// 0.85: casi nada; un título que no debe verse más chico que sus vecinos.
    public static let slight: CGFloat = 0.85
    /// 0.8: lo normal para una frase o etiqueta de un renglón.
    public static let standard: CGFloat = 0.8
    /// 0.7: un número o nombre en una columna angosta.
    public static let tight: CGFloat = 0.7
    /// 0.6: una cifra grande que tiene que caber entera.
    public static let number: CGFloat = 0.6
    /// 0.5: lo último antes de cortar (relojes, tarjetas diminutas).
    public static let last: CGFloat = 0.5
}

/// Grosores de línea por rol.
public enum CenitStroke {
    /// 0.5: media línea. Separadores entre filas, el filo de una tarjeta (`CenitColor.separator`, `cardFrame`).
    public static let separator: CGFloat = 0.5
    /// 1: el contorno de un botón `.outline` y de una marca de 1 pt.
    public static let outline: CGFloat = 1
    /// Contorno de lo que toca o lo pendiente.
    public static let hairline: CGFloat = 1.5
    /// Contorno de lo de ahora.
    public static let now: CGFloat = 2
    /// La curva del pulso.
    public static let curve: CGFloat = 3
    /// La raya de la meta.
    public static let goal: CGFloat = 2
    /// El marco del color de la rutina en la tarjeta del día que toca entrenar.
    public static let today: CGFloat = 4
}

/// Los cuatro patrones hápticos. El vocabulario es corto a propósito.
public enum CenitHaptic: String, Sendable {
    /// Se registró una serie.
    case tick
    /// Terminó el descanso o bajó el pulso.
    case ready
    /// Superserie: pasa al siguiente ejercicio sin descanso.
    case noRest
    /// Récord personal.
    case record
}

/// El vocabulario de movimiento (auditoría): seis movimientos con nombre, como los roles de letra y de espacio. Ninguna
/// pantalla escribe una curva suelta (la guardia lo revisa en `Features`); elige uno de estos por lo que pasa, no por cómo
/// se ve.
///
/// | Nombre      | Valor                          | Para qué                                   |
/// |-------------|--------------------------------|--------------------------------------------|
/// | `press`     | 0.1 s, salida rápida           | Hundir un botón                            |
/// | `tick`      | resorte 0.3 s, rebote 0.15     | Marcar, elegir, llenar un punto            |
/// | `settle`    | resorte 0.4 s, sin rebote      | Un panel cambia, algo se despliega         |
/// | `travel`    | resorte 0.5 s, sin rebote      | Zoom, cambiar de pantalla                  |
/// | `celebrate` | resorte 0.6 s, rebote 0.3      | Solo récords y el Fin                      |
/// | `count` | salida suave 0.5 s | Una cifra que cuenta al llegar |
/// | `reduced`   | fundido 0.15 s                 | Todo, con Reducir movimiento               |
///
/// Con Reducir movimiento se usa `CenitMotion.animation(_:reduceMotion:)`: devuelve `reduced` (solo un fundido corto), y
/// `CenitMotion.transition(_:reduceMotion:)` cambia cualquier entrada por un fundido.
public enum CenitMotion {
    /// Hundir un botón: 0.1 s, salida rápida.
    public static let press = Animation.easeOut(duration: 0.1)
    /// Marcar, elegir, llenar un punto: resorte de 0.3 s con rebote 0.15.
    public static let tick = Animation.spring(duration: 0.3, bounce: 0.15)
    /// Un panel cambia o algo se despliega: resorte de 0.4 s sin rebote.
    public static let settle = Animation.spring(duration: 0.4, bounce: 0)
    /// Zoom o cambio de pantalla: resorte de 0.5 s sin rebote.
    public static let travel = Animation.spring(duration: 0.5, bounce: 0)
    /// Solo récords y el Fin: resorte de 0.6 s con rebote 0.3.
    public static let celebrate = Animation.spring(duration: 0.6, bounce: 0.3)
    /// Una cifra que sube desde cero al verla por primera vez en el día: salida suave de 0.5 s.
    public static let count = Animation.easeOut(duration: 0.5)
    /// Con Reducir movimiento, todo: un fundido de 0.15 s.
    public static let reduced = Animation.easeInOut(duration: 0.15)

    /// El único respaldo de Reducir movimiento: el movimiento pedido o, si la persona pidió reducirlo, `reduced`.
    public static func animation(_ animation: Animation, reduceMotion: Bool) -> Animation {
        let chosen = reduceMotion ? reduced : animation
        #if DEBUG
        if slowdown > 1 { return chosen.speed(1 / slowdown) }
        #endif
        return chosen
    }

    #if DEBUG
    /// Solo pruebas (`-cenitLento 12`): cuántas veces más despacio se mueve todo, para mirar a media animación.
    nonisolated(unsafe) public static var slowdown: Double = 1
    #endif

    /// La entrada o salida pedida o, con Reducir movimiento, solo un fundido.
    public static func transition(_ transition: AnyTransition, reduceMotion: Bool) -> AnyTransition {
        reduceMotion ? .opacity : transition
    }
}

/// Los dos anchos de lectura en tamaño regular (Duo abierto): `form` para formularios (Bienvenida, Importar, Nuevo
/// ejercicio) y `reading` para lo demás (Fin, Tú, Ajustes, Chat, Rutinas, Programa). Hoy es aparte.
public enum CenitWidth {
    /// Formularios: 560.
    public static let form: CGFloat = 560
    /// Lectura: 720.
    public static let reading: CGFloat = 720
    /// Hoy en tamaño regular: 640, entre los dos.
    public static let today: CGFloat = 640
}

/// Transparencias con nombre: ninguna `.opacity(0.x)` suelta en las pantallas. Las de un solo componente viven en ese
/// componente con su nombre.
public enum CenitAlpha {
    /// Un rastro apenas visible (el día al que vas a soltar en la semana): 0.06.
    public static let trace: Double = 0.06
    /// El fondo teñido de una pastilla: 0.14.
    public static let tint: Double = 0.14
    /// El fondo teñido de lo elegido: 0.18.
    public static let tintSelected: Double = 0.18
    /// La sombra de lo que se levanta al arrastrar: 0.3.
    public static let lift: Double = 0.3
    /// Lo pendiente o lo de fondo con el color del tipo: 0.35.
    public static let soft: Double = 0.35
    /// Un control apagado: 0.4.
    public static let disabled: Double = 0.4
    /// Una línea guía, una marca a medias o lo que ya pasó: 0.5.
    public static let half: Double = 0.5
    /// Un contorno o una línea base atenuados: 0.6.
    public static let muted: Double = 0.6
    /// Una línea punteada de referencia: 0.7.
    public static let guide: Double = 0.7
    /// Un botón mientras se aprieta: 0.7.
    public static let pressed: Double = 0.7
    /// Un texto secundario sobre la foto o el color: 0.8.
    public static let secondary: Double = 0.8
    /// El velo a media altura sobre una foto: 0.85.
    public static let scrimSoft: Double = 0.85
    /// El velo al pie de una foto: 0.9.
    public static let scrim: Double = 0.9
}

/// Los arrastres: cuánto se mueve el dedo antes de que cuente, y lo que se levanta crece, sube y deja sombra.
public enum CenitDrag {
    /// Cuánto crece lo que se levanta: 1.1.
    public static let liftScale: CGFloat = 1.1
    /// Cuánto sube: 6 pt.
    public static let liftOffset: CGFloat = 6
    /// El desenfoque y la caída de su sombra: 8 pt.
    public static let liftShadow: CGFloat = 8
    /// Lo que hay que mover el dedo para que un deslizamiento de fila empiece: 20 pt.
    public static let rowSwipeStart: CGFloat = 20
    /// Lo que hay que mover el dedo para que un deslizamiento de semana empiece (24 pt) y cuenta (40 pt).
    public static let pageSwipeStart: CGFloat = 24
    public static let pageSwipeCommit: CGFloat = 40
    /// Lo que hay que mover el dedo para arrastrar la regla de fuerza: 4 pt.
    public static let rulerStart: CGFloat = 4
}

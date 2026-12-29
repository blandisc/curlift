import SwiftUI

/// Los colores neutros del lenguaje v3. El color de verdad solo lo lleva el tipo de entrenamiento (`TrainingType`).
///
/// Cada token tiene su valor en claro y en oscuro y se resuelve solo con la apariencia. Valores tomados del diseño
/// (`Sistema3`, `HoyV9`, `SesionV10`, `FinV3`).
public enum CenitColor {
    // MARK: Hex de cada token (fuente única; las pruebas los verifican)

    public enum Hex {
        /// En una hoja en oscuro, el fondo elevado del sistema (#1C1C1E) en vez de negro puro.
        public static let background = DynamicHex(light: 0xF2F2F7, dark: 0x000000, elevatedDark: 0x1C1C1E)
        /// En una hoja en oscuro sube un tono (#2C2C2E) para contrastar con el fondo gris.
        public static let card = DynamicHex(light: 0xFFFFFF, dark: 0x141416, elevatedDark: 0x2C2C2E)
        public static let fill = DynamicHex(light: 0xEDEDF2, dark: 0x26262A, elevatedDark: 0x3A3A3C)
        /// La página de toda raíz de pestaña (Entrenar, Biblioteca, Progreso y Tú): gris #ECECF1 en claro, negro en
        /// oscuro y, en la hoja de Tú, el gris elevado #1C1C1E. Es la de Entrenar (`CenitColor.Stage.page`).
        public static let page = DynamicHex(light: 0xECECF1, dark: 0x000000, elevatedDark: 0x1C1C1E)
        /// El relleno gris sobre la página: en claro baja un tono (#E3E3E8) porque `fill` (#EDEDF2) casi no se distingue
        /// del gris de la página; en oscuro es el mismo `fill`. Se usa con `CenitFill()`, que lo elige solo.
        public static let pageFill = DynamicHex(light: 0xE3E3E8, dark: 0x26262A, elevatedDark: 0x3A3A3C)
        public static let label = DynamicHex(light: 0x000000, dark: 0xFFFFFF)
        /// El texto gris sobre un relleno gris (el texto de ayuda del buscador): la secundaria sube al 78 % en claro para
        /// pasar 4.5:1 sobre `pageFill` (#E3E3E8), donde la de 74 % quedaba a 4.4:1. En oscuro es la secundaria.
        public static let secondaryOnFill = DynamicHex(light: HexColor(0x3C3C43, opacity: 0.78), dark: HexColor(0xEBEBF5, opacity: 0.64),
                                                       strongLight: HexColor(0x3C3C43), strongDark: HexColor(0xEBEBF5, opacity: 0.88))
        /// Etiqueta secundaria del sistema. En claro va al 74 % (el diseño dice 72 %) para pasar el contraste AA sobre el
        /// fondo.
        public static let secondaryLabel = DynamicHex(light: HexColor(0x3C3C43, opacity: 0.74), dark: HexColor(0xEBEBF5, opacity: 0.64),
                                                      strongLight: HexColor(0x3C3C43), strongDark: HexColor(0xEBEBF5, opacity: 0.88))
        /// El gris del hilo y del marco en descanso: la secundaria sobre la página, ya sin transparencia. Donde dos hebras se
        /// enciman, un gris transparente se veía casi blanco.
        public static let quietThread = DynamicHex(light: HexColor(0x6A6A70), dark: HexColor(0x96969D),
                                                   strongLight: HexColor(0x3C3C43), strongDark: HexColor(0xCFCFD8))
        /// La terciaria queda en 2:1, para adornos. Con «Aumentar contraste» pasa a 4.5:1 y se lee como texto.
        public static let tertiaryLabel = DynamicHex(light: HexColor(0x3C3C43, opacity: 0.40), dark: HexColor(0xEBEBF5, opacity: 0.32),
                                                     strongLight: HexColor(0x3C3C43, opacity: 0.80), strongDark: HexColor(0xEBEBF5, opacity: 0.68))
        public static let separator = DynamicHex(light: HexColor(0x3C3C43, opacity: 0.18), dark: HexColor(0xFFFFFF, opacity: 0.10),
                                                 strongLight: HexColor(0x3C3C43, opacity: 0.54), strongDark: HexColor(0xFFFFFF, opacity: 0.40))
        /// Rojo: solo para quitar o borrar.
        public static let destructive = DynamicHex(light: 0xD70015, dark: 0xFF6961)
        /// Ámbar de aviso que no asusta: el reloj sigue solo, sin el iPhone.
        public static let caution = DynamicHex(light: 0x9A5B00, dark: 0xF5C27A)
        /// Base de la placa (debajo del tinte del tipo).
        public static let plateBase = DynamicHex(light: 0xFFFFFF, dark: 0x18181B, elevatedDark: 0x2C2C2E)
        /// Hoja: blanco en claro; en oscuro, el gris elevado del sistema (#1C1C1E, como `secondarySystemBackground`).
        public static let sheet = DynamicHex(light: 0xFFFFFF, dark: 0x1C1C1E)
        /// Filo de media línea de la tarjeta.
        public static let cardFrame = DynamicHex(light: HexColor(0x000000, opacity: 0.08), dark: HexColor(0xFFFFFF, opacity: 0.10))
        /// Fondo de los chips dentro de la placa (descanso, nota).
        public static let chip = DynamicHex(light: HexColor(0x000000, opacity: 0.05), dark: HexColor(0xFFFFFF, opacity: 0.08))
        public static let tabBar = DynamicHex(light: HexColor(0xFFFFFF, opacity: 0.80), dark: HexColor(0x1E1E20, opacity: 0.76))
        public static let tabSelected = DynamicHex(light: HexColor(0x000000, opacity: 0.06), dark: HexColor(0xFFFFFF, opacity: 0.12))
        public static let scrim = DynamicHex(light: HexColor(0x000000, opacity: 0.25), dark: HexColor(0x000000, opacity: 0.60))
        /// El aviso de deshacer: casi negro en claro, casi blanco en oscuro.
        public static let toast = DynamicHex(light: 0x1C1C1E, dark: 0x2C2C30) // Oscuro, no compite con el principal
        public static let onToast = DynamicHex(light: 0xFFFFFF, dark: 0xF2F2F7)
        /// La cápsula del botón del aviso cuando abre algo ("Corregir"): la letra del aviso al 16 % en claro (blanco sobre
        /// casi negro) y al 8 % en oscuro (negro sobre casi blanco).
        public static let toastAction = DynamicHex(light: HexColor(0xFFFFFF, opacity: 0.16), dark: HexColor(0xFFFFFF, opacity: 0.12))
        /// La pastilla del interruptor (siempre blanca, como la del sistema).
        public static let toggleThumb = DynamicHex(light: 0xFFFFFF, dark: 0xFFFFFF)
        /// La etiqueta sobre una imagen ("Hoy", "Sáb" en la tarjeta de una rutina): negro al 45 % y letra blanca.
        public static let imageLabel = DynamicHex(light: HexColor(0x000000, opacity: 0.45), dark: HexColor(0x000000, opacity: 0.45))
        public static let onImageLabel = DynamicHex(light: 0xFFFFFF, dark: 0xFFFFFF)
    }

    /// Los grises de las gráficas de Tu progreso y Cómo vas. Las gráficas van en negro y gris con énfasis: el color de una
    /// rutina nunca codifica un dato (morado y azul no se distinguen con daltonismo ni a simple vista); solo va como punto
    /// de identidad junto a un nombre.
    public enum Chart {
        /// La pista: negro al 8 % en claro, blanco al 12 % en oscuro.
        public static let track = DynamicHex(light: HexColor(0x000000, opacity: 0.08), dark: HexColor(0xFFFFFF, opacity: 0.12))
        /// El gris medio de lo que no es el énfasis (semanas fuera de la racha, músculos que ya llegan).
        public static let muted = DynamicHex(light: HexColor(0x000000, opacity: 0.24), dark: HexColor(0xFFFFFF, opacity: 0.32))
        /// Lo planeado que falta en el medidor de la semana.
        public static let projected = DynamicHex(light: HexColor(0x000000, opacity: 0.28), dark: HexColor(0xFFFFFF, opacity: 0.35))
    }

    /// La tarjeta de hoy como portada (7B): el velo oscuro sobre la foto, donde va el texto. Igual en claro y oscuro (el
    /// texto de encima siempre es claro).
    public enum Hero {
        /// El velo termina en el tono de la tarjeta (#141416), no en negro, para que la portada no se funda con la página.
        public static let scrim = DynamicHex(light: HexColor(0x141416), dark: HexColor(0x141416))
    }

    /// El color de Cómo vas: dos tonos que se distinguen por lo claro, no solo por el matiz (la regla de daltonismo del 31
    /// oct sigue: el color de una rutina nunca codifica un dato). Lila para lo que va bien (tu fuerza, lo que ya llega);
    /// ámbar para lo que falta y la racha. Los dos pasan 4.5:1 como texto en su fondo.
    public enum Progress {
        public static let strong = DynamicHex(light: HexColor(0x5B45B0), dark: HexColor(0xCDBCFF))
        public static let due = DynamicHex(light: HexColor(0x9A4F0C), dark: HexColor(0xFFD4A3))
        /// Tu avance en Entrenar: un solo ámbar para los días hechos, hoy, la semana y la racha. El color dice "vas
        /// avanzando"; ya no hay un color por rutina en la semana.
        public static let advance = DynamicHex(light: HexColor(0x9A4F0C), dark: HexColor(0xF5C27A))
        /// "3 de 5 entrenamientos": menta, distinto del lila de Tu fuerza y del ámbar de la racha y de los días.
        public static let week = DynamicHex(light: HexColor(0x2F7A44), dark: HexColor(0x8FD19E))
        /// Lo que se pasa del tope: el coral de "de más", junto al ámbar de lo que falta y la menta de lo parejo.
        public static let over = DynamicHex(light: HexColor(0xB8432F), dark: HexColor(0xFF8A80))
        /// Lo que va encima del ámbar (la palomita de un día hecho).
        public static let onAdvance = DynamicHex(light: HexColor(0xFFFFFF), dark: HexColor(0x1A140C))
    }

    /// Los colores de tema de las filas de Cómo vas: el ícono en su color y el círculo en ese color tenue. Nombran la fila;
    /// no codifican un dato.
    public enum Topic {
        public static let records = DynamicHex(light: HexColor(0x96660A), dark: HexColor(0xF2C66D))
        public static let muscles = DynamicHex(light: HexColor(0x2F7A44), dark: HexColor(0x8FD19E))
        /// Las series que faltan por hacer: el mismo verde, casi apagado (Inicio).
        public static let musclesAhead = DynamicHex(light: HexColor(0xCFE3D5), dark: HexColor(0x2C3A30))
        public static let weekly = DynamicHex(light: HexColor(0x2A5FB8), dark: HexColor(0x8DB8FF))
        public static let history = DynamicHex(light: HexColor(0x1F7A70), dark: HexColor(0x7FD3C9))
        public static let body = DynamicHex(light: HexColor(0xA8395A), dark: HexColor(0xF3A0B5))
        public static let program = DynamicHex(light: HexColor(0xA4541A), dark: HexColor(0xFFB37A))

        /// El color del récord en toda la app: el dorado de Récords, igual en la sesión, el Fin, Historial y Tus récords.
        /// Antes cada pantalla lo pintaba con el color de la rutina.
        public static var record: Color { Color(dynamic: records) }
        /// El círculo detrás del ícono: el color al 10 % en claro y al 16 % en oscuro.
        public static func circle(_ color: DynamicHex) -> DynamicHex {
            DynamicHex(light: color.light.opacity(0.10), dark: color.dark.opacity(0.16))
        }
    }

    /// El descanso por tiempo en Ajustes: el aro que se vacía. Terracota: no se confunde con el ámbar de lo que falta
    /// atender ni con la lila de la fuerza.
    public enum Rest {
        public static let line = DynamicHex(light: HexColor(0xB8532A), dark: HexColor(0xE08A68))
    }

    /// La escala de intensidad: los mismos cinco colores para el esfuerzo (Fácil → Al límite) y las zonas de pulso (1 → 5),
    /// como en Entrenamiento de Apple: azul, verde, amarillo, naranja y rojo. No dependen de la rutina. El pulso se dibuja
    /// en el rojo del último nivel. El amarillo es limón (#E0E66E; en claro #767C0C), lejos del oro de los récords
    /// (`Topic.records`); antes #F2D16D casi era ese oro.
    public enum Intensity {
        public static let levels: [DynamicHex] = [
            DynamicHex(light: HexColor(0x1F7FC2), dark: HexColor(0x6EC6FF)),
            DynamicHex(light: HexColor(0x2F7A44), dark: HexColor(0x8FD19E)),
            DynamicHex(light: HexColor(0x767C0C), dark: HexColor(0xE0E66E)),
            DynamicHex(light: HexColor(0xC4601A), dark: HexColor(0xFFA45C)),
            DynamicHex(light: HexColor(0xC93838), dark: HexColor(0xFF6161)),
        ]

        /// El color del nivel `i` (0 a 4); fuera de rango, el más cercano.
        public static func color(_ i: Int) -> Color { levels[min(max(i, 0), levels.count - 1)].color }

        /// El pulso: el rojo del último nivel.
        public static var pulse: Color { color(levels.count - 1) }
    }

    /// La foto de una rutina como escenario (Detalle de rutina): en oscuro se funde hacia #141416 y lleva un filo de luz de
    /// 0.5 pt abajo y a los lados con su sombra, para que se note como tarjeta sobre el negro; en claro, oscurece abajo para
    /// el texto.
    public enum RoutineStage {
        public static let fade = DynamicHex(light: HexColor(0x000000, opacity: 0.6), dark: HexColor(0x141416))
        public static let bottomEdge = DynamicHex(light: HexColor(0xFFFFFF, opacity: 0), dark: HexColor(0xFFFFFF, opacity: 0.18))
        public static let sideEdge = DynamicHex(light: HexColor(0xFFFFFF, opacity: 0), dark: HexColor(0xFFFFFF, opacity: 0.063))
        public static let shadow = DynamicHex(light: HexColor(0x000000, opacity: 0.10), dark: HexColor(0x000000, opacity: 0.8))
    }

    /// Los discos de la barra dibujada: los colores de competencia, por peso en kilos, para que el dibujo se parezca a la
    /// barra del gimnasio. Igual en claro y oscuro; `onLight` es el número sobre un disco claro.
    public enum Plate {
        public static let red = HexColor(0xD9483B)
        public static let blue = HexColor(0x2F6FD6)
        public static let yellow = HexColor(0xF2C230)
        public static let green = HexColor(0x3E9E5C)
        public static let white = HexColor(0xF2F2F2)
        public static let steel = HexColor(0xD8D8DE)
        public static let bar = HexColor(0x636366)
        public static let onDark = HexColor(0xFFFFFF)
        public static let onLight = HexColor(0x1C1C1E)
    }

    /// Placa oscura: fuera de la app (mini barra, Live Activity, isla). Igual en claro y oscuro.
    public enum DarkPlate {
        public static let base = HexColor(0x0E0E10)
        /// La isla: negro puro.
        public static let island = HexColor(0x000000)
        public static let label = HexColor(0xFFFFFF)
        public static let secondary = HexColor(0xEBEBF5, opacity: 0.70)
        public static let tertiary = HexColor(0xEBEBF5, opacity: 0.50)
        public static let track = HexColor(0xFFFFFF, opacity: 0.16)
        public static let pending = HexColor(0xFFFFFF, opacity: 0.35)
        public static let thumb = HexColor(0x232327)
        public static let row = HexColor(0xFFFFFF, opacity: 0.06)
        public static let ghostButton = HexColor(0xFFFFFF, opacity: 0.14)
        public static let button = HexColor(0xFFFFFF)
        public static let buttonLabel = HexColor(0x000000)
        public static let hairline = HexColor(0xFFFFFF, opacity: 0.08)
    }

    // MARK: Colores listos para usar

    public static let background = Hex.background.color
    public static let card = Hex.card.color
    public static let fill = Hex.fill.color
    public static let page = Hex.page.color
    public static let pageFill = Hex.pageFill.color
    public static let label = Hex.label.color
    public static let secondaryOnFill = Hex.secondaryOnFill.color
    public static let secondaryLabel = Hex.secondaryLabel.color
    public static let quietThread = Hex.quietThread.color
    public static let tertiaryLabel = Hex.tertiaryLabel.color
    public static let separator = Hex.separator.color
    public static let destructive = Hex.destructive.color
    public static let caution = Hex.caution.color
    public static let plateBase = Hex.plateBase.color
    public static let sheet = Hex.sheet.color
    public static let cardFrame = Hex.cardFrame.color
    public static let chip = Hex.chip.color
    public static let tabBar = Hex.tabBar.color
    public static let tabSelected = Hex.tabSelected.color
    public static let scrim = Hex.scrim.color
    public static let toggleThumb = Hex.toggleThumb.color
    public static let toast = Hex.toast.color
    public static let onToast = Hex.onToast.color
    public static let toastAction = Hex.toastAction.color
    /// El descanso en la Live Activity y la isla, en el lila del descanso, sobre la placa oscura.
    public static let restOnPlate = Color(dynamic: DynamicHex(light: Progress.strong.dark, dark: Progress.strong.dark))
    /// «Deshacer» en lila claro sobre el aviso oscuro (en los dos modos el aviso es oscuro).
    public static let onToastAction = Color(dynamic: DynamicHex(light: Progress.strong.dark, dark: Progress.strong.dark))
    public static let imageLabel = Hex.imageLabel.color
    public static let onImageLabel = Hex.onImageLabel.color

    /// Lo principal invierte: negro en claro, blanco en oscuro. Su texto va en el color del fondo.
    public static let primaryAction = Hex.label.color
    public static let onPrimaryAction = DynamicHex(light: 0xFFFFFF, dark: 0x000000).color

    /// Todos los tokens neutros con su nombre (galería y pruebas).
    public static let all: [(name: String, token: DynamicHex)] = [
        ("background", Hex.background), ("card", Hex.card), ("fill", Hex.fill),
        ("label", Hex.label), ("secondaryLabel", Hex.secondaryLabel), ("tertiaryLabel", Hex.tertiaryLabel),
        ("separator", Hex.separator), ("destructive", Hex.destructive),
        ("caution", Hex.caution),
    ]
}

extension Color {
    public init(darkPlate c: HexColor) { self.init(c) }
}

import SwiftUI

// Los colores de las capas de Hoy y Entrenar: el escenario (`Stage`), las repisas (`Shelf`) y la escalera de un programa
// (`Ladder`). Vivían junto a su componente (Stage.swift, Shelf.swift, LadderPieces.swift); se mudaron a Tokens/ para que
// ningún hex quede fuera de los tokens (regla `color-crudo` de la guardia). Los valores no cambiaron.

extension CenitColor {
    /// Los colores del escenario y de las tarjetas con profundidad.
    public enum Stage {
        /// La página detrás del escenario: gris en claro, negro en oscuro. Es la página de toda pestaña (`CenitColor.Hex.page`).
        public static let page = CenitColor.Hex.page
        /// El escenario: blanco casi puro en claro; en oscuro, vidrio (blanco al 4 % arriba y al 2 % abajo).
        /// En claro, vidrio translúcido: el material del sistema más blanco al 45 % (deja ver el cielo del día y deja el
        /// texto secundario en 4.5:1).
        public static let top = DynamicHex(light: HexColor(0xFFFFFF, opacity: 0.45), dark: HexColor(0xFFFFFF, opacity: 0.043))
        public static let bottom = DynamicHex(light: HexColor(0xFFFFFF, opacity: 0.45), dark: HexColor(0xFFFFFF, opacity: 0.02))
        /// Con Reducir transparencia: el escenario sólido (casi blanco en claro; el vidrio oscuro sobre negro en oscuro).
        public static let solid = DynamicHex(light: 0xFAFAFC, dark: 0x0B0B0C)
        /// El filo de luz de 0.5 pt en la orilla de abajo del escenario: blanco al 80 % en claro y al 8 % en oscuro.
        public static let edge = DynamicHex(light: HexColor(0xFFFFFF, opacity: 0.8), dark: HexColor(0xFFFFFF, opacity: 0.08))
        /// La sombra hacia abajo: 0 12 32 negro al 6 % en claro; 0 24 48 al 50 % en oscuro.
        public static let shadow = DynamicHex(light: HexColor(0x000000, opacity: 0.06), dark: HexColor(0x000000, opacity: 0.5))
        /// Lo que va sobre el escenario sin ser tarjeta (el avatar): #EDEDF2 en claro, blanco al 8 % en oscuro.
        public static let chip = DynamicHex(light: HexColor(0xEDEDF2), dark: HexColor(0xFFFFFF, opacity: 0.08))
        /// La tarjeta con profundidad: blanca en claro; en oscuro, un degradado leve de #1A1A1E a #141416.
        public static let raisedTop = DynamicHex(light: 0xFFFFFF, dark: 0x1A1A1E)
        public static let raisedBottom = DynamicHex(light: 0xFFFFFF, dark: 0x141416)
        /// El filo de luz de 0.5 pt arriba de la tarjeta (solo en oscuro).
        public static let raisedEdge = DynamicHex(light: HexColor(0xFFFFFF, opacity: 0), dark: HexColor(0xFFFFFF, opacity: 0.08))
        /// El cierre de la tarjeta: un filo de 0.5 pt en todo el contorno que se marca más abajo. Solo en oscuro, donde la
        /// tarjeta se funde en negro.
        public static let raisedOutline = DynamicHex(light: HexColor(0xFFFFFF, opacity: 0), dark: HexColor(0xFFFFFF, opacity: 0.05))
        public static let raisedClose = DynamicHex(light: HexColor(0xFFFFFF, opacity: 0), dark: HexColor(0xFFFFFF, opacity: 0.12))
        /// La sombra doble de la tarjeta (solo en claro): 0 1 2 al 5 % y 0 6 18 al 4 %.
        public static let raisedNear = DynamicHex(light: HexColor(0x000000, opacity: 0.05), dark: HexColor(0x000000, opacity: 0))
        public static let raisedFar = DynamicHex(light: HexColor(0x000000, opacity: 0.04), dark: HexColor(0x000000, opacity: 0))
    }
}

extension CenitColor {
    /// Los colores de las repisas.
    public enum Shelf {
        /// La primera repisa: en oscuro un degradado de #121214 a #0A0A0B; en claro #F4F4F8.
        public static let firstTop = DynamicHex(light: 0xF4F4F8, dark: 0x121214)
        public static let firstBottom = DynamicHex(light: 0xF4F4F8, dark: 0x0A0A0B)
        /// La segunda, un tono más cerca: en oscuro de #18181B a #0E0E10; en claro #FAFAFC.
        public static let secondTop = DynamicHex(light: 0xFAFAFC, dark: 0x18181B)
        public static let secondBottom = DynamicHex(light: 0xFAFAFC, dark: 0x0E0E10)
        /// El filo de luz de 0.5 pt arriba: blanco al 10 % en oscuro, blanco en claro.
        public static let edge = DynamicHex(light: HexColor(0xFFFFFF), dark: HexColor(0xFFFFFF, opacity: 0.1))
        /// La sombra hacia arriba: 0 −12 28 negro al 60 % en oscuro; 0 −8 24 al 5 % en claro.
        public static let shadow = DynamicHex(light: HexColor(0x000000, opacity: 0.05), dark: HexColor(0x000000, opacity: 0.6))
        /// Las tarjetas dentro de una repisa suben un tono en oscuro: de #202024 a #18181B (en claro siguen blancas).
        public static let raisedTop = DynamicHex(light: 0xFFFFFF, dark: 0x202024)
        public static let raisedBottom = DynamicHex(light: 0xFFFFFF, dark: 0x18181B)
    }
}

extension CenitColor {
    /// El marco del arte de una rutina en chico (inicio rápido A): las portadas son luz cobre sobre negro, así que su
    /// ventana es negra en claro y en oscuro, con un filo de luz arriba y un cierre tenue abajo, como una tarjeta.
    public enum Art {
        /// El negro de las portadas (lo que se ve si la imagen no llena, y la base de Libre).
        public static let base = DynamicHex(light: 0x0B0B0C, dark: 0x0B0B0C)
        /// La tinta de un glifo dibujado sobre ese negro (Libre): blanco al 82 %.
        public static let ink = DynamicHex(light: HexColor(0xFFFFFF, opacity: 0.82), dark: HexColor(0xFFFFFF, opacity: 0.82))
        /// El filo de arriba (luz) y el de abajo (cierre), de 0.5 pt.
        public static let edgeTop = DynamicHex(light: HexColor(0xFFFFFF, opacity: 0.22), dark: HexColor(0xFFFFFF, opacity: 0.16))
        public static let edgeBottom = DynamicHex(light: HexColor(0x000000, opacity: 0.10), dark: HexColor(0xFFFFFF, opacity: 0.05))
        /// La luz interior: blanco muy tenue que baja desde arriba (sin brillo).
        public static let innerLight = DynamicHex(light: HexColor(0xFFFFFF, opacity: 0.07), dark: HexColor(0xFFFFFF, opacity: 0.06))
    }
}

extension CenitColor {
    /// Los colores de la escalera, las casillas y las barritas.
    public enum Ladder {
        /// La pista: la semana de descarga y el fondo de las barritas (negro al 5 % en claro, blanco al 7 % en oscuro).
        public static let track = DynamicHex(light: HexColor(0x000000, opacity: 0.05), dark: HexColor(0xFFFFFF, opacity: 0.07))
        /// Las semanas que vienen (13 % y 15 %).
        public static let upcoming = DynamicHex(light: HexColor(0x000000, opacity: 0.13), dark: HexColor(0xFFFFFF, opacity: 0.15))
        /// La escalera de un programa que no has empezado (20 % y 25 %).
        public static let preview = DynamicHex(light: HexColor(0x000000, opacity: 0.20), dark: HexColor(0xFFFFFF, opacity: 0.25))
        /// Una casilla apagada (4 % y 6 %).
        public static let off = DynamicHex(light: HexColor(0x000000, opacity: 0.04), dark: HexColor(0xFFFFFF, opacity: 0.06))
    }
}

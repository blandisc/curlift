import SwiftUI

// La letra del Apple Watch (lote 3): cuatro letras, ninguna más. Viven entre los tokens (como `WatchMetrics`): las pantallas
// del reloj no escriben `.font(.system(size))`, y la excepción genérica «diseño: libre» ya no vale en el reloj
// (`design-lint.py`, regla `excepcion-reloj`).
//
//   watchFigure   todo número grande: el héroe, «× 10», la cuenta, las opciones de la duda, «Corregir», los minutos
//   watchTitle    el título (19 · 21 · 22): el ejercicio, «Descanso», «Terminaste», el nombre de la rutina
//   watchReading  la lectura y los botones (16 · 17 · 18)
//   watchNote     la nota (14 · 15), solo fuera del entrenamiento: lo de abajo en las listas y el inicio
extension Font {
    /// Las cifras del reloj: SF Compact Rounded seminegrita, dígitos de ancho fijo. Una sola letra para todo número grande.
    public static func watchFigure(_ size: CGFloat) -> Font {
        .system(size: size, weight: .semibold, design: .rounded).monospacedDigit()
    }

    /// El título del reloj: SF Compact seminegrita.
    public static func watchTitle(_ size: CGFloat) -> Font {
        .system(size: size, weight: .semibold).monospacedDigit()
    }

    /// La lectura y los botones del reloj: SF Compact seminegrita, cifras de ancho fijo.
    public static func watchReading(_ size: CGFloat) -> Font {
        .system(size: size, weight: .semibold).monospacedDigit()
    }

    /// El número de «−30» y «+30», más delgado que «Seguir».
    public static func watchTrio(_ size: CGFloat) -> Font {
        .system(size: size, weight: .medium).monospacedDigit()
    }

    /// La nota del reloj: SF Compact regular, cifras de ancho fijo.
    public static func watchNote(_ size: CGFloat) -> Font {
        .system(size: size).monospacedDigit()
    }
}

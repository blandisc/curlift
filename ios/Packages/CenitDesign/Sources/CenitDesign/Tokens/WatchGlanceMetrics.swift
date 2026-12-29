import SwiftUI

/// Cénit en la carátula del reloj: la tarjeta del Smart Stack y las complicaciones.
///
/// La letra es la del sistema por estilo (crece con el tamaño de texto del reloj, como pide WidgetKit) y nunca baja de 12:
/// en watchOS el `footnote` es el más chico que se usa. Cifras de ancho fijo. El único color es el del tipo de
/// entrenamiento, sobre negro.
extension WatchMetrics {
    public enum Glance {
        // MARK: Letra

        /// Arriba: «Hoy toca», «Serie 3 de 4 · Empuje B», «Descanso · Empuje B» (en el color del tipo).
        public static let top = Font.footnote.weight(.semibold).monospacedDigit()
        /// La rutina o el ejercicio.
        public static let title = Font.headline
        /// Lo de abajo: «5 ejercicios», «34 kg × 10», «Sigue · Press banca · 3 de 4».
        public static let line = Font.footnote.monospacedDigit()
        /// La cuenta del descanso en la tarjeta.
        public static let count = Font.title3.weight(.semibold).monospacedDigit()
        /// «Empezar», en su cápsula.
        public static let action = Font.footnote.weight(.semibold)
        /// Al centro de la complicación redonda: «3/4», la cuenta o las iniciales de la rutina.
        public static let center = Font.system(size: 15, weight: .semibold).monospacedDigit()
        /// La línea curva de la esquina y la de la carátula (inline): la pone el sistema; aquí solo el peso.
        public static let label = Font.footnote.weight(.medium).monospacedDigit()

        // MARK: Espacios

        /// Entre los renglones de la tarjeta.
        public static let rowSpacing: CGFloat = WatchMetrics.gapXS
        /// Entre la cuenta y su barra.
        public static let barSpacing: CGFloat = WatchMetrics.gapS
        /// La cápsula de «Empezar».
        public static let actionPadding = EdgeInsets(top: WatchMetrics.gapXS, leading: WatchMetrics.gapM, bottom: WatchMetrics.gapXS,
                                                   trailing: WatchMetrics.gapM)
        /// El contorno de la cápsula cuando el reloj tiñe la carátula o baja la muñeca (sin relleno: no se pierde la letra).
        public static let actionStroke: CGFloat = 1.2

        // MARK: Color

        /// El brillo del color del tipo arriba del fondo negro de la tarjeta («un brillo suave del color del momento arriba
        /// del fondo negro»).
        public static let glowOpacity: Double = 0.30
        /// Hasta dónde baja el brillo (en fracción del alto).
        public static let glowEnd: Double = 0.75
        /// La pista del aro de la complicación redonda.
        public static let trackOpacity: Double = 0.25

        // MARK: Tamaños de la galería y los snapshots (los pone el sistema en el reloj)

        public static let rectangular = CGSize(width: 184, height: 86)
        public static let circular = CGSize(width: 50, height: 50)
        public static let corner = CGSize(width: 40, height: 40)
        public static let inline = CGSize(width: 184, height: 20)
    }
}

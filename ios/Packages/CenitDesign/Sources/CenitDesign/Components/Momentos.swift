import SwiftUI

// MARK: - Momentos de Cómo vas

/// Lo que pasa una sola vez: una cifra que cuenta la primera vez del día, la semana cumplida que se celebra una vez por
/// semana. Se guarda en `UserDefaults` con la llave del momento y el periodo ("2026-11-21", "2026-W47").
public enum CenitOnce {
    /// `true` la primera vez que se pregunta por `key` en este `period`; las siguientes, `false`.
    public static func first(_ key: String, period: String, defaults: UserDefaults = .standard) -> Bool {
        guard pending(key, period: period, defaults: defaults) else { return false }
        defaults.set(period, forKey: storeKey(key))
        return true
    }

    /// Si el momento aún no pasa en este periodo (sin gastarlo).
    public static func pending(_ key: String, period: String, defaults: UserDefaults = .standard) -> Bool {
        defaults.string(forKey: storeKey(key)) != period
    }

    private static func storeKey(_ key: String) -> String { "cenit.once.\(key)" }

    /// El día como periodo: "2026-11-21".
    public static func day(_ date: Date, calendar: Calendar = .current) -> String {
        let parts = calendar.dateComponents([.year, .month, .day], from: date)
        return "\(parts.year ?? 0)-\(parts.month ?? 0)-\(parts.day ?? 0)"
    }

    /// La semana como periodo: "2026-W47".
    public static func week(_ date: Date, calendar: Calendar = .current) -> String {
        let parts = calendar.dateComponents([.yearForWeekOfYear, .weekOfYear], from: date)
        return "\(parts.yearForWeekOfYear ?? 0)-W\(parts.weekOfYear ?? 0)"
    }
}

/// Una cifra que sube desde cero en medio segundo la primera vez que la ves en el día ("+14%", "78.4", "85", "+2.5"). Las
/// demás veces, y con Reducir movimiento, aparece quieta. `text` da el texto de cualquier valor intermedio, con el mismo
/// formato que el final. Cuenta cuando se ve en el desplazamiento, no cuando se carga fuera de pantalla; mientras espera,
/// dice la cifra final. A diferencia de `CenitCountUp` (el Fin, que cuenta cada vez), esta cuenta una vez al día.
public struct CenitDailyCountUp: View {
    private let value: Double
    private let key: String
    private let now: Date
    private let text: (Double) -> String
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var progress: Double = 1

    /// Cuánto de la cifra tiene que verse para que cuente.
    static let visible = 0.9
    private var onceKey: String { "cuenta.\(key)" }

    public init(_ value: Double, key: String, now: Date = .now, text: @escaping (Double) -> String) {
        self.value = value
        self.key = key
        self.now = now
        self.text = text
    }

    public var body: some View {
        // Como `CenitCountUp` (el del Fin): los dígitos ruedan (`numericText`) de cero a la cifra.
        Text(verbatim: text(progress == 1 ? value : value * progress))
            .contentTransition(.numericText(value: value * progress))
            // Mientras espera dice la cifra de verdad (a medio asomarse se leía «+0 kg»). Se va a cero solo al contar.
            .onScrollVisibilityChange(threshold: Self.visible) { visible in
                guard visible, !reduceMotion, value != 0, CenitOnce.first(onceKey, period: CenitOnce.day(now)) else { return }
                var quiet = Transaction()
                quiet.disablesAnimations = true
                withTransaction(quiet) { progress = 0 }
                Task { withAnimation(CenitMotion.animation(CenitMotion.count, reduceMotion: reduceMotion)) { progress = 1 } }
            }
            .accessibilityLabel(Text(verbatim: text(value)))
    }
}

/// El punto final de una curva (el de hoy), con su halo, que aparece con un pequeño rebote cuando la curva termina de
/// dibujarse (`delay`). Con Reducir movimiento, ya está ahí. Mismas medidas que `CenitCurve.end`.
public struct CenitCurveEnd: View {
    private let color: Color
    private let delay: Double
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var shown = false

    public init(color: Color, delay: Double) {
        self.color = color
        self.delay = delay
    }

    /// Cuánto mide el punto antes de aparecer.
    static let startScale: CGFloat = 0.2

    public var body: some View {
        ZStack {
            Circle().fill(color.opacity(CenitCurve.haloOpacity)).frame(width: CenitCurve.halo, height: CenitCurve.halo)
            Circle().fill(color).frame(width: CenitCurve.endDot, height: CenitCurve.endDot)
        }
        .scaleEffect(shown || reduceMotion ? 1 : Self.startScale)
        .opacity(shown || reduceMotion ? 1 : 0)
        .onAppear {
            guard !reduceMotion else { return }
            withAnimation(CenitMotion.animation(CenitMotion.celebrate.delay(delay), reduceMotion: reduceMotion)) { shown = true }
        }
        // Como `cenitReveal`: si la entrada no llegó a correr, el punto queda puesto.
        .task {
            try? await Task.sleep(for: .seconds(delay + 1))
            if !shown { shown = true }
        }
        .accessibilityHidden(true)
    }

    /// Cuándo aparece el punto tras una curva que se revela con `cenitReveal(delay:)`: al terminar de dibujarse.
    public static func delay(afterReveal reveal: Double) -> Double { reveal + ChartRevealTiming.duration }
}

/// La duración de `cenitReveal`, para coordinar lo que aparece cuando la curva termina.
public enum ChartRevealTiming {
    public static let duration: Double = 0.9
}

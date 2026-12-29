import SwiftUI

/// Formatos de números y unidades. Nada de texto armado a mano.
///
/// **Los pesos llegan siempre en kilos** (lo guardado, ver `WeightUnit` en CenitCore) y salen en la unidad que se
/// muestra (`unit`, del entorno: `\.weightUnit`). La conversión usa la libra internacional exacta: Foundation usa
/// 0.453592, que convierte 135 lb guardadas en "135.0001".
public enum CenitFormat {
    /// Kilos por libra (exacto por definición).
    public static let kilogramsPerPound = 0.45359237

    /// Kilos (lo guardado) en la unidad que se muestra.
    public static func massValue(_ kilograms: Double, unit: UnitMass) -> Double {
        if unit == .kilograms { return kilograms }
        if unit == .pounds { return kilograms / kilogramsPerPound }
        return Measurement(value: kilograms, unit: UnitMass.kilograms).converted(to: unit).value
    }

    /// Lo escrito en `unit` (el teclado, la regla), en kilos para guardar. Sin redondear: 135 lb → 61.23496995 kg.
    public static func kilograms(_ value: Double, from unit: UnitMass) -> Double {
        if unit == .kilograms { return value }
        if unit == .pounds { return value * kilogramsPerPound }
        return Measurement(value: value, unit: unit).converted(to: .kilograms).value
    }

    /// "34 kg" o "135 lb" (con `sign`, "+10 kg" para el lastre), con hasta un decimal. `kilograms` es lo guardado.
    public static func mass(_ kilograms: Double, unit: UnitMass = .kilograms, sign: Bool = false,
                            locale: Locale = .autoupdatingCurrent) -> String {
        let number: FloatingPointFormatStyle<Double> = .number.precision(.fractionLength(0...1))
        return minus(Measurement(value: massValue(kilograms, unit: unit), unit: unit).formatted(
            .measurement(width: .abbreviated, usage: .asProvided,
                         numberFormatStyle: sign ? number.sign(strategy: .always()) : number)
            .locale(locale)
        ))
    }

    /// "34" o "135": el peso sin unidad, en la unidad que se muestra, con hasta un decimal. `kilograms` es lo guardado.
    public static func weight(_ kilograms: Double, unit: UnitMass = .kilograms, sign: Bool = false,
                              locale: Locale = .autoupdatingCurrent) -> String {
        let value = massValue(kilograms, unit: unit)
        return minus(sign ? value.formatted(.number.precision(.fractionLength(0...1)).sign(strategy: .always()).locale(locale))
            : number(value, locale: locale))
    }

    /// Los negativos llevan el signo menos tipográfico (−), no el guion.
    public static func minus(_ text: String) -> String {
        text.hasPrefix("-") ? "\u{2212}" + text.dropFirst() : text
    }

    /// "kg" o "lb".
    public static func symbol(_ unit: UnitMass) -> String { unit.symbol }

    /// "34", sin unidad, con hasta un decimal.
    public static func number(_ value: Double, locale: Locale = .autoupdatingCurrent) -> String {
        value.formatted(.number.precision(.fractionLength(0...1)).locale(locale))
    }

    /// "81 %".
    public static func percent(_ value: Double, locale: Locale = .autoupdatingCurrent) -> String {
        value.formatted(.percent.precision(.fractionLength(0)).locale(locale))
    }

    /// "1:12".
    public static func minutesSeconds(_ duration: Duration) -> String {
        duration.formatted(.time(pattern: .minuteSecond))
    }
}

extension EnvironmentValues {
    /// La unidad de peso que se muestra (kilos o libras). La pone la app desde sus ajustes; los componentes la leen de
    /// aquí cuando no se les da una. Lo guardado siempre está en kilos.
    @Entry public var weightUnit: UnitMass = .kilograms
}

/// La regla de la ficha ("Tus marcas"): dónde está tu peso máximo respecto a tu 1RM estimado.
///
/// Lleno hasta el máximo (hecho, con halo de récord); el aro del final es el 1RM (lo estimado); el gris es lo que falta.
public struct StrengthRuler: View {
    /// Alto de la pista y del punto.
    private static let trackHeight: CGFloat = 6
    private static let dotSize: CGFloat = 16

    /// En kilos (lo guardado).
    public var maxWeight: Double
    public var oneRepMax: Double
    /// La unidad que se muestra. Nil: la del entorno (`\.weightUnit`).
    public var unit: UnitMass?

    @Environment(\.trainingType) private var type
    @Environment(\.weightUnit) private var environmentUnit

    public init(maxWeight: Double, oneRepMax: Double, unit: UnitMass? = nil) {
        self.maxWeight = maxWeight
        self.oneRepMax = oneRepMax
        self.unit = unit
    }

    private var shownUnit: UnitMass { unit ?? environmentUnit }

    private var ratio: Double { oneRepMax > 0 ? min(max(maxWeight / oneRepMax, 0), 1) : 0 }

    public var body: some View {
        VStack(alignment: .leading, spacing: CenitSpacing.xs) {
            GeometryReader { proxy in
                let x = proxy.size.width * ratio
                ZStack(alignment: .leading) {
                    Capsule().fill(CenitColor.fill).frame(height: Self.trackHeight)
                    Capsule().fill(type.color).frame(width: x, height: Self.trackHeight)
                    Circle()
                        .strokeBorder(CenitColor.tertiaryLabel, lineWidth: CenitStroke.now)
                        .frame(width: Self.dotSize, height: Self.dotSize)
                        .offset(x: proxy.size.width - Self.dotSize)
                    SetDot(.done, isRecord: true)
                        .offset(x: x - Self.dotSize / 2)
                }
                .frame(height: Self.dotSize)
            }
            .frame(height: Self.dotSize)
            HStack {
                Text(String(localized: "\(CenitFormat.mass(maxWeight, unit: shownUnit)) · peso máximo", bundle: .module))
                Spacer(minLength: CenitSpacing.xs)
                Text(String(localized: "\(CenitFormat.mass(oneRepMax, unit: shownUnit)) · 1RM", bundle: .module))
            }
            .cenitText(.chartLabel, numeric: true)
        }
        .accessibilityElement()
        .accessibilityLabel(Text(String(localized:
            "Tu peso máximo, \(CenitFormat.mass(maxWeight, unit: shownUnit)), es el \(CenitFormat.percent(ratio)) de tu 1RM estimado de \(CenitFormat.mass(oneRepMax, unit: shownUnit))",
            bundle: .module)))
    }
}

/// La regla de peso de la placa: marcas cada incremento y el peso elegido en el color del tipo.
/// Se toca una marca o se desliza el dedo para elegir; cada marca da un toque háptico (lo pone la pantalla).
public struct WeightRuler: View {
    public enum Style: Sendable {
        /// Medidas del tablero `Sistema3`.
        case board
        /// Medidas de la placa de la sesión (`SesionV10`): un poco más altas.
        case session

        var selected: CGSize { self == .board ? CGSize(width: 3, height: 30) : CGSize(width: 3, height: 34) }
        var major: CGSize { self == .board ? CGSize(width: 2, height: 18) : CGSize(width: 2, height: 20) }
        var minor: CGSize { self == .board ? CGSize(width: 2, height: 10) : CGSize(width: 2, height: 12) }
        var rowHeight: CGFloat { self == .board ? 48 : 54 }
    }

    /// Qué mide la regla: peso (34) o tiempo en segundos ("2:00", la hoja de descanso).
    public enum Format: Sendable, Hashable {
        case mass
        case duration
    }

    /// Con `.mass`, en kilos (lo guardado); las etiquetas salen en la unidad que se muestra.
    public var values: [Double]
    public var selected: Double
    /// La unidad que se muestra. Nil: la del entorno (`\.weightUnit`).
    public var unit: UnitMass?
    public var style: Style
    public var format: Format
    /// El valor más bajo al que llega el dedo (una serie por tiempo no puede quedar en 0 segundos).
    public var minimum: Double
    /// Lo que lee VoiceOver; sin él, «Peso» o «Tiempo de descanso».
    public var accessibilityName: Text?
    public var onSelect: ((Double) -> Void)?

    @Environment(\.trainingType) private var type
    @Environment(\.weightUnit) private var environmentUnit
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// La regla gira bajo el dedo como una rueda. El peso sale de dónde empezó el gesto (no de la regla, que se vuelve a
    /// centrar con cada cambio), así no salta; llega tan lejos como arrastres y las marcas siguen al dedo entre paso y paso.
    @State private var dragStart: (value: Double, x: CGFloat)?
    @State private var drift: CGFloat = 0

    private var shownUnit: UnitMass { unit ?? environmentUnit }

    /// El paso entre marcas.
    private var step: Double {
        let diffs = zip(values, values.dropFirst()).map { abs($1 - $0) }.filter { $0 > 0.0001 }
        return diffs.min() ?? 1
    }

    public init(values: [Double], selected: Double, unit: UnitMass? = nil, style: Style = .board,
                format: Format = .mass, minimum: Double = 0, accessibilityName: Text? = nil, onSelect: ((Double) -> Void)? = nil) {
        self.values = values
        self.selected = selected
        self.unit = unit
        self.style = style
        self.format = format
        self.minimum = minimum
        self.accessibilityName = accessibilityName
        self.onSelect = onSelect
    }

    private func label(_ value: Double) -> String {
        switch format {
        case .mass: CenitFormat.weight(value, unit: shownUnit)
        case .duration: CenitFormat.minutesSeconds(.seconds(value))
        }
    }

    public var body: some View {
        HStack(alignment: .bottom, spacing: 0) {
            ForEach(Array(values.enumerated()), id: \.offset) { i, v in
                let on = abs(v - selected) < 0.001
                let major = (i - (values.firstIndex { abs($0 - selected) < 0.001 } ?? 0)).isMultiple(of: 2)
                let size = on ? style.selected : major ? style.major : style.minor
                VStack(spacing: CenitSpacing.xxs) {
                    RoundedRectangle(cornerRadius: CenitRadius.tick, style: .continuous)
                        .fill(on ? type.color : major ? CenitColor.secondaryLabel : CenitColor.tertiaryLabel)
                        .frame(width: size.width, height: size.height)
                    Text(major ? label(v) : "")
                        .cenitFont(.legend, weight: on ? .bold : .regular, numeric: true)
                        .foregroundStyle(on ? AnyShapeStyle(type.color) : AnyShapeStyle(CenitColor.secondaryLabel))
                        .lineLimit(1)
                        .fixedSize()
                }
                .frame(maxWidth: .infinity)
                .contentShape(Rectangle())
                .onTapGesture { onSelect?(v) }
            }
        }
        .offset(x: -drift)
        .frame(minHeight: style.rowHeight, alignment: .bottom)
        .mask {
            LinearGradient(stops: [.init(color: .clear, location: 0), .init(color: .black, location: 0.12),
                                   .init(color: .black, location: 0.88), .init(color: .clear, location: 1)],
                           startPoint: .leading, endPoint: .trailing)
        }
        .overlay {
            if onSelect != nil {
                GeometryReader { proxy in
                    Color.clear.contentShape(Rectangle())
                        .gesture(DragGesture(minimumDistance: CenitDrag.rulerStart).onChanged { drag in
                            guard !values.isEmpty, proxy.size.width > 0 else { return }
                            let spacing = proxy.size.width / CGFloat(values.count)
                            let start = dragStart ?? (selected, drag.startLocation.x)
                            if dragStart == nil { dragStart = start }
                            // Arrastrar a la izquierda sube el peso, como girar una rueda.
                            let moved = (start.x - drag.location.x) / spacing
                            let steps = moved.rounded()
                            let value = max(minimum, ((start.value + Double(steps) * step) * 1000).rounded() / 1000)
                            drift = value <= minimum && steps < 0 ? 0 : (moved - steps) * spacing
                            if abs(value - selected) > 0.001 { onSelect?(value) }
                        }
                        .onEnded { _ in
                            dragStart = nil
                            withAnimation(CenitMotion.animation(CenitMotion.tick, reduceMotion: reduceMotion)) { drift = 0 }
                        })
                        .onTapGesture { location in
                            guard !values.isEmpty, proxy.size.width > 0 else { return }
                            let i = Int((location.x / proxy.size.width * CGFloat(values.count)).rounded(.down))
                            onSelect?(values[min(max(i, 0), values.count - 1)])
                        }
                }
            }
        }
        .accessibilityElement()
        .accessibilityLabel(accessibilityName ?? (format == .mass ? Text("Peso", bundle: .module) : Text("Tiempo de descanso", bundle: .module)))
        .accessibilityValue(Text(format == .mass ? CenitFormat.mass(selected, unit: shownUnit) : label(selected)))
        .accessibilityAdjustableAction { direction in
            guard let i = values.firstIndex(where: { abs($0 - selected) < 0.001 }) else { return }
            switch direction {
            case .increment: if i + 1 < values.count { onSelect?(values[i + 1]) }
            case .decrement: if i > 0 { onSelect?(values[i - 1]) }
            @unknown default: break
            }
        }
    }
}

#Preview("Reglas · claro") {
    VStack(spacing: CenitSpacing.l) {
        StrengthRuler(maxWeight: 34, oneRepMax: 42)
        WeightRuler(values: stride(from: 22.0, through: 46, by: 2).map { $0 }, selected: 34)
    }
    .padding()
    .cenitScreenBackground()
}

#Preview("Reglas · oscuro") {
    VStack(spacing: CenitSpacing.l) {
        StrengthRuler(maxWeight: 34, oneRepMax: 42)
        WeightRuler(values: stride(from: 22.0, through: 46, by: 2).map { $0 }, selected: 34)
    }
    .padding()
    .cenitScreenBackground()
    .preferredColorScheme(.dark)
}

import SwiftUI

/// Curva de pulso: baja hacia la meta punteada. Descanso por pulso.
///
/// La curva llena es lo que ya pasó; la punteada tenue es lo estimado hasta la meta; la línea punteada gris es la meta.
public struct PulseCurve: View {
    public enum Style: Sendable {
        /// 34 pt: el tablero, la Live Activity y la isla.
        case compact
        /// 70 pt: la placa de la sesión, con halo en el punto de ahora y la proyección.
        case regular
        /// 16 pt: la tira de la Live Activity y de la isla expandida.
        case activity

        var height: CGFloat { switch self { case .compact: 34; case .regular: 70; case .activity: 16 } }
        /// Dónde queda la meta, medido desde abajo.
        var goalInset: CGFloat { switch self { case .compact: 6; case .regular: 16; case .activity: 3 } }
        var topInset: CGFloat { switch self { case .compact: 3; case .regular: 6; case .activity: 2 } }
        var dotRadius: CGFloat { switch self { case .compact: 4.5; case .regular: 6; case .activity: 3.5 } }
        var haloRadius: CGFloat { self == .regular ? 11 : 0 }
    }

    /// El trazo de la meta y de la proyección.
    static let goalDash: [CGFloat] = [3, 5]
    static let projectionDash: [CGFloat] = [1, 7]

    public var values: [Double]
    public var goal: Double
    /// Dónde está "ahora", de 0 a 1 del ancho.
    public var now: Double
    public var style: Style
    /// Si la curva va sobre la placa oscura.
    public var onDarkPlate: Bool

    @Environment(\.trainingType) private var type

    /// - Parameters:
    ///   - values: el pulso medido, del pico a ahora (lpm).
    ///   - goal: la meta (lpm).
    ///   - now: posición horizontal del punto de ahora (0 a 1).
    public init(values: [Double], goal: Double, now: Double = 0.72, style: Style = .compact, onDarkPlate: Bool = false) {
        self.values = values
        self.goal = goal
        self.now = now
        self.style = style
        self.onDarkPlate = onDarkPlate
    }

    private var goalColor: Color {
        onDarkPlate ? Color(darkPlate: CenitColor.DarkPlate.tertiary) : CenitColor.secondaryLabel
    }

    public var body: some View {
        Canvas { context, size in
            let points = curvePoints(in: size)
            let goalY = size.height - style.goalInset

            var goalLine = Path()
            goalLine.move(to: CGPoint(x: 0, y: goalY))
            goalLine.addLine(to: CGPoint(x: size.width, y: goalY))
            context.stroke(goalLine, with: .color(goalColor),
                           style: StrokeStyle(lineWidth: CenitStroke.hairline, dash: Self.goalDash))

            guard let last = points.last else { return }
            let color = type.color
            context.stroke(Self.smooth(points), with: .color(color),
                           style: StrokeStyle(lineWidth: CenitStroke.curve, lineCap: .round, lineJoin: .round))

            if style == .regular {
                var projection = Path()
                projection.move(to: last)
                projection.addCurve(to: CGPoint(x: size.width, y: goalY),
                                    control1: CGPoint(x: last.x + (size.width - last.x) * 0.3, y: last.y + (goalY - last.y) * 0.5),
                                    control2: CGPoint(x: last.x + (size.width - last.x) * 0.6, y: goalY))
                var faded = context
                faded.opacity = 0.6
                faded.stroke(projection, with: .color(goalColor),
                             style: StrokeStyle(lineWidth: CenitStroke.curve, lineCap: .round, dash: Self.projectionDash))
                let halo = type.color(opacity: .halo)
                context.fill(Circle().path(in: CGRect(x: last.x - style.haloRadius, y: last.y - style.haloRadius,
                                                      width: style.haloRadius * 2, height: style.haloRadius * 2)),
                             with: .color(halo))
            }
            context.fill(Circle().path(in: CGRect(x: last.x - style.dotRadius, y: last.y - style.dotRadius,
                                                  width: style.dotRadius * 2, height: style.dotRadius * 2)),
                         with: .color(color))
        }
        .frame(height: style.height)
        .accessibilityElement()
        .accessibilityLabel(Text(accessibilityText))
    }

    private var accessibilityText: String {
        let peak = Int((values.max() ?? goal).rounded())
        return String(localized: "El pulso baja desde \(peak) hacia la meta de \(Int(goal.rounded()))", bundle: .module)
    }

    private func curvePoints(in size: CGSize) -> [CGPoint] {
        guard values.count > 1 else {
            return values.map { _ in CGPoint(x: 0, y: style.topInset) }
        }
        let peak = values.max() ?? goal
        let span = max(peak - goal, 1)
        let goalY = size.height - style.goalInset
        let usable = goalY - style.topInset
        let endX = size.width * min(max(now, 0), 1)
        return values.enumerated().map { i, v in
            let x = endX * CGFloat(i) / CGFloat(values.count - 1)
            let y = style.topInset + CGFloat((peak - v) / span) * usable
            return CGPoint(x: x, y: min(max(y, 0), size.height))
        }
    }

    /// Curva suave que pasa por todos los puntos (Catmull-Rom convertida a Bézier).
    static func smooth(_ p: [CGPoint]) -> Path {
        var path = Path()
        guard let first = p.first else { return path }
        path.move(to: first)
        guard p.count > 1 else { return path }
        for i in 0..<(p.count - 1) {
            let p0 = p[max(i - 1, 0)], p1 = p[i], p2 = p[i + 1], p3 = p[min(i + 2, p.count - 1)]
            let c1 = CGPoint(x: p1.x + (p2.x - p0.x) / 6, y: p1.y + (p2.y - p0.y) / 6)
            let c2 = CGPoint(x: p2.x - (p3.x - p1.x) / 6, y: p2.y - (p3.y - p1.y) / 6)
            path.addCurve(to: p2, control1: c1, control2: c2)
        }
        return path
    }
}

// MARK: - La bajada en vivo

/// Una lectura de pulso y cuándo llegó, en segundos desde que empezó el descanso.
public struct PulseReading: Hashable, Sendable {
    public var time: TimeInterval
    public var bpm: Double

    public init(time: TimeInterval, bpm: Double) {
        self.time = time
        self.bpm = bpm
    }
}

/// La bajada del pulso en el descanso por pulso, en la placa de la sesión.
///
/// - Cada lectura va en su momento (x por tiempo real): los puntos ya dibujados nunca se recorren ni se re-espacian.
/// - La escala es fija: arriba el pico y abajo la meta, con «pico 160» sobre el arranque y «meta 112» en su línea.
/// - La punta va una lectura atrás y se desliza hacia la nueva en el tiempo que tarda en llegar la siguiente (`step`),
///   con una curva que no cambia de forma al llegar más lecturas (cada tramo usa solo lo que ya se sabía).
/// - Si el reloj tarda (`stale`), la curva se queda en la última lectura, en gris; no cambia de pantalla.
/// - Con Reducir movimiento (`animates` en falso), la punta salta a cada lectura sin deslizarse.
public struct PulseDescent: View {
    /// El trazo tiene altura propia. Pico y meta se miden con la letra del sistema fuera del lienzo.
    nonisolated public static let plotHeight: CGFloat = 76
    /// Acostado o sin alto: la misma gráfica, más baja.
    nonisolated public static let shortPlotHeight: CGFloat = 56
    /// Entre una etiqueta y su línea.
    nonisolated static let labelGap: CGFloat = CenitSpacing.inline
    nonisolated static let dotRadius: CGFloat = 6
    nonisolated static let haloRadius: CGFloat = 11
    /// El centro claro de la punta.
    nonisolated static let coreRadius: CGFloat = 2.5
    /// La punta no pasa del 90 % del ancho: si el descanso dura más que la ventana, la ventana crece poco a poco.
    static let maxFill: Double = 0.9
    /// Lo que se atenúa la curva cuando el reloj tarda.
    static let staleOpacity: Double = 0.5
    static let framesPerSecond: Double = 30

    public var readings: [PulseReading]
    public var peak: Double
    public var goal: Double
    public var start: Date
    public var now: Date
    public var window: TimeInterval
    public var step: TimeInterval
    public var stale: Bool
    public var animates: Bool
    public var paused: Bool
    public var peakLabel: Text?
    public var goalLabel: Text?
    /// La línea punteada de la meta, aunque su texto vaya fuera, debajo.
    public var showsGoal: Bool
    /// Cuándo se cumple el mínimo (segundos): una marca vertical. El punto llega a ella con el tiempo.
    public var minimum: TimeInterval?
    /// «2:00» junto a su marca y «112» sobre su línea: qué es cada una, sin buscarlo abajo.
    public var minimumLabel: String?
    public var goalValue: String?
    /// Los colores de las zonas del pico a la meta: el trazo los recorre al bajar. Vacío: el de la rutina.
    public var zoneColors: [Color]
    public var height: CGFloat
    public var accessibilityLabel: Text

    /// - Parameters:
    ///   - readings: las lecturas del descanso, la primera el pico (en 0) y luego en orden de tiempo.
    ///   - peak, goal: arriba y abajo de la escala (lpm).
    ///   - start: cuándo empezó el descanso; `now`, el ahora de la sesión (en pausa, quieto).
    ///   - window: los segundos que caben a lo ancho.
    ///   - step: cada cuánto llega una lectura; lo que tarda la punta en llegar a la nueva.
    ///   - animates: en falso (Reducir movimiento), la punta va en la última lectura, sin deslizarse.
    public init(readings: [PulseReading], peak: Double, goal: Double, start: Date, now: Date, window: TimeInterval,
                step: TimeInterval, stale: Bool = false, animates: Bool = true, paused: Bool = false, peakLabel: Text? = nil,
                showsGoal: Bool? = nil, minimum: TimeInterval? = nil, minimumLabel: String? = nil, goalValue: String? = nil,
                zoneColors: [Color] = [],
                height: CGFloat = PulseDescent.plotHeight, goalLabel: Text? = nil, accessibilityLabel: Text) {
        self.minimum = minimum
        self.minimumLabel = minimumLabel
        self.goalValue = goalValue
        self.zoneColors = zoneColors
        self.height = height
        self.showsGoal = showsGoal ?? (goalLabel != nil)
        self.readings = readings
        self.peak = peak
        self.goal = goal
        self.start = start
        self.now = now
        self.window = window
        self.step = step
        self.stale = stale
        self.animates = animates
        self.paused = paused
        self.peakLabel = peakLabel
        self.goalLabel = goalLabel
        self.accessibilityLabel = accessibilityLabel
    }

    @Environment(\.trainingType) private var type

    public var body: some View {
        VStack(spacing: CenitSpacing.line) {
            if let peakLabel {
                peakLabel.cenitText(.chartLabel).frame(maxWidth: .infinity, alignment: .leading)
            }
            Group {
                if animates {
                    // La punta avanza ~2 pt por segundo: 30 cuadros por segundo bastan para que se vea continua (y gasta la
                    // mitad que a 60). En pausa, el reloj se detiene y la punta se queda donde iba.
                    // El ahora de la sesión llega una vez por segundo; entre uno y otro avanza con el reloj de la pantalla
                    // (a lo más un segundo: con el reloj de la sesión detenido, la punta se queda quieta).
                    TimelineView(.animation(minimumInterval: 1 / Self.framesPerSecond, paused: paused)) { context in
                        let between = min(max(context.date.timeIntervalSince(now), 0), 1)
                        frame(display: now.timeIntervalSince(start) + between - step)
                    }
                } else {
                    frame(display: now.timeIntervalSince(start))
                }
            }
            .frame(height: height)
            // Las etiquetas van dentro de un alto fijo: con letra enorme se encimaban (abajo se leen a su tamaño).
            .dynamicTypeSize(...DynamicTypeSize.xLarge)
            if let goalLabel {
                goalLabel.cenitText(.chartLabel).frame(maxWidth: .infinity, alignment: .trailing)
            }
        }
        .accessibilityElement()
        .accessibilityLabel(accessibilityLabel)
    }

    private func frame(display: TimeInterval) -> some View {
        PulseDescentFrame(readings: readings, top: max(peak, readings.map(\.bpm).max() ?? peak), goal: goal,
                          window: window, display: display, stale: stale, showsGoal: showsGoal, minimum: minimum, minimumLabel: minimumLabel, goalValue: goalValue,
                          colors: zoneColors.isEmpty ? [type.color] : zoneColors)
            // El pico puede subir en los primeros segundos (llega la última lectura de la serie) y ±30 mueve la ventana:
            // la escala se acomoda en un movimiento corto, nunca de golpe.
            .animation(animates ? CenitMotion.settle : nil, value: AnimatablePair(AnimatablePair(peak, goal), window))
    }
}

/// Un cuadro de la bajada. Animable en la escala (arriba, meta y ventana) para que esos cambios se deslicen.
struct PulseDescentFrame: View, Animatable {
    var readings: [PulseReading]
    var top: Double
    var goal: Double
    var window: TimeInterval
    /// El momento que dibuja la punta, en segundos desde el inicio del descanso.
    var display: TimeInterval
    var stale: Bool
    var showsGoal: Bool
    var minimum: TimeInterval?
    var minimumLabel: String?
    var goalValue: String?
    /// Del pico a la meta; al menos uno.
    var colors: [Color]

    nonisolated var animatableData: AnimatablePair<AnimatablePair<Double, Double>, Double> {
        get { AnimatablePair(AnimatablePair(top, goal), window) }
        set { top = newValue.first.first; goal = newValue.first.second; window = newValue.second }
    }

    var body: some View {
        Canvas { context, size in
            let geometry = PulseDescentGeometry(top: top, goal: goal, size: size,
                                                window: max(window, display / PulseDescent.maxFill, 1))
            let goalY = geometry.goalY
            let muted = CenitColor.secondaryLabel

            let peakColor = colors.first ?? muted, goalColor = colors.last ?? muted
            /// Del color del pico (arriba) al de la meta (en su línea): cada altura tiene siempre el mismo color.
            func ink(_ opacity: Double = 1) -> GraphicsContext.Shading {
                if stale { return .color(muted.opacity(PulseDescent.staleOpacity * opacity)) }
                return .linearGradient(Gradient(colors: colors.map { $0.opacity(opacity) }),
                                       startPoint: CGPoint(x: 0, y: geometry.topY), endPoint: CGPoint(x: 0, y: goalY))
            }
            /// El relleno bajo un trazo, que se desvanece hacia abajo.
            func fill(_ line: Path, from: CGFloat, to: CGFloat, opacity: Double) {
                var area = line
                area.addLine(to: CGPoint(x: to, y: size.height))
                area.addLine(to: CGPoint(x: from, y: size.height))
                area.closeSubpath()
                let tint = stale ? muted : peakColor, end = stale ? muted : goalColor
                context.fill(area, with: .linearGradient(Gradient(colors: [tint.opacity(opacity), end.opacity(0)]),
                                                         startPoint: CGPoint(x: 0, y: geometry.topY),
                                                         endPoint: CGPoint(x: 0, y: size.height)))
            }

            if let minimum {
                let x = geometry.x(at: minimum)
                var mark = Path()
                mark.move(to: CGPoint(x: x, y: 0))
                mark.addLine(to: CGPoint(x: x, y: size.height))
                context.stroke(mark, with: .color(CenitColor.Chart.track.color), lineWidth: CenitStroke.hairline)
                if let minimumLabel {
                    context.draw(Text(verbatim: minimumLabel).font(CenitTextStyle.chartLabel.font).foregroundStyle(muted),
                                 at: CGPoint(x: x + PulseDescent.labelGap, y: 0), anchor: .topLeading)
                }
            }
            if showsGoal {
                var goalLine = Path()
                goalLine.move(to: CGPoint(x: 0, y: goalY))
                goalLine.addLine(to: CGPoint(x: size.width, y: goalY))
                context.stroke(goalLine, with: stale ? .color(muted) : .color(goalColor.opacity(CenitAlpha.half)),
                               style: StrokeStyle(lineWidth: CenitStroke.hairline, dash: PulseCurve.goalDash))
                if let goalValue {
                    context.draw(Text(verbatim: goalValue).font(CenitTextStyle.chartLabel.font).foregroundStyle(stale ? muted : goalColor),
                                 at: CGPoint(x: size.width, y: goalY - PulseDescent.labelGap), anchor: .bottomTrailing)
                }
            }
            guard let trace = geometry.trace(readings, upTo: display) else { return }
            let head = trace.head
            if showsGoal, head.y < goalY - geometry.inset {
                var projection = Path()
                projection.move(to: head)
                projection.addCurve(to: CGPoint(x: size.width, y: goalY),
                                    control1: CGPoint(x: head.x + (size.width - head.x) * 0.3, y: head.y + (goalY - head.y) * 0.5),
                                    control2: CGPoint(x: head.x + (size.width - head.x) * 0.6, y: goalY))
                fill(projection, from: head.x, to: size.width, opacity: CenitAlpha.tint)
                context.stroke(projection, with: ink(CenitAlpha.half),
                               style: StrokeStyle(lineWidth: CenitStroke.curve, lineCap: .round, dash: PulseCurve.projectionDash))
            }
            // Arranca en el margen, a la altura del pico: el trazo se alinea con el número de arriba.
            var joined = Path()
            // Los primeros segundos aparece poco a poco: un pedacito de relleno solo se veía como un bloque.
            let grown = min(1, Double((head.x - trace.start.x) / (geometry.inset * 2)))
            joined.move(to: grown > 0 ? CGPoint(x: 0, y: trace.start.y) : trace.start)
            joined.addLine(to: trace.start)
            trace.path.forEach { element in
                if case .curve(let to, let c1, let c2) = element { joined.addCurve(to: to, control1: c1, control2: c2) }
            }
            fill(joined, from: grown > 0 ? 0 : head.x, to: head.x, opacity: CenitAlpha.soft * grown)
            context.stroke(joined, with: ink(),
                           style: StrokeStyle(lineWidth: CenitStroke.curve, lineCap: .round, lineJoin: .round))
            func dot(_ r: CGFloat, _ shading: GraphicsContext.Shading) {
                context.fill(Circle().path(in: CGRect(x: head.x - r, y: head.y - r, width: r * 2, height: r * 2)), with: shading)
            }
            if !stale { dot(geometry.inset, ink(CenitAlpha.soft)) }
            dot(min(PulseDescent.dotRadius, geometry.inset), ink())
            if !stale { dot(PulseDescent.coreRadius, .color(.white)) } // diseño: libre — el centro de la punta es luz
        }
    }
}

/// Las cuentas de la bajada, aparte para probarlas: dónde cae cada lectura y el trazo hasta un momento.
struct PulseDescentGeometry {
    var top: Double
    var goal: Double
    var topY: CGFloat
    var goalY: CGFloat
    /// Lo más abajo que puede ir un punto (un pulso bajo la meta no se sale de la gráfica).
    var bottom: CGFloat
    var width: CGFloat
    var window: TimeInterval

    /// El halo completo, no solo el centro del punto, debe caber incluso en la primera lectura.
    let inset: CGFloat

    init(top: Double, goal: Double, size: CGSize, window: TimeInterval) {
        self.top = top
        self.goal = goal
        self.window = window
        width = size.width
        inset = min(PulseDescent.haloRadius, size.width / 2, size.height / 2)
        topY = inset
        bottom = size.height - inset
        goalY = max(topY, bottom - PulseDescent.dotRadius)
    }

    func x(at time: TimeInterval) -> CGFloat { inset + (width - 2 * inset) * CGFloat(min(max(time / window, 0), 1)) }

    func point(_ reading: PulseReading) -> CGPoint {
        let span = max(top - goal, 1)
        let y = topY + CGFloat((top - reading.bpm) / span) * (goalY - topY)
        return CGPoint(x: x(at: reading.time), y: min(max(y, topY), bottom))
    }

    /// El trazo de la primera lectura hasta `display` y dónde queda la punta. Cada tramo es una Bézier cuya tangente en
    /// cada punto es la pendiente del tramo que llega a él: la curva es suave (sin quiebres) y un tramo ya dibujado no
    /// cambia cuando llega otra lectura. Las x de los controles van a tercios, así que la x avanza pareja con el tiempo.
    func trace(_ readings: [PulseReading], upTo display: TimeInterval) -> (path: Path, start: CGPoint, head: CGPoint)? {
        let points = readings.map(point)
        guard let first = points.first else { return nil }
        var path = Path()
        path.move(to: first)
        guard points.count > 1 else { return (path, first, first) }
        func slope(_ i: Int) -> CGFloat {
            let a = points[max(i - 1, 0)], b = points[max(i, 1)]
            let dx = b.x - a.x
            return dx > 0 ? (b.y - a.y) / dx : 0
        }
        var head = first
        for i in 0..<(points.count - 1) {
            let t0 = readings[i].time, t1 = readings[i + 1].time
            guard display > t0 else { break }
            let p0 = points[i], p3 = points[i + 1]
            let dx = p3.x - p0.x
            let p1 = CGPoint(x: p0.x + dx / 3, y: clamp(p0.y + slope(i) * dx / 3))
            let p2 = CGPoint(x: p3.x - dx / 3, y: clamp(p3.y - slope(i + 1) * dx / 3))
            let u = t1 > t0 ? min(1, (display - t0) / (t1 - t0)) : 1
            if u >= 1 {
                path.addCurve(to: p3, control1: p1, control2: p2)
                head = p3
            } else {
                let part = Self.split(p0, p1, p2, p3, at: CGFloat(u))
                path.addCurve(to: part.end, control1: part.c1, control2: part.c2)
                head = part.end
                break
            }
        }
        return (path, first, head)
    }

    private func clamp(_ y: CGFloat) -> CGFloat { min(max(y, topY), bottom) }

    /// La primera parte (de 0 a `u`) de una Bézier cúbica (de Casteljau).
    static func split(_ p0: CGPoint, _ p1: CGPoint, _ p2: CGPoint, _ p3: CGPoint, at u: CGFloat) -> (c1: CGPoint, c2: CGPoint, end: CGPoint) {
        func lerp(_ a: CGPoint, _ b: CGPoint) -> CGPoint { CGPoint(x: a.x + (b.x - a.x) * u, y: a.y + (b.y - a.y) * u) }
        let q1 = lerp(p0, p1), q2 = lerp(p1, p2), q3 = lerp(p2, p3)
        let r1 = lerp(q1, q2), r2 = lerp(q2, q3)
        return (q1, r1, lerp(r1, r2))
    }
}

/// Una de las condiciones para seguir: un arito que se llena y, al cumplirse, una palomita.
public struct RestCondition: View {
    let title: Text
    let fraction: Double
    let color: Color
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public init(_ title: Text, fraction: Double, color: Color) {
        self.title = title
        self.fraction = min(max(fraction, 0), 1)
        self.color = color
    }

    private var met: Bool { fraction >= 1 }

    public var body: some View {
        HStack(spacing: CenitSpacing.item) {
            ZStack {
                if met {
                    Image(systemName: "checkmark.circle.fill").resizable().foregroundStyle(CenitColor.Progress.week.color)
                } else {
                    Circle().inset(by: CenitStroke.outline).stroke(CenitColor.Chart.track.color, lineWidth: CenitStroke.now)
                    Circle().inset(by: CenitStroke.outline).trim(from: 0, to: fraction)
                        .stroke(color, style: StrokeStyle(lineWidth: CenitStroke.now, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                }
            }
            .frame(width: CenitSpacing.cardPadding, height: CenitSpacing.cardPadding)
            title.cenitFont(.supporting, weight: .semibold, numeric: true)
                .foregroundStyle(met ? CenitColor.secondaryLabel : CenitColor.label)
        }
        .animation(CenitMotion.animation(CenitMotion.tick, reduceMotion: reduceMotion), value: fraction)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(title)
        .accessibilityValue(met ? Text("Cumplida", bundle: .module) : Text("Falta", bundle: .module))
    }
}

extension PulseCurve {
    /// Pulso de ejemplo: de 160 a 118 con meta en 112.
    nonisolated public static let sampleValues: [Double] = [160, 159, 155, 147, 138, 130, 124, 120, 118]
    /// Las mismas, una cada 5 s.
    nonisolated public static let sampleReadings: [PulseReading] = sampleValues.enumerated().map {
        PulseReading(time: Double($0.offset) * 5, bpm: $0.element)
    }
}

#Preview("Curva de pulso · claro") {
    VStack(spacing: CenitSpacing.l) {
        PulseCurve(values: PulseCurve.sampleValues, goal: 112)
        PulseCurve(values: PulseCurve.sampleValues, goal: 112, style: .regular)
        PulseDescent(readings: PulseCurve.sampleReadings, peak: 160, goal: 112, start: .now.addingTimeInterval(-44), now: .now,
                     window: 150, step: 5, peakLabel: Text(verbatim: "pico 160"), goalLabel: Text(verbatim: "meta 112"),
                     accessibilityLabel: Text(verbatim: "Pulso"))
    }
    .padding()
    .cenitScreenBackground()
}

#Preview("Curva de pulso · oscuro") {
    VStack(spacing: CenitSpacing.l) {
        PulseCurve(values: PulseCurve.sampleValues, goal: 112)
        PulseCurve(values: PulseCurve.sampleValues, goal: 112, style: .regular)
    }
    .padding()
    .cenitScreenBackground()
    .preferredColorScheme(.dark)
}

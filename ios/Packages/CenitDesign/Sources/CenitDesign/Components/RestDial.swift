import SwiftUI

// El descanso dibujado con una sola línea (Ajustes): aro cuando cuenta tiempo, curva cuando espera a tu
// pulso. Al cambiar de manera los puntos viajan de una forma a la otra; nada se apaga para que aparezca otra cosa, y si se
// toca otra a medio camino sigue desde donde va.

/// La geometría de la línea: 121 puntos que son aro (`morph` 0) o curva de pulso (`morph` 1).
public enum RestDialGeometry {
    static let segments = 120
    /// La curva de ejemplo: de 160 lpm hacia 95, en 150 segundos.
    public static let peak = 160.0
    static let floorPulse = 95.0
    static let decay = 71.0
    static let span = 150.0
    /// El aire del aro a su caja y los márgenes de la curva (a los lados, arriba y abajo).
    static let ringInset: CGFloat = 6
    static let curveLeading: CGFloat = 8, curveTrailing: CGFloat = 12, curveTop: CGFloat = 12, curveBottom: CGFloat = 30
    /// Cuánto baja el pulso del ejemplo entre el borde de arriba y el de abajo.
    static let pulseRange = 70.0

    /// El pulso de ejemplo a los `seconds` de empezar el descanso.
    public static func pulse(at seconds: Double) -> Double { floorPulse + (peak - floorPulse) * exp(-seconds / decay) }

    static func x(seconds: Double, in size: CGSize) -> CGFloat {
        curveLeading + (size.width - curveLeading - curveTrailing) * seconds / span
    }

    static func y(pulse: Double, in size: CGSize) -> CGFloat {
        curveTop + (peak - pulse) / pulseRange * (size.height - curveTop - curveBottom)
    }

    static func point(_ fraction: Double, morph: Double, in size: CGSize) -> CGPoint {
        let radius = min(size.width, size.height) / 2 - ringInset
        let angle = (fraction - 0.25) * 2 * .pi
        let ring = CGPoint(x: size.width / 2 + radius * cos(angle), y: size.height / 2 + radius * sin(angle))
        let seconds = fraction * span
        let curve = CGPoint(x: x(seconds: seconds, in: size), y: y(pulse: pulse(at: seconds), in: size))
        return CGPoint(x: ring.x + (curve.x - ring.x) * morph, y: ring.y + (curve.y - ring.y) * morph)
    }
}

/// Lo que se mueve del dibujo, junto: con una sola cuenta, todas las piezas van siempre en el mismo punto del camino, también
/// si se cambia de manera a medio cambio. Con una figura por pieza, cada una traía su propio impulso y se veían dos.
private struct RestDialDrawing: View, @MainActor Animatable {
    var morph: Double
    var progress: Double
    /// Cuánto se ve de cada manera y cuánto de «Listo», de 0 a 1.
    var ring: Double
    var open: Double
    var curve: Double
    var ready: Double

    var animatableData: AnimatablePair<AnimatablePair<Double, Double>, AnimatablePair<AnimatablePair<Double, Double>, AnimatablePair<Double, Double>>> {
        get { .init(.init(morph, progress), .init(.init(ring, open), .init(curve, ready))) }
        set {
            morph = newValue.first.first; progress = newValue.first.second
            ring = newValue.second.first.first; open = newValue.second.first.second
            curve = newValue.second.second.first; ready = newValue.second.second.second
        }
    }

    static let ringWidth: CGFloat = 6
    private static let pointRadius: CGFloat = 5
    /// Los puntos del aro sin límite: 36, del grueso del aro.
    private static let openDots = 36
    /// Menos que esto no se pinta: con punta redonda quedaría un punto suelto.
    private static let nothing = 0.002

    var body: some View {
        Canvas { context, size in
            let whole = Self.line(to: 1, morph: morph, in: size), done = Self.line(to: progress, morph: morph, in: size)
            let width = Self.ringWidth + (CenitStroke.curve - Self.ringWidth) * min(max(curve, 0), 1)
            func paint(_ opacity: Double, _ draw: (GraphicsContext) -> Void) {
                guard opacity > Self.nothing else { return }
                var layer = context
                layer.opacity = min(opacity, 1)
                draw(layer)
            }
            paint(1 - open) { $0.stroke(whole, with: .color(CenitColor.Chart.track.color), style: Self.stroke(width)) }
            paint(open) { $0.stroke(whole, with: .color(CenitColor.tertiaryLabel), style: Self.dots(size.height)) }
            paint(ring * (1 - ready)) { $0.stroke(done, with: .color(CenitColor.Rest.line.color), style: Self.stroke(Self.ringWidth)) }
            paint(ring * ready) { $0.stroke(done, with: .color(CenitColor.Progress.week.color), style: Self.stroke(Self.ringWidth)) }
            paint(curve) { $0.stroke(done, with: Self.pulse(in: size), style: Self.stroke(CenitStroke.curve)) }
            let center = RestDialGeometry.point(min(max(progress, 0), 1), morph: morph, in: size)
            let point = Path(ellipseIn: CGRect(x: center.x - Self.pointRadius, y: center.y - Self.pointRadius,
                                               width: Self.pointRadius * 2, height: Self.pointRadius * 2))
            paint((1 - ring) * (1 - ready)) { $0.fill(point, with: .color(CenitColor.label)) }
            paint((1 - ring) * ready) { $0.fill(point, with: .color(CenitColor.Progress.week.color)) }
        }
    }

    private static func line(to progress: Double, morph: Double, in size: CGSize) -> Path {
        var path = Path()
        let end = min(max(progress, 0), 1)
        guard end > nothing else { return path }
        let segments = Double(RestDialGeometry.segments), steps = end * segments
        path.move(to: RestDialGeometry.point(0, morph: morph, in: size))
        for i in 1...max(Int(steps), 1) where Double(i) <= steps {
            path.addLine(to: RestDialGeometry.point(Double(i) / segments, morph: morph, in: size))
        }
        path.addLine(to: RestDialGeometry.point(end, morph: morph, in: size))
        return path
    }

    private static func stroke(_ width: CGFloat) -> StrokeStyle { StrokeStyle(lineWidth: width, lineCap: .round, lineJoin: .round) }

    private static func dots(_ height: CGFloat) -> StrokeStyle {
        let around = 2 * CGFloat.pi * (height / 2 - RestDialGeometry.ringInset)
        return StrokeStyle(lineWidth: ringWidth, lineCap: .round, dash: [0.1, around / CGFloat(openDots) - 0.1])
    }

    /// El pulso de arriba abajo, con los colores de sus zonas.
    private static func pulse(in size: CGSize) -> GraphicsContext.Shading {
        .linearGradient(Gradient(stops: [
            .init(color: CenitColor.Intensity.color(4), location: 0), .init(color: CenitColor.Intensity.color(3), location: 0.22),
            .init(color: CenitColor.Intensity.color(2), location: 0.48), .init(color: CenitColor.Intensity.color(1), location: 0.72),
        ]), startPoint: .zero, endPoint: CGPoint(x: size.width, y: 0))
    }
}

/// El dibujo: la línea, sus marcas y lo que dice. No tiene reloj: quien lo usa le da el avance.
public struct RestDial: View {
    public enum Figure: Hashable, Sendable {
        /// El aro que se vacía (automático y fijo).
        case ring
        /// Sin límite (manual): el aro punteado, con un punto que da la vuelta.
        case open
        /// La curva del pulso.
        case curve
    }

    /// Lo que se marca sobre la curva: el pulso de la meta, cómo se llama y el mínimo de tiempo.
    public struct Marks: Hashable, Sendable {
        public var goal: Double
        public var goalText: String
        public var minimumSeconds: Double
        public var minimumText: String

        public init(goal: Double, goalText: String, minimumSeconds: Double, minimumText: String) {
            self.goal = goal
            self.goalText = goalText
            self.minimumSeconds = minimumSeconds
            self.minimumText = minimumText
        }
    }

    public static let height: CGFloat = 120
    public nonisolated static let mosaicHeight: CGFloat = 96
    public var compact = false
    private var drawingHeight: CGFloat { compact ? Self.mosaicHeight : Self.height }
    /// Cuándo entran el número y las marcas al cambiar de forma: cuando la línea ya abrió.
    private static let curveReadingWidth: CGFloat = 112
    private static let readingDelay = 0.22

    private let figure: Figure
    private let progress: Double
    private let number: String
    private let caption: String
    private let isReady: Bool
    private let marks: Marks?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public init(figure: Figure, progress: Double, number: String, caption: String, isReady: Bool = false, marks: Marks? = nil) {
        self.figure = figure
        self.progress = progress
        self.number = number
        self.caption = caption
        self.isReady = isReady
        self.marks = marks
    }

    @Environment(\.dynamicTypeSize) private var typeSize

    public var body: some View {
        let stacked = compact && typeSize.isAccessibilitySize
        let layout = stacked ? AnyLayout(VStackLayout(spacing: CenitSpacing.item))
            : AnyLayout(HStackLayout(spacing: CenitSpacing.group))
        let gutter = stacked ? CenitButtonHeight.session : RestDialMarks.gutter
        layout {
            ZStack {
                if figure == .curve, let marks { RestDialMarks(marks: marks, gutter: gutter, stacked: stacked).transition(reading) }
                RestDialDrawing(morph: figure == .curve ? 1 : 0, progress: progress, ring: figure == .ring ? 1 : 0,
                                open: figure == .open ? 1 : 0, curve: figure == .curve ? 1 : 0, ready: isReady ? 1 : 0)
                if figure != .curve && !stacked { text.id(figure).transition(reading) }
            }
            .padding(.horizontal, figure == .curve ? gutter : 0)
            .frame(height: drawingHeight)
            if stacked {
                if figure == .curve, let marks {
                    Text(marks.minimumText).cenitText(.chartLabel, weight: .semibold, numeric: true)
                }
                VStack(spacing: 0) {
                    Text(number).cenitFont(.dataNumber)
                        .foregroundStyle(isReady ? CenitColor.Progress.week.color : CenitColor.label)
                    Text(caption).cenitText(.meta)
                }
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            } else if figure == .curve {
                text.frame(width: Self.curveReadingWidth, alignment: .trailing).transition(reading)
            }
        }
        .dynamicTypeSize(...(stacked ? DynamicTypeSize.accessibility5 : .xLarge))
        .accessibilityHidden(true)
    }

    private var text: some View {
        VStack(alignment: figure == .curve ? .trailing : .center, spacing: 0) {
            Text(verbatim: number).cenitFont(.dataNumber)
                .foregroundStyle(isReady ? CenitColor.Progress.week.color : CenitColor.label)
            Text(verbatim: caption).cenitText(.meta)
        }
        .lineLimit(1)
        .minimumScaleFactor(CenitShrink.tight)
        .contentTransition(.identity) // «0:00» a «Listo» de un cuadro a otro, sin encimarse
        .animation(nil, value: number + caption) // y ya en su lugar: su ancho nuevo no se recorre
        .frame(maxWidth: figure == .curve ? nil : drawingHeight - RestDialDrawing.ringWidth * 4)
    }

    private var reading: AnyTransition {
        let enter = CenitMotion.animation(CenitMotion.reduced, reduceMotion: reduceMotion)
        return .asymmetric(insertion: .opacity.animation(reduceMotion ? enter : enter.delay(Self.readingDelay)), removal: .identity)
    }
}

/// Las marcas de la curva: el pico, la meta y el mínimo.
private struct RestDialMarks: View {
    let marks: RestDial.Marks

    // Los rótulos quedan fuera del lienzo, incluso si la meta coincide con el pico.
    let gutter: CGFloat
    let stacked: Bool
    static let gutter: CGFloat = 32
    private static let tickBottom: CGFloat = 20
    private static let labelBottom: CGFloat = 8
    private static let dash: [CGFloat] = [3, 6]

    var body: some View {
        GeometryReader { proxy in
            let size = proxy.size
            let goal = RestDialGeometry.y(pulse: marks.goal, in: size)
            let minimum = RestDialGeometry.x(seconds: marks.minimumSeconds, in: size)
            Path { path in
                path.move(to: CGPoint(x: RestDialGeometry.curveLeading, y: goal))
                path.addLine(to: CGPoint(x: size.width, y: goal))
            }
            .stroke(CenitColor.tertiaryLabel, style: StrokeStyle(lineWidth: CenitStroke.hairline, dash: Self.dash))
            Path { path in
                path.move(to: CGPoint(x: minimum, y: size.height - Self.tickBottom))
                path.addLine(to: CGPoint(x: minimum, y: size.height - RestDialGeometry.curveBottom))
            }
            .stroke(CenitColor.tertiaryLabel, lineWidth: CenitStroke.hairline)
            label(marks.goalText).position(x: size.width + gutter / 2, y: goal)
            if !stacked { label(marks.minimumText).position(x: minimum, y: size.height - Self.labelBottom) }
            label(Int(RestDialGeometry.peak).formatted())
                .position(x: -gutter / 2, y: RestDialGeometry.y(pulse: RestDialGeometry.peak, in: size))
        }
    }

    private func label(_ text: String) -> some View {
        Text(verbatim: text).cenitText(.chartLabel, weight: .semibold, numeric: true).dynamicTypeSize(...(stacked ? DynamicTypeSize.accessibility1 : .large)).fixedSize()
    }
}

// MARK: - La sacudida de «Probar»

/// Una sacudida corta de lado a lado, a la vez que la vibración: cuatro idas de 2.5 pt en 0.36 s.
private struct RestShake: GeometryEffect {
    var turns: Double
    static let reach = 2.5
    static let waves = 4.0
    static let animation = Animation.linear(duration: 0.36)

    var animatableData: Double {
        get { turns }
        set { turns = newValue }
    }

    func effectValue(size: CGSize) -> ProjectionTransform {
        ProjectionTransform(CGAffineTransform(translationX: Self.reach * sin(turns * Self.waves * 2 * .pi), y: 0))
    }
}

extension View {
    /// Se sacude cada vez que sube `trigger`. Con Reducir movimiento, no se mueve.
    public func cenitShake(trigger: Int, reduceMotion: Bool) -> some View {
        modifier(RestShake(turns: Double(reduceMotion ? 0 : trigger)))
            .animation(CenitMotion.animation(RestShake.animation, reduceMotion: reduceMotion), value: trigger)
    }
}

#Preview("Descanso en una línea") {
    VStack(spacing: CenitSpacing.l) {
        RestDial(figure: .ring, progress: 2 / 3, number: "2:00", caption: "Normal")
        RestDial(figure: .open, progress: 0.5, number: "1:30", caption: "sin límite")
        RestDial(figure: .curve, progress: 0.8, number: "−30 %", caption: "desde tu pico",
                 marks: .init(goal: 112, goalText: "112", minimumSeconds: 120, minimumText: "mín. 2:00"))
    }
    .padding()
    .cenitScreenBackground()
}

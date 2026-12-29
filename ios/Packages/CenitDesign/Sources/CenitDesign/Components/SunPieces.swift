import SwiftUI

// Hoy v10 y Sistema v4: el logotipo vivo y el toque que se hunde.

// MARK: - Logotipo vivo

/// "CURLIFT" con el sol de punto sobre la I (cuando la app se llamaba Cénit era la tilde de la É, opción C): versales anchas
/// con aire. Al aparecer, las letras entran abiertas y se juntan (1.4 s) mientras el sol cae del cielo, arriba y a la
/// derecha, se pasa un poco hacia abajo, rebota corto y se asienta en la tilde, en 2.6 s, con una estela de tres puntos que
/// se apaga al llegar. Arranca 0.35 s después de que el logo se ve con la app activa. Después flota: una órbita pequeña de
/// 6.5 s.
///
/// La entrada se ve una vez por arranque de la app, cuando la app ya está activa y el logo en pantalla: el reloj de la
/// animación es de la app, no de la vista, así que al volver de otra pestaña el sol ya está arriba flotando.
///
/// El sol es un aro plano del color del sol (ámbar; en claro, su tono profundo), sin halo ni reflejo en las letras (unslop:
/// nada brilla). Con Reducir movimiento (o `animates` en falso) las letras quedan juntas y el sol quieto en la tilde; la
/// animación se pausa cuando no se ve.
public struct CenitLogo: View {
    public var weekday: Int
    public var animates: Bool
    public var size: CGFloat
    /// El sol sobre la I. Desde el 3 nov 2026 el logo va sin él: el sol vive en el horizonte de Entrenar. Queda para quien
    /// lo pida.
    public var showsSun: Bool

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var scheme
    @Environment(\.scenePhase) private var scenePhase
    @State private var visible = false

    /// 26 pt, "CURLIFT" en SF Pro Expandida seminegrita con 0.14 em entre letras (opción C: versales con aire).
    public static let defaultSize: CGFloat = 26
    /// El aire entre letras, en em.
    public static let tracking: Double = 0.16
    /// Lo que se abren las letras al empezar la entrada (em de más entre cada una) y cuánto tardan en juntarse.
    public static let spread: Double = 0.3
    public static let gather: Double = 1.4
    /// La salida desde detrás de la C.
    public static let rise: Double = 2.6
    /// La espera entre que el logo se ve (con la app activa) y la salida, para no chocar con la carga inicial.
    public static let riseDelay: Double = 0.35
    /// El ciclo de la flotación (la órbita pequeña).
    public static let float: Double = 6.5
    /// Lo que sube al flotar, en em.
    public static let floatAmplitude: Double = 0.05
    /// Lo que se mueve de lado al flotar, en em.
    public static let floatSway: Double = 0.012
    /// El aro del sol: su radio y su grosor, en em.
    public static let ringRadius: Double = 0.16
    public static let ringWidth: Double = 0.05
    /// Dónde está el acento sobre la línea base, en em (arriba de la altura de las mayúsculas).
    public static let accentHeight: Double = 1.0
    /// Dónde empieza el sol (em desde el acento): arriba, en el cielo, un poco a la derecha; cae hacia la I.
    public static let start = CGPoint(x: 0.55, y: -1.7)

    /// Cuándo salió el sol en este arranque de la app (nil: todavía no).
    @MainActor private static var riseStart: Date?

    public init(weekday: Int, animates: Bool = true, size: CGFloat = CenitLogo.defaultSize, showsSun: Bool = false) {
        self.weekday = weekday
        self.animates = animates
        self.size = size
        self.showsSun = showsSun
    }

    public var body: some View {
        // Sin sol no hay entrada: el logo queda quieto.
        let still = !animates || reduceMotion || !showsSun
        let paused = still || !visible || scenePhase != .active
        let pad = size * 1.2
        word(CenitColor.label)
            .hidden()
            .overlay {
                TimelineView(.animation(minimumInterval: nil, paused: paused)) { timeline in
                    let state = still ? SunState.accent : Self.state(after: Self.elapsed(at: timeline.date))
                    Canvas { context, canvas in draw(in: &context, size: canvas, pad: pad, state: state) }
                        .padding(-pad)
                        .allowsHitTesting(false)
                }
            }
            .onAppear {
                visible = true
                startRise(still: still)
            }
            .onChange(of: scenePhase) { startRise(still: still) }
            .onDisappear { visible = false }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text("Curlift", bundle: .module))
            .accessibilityAddTraits(.isImage)
    }

    /// El sol sale cuando ya se ve: en pantalla y con la app activa (no durante la animación de arranque del sistema).
    private func startRise(still: Bool) {
        guard !still, visible, scenePhase == .active, Self.riseStart == nil else { return }
        Self.riseStart = Date.now.addingTimeInterval(Self.riseDelay)
    }

    @MainActor private static func elapsed(at date: Date) -> Double {
        guard let riseStart else { return 0 }
        return max(0, date.timeIntervalSince(riseStart))
    }

    /// "CURLIFT": SF Pro Expandida mediana (más fina) con aire entre letras; `extra` abre las letras durante la entrada.
    private func word(_ ink: Color, _ text: String = "CURLIFT", extra: Double = 0) -> Text {
        Self.wordmark(text, size: size, ink: ink, extra: extra)
    }

    /// Las letras de la marca, una sola pieza para el logotipo y la marca de la bienvenida (WelcomeMark): SF Pro Expandida
    /// mediana con `tracking` em entre letras; `extra` las abre durante una entrada.
    public static func wordmark(_ text: String = "CURLIFT", size: CGFloat, ink: Color = CenitColor.label, extra: Double = 0) -> Text {
        Text(verbatim: text).font(.system(size: size, weight: .medium).width(.expanded)).tracking((tracking + extra) * size).foregroundStyle(ink) // diseño: libre — el logotipo escala con el tamaño de la marca
    }

    // MARK: Dibujo

    private func draw(in context: inout GraphicsContext, size canvas: CGSize, pad: CGFloat, state: SunState) {
        let em = size
        let glow = CenitColor.sun(for: weekday)
        let deep = CenitColor.sunDeep(for: weekday)
        let light = scheme == .light
        let big = CGSize(width: 10_000, height: 10_000)
        let finalText = context.resolve(word(CenitColor.label))
        let text = state.spread > 0.0001 ? context.resolve(word(CenitColor.label, extra: state.spread)) : finalText
        let textSize = finalText.measure(in: big)
        let baseline = pad + finalText.firstBaseline(in: textSize)
        // El centro de la I, medido con el texto real (sin el aire que la sigue).
        let gap = Self.tracking * em
        let before = context.resolve(word(.clear, "CURL")).measure(in: big).width
        let through = context.resolve(word(.clear, "CURLI")).measure(in: big).width - gap
        let zenith = CGPoint(x: pad + (before + through) / 2, y: baseline - Self.accentHeight * em)
        let spot = CGPoint(x: zenith.x + state.offset.x * em, y: zenith.y + state.offset.y * em)
        let sun = CGPoint(x: spot.x + state.float.x * em, y: spot.y + state.float.y * em)
        let horizon = baseline - 0.056 * em
        func circle(_ center: CGPoint, _ r: CGFloat) -> Path {
            Path(ellipseIn: CGRect(x: center.x - r, y: center.y - r, width: r * 2, height: r * 2))
        }

        // El cielo: recortado en la línea base, detrás de las letras. Sin sol, solo las letras.
        if showsSun { context.drawLayer { sky in
            sky.clip(to: Path(CGRect(x: 0, y: 0, width: canvas.width, height: horizon)))
            // La estela: tres puntos de 0.14 em que se quedan atrás y se apagan al llegar.
            let trailColor = light ? glow : CenitColor.sunCore
            for trail in state.trails where trail.opacity > 0.001 {
                let center = CGPoint(x: spot.x + trail.offset.x * em, y: spot.y + trail.offset.y * em)
                sky.fill(circle(center, 0.07 * em), with: .color(trailColor.opacity(trail.opacity)))
            }
            // El sol es un aro plano (opción B; sin halo desde v17).
            let core = Self.ringRadius * em
            let ring = Self.ringWidth * em
            let ink = light ? deep : glow
            sky.stroke(circle(sun, core - ring / 2), with: .color(ink), lineWidth: ring)
        } }

        // Las letras, sin reflejo del sol.
        context.opacity = state.wordOpacity
        context.draw(text, at: CGPoint(x: pad, y: pad), anchor: .topLeading)
    }

    // MARK: El camino del sol

    /// Dónde va el sol y lo que lo acompaña. `offset` es el acento en camino (em desde el acento; la estela lo sigue);
    /// `float` es la órbita del disco encima de eso.
    public struct SunState: Equatable, Sendable {
        public struct Trail: Equatable, Sendable {
            /// Desde `offset`, en em.
            public var offset: CGPoint
            public var opacity: Double
        }

        public var offset: CGPoint
        public var float: CGPoint
        public var trails: [Trail]
        /// El aire de más entre letras (em) y qué tan visibles están: las letras se juntan al entrar.
        public var spread: Double = 0
        public var wordOpacity: Double = 1

        /// El disco: el camino más la órbita.
        public var sun: CGPoint { CGPoint(x: offset.x + float.x, y: offset.y + float.y) }

        public static let accent = SunState(offset: .zero, float: .zero,
                                            trails: Array(repeating: Trail(offset: .zero, opacity: 0), count: 3))
    }

    /// Un punto del camino: en qué fracción del camino y dónde.
    private typealias Key = (at: Double, value: CGPoint)

    /// El camino de la entrada (opción C, `@keyframes dropC`): cae del cielo, arriba y a la derecha, hacia la É; se pasa un
    /// poco hacia abajo, rebota corto y se asienta. Una curva continua (Hermite con tangentes de Catmull-Rom) pasa por estos
    /// puntos.
    private static let risePath: [Key] = [
        (0, start), (0.35, CGPoint(x: 0.18, y: -0.55)), (0.62, CGPoint(x: 0.02, y: 0.07)),
        (0.8, CGPoint(x: -0.01, y: -0.035)), (1, .zero),
    ]
    /// La estela: cuánto tiempo (fracción de la salida) va atrás cada punto en el mismo camino, qué tan visible es como
    /// máximo y cuándo termina de apagarse.
    private static let trailSpec: [(lag: Double, opacity: Double, out: Double)] = [
        (0.04, 0.55, 0.9), (0.08, 0.35, 0.85), (0.12, 0.2, 0.8),
    ]
    /// `@keyframes float`: una órbita pequeña, no solo arriba y abajo.
    private static let floatKeys: [Key] = [
        (0, .zero), (0.25, CGPoint(x: floatSway, y: -0.035)), (0.5, CGPoint(x: 0, y: -floatAmplitude)),
        (0.75, CGPoint(x: -floatSway, y: -0.02)), (1, .zero),
    ]
    private static let easeInOut = CubicCurve(0.42, 0, 0.58, 1)

    /// Una sola curva de tiempo para toda la salida, cubic-bezier(0.45, 0, 0.2, 1): empieza lenta (el sol se asoma detrás
    /// de la C), toma velocidad a la mitad y se asienta suave al final.
    private static let riseCurve = CubicCurve(0.45, 0, 0.2, 1)

    static func riseProgress(_ t: Double) -> Double { riseCurve(t) }

    /// El punto del camino en la fracción `u` (0…1): Hermite cúbica con tangentes de Catmull-Rom según el espaciado de los
    /// puntos, así la velocidad es continua en cada punto (sin frenadas intermedias).
    static func risePoint(_ u: Double) -> CGPoint {
        let keys = risePath
        let u = min(1, max(0, u))
        func tangent(_ i: Int) -> CGPoint {
            let a = keys[max(0, i - 1)], b = keys[min(keys.count - 1, i + 1)]
            let span = b.at - a.at
            return CGPoint(x: (b.value.x - a.value.x) / span, y: (b.value.y - a.value.y) / span)
        }
        var i = 0
        while i < keys.count - 2, u > keys[i + 1].at { i += 1 }
        let (t0, p0) = keys[i], (t1, p1) = keys[i + 1]
        let h = t1 - t0, s = (u - t0) / h
        let m0 = tangent(i), m1 = tangent(i + 1)
        let h00 = 2 * s * s * s - 3 * s * s + 1, h10 = s * s * s - 2 * s * s + s
        let h01 = -2 * s * s * s + 3 * s * s, h11 = s * s * s - s * s
        return CGPoint(x: h00 * p0.x + h10 * h * m0.x + h01 * p1.x + h11 * h * m1.x,
                       y: h00 * p0.y + h10 * h * m0.y + h01 * p1.y + h11 * h * m1.y)
    }

    /// Interpola fotogramas como CSS: en línea recta entre dos, con la curva aplicada a cada tramo (la órbita).
    private static func value(_ keys: [Key], at t: Double, curve: CubicCurve) -> CGPoint {
        guard let first = keys.first, let last = keys.last else { return .zero }
        if t <= first.at { return first.value }
        if t >= last.at { return last.value }
        for (a, b) in zip(keys, keys.dropFirst()) where t <= b.at {
            let local = curve((t - a.at) / (b.at - a.at))
            return CGPoint(x: a.value.x + (b.value.x - a.value.x) * local, y: a.value.y + (b.value.y - a.value.y) * local)
        }
        return last.value
    }

    private static func smoothstep(_ a: Double, _ b: Double, _ x: Double) -> Double {
        let t = min(1, max(0, (x - a) / (b - a)))
        return t * t * (3 - 2 * t)
    }

    /// El sol a los `seconds` de haber salido: primero la salida (2.6 s por una curva continua, se pasa un poco y regresa)
    /// con su estela en el mismo camino, y después la órbita.
    public static func state(after seconds: Double) -> SunState {
        if seconds < rise {
            let t = max(0, seconds) / rise
            let here = risePoint(riseProgress(t))
            let trails = trailSpec.map { spec in
                let behind = risePoint(riseProgress(max(0, t - spec.lag)))
                // Aparece al salir y se apaga antes de llegar; al frenar el sol, los puntos se juntan con él.
                let fade = smoothstep(0, 0.15, t) * (1 - smoothstep(0.45, spec.out, t))
                return SunState.Trail(offset: CGPoint(x: behind.x - here.x, y: behind.y - here.y),
                                      opacity: spec.opacity * fade)
            }
            let gathered = smoothstep(0, gather / rise, t)
            return SunState(offset: here, float: .zero, trails: trails,
                            spread: spread * (1 - gathered), wordOpacity: 0.25 + 0.75 * smoothstep(0, 0.35, t))
        }
        let after = seconds - rise
        let phase = after.truncatingRemainder(dividingBy: float) / float
        return SunState(offset: .zero, float: value(floatKeys, at: phase, curve: easeInOut), trails: SunState.accent.trails)
    }
}

/// Una curva `cubic-bezier(x1, y1, x2, y2)` de CSS: de la fracción de tiempo a la fracción del camino.
struct CubicCurve: Sendable {
    let x1, y1, x2, y2: Double

    init(_ x1: Double, _ y1: Double, _ x2: Double, _ y2: Double) {
        (self.x1, self.y1, self.x2, self.y2) = (x1, y1, x2, y2)
    }

    func callAsFunction(_ x: Double) -> Double {
        if x <= 0 { return 0 }
        if x >= 1 { return 1 }
        var low = 0.0, high = 1.0, t = 0.5
        for _ in 0..<40 {
            let bx = Self.bezier(t, x1, x2)
            if abs(bx - x) < 1e-7 { break }
            if bx < x { low = t } else { high = t }
            t = (low + high) / 2
        }
        return Self.bezier(t, y1, y2)
    }

    private static func bezier(_ t: Double, _ p1: Double, _ p2: Double) -> Double {
        let u = 1 - t
        return 3 * u * u * t * p1 + 3 * u * t * t * p2 + t * t * t
    }
}

// MARK: - Toque

/// Todo lo tocable se hunde al 97 % y vuelve (Sistema v4, "Toca: así responde"; al presionar en
/// `CenitMotion.press`, 0.1 s con salida rápida, y al soltar en 0.16 s). Sin vibración. Con Reducir movimiento no se hunde:
/// se aclara al 70 % con un fundido.
public struct CenitPressStyle: ButtonStyle {
    public init() {}

    public static let scale: CGFloat = 0.97

    public func makeBody(configuration: Configuration) -> some View {
        configuration.label.cenitPressed(configuration.isPressed)
    }
}

/// Cómo se hunde lo tocable (`CenitPressStyle`, `CapsuleButtonStyle`, `RoundIconButtonStyle`).
struct CenitPressEffect: ViewModifier {
    var isPressed: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// Lo que tarda en volver al soltar (160 ms; al presionar, 100 ms).
    static let release: Double = 0.16

    func body(content: Content) -> some View {
        content
            .scaleEffect(isPressed && !reduceMotion ? CenitPressStyle.scale : 1)
            .opacity(isPressed && reduceMotion ? CenitPressEffect.dimmed : 1)
            .animation(reduceMotion ? CenitMotion.reduced
                       : isPressed ? CenitMotion.press : CenitMotion.press.speed(0.1 / Self.release), value: isPressed)
    }

    /// Con Reducir movimiento, presionado se aclara (como antes).
    static let dimmed: Double = 0.7
}

extension View {
    /// Se hunde al presionar (`CenitPressEffect`).
    func cenitPressed(_ isPressed: Bool) -> some View { modifier(CenitPressEffect(isPressed: isPressed)) }
}

extension ButtonStyle where Self == CenitPressStyle {
    /// `Button { } label: { … }.buttonStyle(.cenitPress)`.
    public static var cenitPress: CenitPressStyle { CenitPressStyle() }
}

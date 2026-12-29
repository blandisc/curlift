import SwiftUI

// El riel: el avance ya no rodea la pantalla; vive en un riel vertical del lado IZQUIERDO (la corona y el botón están a la
// derecha), dentro del área segura de cada reloj, y crece de ABAJO hacia ARRIBA (la serie 1 abajo). Termina 8 pt arriba de
// los botones.
//
// Serie un tramo por serie del ejercicio: hechas en el color del tipo con su filo de luz; la de ahora con contorno y un
// relleno que respira; las que faltan en blanco al 14 % Descanso: las hechas se quedan y el tramo de la serie que sigue
// se carga de abajo arriba con el tiempo (o con el pulso, en el color de su zona); lleno, vibra Récord: el tramo de una
// serie récord queda en oro toda la sesión Final lleno, en oro si hubo récord Pausa los tramos sin color Muñeca abajo lo
// mismo, al 50 %, sin respirar

/// Lo que dice el riel.
public enum WatchRailMode: Hashable, Sendable {
    /// Un tramo por serie del ejercicio de ahora, de abajo (la primera) hacia arriba.
    case sets([WatchRailStep])
    /// Un solo tramo lleno hasta esta fracción (0 a 1), desde abajo (el 3-2-1, una serie por tiempo, «¿Cuántas reps?»).
    case remaining(Double)
    /// Un solo tramo que se vacía solo, fluido, de lleno (al empezar el rango) a vacío (al terminar): los 8 s de «¿Fueron 10
    /// reps?». Se redibuja solo el riel, no la pantalla entera; con la muñeca abajo se queda quieto y con Reducir movimiento
    /// avanza de segundo en segundo.
    case draining(ClosedRange<Date>)
    /// Lleno, en un tono (oro del récord, el tipo en la duda y al final).
    case whole(WatchRailTone)
    /// Sin riel.
    case none
}

extension WatchRailMode {
    /// Lo que queda de un rango (1 al empezar, 0 al terminar).
    public static func left(_ range: ClosedRange<Date>, at date: Date) -> Double {
        let total = range.upperBound.timeIntervalSince(range.lowerBound)
        guard total > 0 else { return 0 }
        return min(max(range.upperBound.timeIntervalSince(date) / total, 0), 1)
    }
}

/// Una serie en el riel.
public enum WatchRailStep: Hashable, Sendable {
    case done, current, pending
    /// Hecha, y fue récord: en oro toda la sesión.
    case record
    /// En el descanso, la que sigue: cargada hasta esta fracción (0 a 1), desde abajo, en el tono del riel.
    case filling(Double)
}

/// El color del riel.
public enum WatchRailTone: Hashable, Sendable {
    /// El color del tipo de entrenamiento.
    case accent
    /// Oro: récord.
    case record
    /// Gris: pausa, calentamiento.
    case muted
    /// El color de una zona de intensidad (1 a 5): solo el tramo que se carga en el descanso por pulso.
    case intensity(Int)
}

/// Dónde empiezan los botones de una pantalla (arriba, en la pantalla): el riel termina `railActionsGap` antes.
struct WatchActionsTopKey: PreferenceKey {
    static let defaultValue: Anchor<CGRect>? = nil
    static func reduce(value: inout Anchor<CGRect>?, nextValue: () -> Anchor<CGRect>?) { value = value ?? nextValue() }
}

extension View {
    /// Estos son los botones de abajo: el riel termina arriba de ellos.
    func watchRailStopsAbove() -> some View {
        anchorPreference(key: WatchActionsTopKey.self, value: .bounds) { $0 }
    }

    /// El fondo negro (con su brillo) y, encima, el riel, terminando arriba de los botones de esta pantalla (los que marca
    /// `watchRailStopsAbove`). Va detrás de todo.
    func watchRail(_ mode: WatchRailMode, tone: WatchRailTone = .accent, glow: WatchGlow) -> some View {
        backgroundPreferenceValue(WatchActionsTopKey.self) { anchor in
            ZStack {
                WatchBackground(glow: glow)
                GeometryReader { proxy in
                    WatchRail(mode, tone: tone, actionsTop: anchor.map { proxy.frame(in: .global).minY + proxy[$0].minY })
                }
            }
            .accessibilityHidden(true)
        }
    }
}

/// El riel del lado izquierdo. Va detrás de todo y ocupa la pantalla entera; se acomoda solo en su franja
/// (`WatchMetrics.railFrame(for:actionsTop:)`).
public struct WatchRail: View {
    public var mode: WatchRailMode
    public var tone: WatchRailTone
    /// Dónde empiezan los botones, en la pantalla (coordenadas globales). Nil: sin botones abajo.
    var actionsTop: CGFloat?

    @Environment(\.trainingType) private var type
    @Environment(\.isLuminanceReduced) private var reduced
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.watchDecorHidden) private var hidden
    @State private var breathing = false

    public init(_ mode: WatchRailMode, tone: WatchRailTone = .accent) {
        self.init(mode, tone: tone, actionsTop: nil)
    }

    init(_ mode: WatchRailMode, tone: WatchRailTone, actionsTop: CGFloat?) {
        self.mode = mode
        self.tone = tone
        self.actionsTop = actionsTop
    }

    private func color(_ tone: WatchRailTone) -> Color {
        switch tone {
        case .accent: type.plateColor
        case .record: Color(watch: WatchMetrics.record)
        case .muted: Color(watch: WatchMetrics.railMuted)
        case .intensity(let zone): Color(watch: WatchMetrics.intensity[min(max(zone, 1), 5) - 1])
        }
    }

    public var body: some View {
        GeometryReader { proxy in
            let global = proxy.frame(in: .global).minY
            let frame = WatchMetrics.railFrame(for: proxy.size, actionsTop: actionsTop.map { $0 - global })
            Group {
                if case .draining = mode {
                    TimelineView(.animation(minimumInterval: reduceMotion ? 1 : nil, paused: reduced)) { context in
                        stack(Self.pieces(mode, at: context.date))
                    }
                } else {
                    stack(pieces)
                }
            }
            .frame(width: frame.width, height: frame.height)
            .position(x: frame.midX, y: frame.midY)
        }
        .opacity(hidden ? 0 : reduced ? WatchMetrics.railReducedOpacity : 1)
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .animation(.snappy, value: mode)
        .onAppear {
            guard !reduceMotion else { return }
            withAnimation(WatchMetrics.breath) { breathing = true }
        }
    }

    private func stack(_ pieces: [WatchRailStep]) -> some View {
        VStack(spacing: WatchMetrics.railGap) {
            // De abajo hacia arriba: la primera serie queda abajo.
            ForEach(Array(pieces.enumerated().reversed()), id: \.offset) { _, piece in
                WatchRailPiece(piece: piece, color: pieceColor(piece), breath: breath)
            }
        }
    }

    /// La de ahora respira de 55 a 100 % (quieta a 55 con Reducir movimiento y con la muñeca abajo).
    private var breath: Double {
        breathing && !reduceMotion && !reduced ? 1 : WatchMetrics.railCurrentLow
    }

    private func pieceColor(_ piece: WatchRailStep) -> Color {
        if tone == .muted { return color(.muted) }
        switch piece {
        case .record: return color(.record)
        case .filling: return color(tone)
        default: return color(.accent)
        }
    }

    /// Los tramos, de la primera serie a la última.
    var pieces: [WatchRailStep] { Self.pieces(mode, tone: tone) }

    static func pieces(_ mode: WatchRailMode, tone: WatchRailTone = .accent, at date: Date = .now) -> [WatchRailStep] {
        switch mode {
        case .draining(let range): [.filling(WatchRailMode.left(range, at: date))]
        case .none: []
        case .whole(let whole): [whole == .record ? .record : .done]
        case .remaining(let fraction): [.filling(min(max(fraction, 0), 1))]
        case .sets(let steps): steps
        }
    }
}

/// Un tramo del riel: el que falta, blanco al 14 %; el hecho, el color al 100 % con su filo de luz de 1 pt; el de ahora,
/// contorno de 1 pt y el color que respira; el que se carga, el color desde abajo hasta donde vaya.
struct WatchRailPiece: View {
    var piece: WatchRailStep
    var color: Color
    var breath: Double

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: WatchMetrics.railWidth / 2, style: .continuous)
        GeometryReader { proxy in
            ZStack(alignment: .bottom) {
                switch piece {
                case .pending:
                    shape.fill(Color(watch: WatchMetrics.railPending))
                case .done, .record:
                    shape.fill(color)
                    WatchGlassEdge(shape: shape)
                case .current:
                    shape.fill(color.opacity(breath))
                    shape.strokeBorder(color, lineWidth: WatchMetrics.railStroke)
                case .filling(let fraction):
                    shape.fill(Color(watch: WatchMetrics.railPending))
                    if fraction > 0 {
                        color.frame(height: proxy.size.height * min(max(fraction, 0), 1))
                    }
                }
            }
            .clipShape(shape)
        }
    }
}

/// La marca del doble toque: un punto dentro de un aro, en el botón que responde al gesto. Con la muñeca abajo se quita.
public struct WatchDoubleTapMark: View {
    public var size: CGFloat

    public init(size: CGFloat = WatchMetrics.doubleTapMark) { self.size = size }

    public var body: some View {
        ZStack {
            Circle().strokeBorder(lineWidth: WatchMetrics.doubleTapStroke)
            Circle().padding(size * WatchMetrics.doubleTapDotInset)
        }
        .frame(width: size, height: size)
        .opacity(WatchMetrics.doubleTapOpacity)
        .accessibilityHidden(true)
    }
}

/// La marca de la corona: una barra fina en el borde derecho, a la altura de la corona, mientras la corona mueve algo.
public struct WatchCrownMark: View {
    public var color: Color
    @Environment(\.watchDecorHidden) private var hidden

    public init(color: Color) { self.color = color }

    public var body: some View {
        GeometryReader { proxy in
            Capsule()
                .fill(color)
                .frame(width: WatchMetrics.crownMarkWidth, height: WatchMetrics.crownMarkHeight)
                .position(x: proxy.size.width - WatchMetrics.crownMarkEdge(for: proxy.size),
                          y: proxy.size.height * WatchMetrics.crownMarkY)
        }
        .opacity(hidden ? 0 : 1)
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

import SwiftUI
import CenitDesign

// El hilo de la entrada. Va y viene como una puntada: sale de la última letra, da la vuelta, ensarta los días hasta el que
// ves, baja de ese círculo y se acuesta en la orilla de su tarjeta.
//
// **Su dibujo vive solo aquí** (`HoyThreadRoute`): de dónde sale, los círculos y la tarjeta los pone la entrada.

/// Por dónde pasa, en la medida de la entrada. Son tres hebras paralelas también en las vueltas.
struct HoyThreadRoute: Equatable, Sendable {
    /// Donde termina la última letra.
    var start: CGPoint
    /// Lo que hay de una hebra a la otra.
    var gap: CGFloat
    /// Donde da la vuelta, a la izquierda de tu foto.
    var turn: CGFloat
    /// La mitad de los círculos: su altura, el centro del primero y de uno al otro.
    var row: CGFloat
    var first: CGFloat
    var step: CGFloat
    /// Lo que mide un círculo.
    var ring: CGFloat
    /// La orilla de arriba de las tarjetas.
    var edge: CGFloat
    /// Lo que mide la tarjeta de enfrente, y cuántas hay.
    var card: CGFloat
    var count: Int

    static let strands: [CGFloat] = [-1, 0, 1]
    /// Lo que mide de grueso una hebra: lo mismo que su hueco, como en las letras. No se nota dónde acaba la T.
    var strand: CGFloat { gap / 2 }
    /// El aire entre un círculo y el hilo, igual al entrar que al salir.
    static let air: CGFloat = 2
    /// La vuelta grande, y la que se acuesta en la orilla.
    static let bend: CGFloat = 24
    static let landing: CGFloat = 12
    /// Lo que entra en la tarjeta para tocarla del todo. Con letra grande el primer círculo queda casi en su esquina.
    static let reach: CGFloat = 26

    /// Las vueltas de una hebra se cierran o se abren para que las tres vayan parejas.
    private static let round: CGFloat = 0.5523

    /// Donde una hebra cae en pixeles completos. A medio pixel se ve más ancha y más pálida que las de las letras.
    static func crisp(_ value: CGFloat, scale: CGFloat) -> CGFloat { ((value * scale).rounded(.down) + 0.5) / max(1, scale) }

    func circle(_ at: CGFloat) -> CGFloat { first + step * at }
    /// Dentro del círculo el hilo dobla hacia abajo: esa vuelta nunca se ve.
    var tuck: CGFloat { ring * 0.4 }
    var large: CGFloat { min(Self.bend, max(1, (row - start.y) / 2)) }
    /// Donde toca la tarjeta.
    func lands(_ at: CGFloat) -> CGFloat { circle(at) + Self.landing }

    /// Un tramo: raya o vuelta.
    private struct Piece {
        var from: CGPoint, to: CGPoint
        var bend: (CGPoint, CGPoint)?

        var length: CGFloat { hypot(to.x - from.x, to.y - from.y) * (bend == nil ? 1 : .pi / 2 / 2.squareRoot()) }

        func add(to path: inout Path, until share: CGFloat) {
            func between(_ a: CGPoint, _ b: CGPoint) -> CGPoint { CGPoint(x: a.x + (b.x - a.x) * share, y: a.y + (b.y - a.y) * share) }
            guard let bend else { return path.addLine(to: between(from, to)) }
            guard share < 1 else { return path.addCurve(to: to, control1: bend.0, control2: bend.1) }
            let a = between(from, bend.0), b = between(bend.0, bend.1), c = between(bend.1, to), d = between(a, b)
            path.addCurve(to: between(d, between(b, c)), control1: a, control2: d)
        }
    }

    private func pieces(_ strand: CGFloat, at: CGFloat, line: CGFloat) -> [Piece] {
        let away = strand * gap, big = large, inside = big - away, x = circle(at), small = tuck, outside = small + away, k = 1 - Self.round
        // Las tres se juntan dentro de la orilla, sin salirse de su grueso: por eso no se nota dónde acaba el hilo.
        let down = min(Self.landing, max(1, edge - row - small)), over = down + away, end = edge + line / 2 + strand * max(0, line - self.strand) / 2
        var all: [Piece] = [], last = CGPoint(x: start.x, y: start.y + away)
        func go(_ x: CGFloat, _ y: CGFloat, _ bend: (CGPoint, CGPoint)? = nil) {
            let to = CGPoint(x: x, y: y)
            all.append(Piece(from: last, to: to, bend: bend))
            last = to
        }
        go(turn - big, start.y + away)
        go(turn - away, start.y + big, (CGPoint(x: turn - away - inside * k, y: start.y + away), CGPoint(x: turn - away, y: start.y + away + inside * k)))
        go(turn - away, row - big)
        go(turn - big, row - away, (CGPoint(x: turn - away, y: row - away - inside * k), CGPoint(x: turn - away - inside * k, y: row - away)))
        go(min(x + small, turn - big), row - away)
        go(x - away, row + small, (CGPoint(x: x - away + outside * k, y: row - away), CGPoint(x: x - away, y: row - away + outside * k)))
        go(x - away, edge - down)
        go(x + down, end, (CGPoint(x: x - away, y: end - over * k), CGPoint(x: x - away + over * k, y: end)))
        return all
    }

    /// - Parameters:
    ///   - strand: −1, 0 o 1.
    ///   - at: en qué círculo va, también a medio camino.
    ///   - line: lo que mide la orilla en la que se acuesta.
    ///   - shown: qué parte se ve. Las tres hebras terminan juntas, aunque en las vueltas no midan lo mismo.
    func path(_ strand: CGFloat, at: CGFloat, line: CGFloat, shown: CGFloat = 1) -> Path {
        let middle = pieces(0, at: at, line: line).map(\.length)
        var path = Path(), left = middle.reduce(0, +) * shown
        path.move(to: CGPoint(x: start.x, y: start.y + strand * gap))
        for (piece, length) in zip(pieces(strand, at: at, line: line), middle) {
            guard left > 0 || shown >= 1 else { break }
            piece.add(to: &path, until: shown >= 1 || length <= 0 ? 1 : min(1, left / length))
            left -= length
        }
        return path
    }

    /// Lo que mide hasta doblar en su círculo, y lo que baja de ahí a la tarjeta.
    func length(at: CGFloat) -> (thread: CGFloat, drop: CGFloat) {
        let quarter = CGFloat.pi / 2, down = min(Self.landing, max(1, edge - row - tuck))
        let across = turn - large - start.x + max(0, turn - large - circle(at) - tuck)
        return (across + max(0, row - start.y - 2 * large) + quarter * (2 * large + tuck), max(0, edge - down - row - tuck) + quarter * down)
    }

    /// Qué tarjeta toca y cuánto (0 a 1). Entre dos no hay orilla: ahí la bajada se recoge a su
    /// círculo y vuelve a salir.
    func touched(at: CGFloat) -> (index: Int, share: CGFloat) {
        let end = CGFloat(max(0, count - 1)), x = lands(at)
        return Set([at.rounded(.down), at.rounded(.up)]).sorted().map { index in
            let place: HoyCardPose.Place = count < 2 ? .only : index == end ? .last : index == end - 1 ? .nextToLast : .inner
            let pose = HoyCardPose(ahead: index - at, left: end - at, place: place, card: card)
            return (Int(index), HoyCardPose.unit((x - pose.x) / Self.reach) * HoyCardPose.unit((pose.x + pose.width(card: card) - x) / Self.reach))
        }.max { $0.1 < $1.1 } ?? (0, 0)
    }
    func touches(at: CGFloat) -> CGFloat { touched(at: at).share }

    /// Qué parte del hilo se ve. La apertura lo saca de la letra; la semana abierta lo recoge a ella.
    func shown(at: CGFloat, arrived: CGFloat, kept: CGFloat) -> CGFloat {
        let (thread, drop) = length(at: at), all = max(1, thread + drop)
        return HoyEntryRamp.eased(HoyEntryRamp.unit(arrived, 0.4, 0.95)) * HoyCardPose.unit(kept) * (thread + drop * HoyEntryRamp.eased(touches(at: at))) / all
    }

    /// El lugar de cada círculo, con su aire: ahí el hilo no se dibuja, ni detrás de su letra.
    func hole(_ index: Int, at: CGFloat) -> CGRect {
        let radius = ring / 2 * HoyMarkSize.scale(1 - abs(CGFloat(index) - at)) + Self.air
        return CGRect(x: circle(CGFloat(index)) - radius, y: row - radius, width: 2 * radius, height: 2 * radius)
    }
}

/// El hilo, del color de la tarjeta de enfrente. Es uno solo: al pasar a otra corre hasta su círculo y toma su color.
struct HoyThread: View, Animatable {
    struct Ink: Equatable {
        var color: Color
        var line: CGFloat
    }

    /// En qué tarjeta va, pegado al dedo.
    var at: CGFloat
    /// Cuánto lleva la apertura.
    var arrived: CGFloat
    /// 1 cosido; 0 recogido a la letra, con la semana abierta.
    var kept: CGFloat
    let route: HoyThreadRoute
    let inks: [Ink]
    let reduceMotion: Bool

    nonisolated var animatableData: AnimatablePair<CGFloat, AnimatablePair<CGFloat, CGFloat>> {
        get { AnimatablePair(at, AnimatablePair(arrived, kept)) }
        set { at = newValue.first; arrived = newValue.second.first; kept = newValue.second.second }
    }

    var body: some View {
        Canvas { context, _ in
            guard !inks.isEmpty, route.step > 0 else { return }
            let from = min(max(0, Int(at.rounded(.down))), inks.count - 1), to = min(from + 1, inks.count - 1)
            let share = HoyCardPose.unit(at - CGFloat(from))
            // El mismo color que las letras, en todo el hilo a la vez.
            let color = HoyTone.color(inks.map(\.color), at: at)
            if reduceMotion {
                // Nada viaja: el de una tarjeta se funde en el de la otra.
                context.opacity = Double(arrived * HoyCardPose.unit(kept))
                draw(color, line: inks[from].line, at: CGFloat(from), shown: 1, opacity: 1 - share, in: context)
                if share > 0 { draw(color, line: inks[to].line, at: CGFloat(to), shown: 1, opacity: share, in: context) }
            } else {
                let card = inks[min(max(0, route.touched(at: at).index), inks.count - 1)]
                draw(color, line: card.line, at: at, shown: route.shown(at: at, arrived: arrived, kept: kept), opacity: 1, in: context)
            }
        }
    }

    private func draw(_ color: Color, line: CGFloat, at: CGFloat, shown: CGFloat, opacity: CGFloat, in context: GraphicsContext) {
        guard shown > 0.01, opacity > 0 else { return }
        var context = context
        context.opacity *= opacity
        context.drawLayer { layer in
            for strand in HoyThreadRoute.strands {
                layer.stroke(route.path(strand, at: at, line: line, shown: shown), with: .color(color), style: StrokeStyle(lineWidth: route.strand, lineJoin: .round))
            }
            layer.blendMode = .destinationOut
            for index in inks.indices { layer.fill(Path(ellipseIn: route.hole(index, at: at)), with: .color(.black)) }
        }
    }
}

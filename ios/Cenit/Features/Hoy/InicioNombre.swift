import SwiftUI
import CenitDesign

// El nombre de la app dibujado con trazos, tejido o liso.
//
// **La cuadrícula.** Va de 5 en 5: una hebra mide 5, su hueco 5, y tres hebras 25. A su alto de la entrada, 5 es un punto: cada
// hebra cae en pixeles completos y se ve igual en todas las letras y en el hilo que sale de la T. Todas empiezan y terminan a la
// misma altura, y entre dos rayas derechas hay 30; junto a una letra abierta (C, R, L, F), menos, para que se vea parejo.

struct HoyBrand: Sendable {
    /// Un trazo de una letra, de donde empieza la aguja a donde termina.
    enum Stitch: Sendable { case from(CGFloat, CGFloat), line(CGFloat, CGFloat), curve(CGFloat, CGFloat, CGFloat, CGFloat, CGFloat, CGFloat) }

    /// Como se lee en voz alta.
    let name: String
    /// Lo que ocupa el dibujo, con el grueso de sus trazos.
    let box: CGRect
    /// Su alto en la entrada, tejido.
    let height: CGFloat
    let strokes: [Path]
    /// Donde termina la última raya: de ahí sale el hilo.
    let tail: CGPoint

    /// La mitad de las rayas acostadas de arriba y de abajo. Las letras llegan a la orilla de esas rayas.
    static let top: CGFloat = 122
    static let bottom: CGFloat = 212

    init(name: String, width: CGFloat, height: CGFloat, tail: CGPoint, _ stitches: [[Stitch]]) {
        self.name = name
        self.height = height
        self.tail = tail
        box = CGRect(x: 44.5, y: 104.5, width: width, height: 125)
        strokes = stitches.map { stroke in
            var path = Path()
            for stitch in stroke {
                switch stitch {
                case .from(let x, let y): path.move(to: CGPoint(x: x, y: y))
                case .line(let x, let y): path.addLine(to: CGPoint(x: x, y: y))
                case .curve(let a, let b, let c, let d, let x, let y):
                    path.addCurve(to: CGPoint(x: x, y: y), control1: CGPoint(x: a, y: b), control2: CGPoint(x: c, y: d))
                }
            }
            return path
        }
    }

    static let current = curlift

    static let curlift = HoyBrand(name: "Curlift", width: 755, height: 25, tail: CGPoint(x: 799.5, y: 122), [
        [.from(145.4, 136.9), .curve(136.9, 127.4, 124.8, 122, 112, 122), .line(102, 122), .curve(77.15, 122, 57, 142.15, 57, 167),
         .curve(57, 191.85, 77.15, 212, 102, 212), .line(112, 212), .curve(124.8, 212, 136.9, 206.6, 145.4, 197.1)],
        [.from(187, 109.5), .line(187, 169.5), .curve(187, 193, 206, 212, 229.5, 212), .curve(253, 212, 272, 193, 272, 169.5), .line(272, 109.5)],
        [.from(327, 224.5), .line(327, 122), .line(374, 122), .curve(389.2, 122, 401.5, 134.3, 401.5, 149.5),
         .curve(401.5, 164.7, 389.2, 177, 374, 177), .line(327, 177)],
        // La pata de la R baja de más: se corta derecha, a la altura de las demás.
        [.from(369, 177), .line(418.3, 242)],
        [.from(457, 109.5), .line(457, 212), .line(524.5, 212)],
        [.from(557, 109.5), .line(557, 224.5)],
        [.from(684.5, 122), .line(612, 122), .line(612, 224.5)],
        [.from(612, 167), .line(674.5, 167)],
        [.from(704.5, 122), .line(799.5, 122)],
        [.from(752, 122), .line(752, 224.5)],
    ])

    /// Lo que mide de ancho a ese alto.
    func width(_ height: CGFloat) -> CGFloat { height * box.width / box.height }
    /// Dónde queda un punto del dibujo a ese alto.
    func place(_ point: CGPoint, height: CGFloat) -> CGPoint {
        CGPoint(x: (point.x - box.minX) * height / box.height, y: (point.y - box.minY) * height / box.height)
    }
}

/// El nombre como silueta: tres hebras por trazo o, liso, un trazo solo. Al abrir la app se cose letra por letra.
struct HoyBrandShape: View, Animatable {
    enum Weave { case woven, plain }

    var brand = HoyBrand.current
    let weave: Weave
    let height: CGFloat
    /// Cuánto lleva la apertura. Con 1 ya está completo.
    var arrived: CGFloat = 1
    /// Con Reducir movimiento no se cose: aparece.
    var reduceMotion = false

    nonisolated var animatableData: CGFloat { get { arrived } set { arrived = newValue } }

    /// Lo que mide de grueso cada trazo, en la medida del dibujo; el de en medio deja el hueco entre las hebras.
    static let woven: [(width: CGFloat, erases: Bool)] = [(25, false), (15, true), (5, false)]
    static let plain: [(width: CGFloat, erases: Bool)] = [(12.5, false)]
    /// Lo que mide de una hebra a la otra.
    static let strandGap: CGFloat = 10
    /// Cada letra empieza antes de que termine la anterior.
    static let overlap: (starts: CGFloat, lasts: CGFloat) = (0.6, 0.4)

    var body: some View {
        let sewn = reduceMotion ? 1 : HoyEntryRamp.unit(arrived, 0, 0.46)
        Canvas { context, size in
            let scale = size.height / brand.box.height, count = CGFloat(brand.strokes.count)
            context.scaleBy(x: scale, y: scale)
            context.translateBy(x: -brand.box.minX, y: -brand.box.minY)
            let passes = weave == .woven ? Self.woven : Self.plain, edge = (passes.first?.width ?? 0) / 2
            context.clip(to: Path(CGRect(x: brand.box.minX, y: HoyBrand.top - edge, width: brand.box.width, height: HoyBrand.bottom - HoyBrand.top + 2 * edge)))
            for pass in passes {
                context.blendMode = pass.erases ? .destinationOut : .normal
                for (index, stroke) in brand.strokes.enumerated() {
                    let starts = CGFloat(index) / count * Self.overlap.starts
                    let share = HoyEntryRamp.eased(HoyEntryRamp.unit(sewn, starts, starts + Self.overlap.lasts))
                    guard share > 0.01 else { continue }
                    context.stroke(share < 1 ? stroke.trimmedPath(from: 0, to: share) : stroke, with: .color(.black),
                                   style: StrokeStyle(lineWidth: pass.width, lineJoin: .round))
                }
            }
        }
        .frame(width: brand.width(height), height: height)
        .opacity(reduceMotion ? arrived : 1)
    }
}

/// El color de la entrada al pasar de una tarjeta a otra: uno solo para todas las letras, el hilo, los círculos y el marco.
/// Cambian al mismo tiempo y con la misma curva; nada entra de lado.
enum HoyTone {
    /// Cuánto lleva el color nuevo cuando la tarjeta va en `share` de su camino.
    nonisolated static func share(_ share: CGFloat) -> CGFloat { HoyEntryRamp.eased((share - 0.1) / 0.8) }

    /// Entre qué dos tarjetas va y cuánto del color de la segunda lleva.
    nonisolated static func between(_ at: CGFloat, count: Int) -> (from: Int, to: Int, share: CGFloat) {
        let last = max(0, count - 1), from = min(max(0, Int(at.rounded(.down))), last)
        return (from, min(from + 1, last), share(at - CGFloat(from)))
    }

    /// El color ahí, ya mezclado.
    static func color(_ colors: [Color], at: CGFloat) -> Color {
        guard !colors.isEmpty else { return .clear }
        let place = between(at, count: colors.count)
        if place.share <= 0 { return colors[place.from] }
        if place.share >= 1 { return colors[place.to] }
        return colors[place.from].mix(with: colors[place.to], by: place.share, in: .device)
    }
}

/// El color del nombre: parejo en todas las letras, pegado al dedo.
struct HoyBrandInk: View, Animatable {
    var at: CGFloat
    let colors: [Color]

    nonisolated var animatableData: CGFloat { get { at } set { at = newValue } }

    var body: some View { HoyTone.color(colors, at: at) }
}

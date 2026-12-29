import SwiftUI

// MARK: - Receta de las curvas (CH)

/// Una sola receta para las curvas con fechas, adentro y afuera: el relleno que se desvanece hacia abajo, una raya punteada
/// tenue en el valor de partida, un punto chico por lectura y el punto final (o el tocado) con un halo suave de su color,
/// sin anillo del fondo.
public enum CenitCurve {
    public static let veil: Double = 0.3
    public static let dataDot: CGFloat = 4
    public static let dataDotOpacity: Double = 0.7
    public static let endDot: CGFloat = 9
    public static let halo: CGFloat = 20
    public static let haloOpacity: Double = 0.22
    public static let startDash: [CGFloat] = [3, 4]
    public static let startOpacity: Double = 0.35
    /// Con pocas lecturas (`sparse`), cada punto real se ve más: no hay tantos que lo tapen.
    public static let sparseDot: CGFloat = 6
    /// El tramo de un hueco largo sin lecturas: punteado y tenue, para que no parezca que ahí hubo datos.
    public static let gapDash: [CGFloat] = [2, 6]
    public static let gapOpacity: Double = 0.8
    /// La raya del día tocado al recorrer una curva con el dedo.
    public static let scrubRule = StrokeStyle(lineWidth: CenitStroke.outline, dash: [3, 3])
    /// La raya de tu meta (el peso que quieres), un poco más espaciada que la del día tocado.
    public static let goalRule = StrokeStyle(lineWidth: CenitStroke.outline, dash: [4, 4])

    /// El relleno bajo la línea, de su color al 30 % arriba a nada abajo. Con `edge`, el relleno sigue parejo desde el
    /// último punto hasta esa x: en una ficha que sangra, llega a la orilla derecha y no deja un hueco junto a "hoy".
    public static func fill(_ points: [CGPoint], color: Color, height: CGFloat, edge: CGFloat? = nil, gaps: [Bool]? = nil,
                            in context: inout GraphicsContext) {
        guard let first = points.first, let last = points.last else { return }
        var area = Path()
        if let gaps { area = shape(points, gaps: gaps) } else { area.addLines(points) }
        let end = max(last.x, edge ?? last.x)
        area.addLine(to: CGPoint(x: end, y: last.y))
        area.addLine(to: CGPoint(x: end, y: height))
        area.addLine(to: CGPoint(x: first.x, y: height))
        area.closeSubpath()
        context.fill(area, with: .linearGradient(Gradient(colors: [color.opacity(veil), color.opacity(0)]),
                                                 startPoint: .zero, endPoint: CGPoint(x: 0, y: height)))
    }

    /// La raya punteada del valor de partida, de orilla a orilla.
    public static func start(_ points: [CGPoint], width: CGFloat, in context: inout GraphicsContext) {
        guard let first = points.first else { return }
        var rule = Path()
        rule.move(to: CGPoint(x: 0, y: first.y))
        rule.addLine(to: CGPoint(x: width, y: first.y))
        context.stroke(rule, with: .color(CenitColor.secondaryLabel.opacity(startOpacity)),
                       style: StrokeStyle(lineWidth: CenitStroke.outline, dash: startDash))
    }

    /// Un punto chico por lectura real.
    public static func dots(_ points: [CGPoint], color: Color, in context: inout GraphicsContext) {
        for point in points {
            context.fill(Path(ellipseIn: CGRect(x: point.x - dataDot / 2, y: point.y - dataDot / 2, width: dataDot, height: dataDot)),
                         with: .color(color.opacity(dataDotOpacity)))
        }
    }

    /// El punto final o el tocado, con su halo.
    public static func end(_ point: CGPoint, color: Color, in context: inout GraphicsContext) {
        context.fill(Path(ellipseIn: CGRect(x: point.x - halo / 2, y: point.y - halo / 2, width: halo, height: halo)),
                     with: .color(color.opacity(haloOpacity)))
        context.fill(Path(ellipseIn: CGRect(x: point.x - endDot / 2, y: point.y - endDot / 2, width: endDot, height: endDot)),
                     with: .color(color))
    }

    /// Una curva suave por los puntos que nunca se pasa de ellos (cúbica monótona, Fritsch–Carlson): sin picos inventados
    /// entre dos lecturas.
    public static func smooth(_ points: [CGPoint]) -> Path {
        var path = Path()
        guard let first = points.first else { return path }
        path.move(to: first)
        appendSmooth(points, to: &path)
        return path
    }

    /// Agrega la curva suave al trazo, que ya está en `points[0]`.
    static func appendSmooth(_ points: [CGPoint], to path: inout Path) {
        guard points.count > 1 else { return }
        let n = points.count
        var slopes = [CGFloat](repeating: 0, count: n - 1)
        for i in 0..<(n - 1) {
            let dx = points[i + 1].x - points[i].x
            slopes[i] = dx == 0 ? 0 : (points[i + 1].y - points[i].y) / dx
        }
        var tangents = [CGFloat](repeating: 0, count: n)
        tangents[0] = slopes[0]
        tangents[n - 1] = slopes[n - 2]
        if n > 2 {
            for i in 1..<(n - 1) {
                tangents[i] = slopes[i - 1] * slopes[i] <= 0 ? 0 : (slopes[i - 1] + slopes[i]) / 2
            }
        }
        for i in 0..<(n - 1) {
            let a = points[i], b = points[i + 1]
            let third = (b.x - a.x) / 3
            path.addCurve(to: b, control1: CGPoint(x: a.x + third, y: a.y + tangents[i] * third),
                          control2: CGPoint(x: b.x - third, y: b.y - tangents[i + 1] * third))
        }
    }

    /// La forma de la línea: suave dentro de cada tramo, recta en los huecos (el relleno la sigue igual).
    public static func shape(_ points: [CGPoint], gaps: [Bool]) -> Path {
        var path = Path()
        guard let first = points.first else { return path }
        path.move(to: first)
        var run: [CGPoint] = [first]
        func flush() { appendSmooth(run, to: &path) }
        for i in 1..<max(1, points.count) where points.count > 1 {
            if gaps.indices.contains(i) && gaps[i] {
                flush()
                path.addLine(to: points[i])
                run = [points[i]]
            } else { run.append(points[i]) }
        }
        flush()
        return path
    }

    /// La línea: suave por los tramos con lecturas seguidas y punteada y tenue en los huecos largos (`gaps[i]`: hay un hueco
    /// entre el punto `i - 1` y el `i`).
    public static func line(_ points: [CGPoint], gaps: [Bool], color: Color, width: CGFloat, in context: inout GraphicsContext) {
        guard points.count > 1 else { return }
        let solid = StrokeStyle(lineWidth: width, lineCap: .round, lineJoin: .round)
        var run: [CGPoint] = [points[0]]
        func flush() {
            if run.count > 1 { context.stroke(smooth(run), with: .color(color), style: solid) }
        }
        for i in 1..<points.count {
            if gaps.indices.contains(i) && gaps[i] {
                flush()
                var bridge = Path()
                bridge.move(to: points[i - 1])
                bridge.addLine(to: points[i])
                context.stroke(bridge, with: .color(color.opacity(gapOpacity)),
                               style: StrokeStyle(lineWidth: width, lineCap: .round, dash: gapDash))
                run = [points[i]]
            } else {
                run.append(points[i])
            }
        }
        flush()
    }

    /// Los puntos reales; con pocas lecturas, más grandes y llenos.
    public static func dots(_ points: [CGPoint], color: Color, sparse: Bool, in context: inout GraphicsContext) {
        guard sparse else { return dots(points, color: color, in: &context) }
        for point in points {
            context.fill(Path(ellipseIn: CGRect(x: point.x - sparseDot / 2, y: point.y - sparseDot / 2, width: sparseDot, height: sparseDot)),
                         with: .color(color))
        }
    }
}

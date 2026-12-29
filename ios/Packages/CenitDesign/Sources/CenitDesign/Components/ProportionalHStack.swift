import SwiftUI

/// Una fila que reparte el ancho entre sus hijas según su peso (`.layoutWeight(_:)`), descontando la separación.
struct ProportionalHStack: Layout {
    /// Lo mínimo entre dos etiquetas que se empujan para no encimarse (4).
    static let minGap: CGFloat = CenitSpacing.xxs
    var spacing: CGFloat
    /// Etiquetas: si la de un tramo corto se sale y pisaría la siguiente, la siguiente se recorre a la derecha.
    var avoidsOverlap = false
    /// Para `ViewThatFits`: sin ancho propuesto, lo que pide es lo justo para que cada hija quepa entera en su tramo (no la
    /// suma de sus anchos).
    var fitsByWeight = false
    /// El peso de cada hija es lo que mide entera (no su `.layoutWeight`): cada una recibe lo suyo y el resto se reparte igual
    /// de proporcional. Para cuando con los pesos fijos la corta no cabe («Don't save» · «Save»).
    var byIdeal = false
    /// Con `byIdeal`: la última (el botón principal) nunca queda más angosta que las otras (lote 3: «Guardar» quedaba más
    /// chico que «No guardar»).
    var lastAtLeastOthers = false

    private func weights(_ subviews: Subviews) -> [Double] {
        var weights = subviews.map { byIdeal ? Double($0.sizeThatFits(.unspecified).width) : max($0[LayoutWeightKey.self], 0) }
        if byIdeal, lastAtLeastOthers, let last = weights.indices.last, let widest = weights.dropLast().max() {
            weights[last] = max(weights[last], widest)
        }
        return weights
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let height = subviews.map { $0.sizeThatFits(.unspecified).height }.max() ?? 0
        // Sin ancho finito (fixedSize, o la Live Activity al medir) no hay qué repartir: se usa el ideal de las hijas.
        let gaps = spacing * CGFloat(max(subviews.count - 1, 0))
        let weights = weights(subviews)
        let total = weights.reduce(0, +)
        let byWeight = fitsByWeight && total > 0
            ? zip(subviews, weights).map { $0.sizeThatFits(.unspecified).width * total / max($1, 0.01) }.max().map { $0 + gaps }
            : nil
        let width = proposal.width.flatMap { $0.isFinite ? $0 : nil }
            ?? byWeight
            ?? subviews.reduce(0) { $0 + $1.sizeThatFits(.unspecified).width } + gaps
        let proposedHeight = proposal.height.flatMap { $0.isFinite ? $0 : nil }
        return CGSize(width: width, height: proposedHeight ?? height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        guard !subviews.isEmpty, bounds.width.isFinite, bounds.height.isFinite else { return }
        let gaps = spacing * CGFloat(subviews.count - 1)
        let available = max(bounds.width - gaps, 0)
        let weights = weights(subviews)
        let total = weights.reduce(0, +)
        var x = bounds.minX
        // Dónde termina la etiqueta anterior (con `avoidsOverlap`).
        var taken = bounds.minX
        for (sub, weight) in zip(subviews, weights) {
            let w = total > 0 ? available * weight / total : available / CGFloat(subviews.count)
            var origin = x
            if avoidsOverlap {
                let ideal = sub.sizeThatFits(.unspecified).width
                if ideal > 0 {
                    origin = min(max(x, taken), bounds.maxX - ideal)
                    taken = origin + ideal + Self.minGap
                }
            }
            sub.place(at: CGPoint(x: origin, y: bounds.minY), proposal: ProposedViewSize(width: w, height: bounds.height))
            x += w + spacing
        }
    }
}

private struct LayoutWeightKey: LayoutValueKey {
    static let defaultValue: Double = 1
}

extension View {
    func layoutWeight(_ weight: Double) -> some View {
        layoutValue(key: LayoutWeightKey.self, value: weight)
    }
}

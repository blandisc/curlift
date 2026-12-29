import SwiftUI

/// Barra de tramos: un tramo por entrenamiento. La semana en Entrenar, el avance en la sesión.
///
/// Gramática: lleno es hecho, contorno es lo que toca, gris es lo que falta y la raya es la meta. Sin ejes.
public struct SegmentBar: View {
    public enum State: String, Sendable {
        /// Hecho: lleno.
        case done
        /// Lo que sigue: el color al 45 %.
        case next
        /// Lo que toca o lo estimado: contorno.
        case planned
        /// Lo que toca hoy: contorno de 2 pt.
        case today
        /// Planeado para otro día: contorno al 60 %.
        case upcoming
        /// Lo que falta: gris.
        case missing
        /// Lo que viene en la semana, con la gramática de las pistas (Sistema v4, `CenitWeekStrip`): el color tenue, sin
        /// contorno.
        case soft
        /// Hoy, por hacer, con la gramática de las pistas: contorno del color (1.75).
        case todayTrack
    }

    public struct Segment: Identifiable, Sendable, Hashable {
        public var id: Int
        public var weight: Double
        public var type: TrainingType
        public var state: State
        /// La etiqueta debajo del tramo ("L", "Hoy"); nil sin etiqueta.
        public var label: String?
        /// La etiqueta va en negrita y en el color de la etiqueta (hoy).
        public var isLabelEmphasized: Bool

        public init(id: Int, weight: Double = 1, type: TrainingType, state: State, label: String? = nil,
                    isLabelEmphasized: Bool = false) {
            self.id = id
            self.weight = weight
            self.type = type
            self.state = state
            self.label = label
            self.isLabelEmphasized = isLabelEmphasized
        }
    }

    public enum Style: Sendable {
        /// 26 pt de alto, radio 8: la semana.
        case week
        /// 30 pt de alto, radio 8: la semana grande de Entrenar.
        case weekLarge
        /// 6 pt de alto, cápsula: el avance en la barra superior de la sesión.
        case progress

        var height: CGFloat {
            switch self {
            case .week: 26
            case .weekLarge: 30
            case .progress: 6
            }
        }
        var spacing: CGFloat { self == .progress ? 2 : 3 }
        /// La raya de la meta sobresale 5 pt arriba y abajo (6 en la semana grande).
        var goalOverhang: CGFloat {
            switch self {
            case .week: 5
            case .weekLarge: 6
            case .progress: 3
            }
        }
        var isRounded: Bool { self != .progress }
    }

    public var segments: [Segment]
    /// Dónde va la meta, de 0 a 1 del ancho.
    public var goal: Double?
    public var style: Style
    public var label: Text?

    public init(_ segments: [Segment], goal: Double? = nil, style: Style = .week, accessibilityLabel: Text? = nil) {
        self.segments = segments
        self.goal = goal
        self.style = style
        self.label = accessibilityLabel
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: CenitSpacing.xs) {
            bar
            if segments.contains(where: { $0.label != nil }) {
                // Dos tramos cortos seguidos ("Hoy" de 1 min y el sábado): la segunda etiqueta se recorre, no se encima.
                ProportionalHStack(spacing: style.spacing, avoidsOverlap: true) {
                    ForEach(segments) { seg in
                        Text(verbatim: seg.label ?? "")
                            .cenitFont(.chartLabel, weight: seg.isLabelEmphasized ? .bold : .regular)
                            .foregroundStyle(seg.isLabelEmphasized ? CenitColor.label : CenitColor.secondaryLabel)
                            .lineLimit(1)
                            // Un tramo corto (una sesión de 15 min) no corta "Hoy" en "H…": la etiqueta sale de su tramo.
                            .fixedSize(horizontal: true, vertical: false)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .layoutWeight(seg.weight)
                    }
                }
                // Etiquetas de gráfica: crecen con Dynamic Type hasta XXXL (no caben más en un tramo).
                .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                .accessibilityHidden(true)
            }
        }
        .accessibilityElement()
        .accessibilityLabel(label ?? Text(defaultLabel))
    }

    private var bar: some View {
        ProportionalHStack(spacing: style.spacing) {
            ForEach(segments) { seg in
                SegmentShape(segment: seg, style: style)
                    .layoutWeight(seg.weight)
            }
        }
        .frame(height: style.height)
        .overlay(alignment: .leading) {
            if let goal {
                GeometryReader { proxy in
                    Capsule()
                        .fill(CenitColor.label)
                        .frame(width: CenitStroke.goal, height: style.height + style.goalOverhang * 2)
                        .offset(x: proxy.size.width * min(max(goal, 0), 1) - CenitStroke.goal / 2, y: -style.goalOverhang)
                }
            }
        }
    }

    private var defaultLabel: String {
        let done = segments.filter { $0.state == .done }.count
        return String(localized: "\(done) de \(segments.count) hechos", bundle: .module)
    }
}

private struct SegmentShape: View {
    let segment: SegmentBar.Segment
    let style: SegmentBar.Style

    var body: some View {
        let shape = style.isRounded
            ? AnyShape(RoundedRectangle(cornerRadius: CenitRadius.tight, style: .continuous))
            : AnyShape(Capsule())
        switch segment.state {
        case .done: shape.fill(segment.type.color)
        case .next: shape.fill(segment.type.color(opacity: .next))
        case .missing: shape.fill(CenitFill())
        case .planned: outline(segment.type.color, width: CenitStroke.hairline)
        case .today: outline(segment.type.color, width: CenitStroke.now)
        case .upcoming: outline(segment.type.color(opacity: .upcoming), width: CenitStroke.hairline)
        case .soft: shape.fill(segment.type.planned)
        case .todayTrack: outline(segment.type.color, width: CenitStroke.todayPill)
        }
    }

    @ViewBuilder
    private func outline(_ color: Color, width: CGFloat) -> some View {
        if style.isRounded {
            RoundedRectangle(cornerRadius: CenitRadius.tight, style: .continuous).strokeBorder(color, lineWidth: width)
        } else {
            Capsule().strokeBorder(color, lineWidth: width)
        }
    }
}

extension SegmentBar {
    /// La semana del tablero `Sistema3`: tres hechos, dos que tocan, lo que falta y la meta al 96 %.
    public static var sample: SegmentBar {
        SegmentBar([
            .init(id: 0, weight: 60, type: .pierna, state: .done),
            .init(id: 1, weight: 50, type: .tiron, state: .done),
            .init(id: 2, weight: 45, type: .full, state: .done),
            .init(id: 3, weight: 55, type: .empuje, state: .planned),
            .init(id: 4, weight: 50, type: .tiron, state: .planned),
            .init(id: 5, weight: 10, type: .tiron, state: .missing),
        ], goal: 0.96)
    }

    /// La semana de Entrenar: tres hechos, hoy, el sábado y la meta en 250 de 260.
    public static var sampleWeek: SegmentBar {
        SegmentBar([
            .init(id: 0, weight: 60, type: .pierna, state: .done, label: "L"),
            .init(id: 1, weight: 50, type: .tiron, state: .done, label: "M"),
            .init(id: 2, weight: 45, type: .full, state: .done, label: "X"),
            .init(id: 3, weight: 55, type: .empuje, state: .today, label: String(localized: "Hoy", bundle: .module), isLabelEmphasized: true),
            .init(id: 4, weight: 50, type: .tiron, state: .upcoming, label: "S"),
        ], goal: 250.0 / 260, style: .weekLarge)
    }

    /// El avance de la sesión: 6 de 21 series hechas y la que sigue.
    public static func sessionProgress(done: Int, total: Int, type: TrainingType) -> SegmentBar {
        SegmentBar((0..<total).map { i in
            .init(id: i, type: type, state: i < done ? .done : i == done ? .next : .missing)
        }, style: .progress)
    }
}

#Preview("Barra de tramos · claro") {
    VStack(spacing: CenitSpacing.l) {
        SegmentBar.sample
        SegmentBar.sessionProgress(done: 6, total: 21, type: .empuje)
    }
    .padding()
    .cenitScreenBackground()
}

#Preview("Barra de tramos · oscuro") {
    VStack(spacing: CenitSpacing.l) {
        SegmentBar.sample
        SegmentBar.sessionProgress(done: 6, total: 21, type: .empuje)
    }
    .padding()
    .cenitScreenBackground()
    .preferredColorScheme(.dark)
}

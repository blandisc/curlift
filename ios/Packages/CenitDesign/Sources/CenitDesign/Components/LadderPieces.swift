import SwiftUI

// Entrenar en tres pestañas: la escalera de un programa, las siete casillas de una rutina y las barritas del equilibrio.

/// La escalera de un programa: una barrita por semana, a la altura de su carga. Las hechas van llenas, la actual en
/// contorno, la de descarga tenue y las que vienen apagadas. Con `numbers`, el número de cada semana debajo.
public struct CenitLadder: View {
    public enum State: Hashable, Sendable { case done, current, deload, upcoming, preview }

    public struct Step: Identifiable, Hashable, Sendable {
        public var id: Int
        /// De 0 a 1.
        public var height: Double
        public var state: State

        public init(id: Int, height: Double, state: State) {
            self.id = id
            self.height = height
            self.state = state
        }
    }

    public let steps: [Step]
    public var height: CGFloat
    public var gap: CGFloat
    public var radius: CGFloat
    public var currentStroke: CGFloat
    public var numbers: Bool

    public init(steps: [Step], height: CGFloat = 40, gap: CGFloat = 3, radius: CGFloat = 3, currentStroke: CGFloat = 1.5,
                numbers: Bool = false) {
        self.steps = steps
        self.height = height
        self.gap = gap
        self.radius = radius
        self.currentStroke = currentStroke
        self.numbers = numbers
    }

    public var body: some View {
        HStack(alignment: .bottom, spacing: gap) {
            ForEach(steps) { step in
                VStack(spacing: CenitSpacing.xxs) {
                    bar(step)
                        .frame(maxWidth: .infinity)
                        .frame(height: max(4, height * min(1, max(0, step.height))))
                        .frame(height: height, alignment: .bottom)
                    if numbers {
                        Text(verbatim: "\(step.id)")
                            .cenitFont(.legend, weight: step.state == .current ? .bold : .medium, rounded: true)
                            .foregroundStyle(step.state == .current ? CenitColor.label : CenitColor.secondaryLabel)
                            .lineLimit(1)
                            .minimumScaleFactor(CenitShrink.number)
                    }
                }
            }
        }
        .accessibilityHidden(true)
    }

    @ViewBuilder
    private func bar(_ step: Step) -> some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        switch step.state {
        case .done: shape.fill(CenitColor.label)
        case .current: shape.strokeBorder(CenitColor.label, lineWidth: currentStroke)
        case .deload: shape.fill(CenitColor.Ladder.track.color)
        case .upcoming: shape.fill(CenitColor.Ladder.upcoming.color)
        case .preview: shape.fill(CenitColor.Ladder.preview.color)
        }
    }
}

/// Las siete casillas de una rutina (L a D): los días que le tocan, con contorno del color de la rutina.
public struct CenitWeekBoxes: View {
    public let initials: [String]
    /// Los días encendidos (0 = lunes).
    public let on: Set<Int>
    public let type: TrainingType

    /// De 14 × 18 a 18 × 24, con letra de 13 (`.meta`) para que se lean en oscuro. 18 de ancho deja que "20 min · cuando
    /// quieras" quepa completo a su lado en la fila de Rutinas.
    public static let size = CGSize(width: 18, height: 24)
    /// El radio de la escala para lo que va dentro de una tarjeta (`CenitRadius.tight`, 8).
    static let boxRadius: CGFloat = CenitRadius.tight

    public init(initials: [String], on: Set<Int>, type: TrainingType) {
        self.initials = initials
        self.on = on
        self.type = type
    }

    public var body: some View {
        // A 2 entre casillas: así cabe "20 min · cuando quieras" a su lado en la fila de Rutinas.
        HStack(spacing: CenitSpacing.xxxs) {
            ForEach(Array(initials.enumerated()), id: \.offset) { index, initial in
                let lit = on.contains(index)
                let shape = RoundedRectangle(cornerRadius: Self.boxRadius, style: .continuous)
                Text(verbatim: initial)
                    .cenitFont(.meta, weight: .bold)
                    // Los días de la rutina, en neutro: la etiqueta con su contorno; el color ya lo dice la imagen. Los días
                    // sin rutina en gris secundario (el terciario casi no se leía en oscuro).
                    .foregroundStyle(lit ? CenitColor.label : CenitColor.secondaryLabel)
                    .frame(minWidth: Self.size.width, minHeight: Self.size.height)
                    .background(lit ? Color.clear : CenitColor.Ladder.off.color, in: shape)
                    .overlay { if lit { shape.strokeBorder(CenitColor.label, lineWidth: CenitStroke.todayPill) } }
            }
        }
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
        .accessibilityHidden(true)
    }
}

/// Las barritas del equilibrio: una por músculo, de 6 pt, con la raya punteada del mínimo.
public struct CenitBalanceBars: View {
    public struct Row: Identifiable, Hashable, Sendable {
        public var id: String
        /// De 0 a 1 de la escala.
        public var value: Double
        public var type: TrainingType?

        public init(id: String, value: Double, type: TrainingType?) {
            self.id = id
            self.value = value
            self.type = type
        }
    }

    public let rows: [Row]
    /// Dónde va la raya del mínimo (de 0 a 1).
    public let goal: Double

    /// El alto de cada barrita.
    static let barHeight: CGFloat = 6

    public init(rows: [Row], goal: Double) {
        self.rows = rows
        self.goal = goal
    }

    public var body: some View {
        VStack(spacing: CenitSpacing.xs) {
            ForEach(rows) { row in
                GeometryReader { proxy in
                    ZStack(alignment: .leading) {
                        Capsule().fill(CenitColor.Ladder.track.color)
                        Capsule().fill(row.type.map { AnyShapeStyle($0.color) } ?? AnyShapeStyle(CenitColor.tertiaryLabel))
                            .frame(width: proxy.size.width * min(1, max(0, row.value)))
                    }
                }
                .frame(height: Self.barHeight)
                .clipShape(Capsule())
            }
        }
        .overlay {
            GeometryReader { proxy in
                Path { path in
                    let x = proxy.size.width * min(1, max(0, goal))
                    path.move(to: CGPoint(x: x, y: -3))
                    path.addLine(to: CGPoint(x: x, y: proxy.size.height + 3))
                }
                .stroke(CenitColor.label.opacity(CenitAlpha.half), style: StrokeStyle(lineWidth: 1.5, dash: [3, 3]))
            }
        }
        .accessibilityHidden(true)
    }
}

#Preview("Escalera, casillas y equilibrio") {
    VStack(spacing: CenitSpacing.l) {
        CenitLadder(steps: [0.36, 0.42, 0.48, 0.54, 0.6, 0.66, 0.72, 0.3, 0.62, 0.7, 0.78, 0.86].enumerated().map { i, h in
            .init(id: i + 1, height: h, state: i < 4 ? .done : i == 4 ? .current : i == 7 ? .deload : .upcoming)
        }, height: 120, gap: 5, radius: 6, currentStroke: 2, numbers: true)
        CenitWeekBoxes(initials: ["L", "M", "X", "J", "V", "S", "D"], on: [1, 5], type: .tiron)
        CenitBalanceBars(rows: [.init(id: "a", value: 0.23, type: .empuje), .init(id: "b", value: 0.9, type: .tiron)], goal: 1.0 / 3)
    }
    .padding()
    .cenitStagePage()
}

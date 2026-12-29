import SwiftUI

// Piezas de Progreso v2: la curva de tu fuerza y las barras de series por semana con la raya del mínimo útil. Gramática de
// toda gráfica: lleno es hecho, la raya es la meta, sin ejes.

// MARK: - La curva de tu fuerza

/// "Tu fuerza": una curva con su área (lo hecho) y un punto en hoy. Sin ejes; abajo, unas pocas fechas.
public struct StrengthCurve: View {
    public var values: [Double]
    public var labels: [Text]
    public var accessibilityLabel: Text
    /// Alto de la curva: 120 en Tu fuerza; 150 en Peso corporal.
    public var height: CGFloat

    /// Alto de la curva.
    public static let height: CGFloat = 120
    /// Alto de la curva del peso corporal.
    public static let tallHeight: CGFloat = 150
    /// El punto de hoy con su aro del color del fondo (2).
    static let endDot: CGFloat = 12
    static let endRing: CGFloat = 2
    /// La curva usa del 8 % al 92 % del alto; el área llega abajo.
    static let top: CGFloat = 10.0 / 120
    static let bottom: CGFloat = 110.0 / 120

    public init(values: [Double], labels: [Text] = [], accessibilityLabel: Text, height: CGFloat = StrengthCurve.height) {
        self.values = values
        self.labels = labels
        self.accessibilityLabel = accessibilityLabel
        self.height = height
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: CenitSpacing.xs) {
            GeometryReader { proxy in
                let points = Self.points(values, in: proxy.size)
                ZStack(alignment: .topLeading) {
                    area(points, size: proxy.size).fill(CenitColor.chip)
                    line(points)
                        .stroke(CenitColor.label, style: StrokeStyle(lineWidth: CenitStroke.curve, lineCap: .round, lineJoin: .round))
                    if let end = points.last {
                        Circle()
                            .fill(CenitColor.label)
                            .frame(width: Self.endDot, height: Self.endDot)
                            .background(Circle().fill(CenitColor.background).padding(-Self.endRing))
                            .position(end)
                    }
                }
            }
            .frame(height: height)
            if !labels.isEmpty {
                HStack(spacing: 0) {
                    ForEach(Array(labels.enumerated()), id: \.offset) { index, label in
                        if index > 0 { Spacer(minLength: CenitSpacing.xs) }
                        // Con prioridad: si no, el aire entre etiquetas las encoge aunque quepan.
                        label.lineLimit(1).minimumScaleFactor(CenitShrink.standard).layoutPriority(1)
                    }
                }
                .cenitFont(.chartLabel)
                .foregroundStyle(CenitColor.secondaryLabel)
                .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                .accessibilityHidden(true)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityLabel)
        .accessibilityAddTraits(.isImage)
    }

    /// Los puntos en la caja: x parejo de un extremo al otro; y entre `top` y `bottom` (lo más bajo un poco arriba del
    /// fondo, para que el área se vea).
    static func points(_ values: [Double], in size: CGSize) -> [CGPoint] {
        guard let low = values.min(), let high = values.max() else { return [] }
        let span = high - low
        let floor = low - span / 6
        let range = span * 1.25
        let count = values.count
        return values.enumerated().map { index, value in
            let x = count > 1 ? size.width * CGFloat(index) / CGFloat(count - 1) : size.width
            let fraction = range > 0 ? (value - floor) / range : 0.5
            let y = size.height * (bottom - (bottom - top) * CGFloat(fraction))
            return CGPoint(x: x, y: y)
        }
    }

    private func line(_ points: [CGPoint]) -> Path {
        Path { path in
            guard let first = points.first else { return }
            path.move(to: first)
            for point in points.dropFirst() { path.addLine(to: point) }
        }
    }

    private func area(_ points: [CGPoint], size: CGSize) -> Path {
        Path { path in
            guard let first = points.first, let last = points.last else { return }
            path.move(to: first)
            for point in points.dropFirst() { path.addLine(to: point) }
            path.addLine(to: CGPoint(x: last.x, y: size.height))
            path.addLine(to: CGPoint(x: first.x, y: size.height))
            path.closeSubpath()
        }
    }
}

// MARK: - Barras contra la meta

/// "Series por semana": una barra por fila, llena en el color del tipo, sobre la pista gris, con la raya del mínimo útil.
public struct GoalBars: View {
    public struct Row: Identifiable, Hashable, Sendable {
        public var id: String
        public var title: String
        public var value: Double
        public var valueText: String
        public var type: TrainingType

        public init(id: String, title: String, value: Double, valueText: String, type: TrainingType) {
            self.id = id
            self.title = title
            self.value = value
            self.valueText = valueText
            self.type = type
        }
    }

    public var rows: [Row]
    /// El valor que llena la barra entera.
    public var scale: Double
    /// Dónde va la raya.
    public var goal: Double
    public var titleWidth: CGFloat
    public var accessibilityLabel: Text

    /// Medidas del diseño: barra de 10, raya de 2 que sobresale 3 arriba y abajo, 28 para el número.
    static let barHeight: CGFloat = 10
    static let tickOverhang: CGFloat = 3
    static let numberWidth: CGFloat = 28

    @Environment(\.dynamicTypeSize) private var typeSize

    public init(rows: [Row], scale: Double, goal: Double, titleWidth: CGFloat = 76, accessibilityLabel: Text) {
        self.rows = rows
        self.scale = max(scale, 1)
        self.goal = goal
        self.titleWidth = titleWidth
        self.accessibilityLabel = accessibilityLabel
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: CenitSpacing.s) {
            ForEach(rows) { row in
                if typeSize.isAccessibilitySize {
                    // Con letra muy grande el nombre y el número van arriba y la barra debajo.
                    VStack(alignment: .leading, spacing: CenitSpacing.xs) {
                        HStack(alignment: .firstTextBaseline) {
                            title(row)
                            Spacer(minLength: CenitSpacing.xs)
                            number(row)
                        }
                        bar(row)
                    }
                } else {
                    HStack(spacing: CenitSpacing.xs) {
                        title(row).frame(width: titleWidth, alignment: .leading)
                        bar(row)
                        number(row).frame(minWidth: Self.numberWidth, alignment: .trailing)
                    }
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityLabel)
    }

    private func title(_ row: Row) -> some View {
        Text(row.title)
            .cenitFont(.supporting)
            .foregroundStyle(CenitColor.label)
            .lineLimit(typeSize.isAccessibilitySize ? 2 : 1)
            .minimumScaleFactor(typeSize.isAccessibilitySize ? 1 : CenitShrink.standard)
    }

    private func number(_ row: Row) -> some View {
        Text(row.valueText)
            .cenitFont(.supporting, weight: .semibold, numeric: true)
            .foregroundStyle(CenitColor.label)
    }

    private func bar(_ row: Row) -> some View {
        GeometryReader { proxy in
            let width = proxy.size.width
            let fraction = min(1, max(0, row.value / scale))
            let goalX = width * min(1, max(0, goal / scale))
            ZStack(alignment: .leading) {
                Capsule().fill(CenitFill())
                Capsule().fill(row.type.color).frame(width: fraction > 0 ? max(Self.barHeight, width * fraction) : 0)
                Capsule()
                    .fill(CenitColor.label.opacity(CenitAlpha.half))
                    .frame(width: CenitStroke.goal, height: Self.barHeight + Self.tickOverhang * 2)
                    .offset(x: goalX - CenitStroke.goal / 2)
            }
            .frame(height: Self.barHeight)
            .frame(maxHeight: .infinity)
        }
        .frame(height: Self.barHeight + Self.tickOverhang * 2)
    }
}

extension StrengthCurve {
    /// La curva del diseño: +12 % en 3 meses.
    public static var sample: StrengthCurve {
        StrengthCurve(values: [100, 101, 101.5, 103, 102.5, 104, 105.5, 106, 107.5, 108, 110, 111, 112],
                      labels: [Text(verbatim: "Julio"), Text(verbatim: "Agosto"), Text(verbatim: "Septiembre"), Text(verbatim: "Hoy")],
                      accessibilityLabel: Text(verbatim: "Tu fuerza subió 12 por ciento en 3 meses"))
    }
}

extension GoalBars {
    /// Las series por semana del diseño.
    public static var sample: GoalBars {
        let rows: [(String, Double, TrainingType)] = [("Pecho", 11, .empuje), ("Espalda", 14, .tiron), ("Piernas", 16, .pierna),
                                                     ("Hombros", 8, .empuje), ("Brazos", 10, .tiron), ("Core", 5, .full)]
        return GoalBars(rows: rows.map { GoalBars.Row(id: $0.0, title: $0.0, value: $0.1, valueText: Int($0.1).formatted(), type: $0.2) },
                        scale: 20, goal: 10, accessibilityLabel: Text(verbatim: "Series por semana"))
    }
}

#Preview("Progreso · claro") {
    VStack(alignment: .leading, spacing: CenitSpacing.block) {
        StrengthCurve.sample
        GoalBars.sample
    }
    .padding()
    .cenitScreenBackground()
}

#Preview("Progreso · oscuro") {
    VStack(alignment: .leading, spacing: CenitSpacing.block) {
        StrengthCurve.sample
        GoalBars.sample
    }
    .padding()
    .cenitScreenBackground()
    .preferredColorScheme(.dark)
}

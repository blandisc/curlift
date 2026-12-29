import SwiftUI

// Piezas de Programa v2 y Explorar programas v2: el camino de semanas, la tendencia de cada ejercicio, la escalera y los
// degradados de dos tipos.

// MARK: - El camino: una columna por semana, un punto por sesión

/// El camino del programa: una columna por semana con un punto por día. Lleno es hecho, contorno del tipo es lo que toca,
/// contorno gris es lo que falta; la descarga es un puntito y la prueba un punto gris con aro. La semana actual lleva la
/// franja del tipo de lo que toca.
public struct ProgramPath: View {
    public enum DayState: Sendable, Hashable { case done, next, pending }
    public enum WeekKind: Sendable, Hashable { case normal, deload, test }

    public struct Day: Sendable, Hashable {
        public var type: TrainingType
        public var state: DayState
        public init(_ type: TrainingType, _ state: DayState) {
            self.type = type
            self.state = state
        }
    }

    public struct Week: Sendable, Hashable, Identifiable {
        public var index: Int
        public var kind: WeekKind
        public var isCurrent: Bool
        public var days: [Day]
        public var id: Int { index }
        public init(index: Int, kind: WeekKind, isCurrent: Bool, days: [Day]) {
            self.index = index
            self.kind = kind
            self.isCurrent = isCurrent
            self.days = days
        }
    }

    public var weeks: [Week]
    public var accessibilityLabel: Text

    /// Caja de cada punto (16), punto (10), puntito de descarga (6) y separación entre columnas (2).
    static let box: CGFloat = 16
    static let dot: CGFloat = 10
    static let small: CGFloat = 6
    static let columnGap: CGFloat = 2

    public init(weeks: [Week], accessibilityLabel: Text) {
        self.weeks = weeks
        self.accessibilityLabel = accessibilityLabel
    }

    public var body: some View {
        HStack(alignment: .top, spacing: Self.columnGap) {
            ForEach(weeks) { week in
                column(week)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityLabel)
        .accessibilityAddTraits(.isImage)
    }

    private func column(_ week: Week) -> some View {
        let current = week.days.first { $0.state == .next }?.type ?? week.days.first?.type ?? .empuje
        return VStack(spacing: CenitSpacing.xs) {
            ForEach(Array(week.days.enumerated()), id: \.offset) { _, day in
                Self.dot(day, kind: week.kind).frame(width: Self.box, height: Self.box)
            }
            Text(week.index, format: .number)
                .cenitFont(.legend, weight: week.isCurrent ? .bold : .regular, numeric: true)
                .foregroundStyle(week.isCurrent ? CenitColor.label : CenitColor.secondaryLabel)
                .lineLimit(1)
                .minimumScaleFactor(CenitShrink.number)
                .dynamicTypeSize(...DynamicTypeSize.xxLarge)
        }
        .padding(.top, CenitSpacing.s)
        .padding(.bottom, CenitSpacing.xs)
        .frame(maxWidth: .infinity)
        .background {
            if week.isCurrent {
                RoundedRectangle(cornerRadius: CenitRadius.row, style: .continuous).fill(current.tint(.band))
            }
        }
    }

    @ViewBuilder
    static func dot(_ day: Day, kind: WeekKind) -> some View {
        switch (day.state, kind) {
        case (.done, _):
            Circle().fill(day.type.color).frame(width: dot, height: dot)
        case (.next, _):
            Circle().strokeBorder(day.type.color, lineWidth: CenitStroke.now).frame(width: dot, height: dot)
        case (.pending, .deload):
            LegendDot(.deload)
        case (.pending, .test):
            LegendDot(.test)
        case (.pending, .normal):
            Circle().strokeBorder(CenitColor.tertiaryLabel, lineWidth: CenitStroke.hairline).frame(width: dot, height: dot)
        }
    }

    /// El punto de la leyenda: el puntito de la descarga o el punto con aro de la prueba.
    public struct LegendDot: View {
        public var kind: WeekKind
        public init(_ kind: WeekKind) { self.kind = kind }

        public var body: some View {
            switch kind {
            case .deload:
                Circle().strokeBorder(CenitColor.tertiaryLabel, lineWidth: CenitStroke.hairline)
                    .frame(width: ProgramPath.small, height: ProgramPath.small)
            case .test:
                // Punto de 10 con un aro de 1 a 2 pt de distancia (caja de 16), como el diseño.
                Circle().fill(CenitColor.tertiaryLabel)
                    .frame(width: ProgramPath.dot, height: ProgramPath.dot)
                    .frame(width: ProgramPath.box, height: ProgramPath.box)
                    .overlay(Circle().strokeBorder(CenitColor.tertiaryLabel, lineWidth: 1))
            case .normal:
                Circle().strokeBorder(CenitColor.tertiaryLabel, lineWidth: CenitStroke.hairline)
                    .frame(width: ProgramPath.dot, height: ProgramPath.dot)
            }
        }
    }
}

// MARK: - Cómo sube un ejercicio

/// Las últimas sesiones de un ejercicio (llenas, en el color del tipo) y, en contorno, la que sigue. Sin ejes: la altura va
/// de 8 a 30 pt entre el mínimo y el máximo.
public struct ProgressionTrend: View {
    public var history: [Double]
    public var next: Double

    static let width: CGFloat = 66
    static let height: CGFloat = 30
    static let minimum: CGFloat = 8
    static let gap: CGFloat = 3

    @Environment(\.trainingType) private var type

    public init(history: [Double], next: Double) {
        self.history = history
        self.next = next
    }

    public var body: some View {
        let all = history + [next]
        let low = all.min() ?? 0
        let span = max((all.max() ?? 0) - low, 0)
        func height(_ value: Double) -> CGFloat {
            span == 0 ? Self.height : Self.minimum + CGFloat((value - low) / span) * (Self.height - Self.minimum)
        }
        return HStack(alignment: .bottom, spacing: Self.gap) {
            ForEach(Array(history.enumerated()), id: \.offset) { _, value in
                RoundedRectangle(cornerRadius: CenitRadius.tick, style: .continuous).fill(type.color)
                    .frame(maxWidth: .infinity).frame(height: height(value))
            }
            RoundedRectangle(cornerRadius: CenitRadius.tick, style: .continuous)
                .strokeBorder(type.color, lineWidth: CenitStroke.hairline)
                .frame(maxWidth: .infinity).frame(height: height(next))
        }
        .frame(width: Self.width, height: Self.height, alignment: .bottom)
        .accessibilityHidden(true)
    }
}

// MARK: - La escalera

/// La escalera (gráfica A de Explorar): el peso del ejercicio principal semana a semana, con la descarga como un escalón
/// abajo. Línea del color del tipo y área con su tinte.
public struct StairChart: View {
    public var weights: [Double]
    public var height: CGFloat
    public var accessibilityLabel: Text

    /// 64 en la placa recomendada; 44 en la lista.
    public static let plateHeight: CGFloat = 64
    public static let rowHeight: CGFloat = 44
    static let lineWidth: CGFloat = 2.5

    @Environment(\.trainingType) private var type

    public init(weights: [Double], height: CGFloat = StairChart.rowHeight, accessibilityLabel: Text) {
        self.weights = weights
        self.height = height
        self.accessibilityLabel = accessibilityLabel
    }

    public var body: some View {
        Canvas { context, size in
            guard !weights.isEmpty else { return }
            let line = Self.path(weights, in: size)
            var area = line
            area.addLine(to: CGPoint(x: size.width, y: size.height))
            area.addLine(to: CGPoint(x: 0, y: size.height))
            area.closeSubpath()
            context.fill(area, with: .color(type.tint(.selected)))
            context.stroke(line, with: .color(type.color), style: StrokeStyle(lineWidth: Self.lineWidth, lineJoin: .round))
        }
        .frame(height: height)
        .accessibilityElement()
        .accessibilityLabel(accessibilityLabel)
        .accessibilityAddTraits(.isImage)
    }

    /// Como el diseño: abajo el 97 % del mínimo, arriba el máximo; un escalón por semana.
    static func path(_ weights: [Double], in size: CGSize) -> Path {
        let low = (weights.min() ?? 0) * 0.97
        let high = weights.max() ?? 1
        let span = max(high - low, 1e-9)
        let step = size.width / CGFloat(weights.count)
        func y(_ w: Double) -> CGFloat { size.height - 2 - CGFloat((w - low) / span) * (size.height - 8) }
        var path = Path()
        path.move(to: CGPoint(x: 0, y: y(weights[0])))
        for (i, w) in weights.enumerated() {
            path.addLine(to: CGPoint(x: CGFloat(i) * step, y: y(w)))
            path.addLine(to: CGPoint(x: CGFloat(i + 1) * step, y: y(w)))
        }
        return path
    }
}

// MARK: - Degradados de dos tipos

extension View {
    /// El fondo de Programa: el primer tipo arriba (12 %, 16 % en oscuro), el segundo a media altura (8 %) y el fondo a los
    /// 300 pt.
    public func cenitProgramBackground(_ types: [TrainingType]) -> some View {
        background(ProgramTintBackground(types: types).ignoresSafeArea())
    }

    /// La placa recomendada de Explorar: degradado a 160° del primer tipo (14 %) al segundo (8 %) y a la tarjeta, radio 28
    /// y la sombra de la placa.
    public func cenitProgramPlate(_ types: [TrainingType]) -> some View {
        let shape = RoundedRectangle(cornerRadius: CenitRadius.card, style: .continuous)
        let first = types.first ?? .empuje
        let second = types.dropFirst().first ?? first
        return background {
            CSSLinearGradient(angle: .degrees(160), stops: [
                .init(color: first.tint(.screen), location: 0),
                .init(color: second.tint(.trail), location: 0.4),
                .init(color: CenitColor.card, location: 0.75),
            ])
            .background(CenitColor.card)
            .clipShape(shape)
            .overlay(shape.strokeBorder(CenitColor.cardFrame.opacity(CenitAlpha.muted), lineWidth: CenitStroke.separator))
            .cenitShadow(.plate)
        }
    }
}

private struct ProgramTintBackground: View {
    let types: [TrainingType]
    static let fadeHeight: CGFloat = 300

    var body: some View {
        let first = types.first ?? .empuje
        let second = types.dropFirst().first ?? first
        VStack(spacing: 0) {
            LinearGradient(stops: [
                .init(color: first.tint(.plate), location: 0),
                .init(color: second.tint(.trail), location: 0.45),
                .init(color: CenitColor.background, location: 1),
            ], startPoint: .top, endPoint: .bottom)
            .frame(height: Self.fadeHeight)
            CenitColor.background
        }
        .background(CenitColor.background)
    }
}

// MARK: - Muestras

extension ProgramPath {
    /// El camino del diseño: semana 6 de 12, pierna, tirón y empuje; descarga en la 8 y prueba en la 12.
    public static var sample: ProgramPath {
        let order: [TrainingType] = [.pierna, .tiron, .empuje]
        let weeks = (1...12).map { n in
            Week(index: n, kind: n == 8 ? .deload : n == 12 ? .test : .normal, isCurrent: n == 6,
                 days: order.enumerated().map { k, type in
                     Day(type, n < 6 || (n == 6 && k < 2) ? .done : n == 6 && k == 2 ? .next : .pending)
                 })
        }
        return ProgramPath(weeks: weeks, accessibilityLabel: Text(verbatim: "Semana 6 de 12"))
    }
}

#Preview("Programa · claro") {
    ProgramPiecesPreview().padding().cenitScreenBackground()
}

#Preview("Programa · oscuro") {
    ProgramPiecesPreview().padding().cenitScreenBackground().preferredColorScheme(.dark)
}

struct ProgramPiecesPreview: View {
    /// El alto de la placa de muestra.
    static let samplePlateHeight: CGFloat = 120

    var body: some View {
        VStack(alignment: .leading, spacing: CenitSpacing.l) {
            ProgramPath.sample
            HStack(spacing: CenitSpacing.m) {
                ProgressionTrend(history: [92.5, 95, 95, 97.5, 100], next: 102.5).trainingType(.empuje)
                ProgressionTrend(history: [105, 112.5, 120, 105, 112.5], next: 120).trainingType(.pierna)
                ProgressionTrend(history: [5, 7.5, 7.5, 10, 10], next: 12.5).trainingType(.tiron)
            }
            StairChart(weights: [100, 102.5, 102.5, 105, 105, 107.5, 107.5, 100, 110, 112.5, 112.5, 115], height: StairChart.plateHeight,
                       accessibilityLabel: Text(verbatim: "Press banca, de 100 a 115 kg"))
                .trainingType(.empuje)
            Color.clear.frame(height: Self.samplePlateHeight).frame(maxWidth: .infinity)
                .cenitProgramPlate([.pierna, .tiron])
        }
    }
}

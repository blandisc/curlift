import SwiftUI

// MARK: - Barras contra la meta

/// Por músculo: una barra horizontal por fila contra la meta (la raya), ordenadas de lo que más falta a lo que sobra. Las
/// que no llegan van en el color de la etiqueta con "faltan 4" en seminegrita; las que llegan, en gris medio con
/// "12 de 10".
public struct TargetBars: View {
    public struct Row: Identifiable, Hashable, Sendable {
        public var id: String
        public var title: String
        public var value: Double
        public var isShort: Bool
        public var valueText: String

        public init(id: String, title: String, value: Double, isShort: Bool, valueText: String) {
            self.id = id
            self.title = title
            self.value = value
            self.isShort = isShort
            self.valueText = valueText
        }
    }

    private let rows: [Row]
    private let goal: Double
    private let accessibilityLabel: Text
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.cenitChartEmphasis) private var emphasis

    static let barHeight: CGFloat = 10
    static let titleWidth: CGFloat = 76
    static let valueWidth: CGFloat = 78
    static let mark = CGSize(width: 2, height: 18)

    public init(rows: [Row], goal: Double, accessibilityLabel: Text) {
        self.rows = rows
        self.goal = goal
        self.accessibilityLabel = accessibilityLabel
    }

    private var scale: Double { max(goal * 1.4, rows.map(\.value).max() ?? 0, 1) }

    public var body: some View {
        VStack(alignment: .leading, spacing: CenitSpacing.group) {
            ForEach(rows) { row in
                if typeSize.isAccessibilitySize {
                    VStack(alignment: .leading, spacing: CenitSpacing.inline) {
                        HStack {
                            title(row)
                            Spacer(minLength: CenitSpacing.item)
                            value(row)
                        }
                        bar(row)
                    }
                } else {
                    HStack(spacing: CenitSpacing.group) {
                        title(row).frame(width: Self.titleWidth, alignment: .leading)
                        bar(row)
                        value(row).frame(width: Self.valueWidth, alignment: .trailing)
                    }
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityLabel)
    }

    private func title(_ row: Row) -> some View {
        Text(verbatim: row.title).cenitFont(.supporting).lineLimit(1).minimumScaleFactor(CenitShrink.standard)
    }

    private func value(_ row: Row) -> some View {
        Text(verbatim: row.valueText)
            .cenitFont(.meta, weight: row.isShort ? .semibold : nil, rounded: true)
            .foregroundStyle(row.isShort ? emphasis?.due ?? CenitColor.label : CenitColor.secondaryLabel)
            .lineLimit(1)
    }

    private func bar(_ row: Row) -> some View {
        GeometryReader { proxy in
            let width = proxy.size.width
            ZStack(alignment: .leading) {
                Capsule().fill(CenitColor.Chart.track.color).frame(height: Self.barHeight)
                if row.value > 0 {
                    Capsule().fill(row.isShort ? emphasis?.due ?? CenitColor.label : emphasis?.strong ?? CenitColor.Chart.muted.color)
                        .frame(width: max(Self.barHeight, width * CGFloat(min(1, row.value / scale))), height: Self.barHeight)
                }
                RoundedRectangle(cornerRadius: Self.mark.width / 2)
                    .fill(CenitColor.label)
                    .frame(width: Self.mark.width, height: Self.mark.height)
                    .offset(x: width * CGFloat(min(1, goal / scale)) - Self.mark.width / 2)
            }
            .frame(maxHeight: .infinity)
        }
        .frame(height: Self.mark.height)
    }
}

/// Por músculo parejo: una barra con nombre por músculo y una rayita en tu mínimo. La que no llega va en gris con la palabra
/// "poco" (el ámbar ya es racha y récord), la que se pasa en coral y la que cae adentro en menta. `compact` es la ficha de
/// Cómo vas: más delgada y sin números.
public struct BalanceBars: View {
    public enum Level: Hashable, Sendable { case short, even, over }

    public struct Row: Identifiable, Hashable, Sendable {
        public var id: String
        public var title: String
        public var value: Double
        public var level: Level
        public var valueText: String

        public init(id: String, title: String, value: Double, level: Level, valueText: String) {
            self.id = id
            self.title = title
            self.value = value
            self.level = level
            self.valueText = valueText
        }
    }

    private let rows: [Row]
    private let floor: Double
    private let ceiling: Double
    private let compact: Bool
    private let accessibilityLabel: Text
    /// Con selección, los nombres van en su color y el número sale solo del músculo que tocas.
    private let selection: Binding<String?>?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ScaledMetric(relativeTo: .caption) private var compactRow: CGFloat = 15
    @ScaledMetric(relativeTo: .body) private var regularRow: CGFloat = 28

    static let compactBar: CGFloat = 6
    static let regularBar: CGFloat = 10
    /// Cuánto aire queda a la derecha del tope: la escala llega a 1.3 veces el tope (o a la barra más larga).
    static let headroom = 1.3
    /// Sin franja ni orillas verdes, que cruzaban todos los renglones como una reja; en cada renglón, una rayita gris en tu
    /// mínimo. Lo que se pasa del tope lo dice el coral de la barra.
    public static let tick: CGFloat = 2
    static let tickOverhang: CGFloat = 3
    public static var tickColor: Color { CenitColor.secondaryLabel }

    public init(rows: [Row], floor: Double, ceiling: Double, compact: Bool = false, selection: Binding<String?>? = nil,
                accessibilityLabel: Text) {
        self.selection = selection
        self.rows = rows
        self.floor = floor
        self.ceiling = ceiling
        self.compact = compact
        self.accessibilityLabel = accessibilityLabel
    }

    private var rowHeight: CGFloat { compact ? compactRow : regularRow }
    private var barHeight: CGFloat { compact ? Self.compactBar : Self.regularBar }
    private var scale: Double { max(ceiling * Self.headroom, rows.map(\.value).max() ?? 0, 1) }

    public static func color(_ level: Level) -> Color {
        switch level {
        case .short: CenitColor.secondaryLabel
        case .even: CenitColor.Topic.muscles.color
        case .over: CenitColor.Progress.over.color
        }
    }

    public var body: some View {
        HStack(alignment: .top, spacing: compact ? CenitSpacing.item : CenitSpacing.group) {
            VStack(alignment: .leading, spacing: 0) {
                ForEach(rows) { row in
                    Text(verbatim: row.title)
                        .cenitFont(compact ? .meta : .supporting, weight: !compact || row.level == .even ? nil : .semibold)
                        .foregroundStyle(compact && row.level == .even ? CenitColor.secondaryLabel
                                         : compact && row.level == .short ? CenitColor.label
                                         : compact || (selection != nil && row.level != .even) ? Self.color(row.level) : CenitColor.label)
                        .lineLimit(1).minimumScaleFactor(CenitShrink.standard)
                        .frame(height: rowHeight)
                }
            }
            .fixedSize(horizontal: true, vertical: false)
            bars
            if compact, rows.contains(where: { $0.level == .short }) {
                // Lo que va atrás lo dice la palabra, no un color.
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(rows) { row in
                        Text("poco", bundle: .module, comment: "Por músculo: un músculo que va atrás esta semana")
                            .cenitFont(.meta)
                            .foregroundStyle(CenitColor.secondaryLabel)
                            .opacity(row.level == .short ? 1 : 0)
                            .lineLimit(1)
                            .frame(height: rowHeight)
                    }
                }
                .fixedSize(horizontal: true, vertical: false)
                .accessibilityHidden(true)
            }
            if !compact {
                VStack(alignment: .trailing, spacing: 0) {
                    ForEach(rows) { row in
                        Text(verbatim: row.valueText)
                            .opacity(selection == nil || selection?.wrappedValue == row.id ? 1 : 0)
                            .cenitFont(.meta, weight: row.level == .even ? nil : .semibold, rounded: true)
                            .foregroundStyle(row.level == .even ? CenitColor.secondaryLabel : Self.color(row.level))
                            .lineLimit(1)
                            .frame(height: rowHeight)
                    }
                }
                .fixedSize(horizontal: true, vertical: false)
            }
        }
        .overlay {
            if let selection {
                VStack(spacing: 0) {
                    ForEach(rows) { row in
                        Color.clear.contentShape(Rectangle()).frame(height: rowHeight)
                            .onTapGesture {
                                withAnimation(CenitMotion.animation(CenitMotion.tick, reduceMotion: reduceMotion)) { selection.wrappedValue = selection.wrappedValue == row.id ? nil : row.id }
                            }
                    }
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityLabel)
    }

    /// La franja una sola vez detrás de todas las filas, y encima una barra por fila.
    private var bars: some View {
        GeometryReader { proxy in
            let width = proxy.size.width
            let x: (Double) -> CGFloat = { width * CGFloat(min(1, $0 / scale)) }
            let y: (Int) -> CGFloat = { rowHeight * CGFloat($0) + (rowHeight - barHeight) / 2 }
            ZStack(alignment: .topLeading) {
                // Las pistas abajo, la franja encima de ellas (se ve aun dentro de la pista) y las barras arriba.
                ForEach(rows.indices, id: \.self) { index in
                    Capsule().fill(CenitColor.Chart.track.color)
                        .frame(width: width, height: barHeight)
                        .offset(y: y(index))
                }
                ForEach(Array(rows.enumerated()), id: \.element.id) { index, row in
                    if row.value > 0 {
                        Capsule().fill(Self.color(row.level))
                            .frame(width: max(barHeight, x(row.value)), height: barHeight)
                            .offset(y: y(index))
                    }
                }
                // La marca de tu mínimo en cada renglón, encima de la barra, como la meta de una carrera.
                ForEach(rows.indices, id: \.self) { index in
                    Capsule().fill(Self.tickColor)
                        .frame(width: Self.tick, height: barHeight + 2 * Self.tickOverhang)
                        .offset(x: x(floor) - Self.tick / 2, y: y(index) - Self.tickOverhang)
                }
            }
        }
        .frame(height: rowHeight * CGFloat(rows.count))
    }
}

// MARK: - Racha en barritas

/// Constancia en Cómo vas: una barrita por semana (alto 22, radio 4, a 3). La racha actual en el color de la etiqueta,
/// las semanas que cumplieron fuera de la racha en gris medio y las que no, en la pista. La semana en curso va al 55 %.
public struct StreakBars: View {
    public enum Week: Hashable, Sendable { case streak, met, missed }

    private let weeks: [Week]
    @Environment(\.cenitChartEmphasis) private var emphasis
    public static let height: CGFloat = 22
    static let radius: CGFloat = 4
    static let gap: CGFloat = 3
    /// La semana en curso (la última) todavía no termina.
    static let currentOpacity: Double = 0.55

    /// - Parameter weeks: de la más vieja a la semana en curso.
    public init(weeks: [Week]) {
        self.weeks = weeks
    }

    public var body: some View {
        HStack(spacing: Self.gap) {
            ForEach(Array(weeks.enumerated()), id: \.offset) { index, week in
                RoundedRectangle(cornerRadius: Self.radius, style: .continuous)
                    .fill(week == .streak ? emphasis?.due ?? Self.color(week) : Self.color(week))
                    .opacity(index == weeks.count - 1 ? Self.currentOpacity : 1)
            }
        }
        .frame(height: Self.height)
        .accessibilityHidden(true)
    }

    static func color(_ week: Week) -> Color {
        switch week {
        case .streak: CenitColor.label
        case .met: CenitColor.Chart.muted.color
        case .missed: CenitColor.Chart.track.color
        }
    }
}

// MARK: - Mapa de constancia

/// Constancia en Tu progreso: un cuadro por día (semanas × 7) en un solo color: entrenaste en el color de la etiqueta,
/// descanso en la pista y lo que no ha llegado con contorno. Los meses van arriba.
public struct ActivityHeatmap: View {
    @Environment(\.cenitChartEmphasis) private var emphasis
    public enum Cell: Hashable, Sendable { case trained, rest, future, paused }

    private let columns: [[Cell]]
    private let months: [Int: String]
    private let accessibilityLabel: Text
    /// El mapa chico de la tarjeta de Constancia: cuadros cuadrados pegados, sin meses.
    private let compact: Bool

    public static let cell: CGFloat = 14
    static let gap: CGFloat = 4
    static let radius: CGFloat = 3
    static let compactGap: CGFloat = 2
    static let pausedOpacity: Double = 0.28
    static let compactRadius: CGFloat = 2
    /// El alto del renglón de los meses.
    static let monthRow: CGFloat = 16

    /// - Parameters:
    ///   - columns: una columna por semana (lunes arriba), de la más vieja a la de hoy.
    ///   - months: la etiqueta del mes sobre la columna donde empieza.
    public init(columns: [[Cell]], months: [Int: String] = [:], compact: Bool = false, accessibilityLabel: Text) {
        self.columns = columns
        self.months = months
        self.compact = compact
        self.accessibilityLabel = accessibilityLabel
    }

    public var body: some View {
        if compact { grid } else { full }
    }

    /// Solo los cuadros, cuadrados.
    private var grid: some View {
        HStack(spacing: Self.compactGap) {
            ForEach(columns.indices, id: \.self) { index in
                VStack(spacing: Self.compactGap) {
                    ForEach(columns[index].indices, id: \.self) { row in
                        cell(columns[index][row]).aspectRatio(1, contentMode: .fit)
                    }
                }
                .frame(maxWidth: .infinity)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityLabel)
    }

    private var full: some View {
        VStack(alignment: .leading, spacing: CenitSpacing.inline) {
            HStack(spacing: Self.gap) {
                ForEach(columns.indices, id: \.self) { index in
                    Color.clear
                        .frame(maxWidth: .infinity)
                        .overlay(alignment: .leading) {
                            if let month = months[index] {
                                Text(verbatim: month).cenitFont(.meta).foregroundStyle(CenitColor.secondaryLabel).fixedSize()
                            }
                        }
                }
            }
            .frame(height: Self.monthRow)
            .dynamicTypeSize(...DynamicTypeSize.xxLarge)
            HStack(spacing: Self.gap) {
                ForEach(columns.indices, id: \.self) { index in
                    VStack(spacing: Self.gap) {
                        ForEach(columns[index].indices, id: \.self) { row in
                            cell(columns[index][row])
                        }
                    }
                    .frame(maxWidth: .infinity)
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityLabel)
    }

    @ViewBuilder
    private func cell(_ cell: Cell) -> some View {
        let shape = RoundedRectangle(cornerRadius: compact ? Self.compactRadius : Self.radius, style: .continuous)
        Group {
            switch cell {
            case .trained: shape.fill(emphasis?.due ?? CenitColor.label)
            case .rest: shape.fill(CenitColor.Chart.track.color)
            case .future: shape.strokeBorder(CenitColor.Chart.track.color, lineWidth: 1)
            // Un día en pausa (racha en pausa): el color de entrenar, tenue.
            case .paused: shape.fill((emphasis?.due ?? CenitColor.label).opacity(Self.pausedOpacity))
            }
        }
        .frame(height: compact ? nil : Self.cell)
    }
}

// MARK: - Leyenda

/// La leyenda de una gráfica: "■ Hecho  ⬚ Planeado", "■ Entrenaste  ■ Descanso".
public struct ChartLegend: View {
    public enum Mark: Hashable, Sendable { case filled, dashed, track }

    private let items: [(mark: Mark, title: Text)]
    private let filled: Color?
    static let swatch: CGFloat = 10

    /// - Parameter filled: el color de lo lleno, si la gráfica no va en el de la etiqueta (la constancia en ámbar).
    public init(_ items: [(mark: Mark, title: Text)], filled: Color? = nil) {
        self.items = items
        self.filled = filled
    }

    public var body: some View {
        HStack(spacing: CenitSpacing.m) {
            ForEach(Array(items.enumerated()), id: \.offset) { _, item in
                HStack(spacing: CenitSpacing.inline) {
                    swatch(item.mark)
                    item.title
                }
            }
        }
        .cenitFont(.meta)
        .foregroundStyle(CenitColor.secondaryLabel)
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder
    private func swatch(_ mark: Mark) -> some View {
        let shape = RoundedRectangle(cornerRadius: CenitRadius.tick, style: .continuous)
        switch mark {
        case .filled: shape.fill(filled ?? CenitColor.label).frame(width: Self.swatch, height: Self.swatch)
        case .track: shape.fill(CenitColor.Chart.track.color).frame(width: Self.swatch, height: Self.swatch)
        case .dashed:
            shape.strokeBorder(CenitColor.secondaryLabel, style: StrokeStyle(lineWidth: CenitStroke.hairline, dash: [2, 2]))
                .frame(width: Self.swatch, height: Self.swatch)
        }
    }
}

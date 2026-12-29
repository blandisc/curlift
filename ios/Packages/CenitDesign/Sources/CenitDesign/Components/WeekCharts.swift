import SwiftUI

// Las gráficas de Entrenar y del detalle de rutina: el punto del tipo, las series por músculo, la constancia y las barritas
// de un programa.

/// Un punto del color de un tipo: lleno es hecho; contorno es lo que toca.
public struct TypeDot: View {
    public var type: TrainingType
    public var filled: Bool
    public var diameter: CGFloat
    /// Opacidad del contorno (lo que toca va al 70 % en las filas de puntos).
    public var outlineOpacity: CenitOpacity?

    public init(_ type: TrainingType, filled: Bool, diameter: CGFloat = 8, outlineOpacity: CenitOpacity? = nil) {
        self.type = type
        self.filled = filled
        self.diameter = diameter
        self.outlineOpacity = outlineOpacity
    }

    public var body: some View {
        Group {
            if filled {
                Circle().fill(type.color)
            } else {
                Circle().strokeBorder(outlineOpacity.map { type.color(opacity: $0) } ?? type.color, lineWidth: CenitStroke.hairline)
            }
        }
        .frame(width: diameter, height: diameter)
    }
}

/// Una serie planeada de una rutina: contorno del tipo al 70 %; el calentamiento es un puntito gris, al fallo lleva el
/// contorno marcado y el drop un puntito a la derecha.
public struct PlannedSetDot: View {
    public enum Size: Sendable {
        /// 10 pt: en la fila del ejercicio.
        case row
        /// 12 pt: en la lista de series al editar.
        case editor

        var diameter: CGFloat { self == .row ? 10 : 12 }
    }

    /// El calentamiento mide 6 pt; el puntito del drop, 4 pt a 7 pt del centro.
    private static let warmup: CGFloat = 6
    private static let dropDot: CGFloat = 4
    private static let dropOffset: CGFloat = 7

    public var kind: SetDot.Kind
    public var size: Size
    @Environment(\.trainingType) private var type

    public init(_ kind: SetDot.Kind, size: Size = .row) {
        self.kind = kind
        self.size = size
    }

    public var body: some View {
        Group {
            switch kind {
            case .warmup:
                Circle().fill(CenitColor.secondaryLabel).frame(width: Self.warmup, height: Self.warmup)
            case .failure:
                Circle().strokeBorder(type.color, lineWidth: CenitStroke.now).frame(width: size.diameter, height: size.diameter)
            case .drop:
                Circle().strokeBorder(type.color(opacity: .toDo), lineWidth: CenitStroke.hairline)
                    .frame(width: size.diameter, height: size.diameter)
                    .overlay {
                        Circle().fill(type.color(opacity: .toDo)).frame(width: Self.dropDot, height: Self.dropDot).offset(x: Self.dropOffset)
                    }
            case .normal, .perSide, .timed:
                Circle().strokeBorder(type.color(opacity: .toDo), lineWidth: CenitStroke.hairline)
                    .frame(width: size.diameter, height: size.diameter)
            }
        }
        .accessibilityHidden(true)
    }
}

// MARK: - Series por músculo

/// Filas de puntos por músculo: un punto por serie, lo hecho lleno en el color del tipo de la sesión donde se hizo y lo
/// que toca en contorno. La raya es el mínimo útil; el número de la derecha se marca cuando queda corto.
public struct MuscleDotChart: View {
    public struct Row: Identifiable, Hashable, Sendable {
        public var id: String
        public var title: String
        public var dots: [DotRow.Dot]
        public var count: Int

        public init(id: String, title: String, dots: [DotRow.Dot], count: Int? = nil) {
            self.id = id
            self.title = title
            self.dots = dots
            self.count = count ?? dots.count
        }
    }

    /// Medidas del diseño: punto de 8, separación de 4, 76 pt para el nombre y 28 para el número.
    private static let dot: CGFloat = 8
    private static let gap: CGFloat = 4
    private static let numberWidth: CGFloat = 28
    /// Como mucho 20 puntos por fila (el diseño corta ahí).
    private static let cap = 20

    public var rows: [Row]
    /// El mínimo útil: dónde va la raya y la etiqueta de arriba. Nil: sin raya (lo que trabaja una rutina).
    public var goal: Int?
    /// El color con que se marca el número de lo que queda corto (el tipo que toca). Nil: no se marca.
    public var warning: TrainingType?
    public var titleWidth: CGFloat
    public var label: Text

    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var dotsWidth: CGFloat = 0

    public init(rows: [Row], goal: Int? = nil, warning: TrainingType? = nil, titleWidth: CGFloat = 76, accessibilityLabel: Text) {
        self.rows = rows
        self.goal = goal
        self.warning = warning
        self.titleWidth = titleWidth
        self.label = accessibilityLabel
    }

    private func isShort(_ row: Row) -> Bool { goal.map { row.count < $0 } ?? false }
    private var slot: CGFloat { Self.dot + Self.gap }
    /// La raya va entre el punto `goal` y el siguiente.
    private var goalX: CGFloat { CGFloat(goal ?? 0) * slot - Self.gap / 2 }

    public var body: some View {
        VStack(alignment: .leading, spacing: CenitSpacing.xs) {
            if let goal, !typeSize.isAccessibilitySize {
                // La etiqueta del mínimo, centrada sobre la raya.
                HStack(spacing: 0) {
                    Color.clear.frame(width: titleWidth, height: 0)
                    Text(goal.formatted())
                        .cenitFont(.legend, numeric: true)
                        .foregroundStyle(CenitColor.secondaryLabel)
                        .fixedSize()
                        .frame(width: 0)
                        .offset(x: goalX)
                    Spacer(minLength: 0)
                }
                .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
            }
            ForEach(rows) { row in
                if typeSize.isAccessibilitySize {
                    // Con letra muy grande el nombre y el número van arriba y los puntos debajo.
                    VStack(alignment: .leading, spacing: CenitSpacing.xxs) {
                        HStack(alignment: .firstTextBaseline) {
                            title(row)
                            Spacer(minLength: CenitSpacing.xs)
                            number(row)
                        }
                        dots(row)
                    }
                } else {
                    HStack(spacing: 0) {
                        title(row).frame(width: titleWidth, alignment: .leading)
                        dots(row)
                        number(row).frame(minWidth: Self.numberWidth, alignment: .trailing)
                    }
                }
            }
        }
        .accessibilityElement()
        .accessibilityLabel(label)
    }

    private func title(_ row: Row) -> some View {
        Text(row.title)
            .cenitFont(.supporting)
            .foregroundStyle(goal == nil || isShort(row) ? CenitColor.label : CenitColor.secondaryLabel)
            .lineLimit(typeSize.isAccessibilitySize ? 2 : 1)
            .minimumScaleFactor(typeSize.isAccessibilitySize ? 1 : CenitShrink.standard)
    }

    private func number(_ row: Row) -> some View {
        Text(row.count.formatted())
            .cenitFont(.supporting, weight: .semibold, numeric: true)
            .foregroundStyle(isShort(row) && warning != nil ? AnyShapeStyle(TypeColor(warning)) : AnyShapeStyle(CenitColor.label))
    }

    private func dots(_ row: Row) -> some View {
        // Los que caben en el ancho (y nunca más de 20).
        let capacity = dotsWidth > 0 ? max(0, Int((dotsWidth + Self.gap) / slot)) : Self.cap
        let shown = Array(row.dots.prefix(min(Self.cap, capacity)))
        return HStack(spacing: Self.gap) {
            ForEach(Array(shown.enumerated()), id: \.offset) { _, dot in
                TypeDot(dot.type, filled: dot.filled, diameter: Self.dot, outlineOpacity: .toDo)
            }
        }
        .frame(maxWidth: .infinity, minHeight: Self.dot * 2, alignment: .leading)
        .overlay(alignment: .leading) {
            if goal != nil {
                Capsule()
                    .fill(CenitColor.separator)
                    .frame(width: CenitStroke.goal, height: Self.dot * 2 + Self.gap)
                    .offset(x: goalX - CenitStroke.goal / 2)
            }
        }
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { dotsWidth = $0 }
    }
}

extension MuscleDotChart {
    /// Las series por músculo del diseño: hombros y core van cortos.
    public static var sample: MuscleDotChart {
        func dots(_ done: [(TrainingType, Int)], _ planned: [(TrainingType, Int)]) -> [DotRow.Dot] {
            done.flatMap { Array(repeating: DotRow.Dot($0.0, filled: true), count: $0.1) }
                + planned.flatMap { Array(repeating: DotRow.Dot($0.0, filled: false), count: $0.1) }
        }
        let rows: [Row] = [
            Row(id: "pecho", title: String(localized: "Pecho", bundle: .module), dots: dots([(.full, 3)], [(.empuje, 8)])),
            Row(id: "espalda", title: String(localized: "Espalda", bundle: .module), dots: dots([(.tiron, 8), (.full, 3)], [(.tiron, 8)])),
            Row(id: "hombros", title: String(localized: "Hombros", bundle: .module), dots: dots([(.tiron, 2)], [(.empuje, 4)])),
            Row(id: "core", title: String(localized: "Core", bundle: .module), dots: dots([(.pierna, 2), (.full, 2)], [])),
        ]
        return MuscleDotChart(rows: rows, goal: 10, warning: .empuje,
                              accessibilityLabel: Text("Pecho 11, Espalda 19, Hombros 6, Core 4. Mínimo útil, 10 series.", bundle: .module))
    }
}

// MARK: - Constancia

/// La constancia: un punto por día, una columna por semana (de lunes a domingo) y los meses arriba.
/// Grande y del color del tipo si se entrenó; un puntito si no; hoy, un aro del tipo que toca. Se toca un día para verlo.
public struct ConsistencyGrid: View {
    public enum Cell: Hashable, Sendable {
        case done(TrainingType)
        case rest
        case today(TrainingType?)
        case future
    }

    public struct Day: Identifiable, Hashable, Sendable {
        public var id: Int
        public var cell: Cell
        /// "miércoles 21 de oct, Full body".
        public var accessibilityLabel: String

        public init(id: Int, cell: Cell, accessibilityLabel: String) {
            self.id = id
            self.cell = cell
            self.accessibilityLabel = accessibilityLabel
        }
    }

    /// Medidas del diseño: filas de 17 pt con 3 de separación, 2 entre columnas, 14 para las iniciales.
    private static let rowHeight: CGFloat = 17
    private static let rowGap: CGFloat = 3
    private static let columnGap: CGFloat = 2
    private static let initialsWidth: CGFloat = 14
    private static let headerHeight: CGFloat = 14
    private static let big: CGFloat = 13
    private static let small: CGFloat = 5
    /// Una etiqueta de mes ocupa cuatro columnas.
    private static let monthSpan = 4

    public var columns: [[Day]]
    /// Etiquetas de mes por columna.
    public var months: [Int: String]
    /// Iniciales a la izquierda por fila (0 = lunes): L, X, V.
    public var initials: [Int: String]
    @Binding public var selection: Int?

    public init(columns: [[Day]], months: [Int: String], initials: [Int: String], selection: Binding<Int?>) {
        self.columns = columns
        self.months = months
        self.initials = initials
        _selection = selection
    }

    public var body: some View {
        HStack(alignment: .top, spacing: Self.columnGap) {
            VStack(alignment: .leading, spacing: Self.rowGap) {
                Color.clear.frame(height: Self.headerHeight)
                ForEach(0..<7, id: \.self) { row in
                    Text(verbatim: initials[row] ?? "")
                        .cenitFont(.legend)
                        .foregroundStyle(CenitColor.tertiaryLabel)
                        .frame(height: Self.rowHeight)
                }
            }
            .frame(width: Self.initialsWidth, alignment: .leading)
            .accessibilityHidden(true)
            HStack(alignment: .top, spacing: Self.columnGap) {
                ForEach(Array(columns.enumerated()), id: \.offset) { index, column in
                    VStack(spacing: Self.rowGap) {
                        Color.clear.frame(height: Self.headerHeight)
                        ForEach(column) { day in cell(day) }
                    }
                    .frame(maxWidth: .infinity)
                }
            }
            .overlay(alignment: .topLeading) { monthLabels }
        }
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
        .accessibilityElement(children: .contain)
    }

    private var monthLabels: some View {
        GeometryReader { proxy in
            let count = CGFloat(max(columns.count, 1))
            let width = (proxy.size.width - Self.columnGap * (count - 1)) / count
            ForEach(months.sorted(by: { $0.key < $1.key }), id: \.key) { column, label in
                Text(label)
                    .cenitFont(.legend)
                    .foregroundStyle(CenitColor.secondaryLabel)
                    .lineLimit(1)
                    .frame(width: width * CGFloat(Self.monthSpan), height: Self.headerHeight, alignment: .leading)
                    .offset(x: CGFloat(column) * (width + Self.columnGap))
            }
        }
        .frame(height: Self.headerHeight)
        .accessibilityHidden(true)
    }

    private func cell(_ day: Day) -> some View {
        let on = selection == day.id
        return Button {
            selection = day.id
        } label: {
            dot(day.cell, selected: on)
                .frame(maxWidth: .infinity)
                .frame(height: Self.rowHeight)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(day.cell == .future)
        .accessibilityLabel(Text(day.accessibilityLabel))
        .accessibilityAddTraits(on ? .isSelected : [])
        .accessibilityHidden(day.cell == .future)
    }

    @ViewBuilder
    private func dot(_ cell: Cell, selected: Bool) -> some View {
        let size: CGFloat = {
            switch cell {
            case .done, .today: Self.big
            case .rest: selected ? Self.big : Self.small
            case .future: Self.small
            }
        }()
        ZStack {
            switch cell {
            case .done(let type): Circle().fill(type.color)
            case .rest: Circle().fill(CenitColor.tertiaryLabel)
            case .today(let type):
                if let type { Circle().strokeBorder(type.color, lineWidth: CenitStroke.hairline) }
                else { Circle().strokeBorder(CenitColor.tertiaryLabel, lineWidth: CenitStroke.hairline) }
            case .future: Color.clear
            }
        }
        .frame(width: size, height: size)
        .overlay {
            if selected {
                // El elegido: un aro de la etiqueta separado 2 pt por el color del fondo.
                Circle()
                    .strokeBorder(CenitColor.label, lineWidth: CenitStroke.hairline)
                    .padding(-(2 + CenitStroke.hairline))
            }
        }
    }
}

extension ConsistencyGrid {
    /// Seis semanas de muestra: casi todas completas, hoy por hacer y el miércoles elegido.
    public static func sample(selection: Binding<Int?>) -> ConsistencyGrid {
        let plan: [TrainingType?] = [.pierna, .tiron, .full, .empuje, nil, .tiron, nil]
        let columns: [[Day]] = (0..<6).map { week in
            (0..<7).map { row in
                let id = week * 7 + row
                let cell: Cell
                if week == 5 && row == 3 { cell = .today(.empuje) }
                else if week == 5 && row > 3 { cell = .future }
                else if let type = plan[row], (week + row) % 5 != 0 { cell = .done(type) }
                else { cell = .rest }
                return Day(id: id, cell: cell, accessibilityLabel: "")
            }
        }
        return ConsistencyGrid(columns: columns, months: [1: "sep"], initials: [0: "L", 2: "X", 4: "V"], selection: selection)
    }
}

// MARK: - Programa

/// Las barritas de un programa: una por semana, del alto de su carga; las de descarga más tenues. Decorativas.
public struct ProgramBars: View {
    /// Alto de cada semana, de 0 a 1.
    public var values: [Double]
    /// Semanas de descarga (índices).
    public var deloads: Set<Int>

    private static let height: CGFloat = 26
    private static let gap: CGFloat = 3

    public init(values: [Double], deloads: Set<Int> = []) {
        self.values = values
        self.deloads = deloads
    }

    public var body: some View {
        HStack(alignment: .bottom, spacing: Self.gap) {
            ForEach(Array(values.enumerated()), id: \.offset) { index, value in
                RoundedRectangle(cornerRadius: CenitRadius.tick, style: .continuous)
                    .fill(deloads.contains(index) ? CenitColor.tertiaryLabel : CenitColor.secondaryLabel)
                    .frame(height: max(2, Self.height * min(max(value, 0), 1)))
                    .frame(maxWidth: .infinity)
            }
        }
        .frame(height: Self.height, alignment: .bottom)
        .accessibilityHidden(true)
    }
}

#Preview("Gráficas de Entrenar · claro") {
    WeekChartsPreview().padding().cenitScreenBackground()
}

#Preview("Gráficas de Entrenar · oscuro") {
    WeekChartsPreview().padding().cenitScreenBackground().preferredColorScheme(.dark)
}

private struct WeekChartsPreview: View {
    @State private var selection: Int? = 37
    var body: some View {
        VStack(alignment: .leading, spacing: CenitSpacing.l) {
            SegmentBar.sampleWeek
            MuscleDotChart.sample
            ConsistencyGrid.sample(selection: $selection)
            ProgramBars(values: [0.6, 0.75, 0.9, 0.4, 0.64, 0.79, 0.94, 0.42], deloads: [3, 7])
            HStack(spacing: CenitSpacing.xs) {
                ForEach([SetDot.Kind.warmup, .normal, .failure, .drop], id: \.self) { PlannedSetDot($0) }
            }
            .trainingType(.empuje)
        }
    }
}

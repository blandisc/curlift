import SwiftUI

// MARK: - Énfasis y entrada

/// El énfasis de las gráficas. Sin él (lo normal) lo que importa va en el color de la etiqueta, negro o blanco; Cómo vas lo
/// cambia a lila para lo que va bien y ámbar para lo que falta o la racha (`CenitColor.Progress`).
public struct ChartEmphasis: Sendable {
    public var strong: Color
    public var due: Color

    public init(strong: Color, due: Color) {
        self.strong = strong
        self.due = due
    }

    /// Lila y ámbar de Cómo vas.
    public static let progress = ChartEmphasis(strong: CenitColor.Progress.strong.color, due: CenitColor.Progress.due.color)
}

extension EnvironmentValues {
    @Entry public var cenitChartEmphasis: ChartEmphasis?
}

extension View {
    /// Lila y ámbar en las gráficas de adentro.
    public func cenitChartEmphasis(_ emphasis: ChartEmphasis?) -> some View {
        environment(\.cenitChartEmphasis, emphasis)
    }

    /// La gráfica entra de izquierda a derecha al aparecer (la línea se dibuja, las barras crecen, los días se encienden),
    /// en 0.9 s con `delay`. Con Reducir movimiento aparece completa.
    public func cenitReveal(delay: Double = 0) -> some View {
        modifier(ChartReveal(delay: delay))
    }
}

private struct ChartReveal: ViewModifier {
    let delay: Double
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var shown = false

    static let duration: Double = ChartRevealTiming.duration

    func body(content: Content) -> some View {
        content
            .mask(alignment: .leading) {
                Rectangle().scaleEffect(x: shown || reduceMotion ? 1 : 0, anchor: .leading)
            }
            .onAppear {
                guard !reduceMotion else { return }
                withAnimation(.easeOut(duration: Self.duration).delay(delay)) { shown = true }
            }
            // Lo de adentro nunca depende de que la animación corra. Si la entrada no llegó a pasar (la vista apareció fuera
            // de pantalla, el sistema iba cargado, se desplazó de golpe), al rato queda dibujado entero.
            .task {
                try? await Task.sleep(for: .seconds(delay + Self.duration + Self.fallbackMargin))
                if !shown { shown = true }
            }
    }

    /// Lo que se espera de más, después de la entrada, antes de mostrar todo sin animación.
    static let fallbackMargin: Double = 0.3
}

// Las gráficas de Tu progreso y de Cómo vas. Gramática de todas: negro (la etiqueta) es lo hecho o el énfasis, gris medio lo
// demás, la pista gris al 8 %, el contorno punteado lo planeado y la raya la meta. Sin ejes ni cuadrícula. El color de una
// rutina nunca codifica un dato: solo va como punto de identidad junto a un nombre (morado y azul no se distinguen con
// daltonismo ni a simple vista).

// MARK: - Medidor de la meta

/// La meta de la semana en una línea de 8: lo hecho en el color de la etiqueta, lo planeado que falta en gris translúcido
/// pegado después (a 2), la pista gris y una raya de 2 × 16 en la meta.
public struct GoalMeter: View {
    @Environment(\.cenitChartEmphasis) private var emphasis
    private let done: Double
    private let pending: Double
    private let goal: Double
    private let accessibilityLabel: Text

    public static let height: CGFloat = 8
    /// Entre lo hecho y lo planeado.
    static let gap: CGFloat = 2
    /// La raya de la meta: 2 × 16.
    static let mark = CGSize(width: 2, height: 16)

    /// - Parameters:
    ///   - done: lo hecho (minutos, sesiones o calorías).
    ///   - pending: lo planeado que falta esta semana.
    ///   - goal: la meta.
    public init(done: Double, pending: Double, goal: Double, accessibilityLabel: Text) {
        self.done = max(0, done)
        self.pending = max(0, pending)
        self.goal = max(0, goal)
        self.accessibilityLabel = accessibilityLabel
    }

    /// Lo que llena la pista entera: lo que sea mayor entre la meta y lo proyectado, con aire para la raya.
    var scale: Double { max(goal, done + pending, 1) * 1.04 }

    public var body: some View {
        GeometryReader { proxy in
            let width = proxy.size.width
            let doneWidth = width * min(1, done / scale)
            let pendingWidth = max(0, width * min(1, (done + pending) / scale) - doneWidth - Self.gap)
            ZStack(alignment: .leading) {
                Capsule().fill(CenitColor.Chart.track.color).frame(height: Self.height)
                if doneWidth > 0 {
                    Capsule().fill(emphasis?.strong ?? CenitColor.label).frame(width: max(Self.height, doneWidth), height: Self.height)
                }
                if pendingWidth > 0 {
                    Capsule().fill(emphasis.map { $0.strong.opacity(CenitAlpha.soft) } ?? CenitColor.Chart.projected.color)
                        .frame(width: max(Self.height, pendingWidth), height: Self.height)
                        .offset(x: doneWidth + (doneWidth > 0 ? Self.gap : 0))
                }
                if goal > 0 {
                    RoundedRectangle(cornerRadius: Self.mark.width / 2)
                        .fill(CenitColor.label)
                        .frame(width: Self.mark.width, height: Self.mark.height)
                        .offset(x: width * min(1, goal / scale) - Self.mark.width / 2)
                }
            }
            .frame(height: Self.height)
        }
        .frame(height: Self.height)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityLabel)
    }
}

// MARK: - La línea de tu fuerza

/// Tu fuerza como una línea de 2.5 contra una raya punteada en el valor de partida, sin relleno ni ejes. El punto de hoy
/// (5 de radio) lleva un aro del color de lo que tiene detrás. Opcional: la etiqueta de la raya ("julio = 100") y la del
/// punto ("119 hoy"), y las fechas de abajo.
public struct StrengthLine: View {
    @Environment(\.cenitChartEmphasis) private var emphasis
    private let values: [Double]
    private let height: CGFloat
    private let ring: Color
    private let baselineLabel: Text?
    private let endLabel: Text?
    private let axis: [Text]
    private let accessibilityLabel: Text

    /// En la tarjeta de Cómo vas: 92.
    public static let compactHeight: CGFloat = 92
    /// En Tu progreso: 150.
    public static let fullHeight: CGFloat = 150
    static let lineWidth: CGFloat = 2.5
    static let dot: CGFloat = 10
    static let dotRing: CGFloat = 2
    /// Lo que queda arriba para la etiqueta del punto.
    static let labelRoom: CGFloat = 24
    /// Lo que sube la etiqueta de la línea base sobre su raya (4).
    static let labelLift: CGFloat = CenitSpacing.xxs

    /// - Parameters:
    ///   - values: de lo más viejo a hoy (el primero es el punto de partida).
    ///   - ring: el color detrás del punto de hoy (la tarjeta o la página).
    public init(values: [Double], height: CGFloat = StrengthLine.compactHeight, ring: Color = CenitColor.page,
                baselineLabel: Text? = nil, endLabel: Text? = nil, axis: [Text] = [], accessibilityLabel: Text) {
        self.values = values
        self.height = height
        self.ring = ring
        self.baselineLabel = baselineLabel
        self.endLabel = endLabel
        self.axis = axis
        self.accessibilityLabel = accessibilityLabel
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: CenitSpacing.item) {
            Canvas { context, size in
                draw(in: &context, size: size)
            }
            .frame(height: height)
            if !axis.isEmpty {
                HStack(spacing: 0) {
                    ForEach(Array(axis.enumerated()), id: \.offset) { index, label in
                        if index > 0 { Spacer(minLength: CenitSpacing.item) }
                        label.lineLimit(1)
                    }
                }
                .cenitFont(.meta)
                .foregroundStyle(CenitColor.secondaryLabel)
                .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityLabel)
        .accessibilityAddTraits(.isImage)
    }

    /// Los puntos en la caja: x parejo; y entre lo más bajo (o la partida) y lo más alto.
    static func points(_ values: [Double], in size: CGSize, top: CGFloat, bottom: CGFloat) -> [CGPoint] {
        guard let first = values.first, let low = values.min(), let high = values.max() else { return [] }
        let floor = min(low, first)
        let span = max(high - floor, abs(first) * 0.02, 1e-9)
        let count = values.count
        let usable = max(1, size.height - top - bottom)
        return values.enumerated().map { index, value in
            let inset = dot / 2 + dotRing
            let x = count > 1 ? (size.width - inset) * CGFloat(index) / CGFloat(count - 1) : size.width - inset
            let y = top + usable * (1 - CGFloat((value - floor) / span))
            return CGPoint(x: x, y: y)
        }
    }

    private func draw(in context: inout GraphicsContext, size: CGSize) {
        let top = endLabel == nil ? Self.dot : Self.labelRoom
        let points = Self.points(values, in: size, top: top, bottom: Self.dot / 2)
        guard let first = points.first, let last = points.last else { return }
        // La raya de partida.
        var baseline = Path()
        baseline.move(to: CGPoint(x: 0, y: first.y))
        baseline.addLine(to: CGPoint(x: size.width, y: first.y))
        context.stroke(baseline, with: .color(CenitColor.secondaryLabel.opacity(CenitAlpha.muted)),
                       style: StrokeStyle(lineWidth: 1, dash: [3, 4]))
        if let baselineLabel {
            context.draw(context.resolve(baselineLabel.font(CenitTextStyle.chartLabel.font).foregroundStyle(CenitColor.secondaryLabel)),
                         at: CGPoint(x: 0, y: first.y - Self.labelLift), anchor: .bottomLeading)
        }
        // La línea.
        var line = Path()
        line.move(to: first)
        for point in points.dropFirst() { line.addLine(to: point) }
        context.stroke(line, with: .color(emphasis?.strong ?? CenitColor.label),
                       style: StrokeStyle(lineWidth: Self.lineWidth, lineCap: .round, lineJoin: .round))
        // El punto de hoy con su aro.
        let ringRect = CGRect(x: last.x - Self.dot / 2 - Self.dotRing, y: last.y - Self.dot / 2 - Self.dotRing,
                              width: Self.dot + 2 * Self.dotRing, height: Self.dot + 2 * Self.dotRing)
        context.fill(Path(ellipseIn: ringRect), with: .color(ring))
        context.fill(Path(ellipseIn: ringRect.insetBy(dx: Self.dotRing, dy: Self.dotRing)), with: .color(emphasis?.strong ?? CenitColor.label))
        if let endLabel {
            context.draw(context.resolve(endLabel.font(CenitTextStyle.meta.font.weight(.semibold)).foregroundStyle(CenitColor.label)),
                         at: CGPoint(x: last.x - Self.dot, y: last.y - Self.dot), anchor: .bottomTrailing)
        }
    }
}

// MARK: - Columnas por día

/// Esta semana en siete columnas: lo hecho lleno en el color de la etiqueta, lo planeado con contorno punteado de 1.5 en
/// gris, el descanso como una raya de 4 en la pista. El valor va encima de cada columna con dato y "Hoy" en negrita
/// debajo de la de hoy. Tocar o mantener una columna la elige (su frase sale en `selection`).
public struct DayColumns: View {
    public enum State: Hashable, Sendable { case done, planned, rest }

    public struct Day: Identifiable, Hashable, Sendable {
        public var id: Int
        public var label: String
        public var value: Double
        public var valueText: String?
        public var state: State
        public var isToday: Bool
        public var accessibilityLabel: String

        public init(id: Int, label: String, value: Double, valueText: String?, state: State, isToday: Bool = false,
                    accessibilityLabel: String) {
            self.id = id
            self.label = label
            self.value = value
            self.valueText = valueText
            self.state = state
            self.isToday = isToday
            self.accessibilityLabel = accessibilityLabel
        }
    }

    private let days: [Day]
    private let scale: Double
    @Binding private var selection: Int?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// Alto de las columnas (sin el valor ni las letras).
    public static let height: CGFloat = 104
    /// La raya del descanso.
    static let restHeight: CGFloat = 4
    static let radius: CGFloat = 4

    /// - Parameter scale: lo que llena una columna entera.
    public init(days: [Day], scale: Double, selection: Binding<Int?>) {
        self.days = days
        self.scale = max(scale, 1)
        _selection = selection
    }

    public var body: some View {
        VStack(spacing: CenitSpacing.item) {
            HStack(alignment: .bottom, spacing: CenitSpacing.item) {
                ForEach(days) { day in column(day) }
            }
            HStack(spacing: CenitSpacing.item) {
                ForEach(days) { day in
                    (day.isToday ? Text("Hoy", bundle: .module) : Text(verbatim: day.label))
                        .cenitFont(.meta, weight: day.isToday ? .bold : nil)
                        .foregroundStyle(day.isToday || selection == day.id ? CenitColor.label : CenitColor.secondaryLabel)
                        .lineLimit(1)
                        .minimumScaleFactor(CenitShrink.tight)
                        .frame(maxWidth: .infinity)
                }
            }
            .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
            .accessibilityHidden(true)
        }
    }

    private func column(_ day: Day) -> some View {
        let fraction = min(1, day.value / scale)
        let barHeight = max(Self.restHeight, Self.height * fraction)
        let shape = UnevenRoundedRectangle(topLeadingRadius: Self.radius, bottomLeadingRadius: CenitRadius.tick, bottomTrailingRadius: CenitRadius.tick,
                                           topTrailingRadius: Self.radius, style: .continuous)
        return VStack(spacing: CenitSpacing.inline) {
            Text(verbatim: day.valueText ?? " ")
                .cenitFont(.chartLabel, weight: selection == day.id ? .semibold : nil, rounded: true)
                .foregroundStyle(selection == day.id ? CenitColor.label : CenitColor.secondaryLabel)
                .lineLimit(1)
                .minimumScaleFactor(CenitShrink.tight)
                .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
            Group {
                switch day.state {
                case .done:
                    shape.fill(CenitColor.label).frame(height: barHeight)
                case .planned:
                    shape.strokeBorder(CenitColor.secondaryLabel,
                                       style: StrokeStyle(lineWidth: CenitStroke.hairline, dash: [3, 3]))
                        .frame(height: barHeight)
                case .rest:
                    Capsule().fill(CenitColor.Chart.track.color).frame(height: Self.restHeight)
                }
            }
        }
        .frame(maxWidth: .infinity)
        .frame(height: Self.height + 20, alignment: .bottom)
        .contentShape(Rectangle())
        .onTapGesture { select(day.id) }
        .onLongPressGesture(minimumDuration: 0.25) { select(day.id) }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: day.accessibilityLabel))
        .accessibilityAddTraits(selection == day.id ? [.isButton, .isSelected] : .isButton)
        .accessibilityAction { select(day.id) }
    }

    private func select(_ id: Int) {
        withAnimation(CenitMotion.animation(CenitMotion.tick, reduceMotion: reduceMotion)) {
            selection = selection == id ? nil : id
        }
    }
}

// MARK: - Columnas por semana

/// Las series de las últimas semanas: columnas en gris medio, la última semana completa en el color de la etiqueta con
/// su valor, la semana en curso con contorno punteado y el promedio como raya punteada. Tocar una columna muestra su
/// valor.
public struct WeekColumns: View {
    public enum State: Hashable, Sendable { case past, highlight, current }

    public struct Week: Identifiable, Hashable, Sendable {
        public var id: Int
        public var value: Double
        public var valueText: String
        public var state: State
        public var accessibilityLabel: String

        public init(id: Int, value: Double, valueText: String, state: State, accessibilityLabel: String) {
            self.id = id
            self.value = value
            self.valueText = valueText
            self.state = state
            self.accessibilityLabel = accessibilityLabel
        }
    }

    private let weeks: [Week]
    private let average: Double?
    private let axis: [Text]
    /// Las semanas del periodo anterior, alineadas una a una: se dibujan punteadas detrás.
    private let previous: [Double]?
    @Binding private var selection: Int?
    /// Con rayitas apiladas (`TickStack`) en lugar de columnas lisas: el estilo de la ficha Series.
    private let ticks: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public static let height: CGFloat = 110
    static let gap: CGFloat = 6
    static let radius: CGFloat = 4
    /// Lo que queda arriba para el valor de la columna resaltada.
    static let valueRoom: CGFloat = 18
    /// Las rayitas de las semanas pasadas y de la en curso, más tenues que la resaltada.
    static let pastTicks = 0.45
    static let currentTicks = 0.7

    public init(weeks: [Week], average: Double?, axis: [Text] = [], previous: [Double]? = nil, ticks: Bool = false,
                selection: Binding<Int?>) {
        self.ticks = ticks
        self.weeks = weeks
        self.average = average
        self.axis = axis
        self.previous = previous
        _selection = selection
    }

    private var scale: Double { max(weeks.map(\.value).max() ?? 0, previous?.max() ?? 0, average ?? 0, 1) }

    public var body: some View {
        VStack(spacing: CenitSpacing.item) {
            ZStack(alignment: .bottom) {
                if let previous {
                    HStack(alignment: .bottom, spacing: Self.gap) {
                        ForEach(previous.indices, id: \.self) { index in ghost(previous[index]) }
                    }
                    .transition(.opacity)
                    .accessibilityHidden(true)
                }
                HStack(alignment: .bottom, spacing: Self.gap) {
                    ForEach(weeks) { week in column(week) }
                }
                if let average, average > 0 {
                    GeometryReader { proxy in
                        let y = proxy.size.height - (proxy.size.height - Self.valueRoom) * CGFloat(min(1, average / scale))
                        Path { path in
                            path.move(to: CGPoint(x: 0, y: y))
                            path.addLine(to: CGPoint(x: proxy.size.width, y: y))
                        }
                        .stroke(CenitColor.secondaryLabel.opacity(CenitAlpha.guide), style: StrokeStyle(lineWidth: 1, dash: [3, 3]))
                    }
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
                }
            }
            .frame(height: Self.height)
            if !axis.isEmpty {
                HStack(spacing: 0) {
                    ForEach(Array(axis.enumerated()), id: \.offset) { index, label in
                        if index > 0 { Spacer(minLength: CenitSpacing.item) }
                        label.lineLimit(1)
                    }
                }
                .cenitFont(.meta)
                .foregroundStyle(CenitColor.secondaryLabel)
                .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                .accessibilityHidden(true)
            }
        }
    }

    /// Una semana del periodo anterior: solo su contorno punteado, más angosto, detrás de la de ahora.
    private func ghost(_ value: Double) -> some View {
        let height = max(2, (Self.height - Self.valueRoom) * CGFloat(min(1, value / scale)))
        return RoundedRectangle(cornerRadius: Self.radius, style: .continuous)
            .strokeBorder(CenitColor.Progress.strong.color, style: StrokeStyle(lineWidth: 1, dash: [2, 2]))
            .frame(height: height)
            .padding(.horizontal, -Self.gap / 2)
            .frame(maxWidth: .infinity)
            .frame(maxHeight: .infinity, alignment: .bottom)
    }

    private func column(_ week: Week) -> some View {
        let height = max(2, (Self.height - Self.valueRoom) * CGFloat(min(1, week.value / scale)))
        let shape = UnevenRoundedRectangle(topLeadingRadius: Self.radius, bottomLeadingRadius: CenitRadius.tick, bottomTrailingRadius: CenitRadius.tick,
                                           topTrailingRadius: Self.radius, style: .continuous)
        let showsValue = week.state == .highlight || selection == week.id
        return VStack(spacing: CenitSpacing.inline) {
            if showsValue {
                Text(verbatim: week.valueText)
                    .cenitFont(.chartLabel, weight: .semibold, rounded: true)
                    .foregroundStyle(CenitColor.label)
                    .lineLimit(1)
                    .fixedSize()
                    .dynamicTypeSize(...DynamicTypeSize.xxLarge)
            }
            if ticks {
                // Rayitas: lo resaltado o elegido en su color lleno; lo demás, más tenue; la semana en curso, a media luz.
                let unit = TickStack.unit(for: scale)
                let color = CenitColor.Topic.weekly.color
                    .opacity(week.state == .highlight || selection == week.id ? 1 : week.state == .current ? Self.currentTicks : Self.pastTicks)
                TickStack(count: Int((week.value / Double(unit)).rounded(.up)), top: Int((scale / Double(unit)).rounded(.up)),
                          height: height, color: color)
            } else {
            Group {
                switch week.state {
                case .past: shape.fill(selection == week.id ? CenitColor.label : CenitColor.Chart.muted.color)
                case .highlight: shape.fill(CenitColor.label)
                case .current:
                    shape.strokeBorder(CenitColor.secondaryLabel, style: StrokeStyle(lineWidth: CenitStroke.hairline, dash: [3, 3]))
                }
            }
            .frame(height: height)
            }
        }
        .frame(maxWidth: .infinity)
        .frame(maxHeight: .infinity, alignment: .bottom)
        .contentShape(Rectangle())
        .onTapGesture {
            withAnimation(CenitMotion.animation(CenitMotion.tick, reduceMotion: reduceMotion)) {
                selection = selection == week.id ? nil : week.id
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: week.accessibilityLabel))
    }
}

// MARK: - Qué la movió

/// Cada levantamiento con su cambio en el mismo eje de %: una barra de 6 en el color de la etiqueta sobre la pista y,
/// debajo, de dónde a dónde ("125 → 140 kg").
public struct ChangeBars: View {
    @Environment(\.cenitChartEmphasis) private var emphasis
    public struct Row: Identifiable, Hashable, Sendable {
        public var id: String
        public var title: String
        public var changeText: String
        public var change: Double
        public var detail: String

        public init(id: String, title: String, changeText: String, change: Double, detail: String) {
            self.id = id
            self.title = title
            self.changeText = changeText
            self.change = change
            self.detail = detail
        }
    }

    private let rows: [Row]
    static let barHeight: CGFloat = 6

    public init(rows: [Row]) {
        self.rows = rows
    }

    /// El mismo eje para todos: el mayor cambio llena el 80 %.
    private var scale: Double { max(0.05, (rows.map(\.change).max() ?? 0) * 1.25) }

    public var body: some View {
        VStack(alignment: .leading, spacing: CenitSpacing.group) {
            ForEach(rows) { row in
                VStack(alignment: .leading, spacing: CenitSpacing.inline) {
                    HStack(alignment: .firstTextBaseline) {
                        Text(verbatim: row.title).cenitFont(.supporting, weight: .semibold)
                        Spacer(minLength: CenitSpacing.item)
                        Text(verbatim: row.changeText).cenitFont(.supporting, weight: .semibold, rounded: true)
                            .foregroundStyle(emphasis?.strong ?? CenitColor.label)
                    }
                    GeometryReader { proxy in
                        ZStack(alignment: .leading) {
                            Capsule().fill(CenitColor.Chart.track.color)
                            if row.change > 0 {
                                Capsule().fill(emphasis?.strong ?? CenitColor.label)
                                    .frame(width: max(Self.barHeight, proxy.size.width * CGFloat(min(1, row.change / scale))))
                            }
                        }
                    }
                    .frame(height: Self.barHeight)
                    Text(verbatim: row.detail)
                        .cenitFont(.meta, numeric: true)
                        .foregroundStyle(CenitColor.secondaryLabel)
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text(verbatim: "\(row.title), \(row.changeText). \(row.detail)"))
            }
        }
    }
}

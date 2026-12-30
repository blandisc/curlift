import SwiftUI
import CenitCore
import CenitDesign

// La gráfica de las hojas de un ejercicio y de tu peso: la misma línea de la ficha, más grande. Un punto chico por sesión, uno lleno
// por récord; el dorado, solo el más reciente. El dedo recorre las fechas y cambia el número grande.

struct HoyChart: View {
    struct Point: Equatable {
        var date: Date
        var value: Double
        var isRecord = false
        /// El récord más reciente de todos.
        var isGold = false
    }

    /// La pieza que comparte con su ficha.
    let key: String
    let points: [Point]
    let ink: Color
    static let normalHeight: CGFloat = 176
    var height: CGFloat = Self.normalHeight
    /// Mínimo para ejercicios. En peso se usan intervalos completos de la unidad elegida.
    var least = 0.6
    var grid: Double?
    /// Lo que toca hoy, si sería récord.
    var goal: Point?
    let now: Date
    let number: (Double) -> String
    /// El punto que pidió un renglón de la lista.
    var asked: Int?
    /// El punto que se está leyendo; nil en reposo.
    @Binding var index: Int?

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var at: CGFloat = 1
    @State private var on: CGFloat = 0
    @State private var turn = 0
    @State private var isHeld = false

    struct Frame {
        var left: CGFloat, right: CGFloat, top: CGFloat, base: CGFloat
        var low: Double, high: Double
        var start: Date, end: Date

        func x(_ date: Date) -> CGFloat {
            let span = end.timeIntervalSince(start)
            return left + (right - left) * (span > 0 ? CGFloat(min(1, max(0, date.timeIntervalSince(start) / span))) : 1)
        }
        func y(_ value: Double) -> CGFloat { base + (top - base) * CGFloat((value - low) / max(0.6, high - low)) }
    }

    func frame(_ width: CGFloat) -> Frame {
        let values = points.map(\.value) + (goal.map { [$0.value] } ?? [])
        var low = values.min() ?? 0, high = values.max() ?? 0
        if let grid, grid > 0 {
            // En peso, las rayas exteriores enmarcan las mediciones. Deja al menos dos intervalos para cambios pequeños.
            let middle = (high + low) / 2
            low = (low / grid).rounded(.down) * grid
            high = (high / grid).rounded(.up) * grid
            if ((high - low) / grid).rounded() < 2 {
                let center = (middle / grid).rounded() * grid
                (low, high) = (center - grid, center + grid)
            }
        } else if high - low < least {
            let middle = (high + low) / 2
            (low, high) = (middle - least / 2, middle + least / 2)
        }
        // La fecha de la meta sigue siendo real. Solo se comprime el tramo sin mediciones.
        let start = points.first?.date ?? now, last = points.last?.date ?? now
        let measured = last.timeIntervalSince(start)
        var end = max(last, goal?.date ?? last)
        if measured > 0 { end = min(end, last.addingTimeInterval(measured / 2)) }
        let hasGrid = grid != nil
        return Frame(left: hasGrid ? 48 : 24, right: width - (hasGrid ? 28 : 34), top: hasGrid ? 12 : 34, base: height - (hasGrid ? 30 : 36), low: low, high: high,
                     start: start, end: end)
    }

    var body: some View {
        GeometryReader { proxy in
            let frame = frame(proxy.size.width), trace = trace(frame), line = line(frame)
            ZStack(alignment: .topLeading) {
                under(frame).hoyLate()
                HoySpots { HoyShared(key, .trace(trace)).hoySpot(line) }.opacity(index == nil ? 1 : HoyEase.mix(1, HoyTraceFinger.dim, on))
                // Al recorrerla la línea se apaga; sus puntos, no.
                if index != nil { HoySpots { HoyTraceView(trace: trace.onlyMarks).hoySpot(line) }.transition(.identity) }
                labels(frame, width: proxy.size.width)
                if index != nil { HoySpots { HoyTraceFinger(trace: trace, at: at, on: on, reach: 10).hoySpot(line) }.transition(.identity) }
            }
            .modifier(HoyNearest(at: at, trace: trace) { if on > 0 || index != nil { index = $0 } })
            .contentShape(Rectangle())
            .modifier(HoyScrubGesture { x in
                guard points.count > 1 else { return }
                if let x { hold((x - line.minX) / max(1, line.width)) } else { letGo() }
            })
            .onChange(of: asked) { _, asked in if let asked { walk(to: trace.points[asked].x) } else { letGo() } }
        }
        .frame(height: height)
        .padding(.horizontal, -HoyChart.bleed)
        .sensoryFeedback(.selection, trigger: isHeld ? index : nil) { _, new in new != nil }
        .accessibilityElement(children: .ignore)
        .accessibilityAddTraits(.isImage)
    }

    /// Va de orilla a orilla de la hoja.
    static let bleed = CenitSpacing.stack

    // MARK: El dedo

    private func hold(_ place: CGFloat) {
        isHeld = true
        turn += 1
        if index == nil { index = points.count - 1 }
        withAnimation(reduceMotion ? nil : HoyScrub.follow) { at = min(1, max(0, place)); on = 1 }
    }

    /// Desde la lista, el punto camina hasta ahí.
    private func walk(to place: CGFloat) {
        turn += 1
        if index == nil { index = points.count - 1 }
        withAnimation(CenitMotion.animation(CenitMotion.settle, reduceMotion: reduceMotion)) { at = place; on = 1 }
    }

    /// El punto regresa al último por la misma línea y el número con él.
    private func letGo() {
        isHeld = false
        guard index != nil else { return }
        turn += 1
        let turn = turn
        withAnimation(CenitMotion.animation(CenitMotion.settle, reduceMotion: reduceMotion), completionCriteria: .logicallyComplete) {
            at = 1
            on = 0
        } completion: { if self.turn == turn { index = nil } }
    }

    // MARK: La línea

    private func trace(_ frame: Frame) -> HoyTrace {
        let start = points.first?.date ?? now, span = (points.last?.date ?? now).timeIntervalSince(start)
        var trace = HoyTrace(points.map { (at: span > 0 ? CGFloat($0.date.timeIntervalSince(start) / span) : 1, value: $0.value) }, ink: ink, width: Self.lineWidth, dot: Self.lineDot)
        trace.marks = marks
        return trace
    }

    static let lineWidth: CGFloat = 2.5
    static let lineDot: CGFloat = 4.5

    private func line(_ frame: Frame) -> CGRect {
        let values = points.map(\.value), top = frame.y(values.max() ?? 0), bottom = frame.y(values.min() ?? 0), right = frame.x(points.last?.date ?? now)
        return CGRect(x: frame.left, y: top, width: max(1, right - frame.left), height: bottom - top)
    }

    /// Las rayas de cada kilo y lo que toca hoy.
    private func under(_ frame: Frame) -> some View {
        Canvas { context, size in
            for value in steps(frame) {
                var path = Path()
                path.move(to: CGPoint(x: frame.left - 8, y: frame.y(value)))
                path.addLine(to: CGPoint(x: size.width - 24, y: frame.y(value)))
                context.stroke(path, with: .color(CenitColor.separator), lineWidth: CenitStroke.outline)
            }
            if let goal, let last = points.last {
                let place = CGPoint(x: frame.x(goal.date), y: frame.y(goal.value))
                var path = Path()
                path.move(to: CGPoint(x: frame.x(last.date), y: frame.y(last.value)))
                path.addLine(to: place)
                context.stroke(path, with: .color(CenitColor.secondaryLabel), style: StrokeStyle(lineWidth: CenitStroke.hairline, lineCap: .round, dash: [2, 4]))
                let ring = Path(ellipseIn: CGRect(x: place.x - 5, y: place.y - 5, width: 10, height: 10))
                context.fill(ring, with: .color(CenitColor.sheet))
                context.stroke(ring, with: .color(CenitColor.secondaryLabel), style: StrokeStyle(lineWidth: CenitStroke.hairline, dash: [2.5, 2.5]))
            }
        }
    }

    private static let gridLabelHeight: CGFloat = 24

    private func steps(_ frame: Frame) -> [Double] {
        guard let grid, grid > 0 else { return [] }
        // Conserva la raya inferior aun con la letra más grande de la gráfica.
        let intervals = Int(((frame.high - frame.low) / grid).rounded())
        let capacity = max(1, Int((frame.base - frame.top) / Self.gridLabelHeight))
        let step = max(1, (intervals + capacity - 1) / capacity)
        return stride(from: 0, through: intervals, by: step).map { frame.low + Double($0) * grid }
    }

    /// Una sesión, un punto; los récords, más grandes.
    private var marks: [HoyTrace.Mark] {
        let small: CGFloat = points.count > 6 ? 2.75 : 3.5 // diseño: libre — con muchas sesiones, más chico para que se siga viendo la línea
        let sessions = points.indices.dropLast().filter { !points[$0].isRecord }.map { HoyTrace.Mark(index: $0, radius: small, ink: ink, edge: CenitStroke.outline) }
        return sessions + points.indices.filter { points[$0].isRecord }.map {
            HoyTrace.Mark(index: $0, radius: 5.5, ink: points[$0].isGold ? CenitColor.Topic.record : ink, edge: CenitStroke.hairline)
        }
    }

    // MARK: Los números y las fechas

    /// Lo de hoy, los récords del más nuevo al más viejo y desde cuánto empezaste, en el orden en que ganan lugar.
    private func values(_ frame: Frame) -> [HoyChartNumbers.Wanted] {
        let today = goal.map { [HoyChartNumbers.Wanted(text: number($0.value), dot: CGPoint(x: frame.x($0.date), y: frame.y($0.value)))] } ?? []
        guard grid == nil else { return today }
        let records = points.reversed().filter(\.isRecord).map { HoyChartNumbers.Wanted(text: number($0.value), dot: CGPoint(x: frame.x($0.date), y: frame.y($0.value)), isGold: $0.isGold) }
        guard !records.isEmpty, let first = points.first, !first.isRecord else { return today + records }
        return today + records + [HoyChartNumbers.Wanted(text: number(first.value), dot: CGPoint(x: frame.left, y: frame.y(first.value)))]
    }

    private struct Month { var text: String, x: CGFloat }

    /// Los meses donde empiezan; si llevas poco, el primer día y el último.
    private func months(_ frame: Frame) -> [Month] {
        let calendar = WeekPlan.calendar
        var labels: [Month] = [], known: Date?
        for point in points {
            guard let month = calendar.dateInterval(of: .month, for: point.date)?.start, month != known else { continue }
            known = month
            labels.append(Month(text: BodyWeightData.month(point.date), x: frame.x(max(month, frame.start))))
        }
        guard labels.count > 1 else {
            guard let first = points.first, let last = points.last else { return [] }
            return points.count > 1 ? [Month(text: HoyStrengthCard.day(first.date), x: frame.left), Month(text: HoyStrengthCard.day(last.date), x: frame.x(last.date))]
                : [Month(text: HoyStrengthCard.day(first.date), x: frame.x(first.date))]
        }
        return labels.enumerated().filter { index, label in !labels.indices.contains(index + 1) || labels[index + 1].x - label.x > 30 }.map(\.element)
    }

    private func labels(_ frame: Frame, width: CGFloat) -> some View {
        let line = (points + (goal.map { [$0] } ?? [])).map { CGPoint(x: frame.x($0.date), y: frame.y($0.value)) }
        let side = steps(frame).map { HoyChartNumbers.Quiet(text: number($0), style: .meta, x: 40, y: frame.y($0) - 8, end: 1) }
        let months = months(frame).map { HoyChartNumbers.Quiet(text: $0.text, style: .chartLabel, x: $0.x, y: height - 17, end: $0.x > width - 60 ? 0.5 : 0) }
        return HoyChartNumbers(wanted: values(frame), line: line, quiet: side + months)
            .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
            .hoyLate()
            .allowsHitTesting(false)
    }
}

/// Los números y las fechas de la gráfica. Se dibujan con su medida de verdad: un número sale completo, dentro del margen de la hoja y sin
/// encimarse con otro; el que no cabe no se escribe.
struct HoyChartNumbers: View {
    /// Un número sobre su punto.
    struct Wanted: Equatable { var text: String, dot: CGPoint, isGold = false }
    /// Una fecha o el número de una raya: `end` es cuánto se corre de su propio ancho.
    struct Quiet: Equatable { var text: String, style: CenitTextStyle, x: CGFloat, y: CGFloat, end: CGFloat }

    let wanted: [Wanted]
    let line: [CGPoint]
    var quiet: [Quiet] = []

    /// Lo que queda entre dos números, y entre un número y su punto.
    static let gap: CGFloat = 6
    static let above: CGFloat = 11

    var body: some View {
        Canvas { context, size in
            let numbers = wanted.map { context.resolve(Self.text($0)) }, sizes = numbers.map { $0.measure(in: Self.free) }
            for (number, rect) in zip(numbers, Self.places(wanted, sizes: sizes, line: line, width: size.width)) {
                if let rect { context.draw(number, at: rect.origin, anchor: .topLeading) }
            }
            for word in quiet {
                let text = context.resolve(Text(verbatim: word.text).font(word.end == 1 ? word.style.font.monospacedDigit() : word.style.font).foregroundStyle(CenitColor.secondaryLabel)), size = text.measure(in: Self.free)
                var label = context
                label.translateBy(x: word.x, y: word.y)
                if word.end == 1, size.width > word.x {
                    let scale = word.x / size.width
                    label.scaleBy(x: scale, y: scale)
                }
                label.draw(text, at: .zero, anchor: UnitPoint(x: word.end, y: 0))
            }
        }
    }

    static func text(_ wanted: Wanted) -> Text {
        Text(verbatim: wanted.text).font(CenitTextStyle.meta.font.weight(.semibold).monospacedDigit()).foregroundStyle(wanted.isGold ? CenitColor.Topic.record : CenitColor.label)
    }

    /// Dónde va cada uno, en el orden en que ganan lugar; nil si se encimaría con uno que ya está.
    static func places(_ wanted: [Wanted], sizes: [CGSize], line: [CGPoint], width: CGFloat) -> [CGRect?] {
        var taken: [CGRect] = []
        return zip(wanted, sizes).map { wanted, size in
            let left = HoyChart.bleed, right = max(left, width - HoyChart.bleed - size.width), x = min(right, max(left, wanted.dot.x - size.width / 2))
            guard !taken.contains(where: { $0.minX - gap < x + size.width && x < $0.maxX + gap }) else { return nil }
            let top = min(wanted.dot.y, highest(line, from: x, to: x + size.width) + flat)
            let rect = CGRect(origin: CGPoint(x: x, y: max(0, top - above - size.height)), size: size)
            taken.append(rect)
            return rect
        }
    }

    /// Lo que la línea puede subir debajo de un número sin que se tenga que quitar.
    private static let flat: CGFloat = 4
    private static let free = CGSize(width: 400, height: 100)

    /// Lo más alto que pasa la línea entre dos lugares.
    private static func highest(_ line: [CGPoint], from left: CGFloat, to right: CGFloat) -> CGFloat {
        zip(line, line.dropFirst()).reduce(.infinity) { top, piece in
            let (a, b) = piece, from = max(left, a.x), to = min(right, b.x)
            guard from <= to else { return top }
            func y(_ x: CGFloat) -> CGFloat { b.x > a.x ? a.y + (b.y - a.y) * (x - a.x) / (b.x - a.x) : min(a.y, b.y) }
            return min(top, y(from), y(to))
        }
    }
}

/// Avisa cuál es la sesión más cercana al punto, también mientras regresa solo.
private struct HoyNearest: ViewModifier, Animatable {
    var at: CGFloat
    let trace: HoyTrace
    let onChange: (Int) -> Void

    nonisolated var animatableData: CGFloat { get { at } set { at = newValue } }

    func body(content: Content) -> some View {
        content.onChange(of: trace.nearest(at)) { _, index in onChange(index) }
    }
}

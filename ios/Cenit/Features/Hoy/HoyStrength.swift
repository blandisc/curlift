import SwiftUI
import SwiftData
import CenitCore
import CenitDesign

// MARK: - Tu fuerza

/// Tu fuerza por dentro: cuánto subió, la gráfica con sus fechas y cada básico con los kilos que lo explican. Tocar un
/// básico enciende su línea sobre el promedio; arrastrar la gráfica dice cuánto llevabas ese día.
struct HoyStrengthCard: View {
    let data: ProgresoData
    let workouts: [Workout]
    let now: Date
    @Binding var period: ProgressPeriod

    @State private var memo = StrandsMemo()
    /// El punto bajo el dedo: el número y su frase dicen ese día.
    @State private var scrub: Int?
    /// El básico encendido.
    @State private var lit: String?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let strands = memo.strands(data: data, workouts: workouts, now: now)
        VStack(alignment: .leading, spacing: CenitSpacing.group) {
            if data.strengthIndex.count >= 2, !strands.isEmpty {
                let average = data.strength.points.map { IndexPoint(date: $0.date, value: $0.value) }
                let strand = strands.first { $0.lift == lit }
                let shown = strand?.points ?? average
                let picked = scrub.flatMap { shown.indices.contains($0) && $0 < shown.count - 1 ? $0 : nil }
                let change = (shown[picked ?? shown.count - 1].value / shown[0].value) - 1
                CenitStat(value: Text(verbatim: Self.percent(change, zero: true)).foregroundStyle(CenitColor.Progress.strong.color),
                          caption: Text(verbatim: caption(strand, picked: picked, points: shown, count: strands.count)))
                    .contentTransition(.numericText(value: change))
                    .accessibilityElement(children: .combine)
                HoyStrengthChart(average: average, lit: strand?.points, selection: $scrub,
                                 accessibilityLabel: Text(data.strengthAccessibility))
                HoyStrengthLifts(data: data, strands: strands, lit: $lit.animation(CenitMotion.animation(CenitMotion.settle, reduceMotion: reduceMotion)))
                Text("Cada punto es tu mejor marca de las 3 semanas anteriores.").cenitText(.meta).fixedSize(horizontal: false, vertical: true)
            } else {
                Text("Tus básicos").cenitFont(.sectionTitle)
                Text("Entrena press banca, sentadilla, peso muerto o dominadas un par de semanas y aquí verás cómo sube tu fuerza.")
                    .cenitText(.supporting)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .topLeading)
        .accessibilityElement(children: .contain)
    }

    /// Qué dice el número: el promedio, el básico encendido o el día bajo el dedo.
    private func caption(_ strand: StrengthStrand?, picked: Int?, points: [IndexPoint], count: Int) -> String {
        guard let strand else {
            if let picked { return Self.caption(change: 0, start: points[0].date, scrubbed: points[picked].date) }
            return String(localized: "de promedio en tus \(count) básicos", comment: "Tu fuerza: +11 % de promedio en tus 4 básicos")
        }
        let name = data.name(of: strand.lift)
        guard let picked, strand.tops.indices.contains(picked) else { return [name, Self.kilos(strand)].compactMap(\.self).joined(separator: " · ") }
        let load = MassText.loadLabel(strand.tops[picked].weight, bodyweight: strand.isBodyweight)
        return String(localized: "\(name) · \(load), el \(Self.day(points[picked].date))", comment: "Tu fuerza al arrastrar: Press banca · 92.5 kg, el 7 oct")
    }

    /// Los kilos detrás del cambio: «97.5 → 110 kg». Si lo que subió fueron las repeticiones, las dice («100 kg · 5 → 8 reps»); si
    /// el peso y el cambio van para lados distintos, las dos series completas.
    static func kilos(_ strand: StrengthStrand) -> String? {
        guard let from = strand.tops.first, let to = strand.tops.last else { return nil }
        if from.weight == to.weight {
            if strand.isBodyweight, from.weight == 0 { return sets(from: from, to: to, bodyweight: true) }
            let load = MassText.loadLabel(from.weight, bodyweight: strand.isBodyweight)
            return String(localized: "\(load) · \(from.reps) → \(to.reps) reps", comment: "Tu fuerza: mismos kilos, más repeticiones; 100 kg · 5 → 8 reps")
        }
        if strand.isBodyweight { return sets(from: from, to: to, bodyweight: true) }
        if (to.weight > from.weight) != (strand.change > 0) { return sets(from: from, to: to, bodyweight: false) }
        return "\(MassText.number(from.weight)) → \(MassText.string(to.weight))"
    }

    /// "85 kg × 8 → 94 kg × 6"; dominadas: "lastre +10 → +20 kg" o, sin lastre, "8 → 11 reps".
    static func sets(from: SetPerformance, to: SetPerformance, bodyweight: Bool) -> String {
        if bodyweight {
            if from.weight == 0, to.weight == 0 {
                return String(localized: "\(from.reps) → \(to.reps) reps", comment: "Tu fuerza: dominadas sin lastre")
            }
            if from.weight < 0 || to.weight < 0 {
                // Con ayuda de la máquina, «ayuda 25 kg → ayuda 20 kg».
                return "\(MassText.loadLabel(from.weight, bodyweight: true)) → \(MassText.loadLabel(to.weight, bodyweight: true))"
            }
            return String(localized: "lastre \(MassText.number(from.weight, sign: true)) → \(MassText.string(to.weight, sign: true))",
                          comment: "Tu fuerza: dominadas con lastre, +10 → +20 kg")
        }
        return "\(MassText.string(from.weight)) × \(from.reps) → \(MassText.string(to.weight)) × \(to.reps)"
    }

    /// La barra más larga llena el 80 %.
    static let headroom = 1.25
    static let minScale = 0.05
    static let barHeight: CGFloat = 6

    /// "+12 %", "−3 %", "0 %".
    static func percent(_ change: Double, zero: Bool = false) -> String {
        if zero, abs(change) < 0.005 { return 0.0.formatted(.percent.precision(.fractionLength(0))) }
        return CenitFormat.minus(change.formatted(.percent.precision(.fractionLength(0)).sign(strategy: .always(includingZero: false))))
    }

    /// "3 nov": el día corto.
    static func day(_ date: Date) -> String {
        date.formatted(.dateTime.day().month(.abbreviated)).replacingOccurrences(of: ".", with: "")
    }

    static func caption(change: Double, start: Date, scrubbed: Date?) -> String {
        if let scrubbed { return String(localized: "al \(day(scrubbed))", comment: "Tu fuerza al deslizar: +8 % al 20 oct") }
        if abs(change) < 0.005 { return String(localized: "igual que el \(day(start))", comment: "Tu fuerza sin cambio: 0 % igual que el 3 nov") }
        return String(localized: "desde el \(day(start))", comment: "Tu fuerza: +12 % desde el 3 nov")
    }


    static let chartHeight: CGFloat = 120
}

/// Tus básicos, uno por renglón: su figura, su nombre con los kilos de entonces y de ahora, su línea y cuánto subió. En la hoja
/// de Tu fuerza se encienden (`lit`); en la de Cuerpo solo se leen.
struct HoyStrengthLifts: View {
    let data: ProgresoData
    let strands: [StrengthStrand]
    var lit: Binding<String?>? = nil

    static let row: CGFloat = 51
    static let line = CGSize(width: 48, height: 18)

    var body: some View {
        let range = HoyLiftLine.range(strands)
        VStack(spacing: 0) {
            ForEach(strands) { strand in
                if let lit {
                    let isLit = lit.wrappedValue == strand.lift
                    Button { lit.wrappedValue = isLit ? nil : strand.lift } label: { liftRow(strand, range: range, isLit: isLit) }
                        .buttonStyle(.cenitPress)
                        .accessibilityAddTraits(isLit ? .isSelected : [])
                        .accessibilityHint(Text("Muestra su línea en la gráfica"))
                } else {
                    liftRow(strand, range: range, isLit: false)
                }
            }
        }
    }

    private func liftRow(_ strand: StrengthStrand, range: ClosedRange<Double>, isLit: Bool) -> some View {
        HStack(alignment: .center, spacing: CenitSpacing.item) {
            LiftFigure(lift: strand.lift)
            VStack(alignment: .leading, spacing: 0) {
                Text(verbatim: data.name(of: strand.lift)).cenitFont(.supporting, weight: .semibold)
                if let kilos = HoyStrengthCard.kilos(strand) { Text(verbatim: kilos).cenitText(.meta) }
            }
            .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
            HoyLiftLine(points: strand.points, range: range).frame(width: Self.line.width, height: Self.line.height)
            HoyLiftPercent(strand: strand, all: strands)
                .cenitFont(.supporting, weight: .semibold, numeric: true, rounded: true)
                .foregroundStyle(CenitColor.Progress.strong.color)
        }
        .frame(minHeight: Self.row)
        .background {
            RoundedRectangle(cornerRadius: HoyShape.inner, style: .continuous).fill(CenitColor.fill)
                .padding(.horizontal, -CenitSpacing.item).opacity(isLit ? 1 : 0) // diseño: libre — lo encendido sobresale 8 a cada lado de la fila
        }
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }
}

/// Cuánto subió un básico, del ancho del número más largo de la lista: así las líneas chicas caen en la misma columna.
struct HoyLiftPercent: View {
    let strand: StrengthStrand
    let all: [StrengthStrand]

    var body: some View {
        ZStack(alignment: .trailing) {
            ForEach(all) { Text(verbatim: HoyStrengthCard.percent($0.change, zero: true)).hidden() }
            Text(verbatim: HoyStrengthCard.percent(strand.change, zero: true))
        }
        .fixedSize()
    }
}

/// La línea chica de un básico, con su punto de hoy. Todas en la misma escala: la que más sube se ve más alta.
struct HoyLiftLine: View {
    let points: [IndexPoint]
    let range: ClosedRange<Double>
    static let dot: CGFloat = 5

    /// La misma escala para todos, con lo que valía cada uno al principio (100) siempre adentro.
    static func range(_ strands: [StrengthStrand]) -> ClosedRange<Double> {
        let values: [Double] = strands.flatMap { strand in strand.points.map(\.value) } + [100]
        return HoyStrengthChart.bounds(values, minimum: HoyStrengthCard.minScale * 100)
    }

    var body: some View {
        Canvas { context, size in
            guard let start = points.first?.date, let end = points.last?.date, end > start else { return }
            let inset = Self.dot / 2, color = CenitColor.Progress.strong.color
            let line = points.map { point in
                CGPoint(x: inset + (size.width - Self.dot) * point.date.timeIntervalSince(start) / end.timeIntervalSince(start),
                        y: size.height - inset - (size.height - Self.dot) * (point.value - range.lowerBound) / (range.upperBound - range.lowerBound))
            }
            var path = Path()
            path.addLines(line)
            context.stroke(path, with: .color(color), style: StrokeStyle(lineWidth: CenitStroke.now, lineCap: .round, lineJoin: .round))
            if let last = line.last {
                context.fill(Path(ellipseIn: CGRect(x: last.x - inset, y: last.y - inset, width: Self.dot, height: Self.dot)), with: .color(color))
            }
        }
        .accessibilityHidden(true)
    }
}

/// La gráfica de la hoja: el promedio, o el básico encendido con el promedio en gris detrás, sobre sus rayas de porcentaje.
struct HoyStrengthChart: View {
    let average: [IndexPoint]
    let lit: [IndexPoint]?
    @Binding var selection: Int?
    let accessibilityLabel: Text

    static let height: CGFloat = 140
    static let steps = [0.05, 0.1, 0.2, 0.25, 0.5, 1, 2]
    static let maxLines = 3

    var body: some View {
        let main = Self.changes(lit ?? average), back = lit == nil ? [] : Self.changes(average)
        let all = (main + back).map(\.value) + [0]
        let range = Self.bounds(all)
        let low = range.lowerBound, high = range.upperBound
        VStack(spacing: CenitSpacing.inline) {
            GeometryReader { proxy in
                let area = proxy.size
                ZStack(alignment: .topLeading) {
                    Canvas { context, size in draw(main, back, low: low, high: high, in: &context, size: size) }
                    ForEach(Self.lines(low: low, high: high), id: \.self) { value in
                        let offset = Self.y(value, low: low, high: high, height: area.height)
                        Text(verbatim: HoyStrengthCard.percent(value)).cenitText(.chartLabel)
                            .alignmentGuide(.top) { $0[.bottom] - offset }
                    }
                }
                .contentShape(Rectangle())
                .gesture(DragGesture(minimumDistance: 0)
                    .onChanged { value in
                        let nearest = main.indices.min { abs(Self.x(main[$0], main, area.width) - value.location.x) < abs(Self.x(main[$1], main, area.width) - value.location.x) }
                        if nearest != selection { selection = nearest }
                    }
                    .onEnded { _ in selection = nil })
            }
            .frame(height: Self.height)
            HStack(spacing: 0) {
                if let first = main.first { Text(verbatim: HoyStrengthCard.day(first.date)) }
                Spacer(minLength: CenitSpacing.item)
                Text("hoy")
            }
            .cenitText(.meta).lineLimit(1)
        }
        .sensoryFeedback(.selection, trigger: selection) { _, new in new != nil }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityLabel)
        .accessibilityAddTraits(.isImage)
    }

    /// Cuánto llevaba cada día contra el primero.
    static func changes(_ points: [IndexPoint]) -> [IndexPoint] {
        guard let first = points.first?.value, first > 0 else { return [] }
        return points.map { IndexPoint(date: $0.date, value: $0.value / first - 1) }
    }

    /// Las rayas de porcentaje, tres cuando mucho. La de partida va aparte.
    static func lines(low: Double, high: Double) -> [Double] {
        let step = steps.first { (high - low) / $0 <= Double(maxLines) + 1 } ?? high - low
        return stride(from: (low / step).rounded(.up), through: high / step, by: 1).map { $0 * step }.filter { abs($0) > step / 2 }
    }

    static func bounds(_ values: [Double], minimum: Double = HoyStrengthCard.minScale) -> ClosedRange<Double> {
        let low = values.min() ?? 0, high = values.max() ?? low
        if high == low { return (low - minimum / 2)...(high + minimum / 2) }
        return low...max(high, low + minimum)
    }

    static func y(_ value: Double, low: Double, high: Double, height: CGFloat) -> CGFloat {
        guard high > low else { return height / 2 }
        let pad = CenitCurve.halo / 2
        return height - pad - (height - pad * 2) * (value - low) / (high - low)
    }

    static func x(_ point: IndexPoint, _ all: [IndexPoint], _ width: CGFloat) -> CGFloat {
        guard let start = all.first?.date, let end = all.last?.date, end > start else { return width / 2 }
        let pad = CenitCurve.halo / 2
        return pad + (width - pad * 2) * point.date.timeIntervalSince(start) / end.timeIntervalSince(start)
    }

    private func draw(_ main: [IndexPoint], _ back: [IndexPoint], low: Double, high: Double, in context: inout GraphicsContext, size: CGSize) {
        let color = CenitColor.Progress.strong.color
        func line(_ points: [IndexPoint]) -> [CGPoint] {
            points.map { CGPoint(x: Self.x($0, points, size.width), y: Self.y($0.value, low: low, high: high, height: size.height)) }
        }
        func level(_ value: Double) -> Path {
            var path = Path()
            let y = Self.y(value, low: low, high: high, height: size.height)
            path.move(to: CGPoint(x: 0, y: y))
            path.addLine(to: CGPoint(x: size.width, y: y))
            return path
        }
        let stroke = { (width: CGFloat) in StrokeStyle(lineWidth: width, lineCap: .round, lineJoin: .round) }
        for value in Self.lines(low: low, high: high) { context.stroke(level(value), with: .color(CenitColor.separator), lineWidth: CenitStroke.outline) }
        context.stroke(level(0), with: .color(CenitColor.tertiaryLabel), style: StrokeStyle(lineWidth: CenitStroke.outline, dash: CenitCurve.startDash))
        let front = line(main)
        guard let last = front.last else { return }
        CenitCurve.fill(front, color: color, height: size.height, in: &context)
        if !back.isEmpty {
            var path = Path()
            path.addLines(line(back))
            context.stroke(path, with: .color(CenitColor.secondaryLabel.opacity(CenitAlpha.guide)), style: stroke(CenitStroke.hairline))
        }
        var path = Path()
        path.addLines(front)
        context.stroke(path, with: .color(color), style: stroke(CenitStroke.curve))
        let picked = selection.flatMap { front.indices.contains($0) ? front[$0] : nil }
        if let picked {
            var rule = Path()
            rule.move(to: CGPoint(x: picked.x, y: 0))
            rule.addLine(to: CGPoint(x: picked.x, y: size.height))
            context.stroke(rule, with: .color(CenitColor.secondaryLabel), style: CenitCurve.scrubRule)
        }
        CenitCurve.end(picked ?? last, color: color, in: &context)
    }
}

/// Un básico como hilo: su propio índice (su primer punto vale 100) y cuánto subió en el periodo.
struct StrengthStrand: Identifiable, Equatable {
    var lift: String
    var points: [IndexPoint]
    var change: Double
    /// La serie más pesada detrás de cada punto.
    var tops: [SetPerformance] = []
    var id: String { lift }
    /// Dominadas: se dice el lastre, y el cambio cuenta tu peso.
    var isBodyweight: Bool { ProgresoData.strengthBodyLoad[lift] != nil }
}

/// Un punto de un índice (el primero vale 100).
struct IndexPoint: Equatable {
    var date: Date
    var value: Double
}

/// Los hilos guardados mientras no cambie lo que los mueve: el periodo, tus entrenamientos y el día.
@MainActor
final class StrandsMemo {
    private struct Key: Equatable {
        var saves: Int = ModelSaves.revision
        var period: ProgressPeriod
        var workouts: Int
        var last: Date?
        var now: Date
    }

    private var key: Key?
    private var value: [StrengthStrand] = []

    /// Cada básico de la curva con su propio índice, en el orden de `ProgresoData.strengthLifts`.
    func strands(data: ProgresoData, workouts: [Workout], now: Date) -> [StrengthStrand] {
        let finished = workouts.filter { $0.endedAt != nil && $0.startedAt <= now }.sorted { $0.startedAt < $1.startedAt }
        let current = Key(period: data.period, workouts: finished.count, last: finished.last?.startedAt,
                          now: WeekPlan.calendar.startOfDay(for: now))
        if current == key { return value }
        let logged = ProgresoData.logged(finished)
        // Todos parten del primer día del promedio: con historial corto, el que tenía una semana más contaba lo que subió
        // antes que los demás y salía más alto.
        let start = data.strength.points.first?.date ?? data.start
        value = data.strength.lifts.compactMap { lift in
            let trend = StrengthTrend(workouts: logged, lifts: [lift], start: start, end: now, step: data.period.sampleStep,
                                      calendar: WeekPlan.calendar, bodyLoad: ProgresoData.strengthBodyLoad)
            guard let first = trend.points.first?.value, first > 0, trend.points.count >= 2 else { return nil }
            return StrengthStrand(lift: lift, points: trend.points.map { IndexPoint(date: $0.date, value: $0.value / first * 100) },
                                  change: trend.change ?? 0, tops: trend.tops[lift] ?? [])
        }
        key = current
        return value
    }
}

/// Los hilos: una raya punteada en 100, una línea fina por básico (gris; la encendida en el color de la etiqueta) y la
/// gruesa en lila, el promedio, con el punto de hoy. Todo en la misma escala, x por fecha.
struct StrengthStrandsChart: View {
    let average: [IndexPoint]
    let strands: [StrengthStrand]
    let lit: String?
    /// El día bajo el dedo: una raya vertical y el punto del promedio ahí.
    var scrubbed: Date? = nil

    @Environment(\.colorScheme) private var scheme

    /// El punto del promedio más cercano a `x` (en una gráfica de ancho `width`).
    static func nearest(_ points: [IndexPoint], x: CGFloat, width: CGFloat) -> Date? {
        guard let start = points.first?.date, let end = points.last?.date, end > start else { return nil }
        let right = width - dot / 2 - dotRing
        let fraction = min(max(x / max(right, 1), 0), 1)
        let target = start.addingTimeInterval(end.timeIntervalSince(start) * Double(fraction))
        return points.min { abs($0.date.timeIntervalSince(target)) < abs($1.date.timeIntervalSince(target)) }?.date
    }

    static let thin: CGFloat = 1.5
    static let thinLit: CGFloat = 2
    static let thick: CGFloat = 3
    static let dot: CGFloat = 10
    static let dotRing: CGFloat = 2
    static let thinOpacity: Double = 0.4
    static let dimOpacity: Double = 0.14
    /// La línea fuerte cuando eliges otra: 0.55.
    static let unlitOpacity: Double = 0.55
    /// Lo que queda arriba y abajo para el punto y los trazos.
    static let pad: CGFloat = 8

    var body: some View {
        Canvas { context, size in draw(in: &context, size: size) }
    }

    private func draw(in context: inout GraphicsContext, size: CGSize) {
        guard let base = average.first?.value, base > 0 else { return }
        let averageIndex: [IndexPoint] = average.map { IndexPoint(date: $0.date, value: $0.value / base * 100) }
        // El ancho es el del promedio: los hilos se recortan a sus fechas.
        guard let start = averageIndex.first?.date, let end = averageIndex.last?.date, end > start else { return }
        let clipped: [StrengthStrand] = strands.map { strand in
            var copy = strand
            copy.points = strand.points.filter { $0.date >= start && $0.date <= end }
            return copy
        }
        let values: [Double] = (averageIndex + clipped.flatMap { $0.points }).map { $0.value }
        guard let low = values.min(), let high = values.max() else { return }
        let floor = min(low, 100)
        let span = max(high - floor, 1)
        let right = size.width - Self.dot / 2 - Self.dotRing
        let length = end.timeIntervalSince(start)
        let usable = size.height - 2 * Self.pad
        func point(_ p: IndexPoint) -> CGPoint {
            let x = right * CGFloat(p.date.timeIntervalSince(start) / length)
            let y = Self.pad + usable * (1 - CGFloat((p.value - floor) / span))
            return CGPoint(x: x, y: y)
        }
        // Suave, sin pasarse de los puntos: curvas por los puntos medios.
        func path(_ points: [IndexPoint]) -> Path {
            let xy = points.map(point)
            var path = Path()
            guard let first = xy.first else { return path }
            path.move(to: first)
            guard xy.count > 2 else { path.addLines(xy); return path }
            for index in 1..<(xy.count - 1) {
                let mid = CGPoint(x: (xy[index].x + xy[index + 1].x) / 2, y: (xy[index].y + xy[index + 1].y) / 2)
                path.addQuadCurve(to: mid, control: xy[index])
            }
            path.addLine(to: xy[xy.count - 1])
            return path
        }
        // La partida: 100.
        let baseY = point(IndexPoint(date: start, value: 100)).y
        var baseline = Path()
        baseline.move(to: CGPoint(x: 0, y: baseY))
        baseline.addLine(to: CGPoint(x: size.width, y: baseY))
        context.stroke(baseline, with: .color(CenitColor.secondaryLabel.opacity(CenitCurve.startOpacity)),
                       style: StrokeStyle(lineWidth: CenitStroke.outline, dash: CenitCurve.startDash))
        // Los hilos: el encendido al final, encima de los demás.
        for strand in clipped.sorted(by: { ($0.lift == lit ? 1 : 0) < ($1.lift == lit ? 1 : 0) }) {
            let on = strand.lift == lit
            let opacity = on ? 1 : lit == nil ? Self.thinOpacity : Self.dimOpacity
            context.stroke(path(strand.points), with: .color(CenitColor.label.opacity(opacity)),
                           style: StrokeStyle(lineWidth: on ? Self.thinLit : Self.thin, lineCap: .round, lineJoin: .round))
        }
        // El promedio: tu número.
        let strong = CenitColor.Progress.strong.color.opacity(lit == nil ? 1 : Self.unlitOpacity)
        context.stroke(path(averageIndex), with: .color(strong),
                       style: StrokeStyle(lineWidth: Self.thick, lineCap: .round, lineJoin: .round))
        let marked = scrubbed.flatMap { date in averageIndex.first { $0.date == date } } ?? averageIndex.last
        if scrubbed != nil, let at = marked.map(point) {
            var rule = Path()
            rule.move(to: CGPoint(x: at.x, y: 0))
            rule.addLine(to: CGPoint(x: at.x, y: size.height))
            context.stroke(rule, with: .color(CenitColor.secondaryLabel), style: CenitCurve.scrubRule)
        }
        if let last = marked.map(point) {
            let ring = CGRect(x: last.x - Self.dot / 2 - Self.dotRing, y: last.y - Self.dot / 2 - Self.dotRing,
                              width: Self.dot + 2 * Self.dotRing, height: Self.dot + 2 * Self.dotRing)
            context.fill(Path(ellipseIn: ring), with: .color(CenitColor.Shelf.raisedTop.color))
            context.fill(Path(ellipseIn: ring.insetBy(dx: Self.dotRing, dy: Self.dotRing)), with: .color(CenitColor.Progress.strong.color))
        }
    }
}

/// Deslizar sobre una gráfica de línea (mantener y arrastrar, como Bolsa: así el desplazamiento de la pantalla no se roba
/// el gesto): el punto más cercano al dedo; al soltar, vuelve a nil (hoy). Tu fuerza y la Evolución de la ficha.
struct ChartScrubber: ViewModifier {
    let points: [IndexPoint]
    @Binding var scrubbed: Date?

    /// Lo que hay que mantener antes de deslizar.
    static let hold: Double = 0.15

    func body(content: Content) -> some View {
        content
            .overlay {
                GeometryReader { geometry in
                    Color.clear
                        .contentShape(Rectangle())
                        .gesture(
                            LongPressGesture(minimumDuration: Self.hold)
                                .sequenced(before: DragGesture(minimumDistance: 0))
                                .onChanged { value in
                                    guard case .second(true, let drag?) = value else { return }
                                    scrubbed = StrengthStrandsChart.nearest(points, x: drag.location.x, width: geometry.size.width)
                                }
                                .onEnded { _ in scrubbed = nil }
                        )
                }
            }
            .sensoryFeedback(.selection, trigger: scrubbed) { _, new in new != nil }
    }
}

extension View {
    func chartScrubber(points: [IndexPoint], scrubbed: Binding<Date?>) -> some View {
        modifier(ChartScrubber(points: points, scrubbed: scrubbed))
    }
}

/// La figura de un básico en su círculo gris (FS: en lugar de los símbolos, que no se entendían); la misma de "Por kilo de
/// tu cuerpo".
struct LiftFigure: View {
    let lift: String
    var diameter: CGFloat = HoyHowYouDo.liftIcon

    var body: some View {
        ZStack {
            Circle().fill(CenitColor.fill)
            if let artwork = ExerciseArtwork.figure(for: lift) {
                ExerciseArtworkSilhouette(artwork, framing: ExerciseArtwork.framing(for: diameter), color: CenitColor.secondaryLabel)
                    .padding(diameter * 0.14)
            } else {
                OwnExercisePictogram(key: lift).padding(CenitSpacing.inline)
            }
        }
        .frame(width: diameter, height: diameter)
        .clipShape(Circle())
        .accessibilityHidden(true)
    }
}

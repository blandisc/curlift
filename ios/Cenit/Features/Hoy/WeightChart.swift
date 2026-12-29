import SwiftUI
import SwiftData
import HealthKit
import HealthKitUI
import Charts
import CenitCore
import CenitDesign

// MARK: - La curva del peso con Swift Charts

/// Experimento: la misma curva del peso de `BodyScrubChart`, hecha con Swift Charts para que VoiceOver la recorra punto
/// por punto (y ofrezca su gráfica sonora). Para regresar a la dibujada a mano basta poner `useCharts = false`: la hoja de
/// Cuerpo elige con esa línea.
enum WeightChart {
    static let useCharts = true
}

/// Igual que `BodyScrubChart` (relleno, raya de partida, un punto por lectura, línea de 2.5, punto final con halo, sin
/// ejes ni rejilla, las etiquetas abajo), pero cada lectura es una marca que VoiceOver lee: fecha y valor.
struct WeightChartCharts: View {
    let readings: [BodyMassReading]
    let labels: [String]
    @Binding var selection: Int?
    let accessibilityLabel: Text
    /// Cómo se lee un valor ("78.4 kg", "18 %"): el de la medida que se ve.
    let valueText: (Double) -> String
    var color: Color = CenitColor.Topic.body.color
    var height: CGFloat = BodyScrubChart.height
    /// Hasta dónde llega el eje: hoy. El último pesaje queda en su fecha, no pegado a «hoy».
    var now: Date = .now

    /// Los nombres de las series para la gráfica sonora (`String`, no claves de traducción).
    private enum Axis {
        static let start = "Partida"
        static let date = "Fecha"
        static let value = "Valor"
        static let base = "base"
        static let picked = "picked"
        static let run = "tramo"
        static let tail = "sin datos"
    }

    /// La última lectura es de hace más de un mes: de ella a hoy va punteado, porque ahí no hay datos.
    private var stale: Bool { readings.last.map { now.timeIntervalSince($0.date) > BodyTrend.gap } ?? false }
    private var end: Date { max(now, readings.last?.date ?? now) }
    /// Con pocas lecturas, las fechas van donde caen: la primera, la del último pesaje bajo su punto y «hoy» al final.
    /// Con muchas, las del periodo (`labels`), repartidas.
    private var placed: [(date: Date, text: String)] {
        guard sparse, let first = readings.first?.date, let last = readings.last?.date else { return [] }
        let span = max(1, end.timeIntervalSince(first))
        let short = span < 75 * 86_400
        func text(_ date: Date) -> String {
            short ? date.formatted(.dateTime.day().month(.abbreviated)) : date.formatted(.dateTime.month(.abbreviated))
        }
        var marks = [(date: first, text: text(first))]
        let lastFraction = last.timeIntervalSince(first) / span
        if last != first, lastFraction > 0.22, lastFraction < 0.8 { marks.append((last, text(last))) }
        if stale || last == first { marks.append((end, String(localized: "hoy"))) }
        else if marks.count == 1 || lastFraction >= 0.8 { marks.append((end, String(localized: "hoy"))) }
        return marks
    }

    private var low: Double { readings.map(\.kilograms).min() ?? 0 }
    private var high: Double { low + max((readings.map(\.kilograms).max() ?? 0) - low, 0.5) }
    private var start: Double { readings.first?.kilograms ?? 0 }
    private var sparse: Bool { readings.count <= BodyTrend.sparseCount }
    private var dot: CGFloat { sparse ? CenitCurve.sparseDot : CenitCurve.dataDot }
    /// A qué tramo pertenece cada lectura: un hueco de más de un mes empieza otro.
    private var runs: [Int] {
        var run = 0
        return readings.indices.map { index in
            // Una sola serie: la línea va firme entre pesajes reales (crítica UX).
            _ = index
            return run
        }
    }
    /// Los huecos: la lectura de antes y la de después.
    private var bridges: [EnumeratedSequence<[(BodyMassReading, BodyMassReading)]>.Element] {
        let pairs = readings.indices.dropFirst().compactMap { index -> (BodyMassReading, BodyMassReading)? in
            _ = index
            return nil
        }
        return Array(pairs.enumerated())
    }
    /// El punto con halo: el tocado o, si no, el último.
    private var marked: [BodyMassReading] {
        let picked = selection.flatMap { readings.indices.contains($0) ? readings[$0] : nil }
        return [picked ?? readings.last].compactMap { $0 }
    }
    private var picked: [BodyMassReading] {
        selection.flatMap { readings.indices.contains($0) ? [readings[$0]] : nil } ?? []
    }

    var body: some View {
        VStack(alignment: .leading, spacing: CenitSpacing.item) {
            chart.frame(height: height)
            if placed.isEmpty { evenLabels }
        }
        .sensoryFeedback(.selection, trigger: selection) { _, new in new != nil }
    }

    private var evenLabels: some View {
            HStack(spacing: 0) {
                ForEach(Array(labels.enumerated()), id: \.offset) { index, label in
                    if index > 0 { Spacer(minLength: CenitSpacing.item) }
                    Text(verbatim: label).lineLimit(1)
                }
            }
            .cenitText(.meta)
            .accessibilityHidden(true)
    }

    /// La primera fecha se alinea a la izquierda y «hoy» a la derecha, para que no se salgan de la gráfica.
    private func anchor(for date: Date?) -> UnitPoint {
        guard let date else { return .top }
        if date == placed.first?.date { return .topLeading }
        if date == end { return .topTrailing }
        return .top
    }

    private var chart: some View {
        Chart {
            RuleMark(y: .value(Axis.start, start))
                .foregroundStyle(CenitColor.secondaryLabel.opacity(CenitCurve.startOpacity))
                .lineStyle(StrokeStyle(lineWidth: CenitStroke.outline, dash: CenitCurve.startDash))
                .accessibilityHidden(true)
            // Curva suave (monótona) por tramos con lecturas seguidas; entre tramos, una raya punteada y tenue, porque ahí
            // no hubo datos. Con pocas lecturas, los puntos se ven más.
            ForEach(Array(readings.enumerated()), id: \.element.date) { index, reading in
                AreaMark(x: .value(Axis.date, reading.date), yStart: .value(Axis.base, low), yEnd: .value(Axis.value, reading.kilograms))
                    .interpolationMethod(bridges.isEmpty ? .monotone : .linear)
                    .foregroundStyle(LinearGradient(colors: [color.opacity(CenitCurve.veil), color.opacity(0)],
                                                    startPoint: .top, endPoint: .bottom))
                    .accessibilityHidden(true)
                LineMark(x: .value(Axis.date, reading.date), y: .value(Axis.value, reading.kilograms),
                         series: .value(Axis.run, runs[index]))
                    .interpolationMethod(.monotone)
                    .foregroundStyle(color.opacity(selection == nil ? 1 : CenitAlpha.half))
                    .lineStyle(StrokeStyle(lineWidth: BodyScrubChart.line, lineCap: .round, lineJoin: .round))
                    .accessibilityLabel(Text(verbatim: reading.date.formatted(date: .abbreviated, time: .omitted)))
                    .accessibilityValue(Text(verbatim: valueText(reading.kilograms)))
                PointMark(x: .value(Axis.date, reading.date), y: .value(Axis.value, reading.kilograms))
                    .foregroundStyle(color.opacity(sparse ? 1 : CenitCurve.dataDotOpacity))
                    .symbolSize(CGSize(width: dot, height: dot))
                    .accessibilityHidden(true)
            }
            ForEach(bridges, id: \.offset) { bridge in
                ForEach([bridge.element.0, bridge.element.1], id: \.date) { reading in
                    LineMark(x: .value(Axis.date, reading.date), y: .value(Axis.value, reading.kilograms),
                             series: .value(Axis.run, -1 - bridge.offset))
                        .foregroundStyle(color.opacity(CenitCurve.gapOpacity))
                        .lineStyle(StrokeStyle(lineWidth: BodyScrubChart.line, lineCap: .round, dash: CenitCurve.gapDash))
                        .accessibilityHidden(true)
                }
            }
            if stale, let last = readings.last {
                ForEach([last.date, end], id: \.self) { date in
                    LineMark(x: .value(Axis.date, date), y: .value(Axis.value, last.kilograms), series: .value(Axis.run, Axis.tail))
                        .foregroundStyle(color.opacity(CenitCurve.gapOpacity))
                        .lineStyle(StrokeStyle(lineWidth: BodyScrubChart.line, lineCap: .round, dash: CenitCurve.gapDash))
                        .accessibilityHidden(true)
                }
            }
            ForEach(picked, id: \.date) { reading in
                RuleMark(x: .value(Axis.picked, reading.date))
                    .foregroundStyle(CenitColor.secondaryLabel)
                    .lineStyle(CenitCurve.scrubRule)
                    .accessibilityHidden(true)
            }
            ForEach(marked, id: \.date) { reading in
                PointMark(x: .value(Axis.date, reading.date), y: .value(Axis.value, reading.kilograms))
                    .foregroundStyle(color.opacity(CenitCurve.haloOpacity))
                    .symbolSize(CGSize(width: CenitCurve.halo, height: CenitCurve.halo))
                    .accessibilityHidden(true)
                PointMark(x: .value(Axis.date, reading.date), y: .value(Axis.value, reading.kilograms))
                    .foregroundStyle(color)
                    .symbolSize(CGSize(width: CenitCurve.endDot, height: CenitCurve.endDot))
                    .accessibilityHidden(true)
            }
        }
        .chartXAxis {
            AxisMarks(values: placed.map(\.date)) { value in
                AxisValueLabel(anchor: anchor(for: value.as(Date.self))) {
                    if let date = value.as(Date.self), let mark = placed.first(where: { $0.date == date }) {
                        Text(verbatim: mark.text).cenitText(.meta)
                    }
                }
            }
        }
        .chartYAxis(.hidden)
        .chartLegend(.hidden)
        .chartXScale(domain: (readings.first?.date ?? now)...end, range: .plotDimension(padding: BodyScrubChart.pad))
        .chartYScale(domain: low...high, range: .plotDimension(padding: BodyScrubChart.pad))
        .chartOverlay { proxy in
            Rectangle().fill(.clear).contentShape(Rectangle())
                .gesture(
                    DragGesture(minimumDistance: 0)
                        .onChanged { value in
                            let nearest = readings.indices.min { a, b in
                                abs((proxy.position(forX: readings[a].date) ?? 0) - value.location.x)
                                    < abs((proxy.position(forX: readings[b].date) ?? 0) - value.location.x)
                            }
                            if nearest != selection { selection = nearest }
                        }
                        .onEnded { _ in selection = nil }
                )
                .accessibilityHidden(true)
        }
        .accessibilityLabel(accessibilityLabel)
    }
}

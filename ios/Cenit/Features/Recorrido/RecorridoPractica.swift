import SwiftUI
import CenitCore
import CenitDesign

// La práctica: una serie, su descanso, cuándo subir el peso y tu récord. Todo es de ejemplo y nada se guarda.

/// El peso o las reps, con su − y su +.
struct RecorridoStepper: View {
    let value: String
    let unit: String
    /// «Menos kg», «Más reps».
    let less: Text
    let more: Text
    let id: String
    let onStep: (Int) -> Void

    var body: some View {
        VStack(spacing: CenitSpacing.inline) {
            HStack(alignment: .firstTextBaseline, spacing: CenitSpacing.inline) {
                Text(verbatim: value).cenitText(.stageNumber).contentTransition(.numericText())
                    .accessibilityIdentifier("recorrido.\(id)")
                Text(verbatim: unit).cenitText(.supporting)
            }
            .lineLimit(1)
            .minimumScaleFactor(CenitShrink.number)
            .accessibilityElement(children: .combine)
            HStack(spacing: CenitSpacing.group) {
                RoundIconButton(less, systemImage: "minus", size: .large) { onStep(-1) }.accessibilityIdentifier("recorrido.\(id).menos")
                RoundIconButton(more, systemImage: "plus", size: .large) { onStep(1) }.accessibilityIdentifier("recorrido.\(id).mas")
            }
            .buttonRepeatBehavior(.enabled)
        }
        .frame(maxWidth: .infinity)
    }
}

/// La tarjeta de una serie: la de práctica y, al final, la tuya.
struct RecorridoSetCard: View {
    let frame: RecorridoFrame
    let height: CGFloat
    let key: String
    let name: String
    let sets: Int
    /// Nil: sin peso.
    let weight: String?
    let unit: String
    let reps: Int
    /// «Termina cuando aún te salgan 2 más».
    let note: String?
    /// La nota es una indicación para ti, no una de apoyo.
    var strongNote = false
    let onWeight: (Int) -> Void
    let onReps: (Int) -> Void
    let onHow: () -> Void

    static let figure: (least: CGFloat, ideal: CGFloat) = (90, 140)
    private static let rule: CGFloat = 84

    var body: some View {
        RecorridoPane(height: height, fades: true) {
            VStack(alignment: .leading, spacing: CenitSpacing.group) {
                HStack(alignment: .top, spacing: CenitSpacing.group) {
                    RecorridoTwoLines(title: Text(verbatim: name), line: Text("Serie 1 de \(sets)"), style: .cardTitle)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .accessibilityElement(children: .combine)
                    CapsuleButton("Cómo se hace", role: .secondary, size: .filter, action: onHow).accessibilityIdentifier("recorrido.como")
                        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
                }
                Maniqui(key: key)
                    .frame(minHeight: Self.figure.least, idealHeight: Self.figure.ideal, maxHeight: .infinity)
                HStack(spacing: 0) {
                    if let weight {
                        RecorridoStepper(value: weight, unit: unit, less: Text("Menos peso"), more: Text("Más peso"), id: "peso", onStep: onWeight)
                        Rectangle().fill(CenitColor.separator).frame(width: CenitStroke.outline, height: Self.rule).accessibilityHidden(true)
                    }
                    RecorridoStepper(value: reps.formatted(), unit: String(localized: "reps"), less: Text("Menos reps"), more: Text("Más reps"), id: "reps", onStep: onReps)
                }
                if let note {
                    VStack(alignment: .leading, spacing: CenitSpacing.group) {
                        Divider().overlay(CenitColor.separator)
                        Text(verbatim: note).cenitFont(.supporting)
                            .foregroundStyle(strongNote ? CenitColor.label : CenitColor.secondaryLabel)
                    }
                }
            }
            .padding(CenitSpacing.cardPadding)
        }
    }
}

/// El encabezado de las tarjetas que siguen: el ejercicio que acabas de practicar.
struct RecorridoExerciseHeader: View {
    let frame: RecorridoFrame
    let key: String
    let name: String
    let line: Text
    var isExample = false

    private static let figure = CGSize(width: 52, height: 48)

    var body: some View {
        HStack(alignment: .center, spacing: CenitSpacing.group) {
            if !frame.isLargeType { Maniqui(key: key, moves: false, crop: .bust).frame(width: Self.figure.width, height: Self.figure.height) }
            RecorridoTwoLines(title: Text(verbatim: name), line: line, style: .cardTitle)
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityElement(children: .combine)
            if isExample { RecorridoTag(text: "Ejemplo") }
        }
    }
}

// MARK: - El descanso

/// La cuenta del ejemplo: por tiempo o por pulso, más rápida que la de verdad. Corre mientras se ve.
@MainActor
@Observable
final class RecorridoRest {
    private(set) var byPulse = false
    private(set) var total: Double = 0
    /// Por tiempo, lo que falta; por pulso, lo que llevas.
    private(set) var second: Double = 0
    private(set) var isDone = false
    private var isMoving = false
    private var task: Task<Void, Never>?

    /// Dura 6 segundos por tiempo y 7 por pulso; antes de arrancar deja leer.
    private static let lasts: (time: Double, pulse: Double) = (6, 7)
    private static let waits = Duration.milliseconds(650), frame = Duration.milliseconds(33)
    private static let slowest = 0.1

    func start(_ example: RecorridoExample, byPulse: Bool) {
        task?.cancel()
        self.byPulse = byPulse
        total = Double(byPulse ? example.pulseMaximum : example.rest)
        second = byPulse ? 0 : total
        isDone = false
        isMoving = false
        let speed = byPulse ? RecorridoPulse.length / Self.lasts.pulse : total / Self.lasts.time
        task = Task { [weak self] in
            try? await Task.sleep(for: Self.waits)
            let clock = ContinuousClock()
            var last = clock.now
            while !Task.isCancelled {
                try? await Task.sleep(for: Self.frame)
                guard !Task.isCancelled, let self else { return }
                let now = clock.now, passed = min(Self.slowest, (now - last) / .seconds(1))
                last = now
                second = byPulse ? min(RecorridoPulse.length, second + passed * speed) : max(0, second - passed * speed)
                if byPulse ? second >= RecorridoPulse.length : second <= 0 { isDone = true; return }
            }
        }
    }

    func stop() { task?.cancel(); task = nil }

    /// −30 y +30.
    func add(_ seconds: Double) {
        guard !isDone else { return }
        if byPulse { second = min(max(second - seconds, 0), RecorridoPulse.length - 1) } else {
            second = max(1, second + seconds)
            total = max(total, second)
        }
    }

    /// Lo que le falta al aro.
    var ring: Double { byPulse ? RecorridoPulse.remaining(at: second) : total > 0 ? min(max(second / total, 0), 1) : 0 }
    var number: String { byPulse ? RecorridoPulse.beats(at: second).formatted() : Self.clock(second) }
    var line: String {
        byPulse ? String(localized: "Meta \(RecorridoPulse.goal)") : "\(Self.clock(total - second.rounded(.up))) / \(Self.clock(total))"
    }

    static func clock(_ seconds: Double) -> String {
        let whole = max(0, Int((seconds - 0.001).rounded(.up)))
        return "\(whole / 60):\(String(format: "%02d", whole % 60))"
    }
}

/// «Tu descanso arranca solo»: el aro, el reloj y por qué ese tiempo.
struct RecorridoRestCard: View {
    let frame: RecorridoFrame
    let height: CGFloat
    let example: RecorridoExample
    let type: TrainingType
    let rest: RecorridoRest
    /// «80 kg × 10».
    let last: String
    let name: (String) -> String
    @Binding var byPulse: Bool

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private static let ring: (large: CGFloat, short: CGFloat, small: CGFloat) = (152, 132, 120)
    private static let stroke: CGFloat = 9
    private static let watch: (large: CGFloat, short: CGFloat, small: CGFloat) = (1, 0.82, 0.68)

    var body: some View {
        RecorridoPane(height: height, fades: true) {
            VStack(alignment: .leading, spacing: frame.isShort ? CenitSpacing.item : CenitSpacing.cardPadding) {
                RecorridoExerciseHeader(frame: frame, key: example.key, name: name(example.key), line: Text("Serie 1 anotada"))
                // Su propia clave: en inglés un descanso es «By time» y un tipo de serie, «Timed».
                SegmentedCapsule(selection: $byPulse, options: [.init(false, title: Text(LocalizedStringResource("descanso.porTiempo", defaultValue: "Por tiempo"))),
                                                                .init(true, title: Text("Por pulso"))])
                VStack(spacing: CenitSpacing.inline) {
                    HStack(spacing: CenitSpacing.group) {
                        ring.frame(maxWidth: .infinity)
                        watch.frame(maxWidth: .infinity)
                            .recorridoRise(0.52, after: 0.09, distance: 60)
                    }
                    HStack(spacing: CenitSpacing.group) {
                        // Por tiempo, debajo del reloj; por pulso, de los dos.
                        if !byPulse { Color.clear.frame(maxWidth: .infinity, maxHeight: 0) }
                        Text(byPulse ? "Opcional. Necesita Apple Watch" : "Si tienes Apple Watch").cenitText(.meta)
                            .multilineTextAlignment(.center)
                            .frame(maxWidth: .infinity)
                    }
                }
                .frame(maxHeight: .infinity)
                Divider().overlay(CenitColor.separator)
                reasons
            }
            .padding(CenitSpacing.cardPadding)
        }
    }

    private var color: Color { byPulse ? CenitColor.Intensity.pulse : type.color }
    private var diameter: CGFloat { frame.isVeryShort ? Self.ring.small : frame.isShort ? Self.ring.short : Self.ring.large }

    private var ring: some View {
        ZStack {
            Circle().stroke(CenitColor.Chart.track.color, lineWidth: Self.stroke)
            Circle().trim(from: 0, to: rest.ring)
                .stroke(color, style: StrokeStyle(lineWidth: Self.stroke, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .opacity(rest.ring > 0 ? 1 : 0)
            VStack(spacing: 0) {
                Group {
                    if rest.isDone { Text(LocalizedStringResource("recorrido.listo", defaultValue: "Listo")) } else if byPulse {
                        Label { Text("ppm") } icon: { Image(systemName: "heart.fill") }.labelStyle(.titleAndIcon)
                    } else { Text("Descanso") }
                }
                .cenitFont(.meta, weight: .semibold)
                .foregroundStyle(color)
                Text(verbatim: rest.number).cenitText(.heroNumber).accessibilityIdentifier("recorrido.cuenta")
                Text(verbatim: rest.line).cenitText(.meta, numeric: true)
            }
            .lineLimit(1)
            .minimumScaleFactor(CenitShrink.tight)
            .padding(CenitSpacing.cardPadding)
            // El aro no crece: lo de adentro tampoco se sale.
            .dynamicTypeSize(...DynamicTypeSize.xLarge)
        }
        .frame(width: diameter, height: diameter)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.updatesFrequently)
    }

    private var watch: some View {
        CenitWatchDrawing(.init(title: String(localized: "Descanso"), exercise: name(example.key), number: rest.number,
                                note: byPulse ? "\(rest.line) · \(RecorridoRest.clock(rest.second))" : String(localized: "Sigue \(last)"),
                                button: String(localized: "Empezar"), sets: example.sets, share: 1 - rest.ring),
                          color: type.color, scale: frame.isVeryShort ? Self.watch.small : frame.isShort ? Self.watch.short : Self.watch.large)
    }

    // MARK: Por qué ese descanso

    @ViewBuilder
    private var reasons: some View {
        VStack(alignment: .leading, spacing: frame.isShort ? CenitSpacing.inline : CenitSpacing.group) {
            if byPulse {
                RecorridoTwoLines(title: Text("Listo cuando baja 30 %"), line: Text("Desde lo más alto de tu serie"))
                row(String(localized: "Descansas mínimo"), RecorridoRest.clock(Double(RecorridoExample.pulseMinimum)), strong: true)
                row(String(localized: "Si no baja, te avisa a los"), RecorridoRest.clock(Double(example.pulseMaximum)), strong: true)
            } else if let partner = example.partner {
                RecorridoTwoLines(title: Text("Haces los dos y luego descansas"), line: Text("Así acabas antes"))
                row(name(partner.key), String(localized: "sin descanso"), strong: false)
                row(name(example.key), RecorridoRest.clock(Double(example.rest)), strong: true)
            } else {
                RecorridoTwoLines(title: example.isWeightless ? Text("Más difícil, más descanso") : Text("Más peso, más descanso"),
                                  line: Text("Es criterio de Curlift, no de un estudio"))
                row(name(example.key), RecorridoRest.clock(Double(example.rest)), strong: true)
                if let other = example.compared, let seconds = other.rest { row(name(other.key), RecorridoRest.clock(Double(seconds)), strong: false) }
            }
        }
        .id(byPulse)
        .transition(CenitMotion.swap())
    }

    private static let row: (large: CGFloat, short: CGFloat) = (36, 28)

    private func row(_ title: String, _ value: String, strong: Bool) -> some View {
        HStack(spacing: CenitSpacing.group) {
            Text(verbatim: title).cenitText(.rowTitle).frame(maxWidth: .infinity, alignment: .leading)
            Text(verbatim: value).cenitFont(.rowNumber).foregroundStyle(strong ? CenitColor.label : CenitColor.secondaryLabel)
        }
        .frame(minHeight: frame.isShort ? Self.row.short : Self.row.large)
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Las gráficas

/// Cómo avanza una parte de un dibujo que se hace por tramos.
private func share(_ time: CGFloat, from: CGFloat, lasts: CGFloat) -> CGFloat {
    let x = min(max((time - from) / lasts, 0), 1)
    return 1 - pow(1 - x, 3)
}

/// De un punto a otro de la gráfica: raya si van parejos, curva suave si sube.
private func link(_ a: CGPoint, _ b: CGPoint) -> Path {
    Path { path in
        path.move(to: a)
        let middle = (a.x + b.x) / 2
        path.addCurve(to: b, control1: CGPoint(x: middle, y: a.y), control2: CGPoint(x: middle, y: b.y))
    }
}

/// Dónde van los puntos de «Cuándo subir el peso». El récord empieza en el mismo lugar.
struct RecorridoRaisePlace {
    let size: CGSize
    /// Tu serie ya llegó arriba del rango: el siguiente punto es más peso.
    let reachedTop: Bool
    var low: CGFloat { size.height * 0.74 }
    var high: CGFloat { size.height * 0.22 }
    var points: [CGPoint] {
        let first = CGPoint(x: 30, y: low), last = CGPoint(x: size.width - 34, y: high)
        return reachedTop ? [first, last] : [first, CGPoint(x: size.width * 0.6, y: low), last]
    }
}

/// Tu serie de hoy y, de ejemplo, lo que sigue: mismo peso con más reps y, al llegar arriba, más peso.
struct RecorridoRaiseGraph: View, Animatable {
    let example: RecorridoExample
    let weight: Double
    let reps: Int
    /// Lo que lleva dibujándose, en segundos.
    var time: CGFloat

    nonisolated var animatableData: CGFloat { get { time } set { time = newValue } }
    static let lasts: CGFloat = 1.3
    private static let dot: CGFloat = 12, above: CGFloat = 22, below: CGFloat = 26, line: CGFloat = 18

    var body: some View {
        GeometryReader { proxy in
            let top = example.reachedTop(reps), place = RecorridoRaisePlace(size: proxy.size, reachedTop: top), points = place.points
            let lilac = CenitColor.Progress.strong.color
            ZStack(alignment: .topLeading) {
                if !top {
                    link(points[0], points[1]).trim(from: 0, to: share(time, from: 0.28, lasts: 0.42))
                        .stroke(CenitColor.tertiaryLabel, style: StrokeStyle(lineWidth: CenitStroke.now, lineCap: .round))
                }
                link(points[points.count - 2], points[points.count - 1]).trim(from: 0, to: share(time, from: top ? 0.32 : 0.64, lasts: 0.38))
                    .stroke(lilac, style: StrokeStyle(lineWidth: CenitStroke.curve, lineCap: .round))
                mark(points[0], CenitColor.label)
                label(Text(verbatim: example.isWeightless ? String(localized: "\(reps) reps") : example.mass(weight)).fontWeight(.semibold), CenitColor.label,
                      at: CGPoint(x: points[0].x, y: points[0].y - Self.above))
                VStack(spacing: 0) {
                    if !example.isWeightless { Text("\(reps) reps").cenitText(.supporting) }
                    Text("tu prueba").cenitText(.meta)
                }
                .fixedSize()
                .position(x: points[0].x + 4, y: points[0].y + Self.below + (example.isWeightless ? 0 : Self.line / 2))
                if !top {
                    let shown = share(time, from: 0.52, lasts: 0.32)
                    mark(points[1], CenitColor.secondaryLabel).opacity(shown)
                    VStack(spacing: 0) {
                        Text("\(example.range.upperBound) reps").cenitText(.supporting)
                        Text("otro día").cenitText(.meta)
                    }
                    .fixedSize()
                    .position(x: points[1].x, y: points[1].y + Self.below + Self.line / 2)
                    .opacity(shown)
                }
                let shown = share(time, from: 0.88, lasts: 0.32), last = points[points.count - 1]
                Group {
                    mark(last, lilac)
                    label(Text(verbatim: example.isWeightless ? String(localized: "más difícil") : example.mass(weight + example.step)), lilac,
                          at: CGPoint(x: last.x - 8, y: last.y - Self.above), style: .cardTitle)
                }
                .opacity(shown)
            }
        }
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge) // la gráfica no crece: lo dice también el texto de abajo
        .accessibilityHidden(true)
    }

    private func mark(_ point: CGPoint, _ color: Color) -> some View {
        Circle().fill(color).frame(width: Self.dot, height: Self.dot).position(point)
    }

    private func label(_ text: Text, _ color: Color, at point: CGPoint, style: CenitTextStyle = .supporting) -> some View {
        text.cenitFont(style, weight: .semibold).foregroundStyle(color).fixedSize().position(point)
    }
}

/// Las seis semanas del récord. Las primeras son los puntos de la gráfica anterior, que se encogen y dejan lugar a las demás.
struct RecorridoRecordGraph: View, Animatable {
    let example: RecorridoExample
    let weight: Double
    let reps: Int
    /// Cómo se veía la gráfica de antes.
    let raise: CGSize
    var time: CGFloat

    nonisolated var animatableData: CGFloat { get { time } set { time = newValue } }

    private static let levels: [CGFloat] = [0.82, 0.55, 0.28]
    private static let edge: (first: CGFloat, last: CGFloat) = (14, 38)
    private static let dot: (small: CGFloat, large: CGFloat) = (10, 14)
    private static let glow: CGFloat = 92, above: CGFloat = 20
    /// Cuándo empieza a encogerse, cuánto tarda, y desde cuándo salen las semanas nuevas.
    private static let shrinks: (from: CGFloat, lasts: CGFloat) = (0.14, 0.6)
    private static let grows: (from: CGFloat, each: CGFloat, last: CGFloat) = (0.62, 0.12, 0.23)
    static let lasts: CGFloat = 1.9
    /// Cuándo llega el récord.
    static let arrives: CGFloat = 1.33

    var body: some View {
        GeometryReader { proxy in
            let weeks = example.weeks(weight: weight, reps: reps), old = RecorridoRaisePlace(size: raise, reachedTop: example.reachedTop(reps)).points
            let settled = share(time, from: Self.shrinks.from, lasts: Self.shrinks.lasts)
            let points = weeks.enumerated().map { index, week in
                let place = CGPoint(x: Self.edge.first + CGFloat(index) * (proxy.size.width - Self.edge.first - Self.edge.last) / CGFloat(weeks.count - 1),
                                    y: proxy.size.height * Self.levels[week.level.rawValue])
                guard index < old.count else { return place }
                return CGPoint(x: old[index].x + (place.x - old[index].x) * settled, y: old[index].y + (place.y - old[index].y) * settled)
            }
            let gold = CenitColor.Topic.records.color, lilac = CenitColor.Progress.strong.color, last = weeks.count - 1
            ZStack(alignment: .topLeading) {
                let lit = share(time, from: Self.arrives, lasts: 0.52)
                Circle()
                    .fill(RadialGradient(colors: [gold.opacity(CenitAlpha.half), gold.opacity(0)], center: .center, startRadius: 0, endRadius: Self.glow / 2))
                    .frame(width: Self.glow, height: Self.glow)
                    .scaleEffect(CenitAlpha.half + CenitAlpha.half * lit)
                    .opacity(lit)
                    .position(points[last])
                ForEach(1..<weeks.count, id: \.self) { index in
                    let rises = weeks[index].level != weeks[index - 1].level
                    link(points[index - 1], points[index]).trim(from: 0, to: index < old.count ? 1 : drawn(index, of: old.count, last: last))
                        .stroke(rises ? (index == last ? gold : lilac) : CenitColor.tertiaryLabel,
                                style: StrokeStyle(lineWidth: rises ? CenitStroke.curve : CenitStroke.now, lineCap: .round))
                }
                ForEach(0..<weeks.count, id: \.self) { index in
                    let size = index == last ? Self.dot.large : Self.dot.small
                    Circle()
                        .fill(index == last ? gold : weeks[index].level != .start ? lilac : index == 0 ? CenitColor.label : CenitColor.secondaryLabel)
                        .frame(width: size, height: size)
                        .position(points[index])
                        .opacity(index < old.count ? 1 : shown(index, of: old.count, last: last))
                }
                Text(verbatim: example.isWeightless ? String(localized: "\(reps) reps") : example.mass(weight)).cenitFont(.supporting, weight: .semibold)
                    .foregroundStyle(CenitColor.label).fixedSize()
                    .position(x: points[0].x + Self.edge.first, y: points[0].y - Self.above)
                VStack(spacing: 0) {
                    Text("Récord").cenitFont(.meta, weight: .semibold)
                    Text(verbatim: example.isWeightless ? String(localized: "\(weeks[last].reps) reps") : example.mass(weeks[last].weight)).cenitFont(.cardTitle)
                }
                .foregroundStyle(gold)
                .fixedSize()
                .position(x: points[last].x - 4, y: points[last].y - Self.above * 1.7)
                .opacity(lit)
            }
        }
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge) // la gráfica no crece: los renglones de abajo dicen lo mismo
        .accessibilityHidden(true)
    }

    private func drawn(_ index: Int, of old: Int, last: Int) -> CGFloat {
        share(time, from: Self.grows.from + CGFloat(index - old) * Self.grows.each, lasts: index == last ? 0.36 : 0.18)
    }

    private func shown(_ index: Int, of old: Int, last: Int) -> CGFloat {
        share(time, from: Self.grows.from + CGFloat(index - old) * Self.grows.each + (index == last ? Self.grows.last : Self.grows.each), lasts: 0.16)
    }
}

/// «Cuándo subir el peso».
struct RecorridoRaiseCard: View {
    let frame: RecorridoFrame
    let height: CGFloat
    let example: RecorridoExample
    let name: String
    let weight: Double
    let reps: Int
    /// Ya está dibujada: la que se asoma al regresar.
    let settled: Bool
    let onWhy: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var time: CGFloat = 0
    static let graph: (least: CGFloat, ideal: CGFloat) = (150, 200)

    var body: some View {
        RecorridoPane(height: height, fades: true) {
            VStack(alignment: .leading, spacing: CenitSpacing.group) {
                RecorridoExerciseHeader(frame: frame, key: example.key, name: name,
                                        line: Text(verbatim: example.isWeightless ? String(localized: "\(reps) reps") : "\(example.mass(weight)) · \(String(localized: "\(reps) reps"))"),
                                        isExample: true)
                RecorridoRaiseGraph(example: example, weight: weight, reps: reps, time: settled || reduceMotion ? RecorridoRaiseGraph.lasts : time)
                    .frame(minHeight: Self.graph.least, idealHeight: Self.graph.ideal, maxHeight: .infinity)
                Divider().overlay(CenitColor.separator)
                VStack(alignment: .leading, spacing: CenitSpacing.line) {
                    Label { action } icon: { Image(systemName: "arrow.up") }
                        .cenitFont(.cardTitle)
                        .foregroundStyle(CenitColor.Progress.strong.color)
                    Text("Con \(example.range.upperBound) reps en todas las series").cenitText(.supporting)
                }
                .accessibilityElement(children: .combine)
                .recorridoRise(0.32, after: 0.26, distance: 8, isOn: !settled)
                VStack(spacing: 0) {
                    Divider().overlay(CenitColor.separator)
                    Button(action: onWhy) {
                        HStack {
                            Text("Por qué funciona").cenitText(.chip).frame(maxWidth: .infinity, alignment: .leading)
                            RecorridoChevron()
                        }
                        .frame(minHeight: CenitButtonHeight.compact)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(CenitPressStyle())
                    .accessibilityIdentifier("recorrido.porque")
                }
            }
            .padding(.horizontal, CenitSpacing.cardPadding)
            .padding(.top, CenitSpacing.cardPadding)
            .padding(.bottom, CenitSpacing.item)
        }
        .onAppear {
            guard !settled, time == 0, !reduceMotion else { return }
            withAnimation(CenitMotion.animation(CenitMotion.run(RecorridoRaiseGraph.lasts), reduceMotion: reduceMotion)) { time = RecorridoRaiseGraph.lasts }
        }
    }

    private var action: Text {
        if !example.isWeightless { return Text("Sube \(example.mass(example.step))") }
        return example.usesBand ? Text("Usa una liga más dura") : Text("Pasa a una más difícil")
    }
}

/// «Tus récords se guardan solos».
struct RecorridoRecordCard: View {
    let frame: RecorridoFrame
    let height: CGFloat
    let example: RecorridoExample
    let name: String
    let weight: Double
    let reps: Int
    let settled: Bool

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var time: CGFloat = 0

    var body: some View {
        let weeks = example.weeks(weight: weight, reps: reps)
        RecorridoPane(height: height, fades: true) {
            VStack(alignment: .leading, spacing: CenitSpacing.group) {
                RecorridoExerciseHeader(frame: frame, key: example.key, name: name, line: Text("Te avisa si rompes uno"), isExample: true)
                GeometryReader { proxy in
                    RecorridoRecordGraph(example: example, weight: weight, reps: reps, raise: proxy.size,
                                         time: settled || reduceMotion ? RecorridoRecordGraph.lasts : time)
                }
                .frame(minHeight: RecorridoRaiseCard.graph.least, idealHeight: RecorridoRaiseCard.graph.ideal, maxHeight: .infinity)
                VStack(spacing: 0) {
                    if let best = weeks.last {
                        row(String(localized: "Semana \(weeks.count)"), example.note(weight: best.weight, reps: best.reps), isRecord: true)
                            .recorridoRise(0.3, after: RecorridoRecordGraph.arrives, distance: 8, isOn: !settled)
                    }
                    row(String(localized: "Hoy"), example.note(weight: weight, reps: reps), isRecord: false)
                }
            }
            .padding(.horizontal, CenitSpacing.cardPadding)
            .padding(.top, CenitSpacing.cardPadding)
            .padding(.bottom, CenitSpacing.item)
        }
        .onAppear {
            guard !settled, time == 0, !reduceMotion else { return }
            withAnimation(CenitMotion.animation(CenitMotion.run(RecorridoRecordGraph.lasts), reduceMotion: reduceMotion)) { time = RecorridoRecordGraph.lasts }
        }
    }

    private static let label: CGFloat = 92

    private func row(_ when: String, _ note: String, isRecord: Bool) -> some View {
        let gold = CenitColor.Topic.records.color
        return VStack(spacing: 0) {
            Divider().overlay(CenitColor.separator)
            HStack(spacing: frame.isLargeType ? CenitSpacing.group : 0) {
                Text(verbatim: when).cenitText(.supporting).frame(minWidth: Self.label, alignment: .leading)
                Text(verbatim: note).cenitFont(.rowNumber).foregroundStyle(isRecord ? gold : CenitColor.label)
                    .frame(maxWidth: .infinity, alignment: .leading)
                if isRecord {
                    if frame.isLargeType {
                        Image(systemName: "trophy").cenitIcon(.inRow).foregroundStyle(gold).accessibilityLabel("Récord")
                    } else {
                        Label("Récord", systemImage: "trophy").cenitFont(.chip).foregroundStyle(gold)
                    }
                }
            }
            .lineLimit(1)
            .minimumScaleFactor(CenitShrink.tight)
            .frame(minHeight: CenitButtonHeight.compact)
        }
        .accessibilityElement(children: .combine)
    }
}

import SwiftUI
import CenitCore
import CenitDesign

/// La bienvenida, «una placa, tres tiempos». Primero la marca sola y al centro: CÉNIT y su sol, un punto sólido con un poco
/// de luz que recorre su arco y se detiene en lo más alto, el acento. Luego el logotipo sube a la cabecera y nace la placa
/// de la app, que cuenta tres tiempos con una sola línea debajo: «Te dice qué toca» (la semana), «cuánto subir» (el peso
/// rueda de 97.5 a 100) y «cuándo descansar» (las marcas corren). Al final, la frase entera y «Tú solo levantas.».
///
/// «Empezar» se puede tocar desde el primer segundo y un toque en cualquier parte salta al final. Con Reducir movimiento,
/// todo quieto en su lugar.
struct WelcomeView: View {
    /// Quieta aunque el sistema no pida reducir el movimiento (capturas y pruebas).
    var still = false
    var onStart: () -> Void
    /// «¿Ya entrenabas? Trae tu historial o tu plan».
    var onImport: () -> Void = {}

    @Environment(\.accessibilityReduceMotion) private var systemReduceMotion
    @Environment(\.horizontalSizeClass) private var sizeClass
    /// Lo que se ve; nil antes de aparecer (se pinta el de partida).
    @State private var frame: WelcomeMotion.Frame?
    /// Cuándo empezó la marca (el reloj del sol).
    @State private var markStart: Date?
    @State private var played = false
    @State private var script: Task<Void, Never>?

    private let sample = WelcomeSample.current
    private var reduceMotion: Bool { still || systemReduceMotion }
    private var shown: WelcomeMotion.Frame { frame ?? WelcomeMotion.initial(reduceMotion: reduceMotion) }

    var body: some View {
        GeometryReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: CenitSpacing.stack) {
                    WelcomeMark(start: shown.markDone ? nil : markStart)
                        .scaleEffect(shown.logoUp ? 1 : WelcomeMark.heroScale)
                        .frame(maxWidth: .infinity, alignment: shown.logoUp ? .leading : .center)
                        .offset(y: shown.logoUp ? 0 : proxy.size.height * WelcomeMark.heroDrop)
                        .padding(.horizontal, CenitSpacing.inline)
                        .zIndex(1)
                    VStack(alignment: .leading, spacing: CenitSpacing.group) {
                        plate
                            .opacity(shown.plate ? 1 : 0)
                            .offset(y: shown.plate ? 0 : OnboardingTravel.rise)
                            .scaleEffect(shown.plate ? 1 : WelcomeSample.plateRise, anchor: .top)
                        promise
                    }
                    Spacer(minLength: 0)
                    bottom
                }
                .padding(.horizontal, CenitSpacing.screenMargin)
                .padding(.top, CenitSpacing.group)
                .padding(.bottom, CenitSpacing.item)
                .frame(maxWidth: sizeClass == .regular ? OnboardingView.regularWidth : .infinity)
                .frame(maxWidth: .infinity, minHeight: proxy.size.height, alignment: .top)
                .contentShape(Rectangle())
                .onTapGesture { skip() }
            }
            .scrollIndicators(.hidden)
            .scrollBounceBehavior(.basedOnSize)
        }
        .trainingType(sample.type)
        .cenitBalancedEdges()
        .cenitSessionBackground()
        .foregroundStyle(CenitColor.label)
        .task { appear() }
        .onChange(of: reduceMotion) { _, reduced in if reduced { skip() } }
        .onDisappear { script?.cancel() }
    }

    // MARK: La placa

    private var plate: some View {
        Plate(padding: EdgeInsets(CenitSpacing.cardPadding), spacing: CenitSpacing.group) {
            ZStack(alignment: .topLeading) {
                weekLayer
                    .opacity(shown.layer == .week ? 1 : 0)
                    .offset(y: shown.layer == .week ? 0 : -OnboardingTravel.step)
                setLayer
                    .opacity(shown.layer == .set ? 1 : 0)
                    .offset(y: shown.layer == .set ? 0 : OnboardingTravel.step)
            }
            restLayer
                .opacity(shown.showsRest ? 1 : 0)
                .offset(y: shown.showsRest ? 0 : OnboardingTravel.nudge)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(sample.accessibilityText))
    }

    /// Te dice qué toca: tu semana, los días hechos se llenan y hoy se marca; debajo, lo de hoy.
    private var weekLayer: some View {
        VStack(alignment: .leading, spacing: CenitSpacing.item) {
            Text("Tu semana").cenitFont(.meta).foregroundStyle(CenitColor.secondaryLabel)
            HStack(spacing: 0) {
                ForEach(sample.week) { day in
                    VStack(spacing: CenitSpacing.inline) {
                        Text(day.initial).cenitFont(.chartLabel).foregroundStyle(CenitColor.secondaryLabel)
                        dot(day).frame(width: WelcomeSample.dot, height: WelcomeSample.dot)
                    }
                    .padding(.vertical, CenitSpacing.item)
                    .frame(maxWidth: .infinity)
                    .background {
                        if day.state == .now {
                            RoundedRectangle(cornerRadius: CenitRadius.row, style: .continuous)
                                .fill(TypeColor(day.type ?? sample.type, tint: .band))
                                .opacity(shown.todayMarked ? 1 : 0)
                                .scaleEffect(shown.todayMarked ? 1 : WelcomeSample.bandRise)
                        }
                    }
                }
            }
            .dynamicTypeSize(...DynamicTypeSize.accessibility2)
            VStack(alignment: .leading, spacing: CenitSpacing.line) {
                Text("Hoy toca").cenitFont(.meta).foregroundStyle(CenitColor.secondaryLabel)
                Text(sample.routine).cenitFont(.displayTitle)
                Text(sample.todayDetail).cenitFont(.meta, numeric: true).foregroundStyle(CenitColor.secondaryLabel)
            }
            .fixedSize(horizontal: false, vertical: true)
            .padding(.top, CenitSpacing.group)
            .overlay(alignment: .top) { CenitSeparator() }
            .opacity(shown.todayInfo ? 1 : 0)
            .offset(y: shown.todayInfo ? 0 : OnboardingTravel.nudge)
        }
    }

    @ViewBuilder
    private func dot(_ day: WelcomeSample.Day) -> some View {
        switch day.state {
        case .done:
            let filled = day.id <= shown.doneDays
            ZStack {
                Circle().strokeBorder(CenitColor.tertiaryLabel, lineWidth: CenitStroke.hairline)
                Circle().fill(CenitColor.Progress.advance.color)
                    .scaleEffect(filled ? 1 : WelcomeSample.dotRise)
                    .opacity(filled ? 1 : 0)
            }
        case .now, .planned:
            Circle().strokeBorder(TypeColor(day.type ?? sample.type), lineWidth: CenitStroke.now)
        case .rest:
            Circle().fill(CenitColor.tertiaryLabel).frame(width: WelcomeSample.restDot, height: WelcomeSample.restDot)
        }
    }

    /// Te dice cuánto subir: la serie de hoy; el peso rueda de la vez pasada a hoy y luego aparece la subida.
    private var setLayer: some View {
        VStack(alignment: .leading, spacing: CenitSpacing.inline) {
            Text(sample.position)
                .cenitFont(.meta, weight: .semibold, numeric: true)
                .foregroundStyle(TypeColor())
            Text(sample.exercise).cenitFont(.displayTitle)
            SetNumber(weightText: MassText.number(shown.weight), repsText: sample.reps.formatted(),
                      accessibilityLabel: Text(verbatim: sample.accessibilityText))
                .contentTransition(.numericText(value: shown.weight))
                .padding(.vertical, CenitSpacing.line)
            Text(SessionText.tinted(sample.hint, shown.showsRaise ? sample.type.color : .clear))
                .cenitFont(.bodyText, numeric: true)
                .foregroundStyle(CenitColor.secondaryLabel)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    /// Te dice cuándo descansar: el descanso en la misma placa, con sus marcas y el reloj.
    private var restLayer: some View {
        VStack(alignment: .leading, spacing: CenitSpacing.item) {
            HStack(spacing: CenitSpacing.group) {
                RestTicks(elapsed: .seconds(shown.ticks * WelcomeSample.secondsPerTick), total: .seconds(sample.restSeconds),
                          style: .compact)
                Text(verbatim: SessionText.clock(TimeInterval(sample.restSeconds - shown.ticks * WelcomeSample.secondsPerTick)))
                    .cenitFont(.supporting, weight: .semibold, numeric: true)
                    .foregroundStyle(CenitColor.secondaryLabel)
                    .contentTransition(.numericText(countsDown: true))
            }
            Text(sample.after)
                .cenitFont(.supporting, numeric: true)
                .foregroundStyle(CenitColor.secondaryLabel)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.top, CenitSpacing.group)
        .overlay(alignment: .top) { CenitSeparator() }
    }

    // MARK: La promesa

    /// Una sola línea que cambia con cada tiempo; al final, la frase entera y el remate, palabra por palabra.
    private var promise: some View {
        VStack(alignment: .leading, spacing: CenitSpacing.item) {
            ZStack(alignment: .topLeading) {
                // La frase entera, invisible, aparta su lugar: nada brinca cuando llega.
                Text("Te dice qué toca, cuánto subir y cuándo descansar.")
                    .opacity(shown.line == .whole ? 1 : 0)
                if let tail = shown.line?.tail {
                    HStack(alignment: .firstTextBaseline, spacing: 0) {
                        Text("Te dice ")
                        ZStack(alignment: .leading) {
                            Text(tail)
                                .id(shown.line)
                                .transition(reduceMotion ? .opacity : .asymmetric(
                                    insertion: .opacity.combined(with: .offset(y: OnboardingTravel.step)),
                                    removal: .opacity.combined(with: .offset(y: -OnboardingTravel.step))))
                        }
                    }
                }
            }
            .cenitFont(.cardTitle, weight: .regular)
            .foregroundStyle(CenitColor.secondaryLabel)
            .fixedSize(horizontal: false, vertical: true)
            .opacity(shown.line == nil ? 0 : 1)
            HStack(alignment: .firstTextBaseline, spacing: CenitSpacing.inline) {
                ForEach(Array(WelcomeSample.remate.enumerated()), id: \.offset) { index, word in
                    Text(verbatim: word)
                        .opacity(index < shown.remateWords ? 1 : 0)
                        .offset(y: index < shown.remateWords ? 0 : OnboardingTravel.step)
                }
            }
            .cenitFont(.screenTitle)
            .foregroundStyle(CenitColor.Progress.advance.color)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text("Tú solo levantas."))
            .accessibilityHidden(shown.remateWords == 0)
        }
        .padding(.horizontal, CenitSpacing.inline)
        .padding(.top, CenitSpacing.inline)
    }

    // MARK: Abajo

    private var bottom: some View {
        VStack(spacing: CenitSpacing.item) {
            CapsuleButton("Empezar", size: .session, fullWidth: true) {
                script?.cancel()
                onStart()
            }
            Button(action: onImport) {
                Text("Ya tengo un plan o historial").foregroundStyle(CenitColor.Progress.advance.color)
                    .cenitFont(.supporting, weight: .semibold)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity, minHeight: CenitButtonHeight.compact)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
    }

    // MARK: Movimiento

    private func appear() {
        guard !played else { return }
        played = true
        guard !reduceMotion else { frame = WelcomeMotion.final; return }
        frame = WelcomeMotion.initial(reduceMotion: false)
        markStart = .now
        script = Task { @MainActor in
            var elapsed: Duration = .zero
            for step in WelcomeMotion.steps {
                try? await Task.sleep(for: step.at - elapsed)
                guard !Task.isCancelled else { return }
                elapsed = step.at
                withAnimation(step.animation) { step.apply(&frame!) }
            }
        }
    }

    /// Un toque salta al final.
    private func skip() {
        guard let frame, frame != WelcomeMotion.final else { return }
        script?.cancel()
        withAnimation(CenitMotion.animation(CenitMotion.settle, reduceMotion: reduceMotion)) { self.frame = WelcomeMotion.final }
    }
}

/// El movimiento de la bienvenida, como datos: de qué estado parte y por cuáles pasa, cada uno a su hora desde que
/// aparece. Con Reducir movimiento parte del final y no tiene pasos.
enum WelcomeMotion {
    /// La línea de la promesa: el final de «Te dice…» en cada tiempo, o la frase entera.
    enum Line: Hashable {
        case what, raise, rest, whole

        var tail: LocalizedStringKey? {
            switch self {
            case .what: "qué toca."
            case .raise: "cuánto subir."
            case .rest: "cuándo descansar."
            case .whole: nil
            }
        }
    }

    enum Layer: Hashable { case week, set }

    struct Frame: Equatable {
        var markDone = false
        var showsButton = false
        var logoUp = false
        var plate = false
        var layer: Layer = .week
        /// Días hechos ya llenos (1 = lunes…).
        var doneDays = 0
        var todayMarked = false
        var todayInfo = false
        var showsRest = false
        var line: Line?
        /// En kilos.
        var weight: Double
        var showsRaise = false
        /// Marcas encendidas.
        var ticks = 0
        /// Palabras de «Tú solo levantas.» que ya llegaron.
        var remateWords = 0
        var showsLink = false
    }

    struct Step {
        var at: Duration
        var animation: Animation
        var apply: (inout Frame) -> Void
    }

    private static var sample: WelcomeSample { .current }

    static var final: Frame {
        Frame(markDone: true, showsButton: true, logoUp: true, plate: true, layer: .set, doneDays: 3, todayMarked: true,
              todayInfo: true, showsRest: true, line: .whole, weight: sample.weight, showsRaise: true, ticks: sample.litTicks,
              remateWords: WelcomeSample.remate.count, showsLink: true)
    }

    static func initial(reduceMotion: Bool) -> Frame {
        reduceMotion ? final : Frame(weight: sample.lastWeight)
    }

    /// Un protagonista a la vez; la siguiente promesa entra cuando la anterior va a la mitad.
    static var steps: [Step] {
        func ms(_ value: Int) -> Duration { .milliseconds(value) }
        var steps: [Step] = [
            Step(at: ms(1000), animation: CenitMotion.settle) { $0.showsButton = true },
            // 2 s · El logotipo sube a la cabecera y de ahí nace la placa.
            Step(at: ms(2000), animation: CenitMotion.travel) { $0.logoUp = true },
            Step(at: ms(2200), animation: CenitMotion.travel) { $0.plate = true },
            Step(at: ms(2350), animation: CenitMotion.travel) { $0.line = .what },
        ]
        // Te dice qué toca: los días hechos se llenan de ámbar y hoy se marca.
        for day in 1...3 {
            steps.append(Step(at: ms(2450 + (day - 1) * 90), animation: CenitMotion.tick) { $0.doneDays = day })
        }
        steps += [
            Step(at: ms(2720), animation: CenitMotion.tick) { $0.todayMarked = true },
            Step(at: ms(2780), animation: CenitMotion.settle) { $0.todayInfo = true },
            // 3.4 s · Te dice cuánto subir: la semana se va, entra la serie; el peso rueda y luego la subida.
            Step(at: ms(3400), animation: CenitMotion.settle) { $0.layer = .set; $0.line = .raise },
            Step(at: ms(3750), animation: CenitMotion.settle) { $0.weight = sample.weight },
            Step(at: ms(4120), animation: CenitMotion.settle) { $0.showsRaise = true },
            // 4.4 s · Te dice cuándo descansar: el descanso aparece en la misma placa y corre.
            Step(at: ms(4400), animation: CenitMotion.settle) { $0.showsRest = true; $0.line = .rest },
        ]
        for tick in 1...sample.litTicks {
            steps.append(Step(at: ms(4560 + (tick - 1) * 65), animation: CenitMotion.tick) { $0.ticks = tick })
        }
        // 5.3 s · La frase entera y el remate, palabra por palabra.
        steps.append(Step(at: ms(5300), animation: CenitMotion.settle) { $0.line = .whole })
        for word in 1...WelcomeSample.remate.count {
            steps.append(Step(at: ms(5420 + (word - 1) * 90), animation: CenitMotion.settle) { $0.remateWords = word })
        }
        steps += [
            Step(at: ms(5650), animation: CenitMotion.settle) { $0.showsLink = true },
            Step(at: ms(6300), animation: CenitMotion.settle) { $0 = final },
        ]
        return steps
    }
}

/// El ejemplo fijo de la bienvenida: Empuje B, serie 1 de 4, press banca 100 × 6, la vez pasada 97.5 × 6. En libras,
/// números redondos de un gimnasio en libras: 225 × 6, la vez pasada 220 × 6 (sube 5 lb).
struct WelcomeSample {
    enum State { case done, now, planned, rest }

    struct Day: Identifiable {
        let id: Int
        let initial: String
        let type: TrainingType?
        let state: State
    }

    /// El punto de la semana (10) y el de descanso (4).
    static let dot: CGFloat = 10
    static let restDot: CGFloat = 4
    /// De qué tamaño parten el punto que se llena, la franja de hoy y la placa al nacer.
    static let dotRise: CGFloat = 0.35
    static let bandRise: CGFloat = 0.8
    static let plateRise: CGFloat = 0.97
    static let secondsPerTick = 5

    let type: TrainingType = .empuje
    let unit: MassUnit
    /// En kilos (lo guardado).
    let weight: Double
    let lastWeight: Double
    let reps = 6
    let restSeconds = 120
    /// 9 de 24 marcas (45 s de 2:00).
    let litTicks = 9

    static var current: WelcomeSample { WelcomeSample(unit: WeightDisplay.unit) }

    init(unit: MassUnit) {
        self.unit = unit
        if unit == .pounds {
            weight = unit.kilograms(225)
            lastWeight = unit.kilograms(220)
        } else {
            weight = 100
            lastWeight = 97.5
        }
    }

    /// «Tú solo levantas.», palabra por palabra.
    static var remate: [String] {
        String(localized: "Tú solo levantas.").split(separator: " ").map(String.init)
    }

    var routine: String { String(localized: "Empuje B", comment: "Bienvenida: la rutina del ejemplo") }
    var exercise: String { String(localized: "Press banca", comment: "Bienvenida: el ejercicio del ejemplo") }

    /// «Press banca y 4 ejercicios más · 50 min».
    var todayDetail: String {
        String(localized: "\(exercise) y \(4) ejercicios más · \(50) min", comment: "Bienvenida: lo de hoy en el ejemplo")
    }

    /// «Hoy toca Empuje B · serie 1 de 4».
    var position: String { String(localized: "Hoy toca \(routine) · serie \(1) de \(4)", comment: "Bienvenida: la placa del ejemplo") }

    /// «La vez pasada 97.5 × 6 · **sube 2.5 kg**» (lo de negritas va en el color del tipo).
    var hint: AttributedString {
        let last = String(localized: "\(MassText.string(lastWeight, unit: unit)) · \(String(localized: "\(reps) reps"))", comment: "Peso y reps de la vez pasada")
        let raise = MassText.string(weight - lastWeight, unit: unit)
        return AttributedString(localized: "La vez pasada \(last) · **sube \(raise)**")
    }

    /// «Descansa · después, la serie 2».
    var after: String { String(localized: "Descansa · después, la serie \(2)") }

    /// Pierna, tirón y full body hechos; hoy empuje; viernes descanso; sábado tirón; domingo descanso.
    var week: [Day] {
        let plan: [(TrainingType?, State)] = [(.pierna, .done), (.tiron, .done), (.full, .done), (.empuje, .now), (nil, .rest),
                                              (.tiron, .planned), (nil, .rest)]
        return plan.enumerated().map { index, entry in
            Day(id: index + 1, initial: WeekPlan.initial(index + 1), type: entry.0, state: entry.1)
        }
    }

    /// Lo que lee VoiceOver del ejemplo.
    var accessibilityText: String {
        String(localized: "Ejemplo: hoy toca \(routine). \(exercise), \(MassText.string(weight, unit: unit)) por \(reps) repeticiones; la vez pasada \(MassText.number(lastWeight, unit: unit)), sube \(MassText.string(weight - lastWeight, unit: unit)).",
               comment: "Bienvenida: VoiceOver del ejemplo")
    }
}

// MARK: - La marca

/// CURLIFT con su sol (con el nombre nuevo): el sol es un punto sólido con un poco de luz que recorre su arco, como en un
/// reloj de sol, y se detiene en lo más alto, el punto de la I. El arco se enciende detrás del sol y se engrosa hacia él; al
/// llegar, la luz se abre un instante y el arco se apaga.
///
/// `start` nil: quieta, con el sol en su lugar.
struct WelcomeMark: View {
    var start: Date?

    @Environment(\.colorScheme) private var scheme

    static let size: CGFloat = 32
    /// Al centro de la pantalla, al principio: más grande y a esta fracción del alto.
    static let heroScale: CGFloat = 1.5
    static let heroDrop: CGFloat = 0.3
    /// El aire entre letras, en em (el mismo del logotipo), y lo que se abren al entrar.
    static let tracking: Double = CenitLogo.tracking
    static let spread: Double = 0.14
    /// El punto de la I: arriba de la línea base, en em.
    static let accentHeight: Double = 0.95
    /// El arco del día: su radio de lado, en em, y en cuántos tramos se dibuja.
    static let arcRadius: Double = 1.6
    static let segments = 40
    /// La transparencia del arco: 0.08 en su inicio y sube 0.55 hacia el sol.
    static let rayFloor = 0.08
    static let rayGain = 0.55
    /// El sol: su radio y el de su luz, en em.
    static let sunRadius: Double = 0.15
    static let glowRadius: Double = 0.35
    /// Los tiempos, en segundos desde que aparece: las letras, la salida del sol y su llegada, y el arco que se apaga.
    static let lettersIn = 0.5
    static let sunStart = 0.5
    static let sunTravel = 1.25
    static let bloom = 1.0
    static let dialOut = 2.0
    static let dialFade = 0.7
    static var end: Double { dialOut + dialFade }

    var body: some View {
        let pad = Self.size * Self.arcRadius
        word(extra: 0)
            .hidden()
            .overlay {
                TimelineView(.animation(minimumInterval: nil, paused: start == nil)) { timeline in
                    let t = start.map { timeline.date.timeIntervalSince($0) } ?? Self.end
                    Canvas { context, canvas in draw(in: &context, size: canvas, pad: pad, t: min(t, Self.end)) }
                        .padding(-pad)
                        .allowsHitTesting(false)
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text(verbatim: "Curlift"))
            .accessibilityAddTraits([.isHeader, .isImage])
            // El arco del sol se dibuja 1.6 em fuera de la marca y cae sobre la fecha de Entrenar: la marca entera no se
            // toca, para que la fecha (que abre la semana) reciba el toque en todo iOS.
            .allowsHitTesting(false)
    }

    private func word(extra: Double, _ text: String = "CURLIFT") -> Text {
        CenitLogo.wordmark(text, size: Self.size, extra: extra)
    }

    /// 1 − (1 − x)³: sale rápido y frena sin rebote.
    static func easeOut(_ x: Double) -> Double { 1 - pow(1 - min(1, max(0, x)), 3) }

    /// Cuánto del arco lleva el sol a los `t` segundos (0…1).
    static func sunProgress(at t: Double) -> Double { easeOut((t - sunStart) / sunTravel) }

    private func draw(in context: inout GraphicsContext, size canvas: CGSize, pad: CGFloat, t: Double) {
        let em = Self.size
        let light = scheme == .light
        let sun = light ? CenitColor.sunDeep(for: 1) : CenitColor.sun(for: 1)
        let big = CGSize(width: 10_000, height: 10_000)
        let gather = Self.easeOut(t / Self.lettersIn)
        let finalText = context.resolve(word(extra: 0))
        let textSize = finalText.measure(in: big)
        let baseline = pad + finalText.firstBaseline(in: textSize)
        let gap = Self.tracking * em
        let before = context.resolve(word(extra: 0, "CURL")).measure(in: big).width
        let through = context.resolve(word(extra: 0, "CURLI")).measure(in: big).width - gap
        let accent = CGPoint(x: pad + (before + through) / 2, y: baseline - Self.accentHeight * em)
        let radius = Self.arcRadius * em, rise = baseline - accent.y
        func point(_ p: Double) -> CGPoint {
            let a = Double.pi * (1 - p / 2)
            return CGPoint(x: accent.x + cos(a) * radius, y: baseline - sin(a) * rise)
        }
        func circle(_ center: CGPoint, _ r: CGFloat) -> Path {
            Path(ellipseIn: CGRect(x: center.x - r, y: center.y - r, width: r * 2, height: r * 2))
        }

        // Las letras se juntan mientras aparecen.
        var letters = context
        letters.opacity = gather
        letters.draw(context.resolve(word(extra: Self.spread * (1 - gather))), at: CGPoint(x: pad, y: pad), anchor: .topLeading)

        // El arco: cada tramo se enciende cuando el sol pasa, más grueso y más claro hacia el sol; luego se apaga.
        let progress = Self.sunProgress(at: t)
        let dial = 1 - min(1, max(0, (t - Self.dialOut) / Self.dialFade))
        if dial > 0.001 {
            let scale = em / CenitLogo.defaultSize
            for i in 0..<Self.segments {
                let p0 = Double(i) / Double(Self.segments), p1 = Double(i + 1) / Double(Self.segments)
                let shown = min(1, max(0, (progress - p0) * Double(Self.segments)))
                guard shown > 0 else { break }
                var path = Path()
                path.move(to: point(p0))
                path.addLine(to: point(p1))
                let k = p1 * p1
                context.stroke(path, with: .color(sun.opacity((Self.rayFloor + Self.rayGain * k) * shown * dial)),
                               style: StrokeStyle(lineWidth: (0.5 + 1.05 * k) * scale, lineCap: .round))
            }
        }

        // El sol: sale al empezar su camino; al llegar, su luz se abre un instante.
        guard t >= Self.sunStart else { return }
        let here = point(progress)
        let arrive = Self.sunStart + Self.sunTravel
        let x = (t - (arrive - 0.18)) / Self.bloom
        let open = x < 0 || x > 1 ? 0 : (x < 0.35 ? x / 0.35 : (1 - x) / 0.65)
        let appear = min(1, (t - Self.sunStart) / 0.1)
        context.drawLayer { glow in
            glow.addFilter(.blur(radius: Self.glowRadius * em * (1 + 0.6 * open)))
            glow.fill(circle(here, Self.sunRadius * em * (1.6 + 0.8 * open)),
                      with: .color(sun.opacity((light ? 0.25 : 0.45 + 0.25 * open) * appear)))
        }
        context.fill(circle(here, Self.sunRadius * em), with: .color(sun.opacity(appear)))
    }
}

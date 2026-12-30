import SwiftUI
import CenitCore
import CenitDesign

// MARK: - Descanso dentro de la placa

extension SessionModel {
    /// El reloj de respaldo usa la misma composición que un descanso por tiempo.
    var showsPulseCurve: Bool {
        guard let run = rest ?? readyRest, case .heartRate = run.plan else { return false }
        return heartRate.heartRate(at: restNow, restStartedAt: run.startedAt) != nil
            || heartRate.timedReadings(from: run.startedAt, to: restNow).count >= 2
    }

    /// El pulso en el color de su zona, igual en el aro de arriba y en el descanso. Sin zonas (falta la edad), el de siempre.
    func pulseColor(bpm: Double) -> Color {
        guard let zone = heartRate.zones?.zone(of: bpm) else { return CenitColor.label }
        return CenitColor.Intensity.color(zone - 1)
    }

    /// Los colores de las zonas que cruza el pulso al bajar de `peak` a `goal`. Sin zonas, vacío.
    func pulseColors(from peak: Double, to goal: Double) -> [Color] {
        guard let zones = heartRate.zones, let high = zones.zone(of: peak) else { return [] }
        let low = min(high, zones.zone(of: goal) ?? 1)
        return (low...high).reversed().map { CenitColor.Intensity.color($0 - 1) }
    }
}

struct RestPanel: View {
    let model: SessionModel
    @Environment(\.verticalSizeClass) private var heightClass
    private var inlinePulse: Bool { !model.benchMode && model.showsPulseCurve }
    /// Entre dos ejercicios, con «Hacer ahora» debajo: el reloj va más chico, porque el de siempre empujaba el nombre del
    /// ejercicio bajo la barra de arriba.
    private var tight: Bool { !model.benchMode && model.isBetweenExercises && !model.otherPending(than: model.current?.slot ?? "").isEmpty }
    @Environment(\.trainingType) private var type
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        // El descanso que acaba de terminar se queda un momento, con el anillo cerrado en menta.
        if let rest = model.rest ?? model.readyRest {
            let ready = model.rest == nil
            let elapsed = model.restElapsed
            VStack(alignment: .leading, spacing: CenitSpacing.group) {
                switch rest.plan {
                case .timer(let seconds, _):
                    // Por tiempo (RA): un círculo que respira contigo y el anillo que se vacía.
                    let total = SessionText.clock(Double(seconds))
                    let spent = SessionText.clock(min(elapsed, Double(seconds)))
                    RestBreath(value: SessionText.clock(ready ? 0 : Double(seconds) - elapsed),
                               caption: tight ? String(localized: "de \(total)") : "\(spent) / \(total)",
                               remaining: seconds > 0 ? (ready ? 0 : max(0, 1 - elapsed / Double(seconds))) : nil,
                               done: ready || elapsed >= Double(seconds),
                               color: type.color, benchMode: model.benchMode, tight: tight,
                               total: Double(seconds), running: !ready && !model.isPaused,
                               captionAccessibility: String(localized: "de \(total)"))
                case .heartRate(_, let minimum, let maximum, let fallback, _):
                    let readings = model.heartRate.timedReadings(from: rest.startedAt, to: model.restNow)
                    let live = model.heartRate.heartRate(at: model.restNow, restStartedAt: rest.startedAt)
                    if live == nil, readings.count < 2 {
                        // Sin señal del reloj desde el principio, el descanso cuenta el tiempo de respaldo (regla de
                        // `RestClock`). Si la señal se pierde a media bajada, la curva se queda: no cambia de pantalla.
                        RestBreath(value: SessionText.clock(ready ? 0 : Double(fallback) - elapsed),
                                   caption: String(localized: "sin pulso · por tiempo"),
                                   remaining: fallback > 0 ? (ready ? 0 : max(0, 1 - elapsed / Double(fallback))) : nil,
                                   done: ready || elapsed >= Double(fallback), color: type.color, benchMode: model.benchMode, tight: tight,
                                   total: Double(fallback), running: !ready && !model.isPaused)
                    } else {
                        heartRate(rest, minimum: minimum, maximum: maximum, fallback: fallback, readings: readings, live: live, ready: ready)
                    }
                case .open, .none:
                    // Manual: el mismo círculo que respira, contando hacia arriba (sin anillo: no hay límite).
                    RestBreath(value: SessionText.clock(elapsed), caption: String(localized: "contando · sin límite"),
                               remaining: nil, done: false, color: type.color, benchMode: model.benchMode, tight: tight,
                               running: !model.isPaused)
                }
            }
            .padding(.top, inlinePulse ? 0 : CenitSpacing.inline)
        }
    }

    private func big(_ value: String, caption: String, tint: Color) -> some View {
        let number = Text(value).cenitFont(model.benchMode ? .benchNumber : .stageNumber)
            .foregroundStyle(tint)
            .lineLimit(1).fixedSize()
        let text = Text(caption)
            .cenitFont(.supporting, numeric: true)
            .foregroundStyle(model.benchMode ? CenitColor.label : CenitColor.secondaryLabel)
            .fixedSize(horizontal: false, vertical: true)
        return ViewThatFits(in: .horizontal) {
            HStack(alignment: .firstTextBaseline, spacing: CenitSpacing.item) { number; text.fixedSize() }
            VStack(alignment: .leading, spacing: 0) { number; text }
        }
        .accessibilityElement(children: .combine)
    }

    /// La lectura y la meta explican la curva. El pico queda disponible en la descripción de VoiceOver.
    /// Si se pierde señal, el último pulso aparece en gris y sigue el tiempo de respaldo.
    @ViewBuilder
    private func heartRate(_ rest: RestRun, minimum: Int, maximum: Int, fallback: Int, readings: [(time: TimeInterval, bpm: Double)],
                           live: Double?, ready: Bool) -> some View {
        let elapsed = max(0, model.restNow.timeIntervalSince(rest.startedAt))
        let measuredPeak = model.heartRate.peak(restStartedAt: rest.startedAt)
        let peak = measuredPeak ?? readings.first?.bpm ?? live ?? 0
        let status = RestClock.status(rest.plan, elapsed: elapsed, heartRate: live, peak: measuredPeak,
                                      zones: model.heartRate.zones)
        let target = status.targetHeartRate
        let targetLabel = target.map { Int($0.rounded(.down)) }
        let goal = target ?? readings.map(\.bpm).min() ?? live ?? peak
        let stale = live == nil
        let bpm = live ?? readings.last?.bpm ?? 0
        let chartDescription: Text = if stale {
            Text("Sin pulso: el reloj no manda lectura")
        } else if let targetLabel {
            Text("El pulso baja desde \(Int(peak.rounded())) hacia la meta de \(targetLabel)")
        } else {
            Text("Pulso")
        }
        // Si el pulso aún supera la meta, ambos enteros deben conservar esa relación.
        let reading = Int(bpm.rounded(status.phase == .waitingForHeartRate ? .up : .toNearestOrAwayFromZero)).formatted()
        let tint = stale ? CenitColor.tertiaryLabel : model.pulseColor(bpm: bpm)
        let usesFallback = status.phase == .fallbackCounting || status.phase == .fallbackDone
        let calm = targetLabel != nil && !usesFallback && status.phase != .waitingForHeartRate
        let rested = elapsed >= Double(minimum)
        let spent = SessionText.clock(elapsed)
        // Tres pisos: el pulso de ahora y el tiempo; la bajada a todo lo ancho, que también es la barra del tiempo (el punto
        // llega a la marca del mínimo); y qué falta para seguir.
        VStack(alignment: .leading, spacing: CenitSpacing.inline) {
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .firstTextBaseline, spacing: CenitSpacing.item) {
                    big(reading, caption: String(localized: "lpm"), tint: tint).fixedSize()
                    Spacer(minLength: CenitSpacing.item)
                    clock(spent).fixedSize()
                }
                VStack(alignment: .leading, spacing: 0) {
                    big(reading, caption: String(localized: "lpm"), tint: tint)
                    clock(spent)
                }
            }
            PulseDescent(readings: readings.map { PulseReading(time: $0.time, bpm: $0.bpm) }, peak: peak, goal: goal,
                         start: rest.startedAt, now: model.restNow,
                         window: Double(max(minimum, Self.shortestWindow)) / Self.minimumAt, step: PulseReadingGrid.step,
                         stale: stale, animates: !reduceMotion, paused: model.isPaused, showsGoal: target != nil,
                         minimum: minimum > 0 ? Double(minimum) : nil,
                         minimumLabel: SessionText.clock(Double(minimum)), goalValue: targetLabel.map { $0.formatted() },
                         zoneColors: model.pulseColors(from: peak, to: goal),
                         height: heightClass == .compact ? PulseDescent.shortPlotHeight : PulseDescent.plotHeight,
                         accessibilityLabel: chartDescription)
            if !ready, !usesFallback, let targetLabel {
                let pulse = RestCondition(Text("Baja a \(targetLabel)", comment: "Condición del descanso: que el pulso baje a 112"),
                                          fraction: calm ? 1 : min(0.99, (peak - bpm) / max(peak - goal, 1)), color: tint)
                let time = RestCondition(Text("Descansa \(SessionText.clock(Double(minimum)))", comment: "Condición del descanso: el tiempo mínimo"),
                                         fraction: rested ? 1 : elapsed / Double(minimum), color: CenitColor.label)
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: CenitSpacing.cardPadding) { pulse; if minimum > 0 { time } }.fixedSize()
                    VStack(alignment: .leading, spacing: CenitSpacing.inline) { pulse; if minimum > 0 { time } }
                }
            }
            Group {
                if ready {
                    Text("Listo").fontWeight(.semibold).foregroundStyle(CenitColor.Progress.week.color)
                } else if usesFallback {
                    Text("Sin pulso · quedan \(SessionText.clock(status.remaining ?? 0))")
                } else {
                    let top = SessionText.clock(Double(maximum))
                    if calm { Text("Tu pulso ya bajó. Faltan \(SessionText.clock(status.remaining ?? 0))") }
                    else if rested { Text("Falta que baje tu pulso. A los \(top) sigues igual") }
                    else { Text("Cumple ambas condiciones o espera hasta \(top)", comment: "Regla del descanso por pulso: pulso y mínimo cumplidos, o el tope") }
                }
            }
            .cenitText(.meta, numeric: true)
            .fixedSize(horizontal: false, vertical: true)
            .animation(reduceMotion ? nil : CenitMotion.tick, value: ready)
        }
    }

    /// Lo que llevas: «1:24 de descanso», al parejo de «118 lpm».
    private func clock(_ spent: String) -> some View {
        CenitAdaptiveRow(alignment: .firstTextBaseline, spacing: CenitSpacing.inline, stackedSpacing: 0) {
            Text(verbatim: spent).cenitFont(.cardTitle, numeric: true).foregroundStyle(CenitColor.label)
            Text("de descanso", comment: "Junto al tiempo que llevas: 1:24 de descanso").cenitText(.supporting)
        }
        .lineLimit(1)
        .accessibilityElement(children: .combine)
    }

    /// La ventana de la bajada: el mínimo cae al 80 % del ancho (y nunca menos de un minuto a lo ancho).
    static let minimumAt: Double = 0.8
    static let shortestWindow = 60
}

// MARK: - Respira

/// El descanso por tiempo y el manual (RA): un círculo del color de la rutina que respira contigo (inhala 4 s, exhala 6 s),
/// con el tiempo en grande al centro y, por tiempo, un anillo que se vacía. Al terminar, el anillo se vuelve menta (en 0.3
/// s, sin escala).
///
/// Sin resplandor que crece y se encoge ("nada brilla", nada que pulse). La respiración la marca el grosor del anillo (de 10
/// a 12) y la palabra "inhala / exhala", y se redibuja 15 veces por segundo en lugar de 60 a 120 (menos calor y batería).
/// Con Reducir movimiento el anillo no respira.
struct RestBreath: View {
    let value: String
    let caption: String
    /// Lo que queda del descanso, de 1 a 0. Nil: manual (el anillo queda entero, solo la pista).
    let remaining: Double?
    let done: Bool
    let color: Color
    var benchMode = false
    /// Más chico aún: entre dos ejercicios con «Hacer ahora» en una columna.
    var tight = false

    /// Lo que dura el descanso entero, para correr el anillo entre un segundo y otro del modelo. Nil: sin límite.
    var total: Double? = nil
    /// Corre (no está en pausa ni terminado): solo entonces el anillo avanza entre segundos.
    var running = true
    var captionAccessibility: String? = nil

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var clockScheme
    /// Cuándo llegó el último `remaining` del modelo.
    @State private var receivedAt = Date()

    static let size: CGFloat = 184
    static let tightSize: CGFloat = 144
    static let benchSize: CGFloat = 240
    private var diameter: CGFloat { benchMode ? Self.benchSize : tight ? Self.tightSize : Self.size }
    static let ring: CGFloat = 10
    /// Lo que engrosa el anillo al inhalar (de 10 a 12).
    static let breathWidth: CGFloat = 2
    static let inhale: Double = 4
    static let exhale: Double = 6
    /// Cuadros por segundo de la respiración.
    static let framesPerSecond: Double = 15

    var body: some View {
        let tint = done ? CenitColor.Progress.week.color : color
        TimelineView(.periodic(from: .now, by: 1 / Self.framesPerSecond)) { context in
            let instant = context.date.timeIntervalSinceReferenceDate
            let breath = reduceMotion || done || !running ? 0 : Self.breath(at: instant)
            let width = Self.ring + Self.breathWidth * breath
            ZStack {
                Circle().stroke(CenitColor.Chart.track.color, lineWidth: width)
                    .padding(Self.ring / 2 + Self.breathWidth / 2)
                if let remaining {
                    // El anillo se calcula en cada cuadro con la hora del TimelineView, sin una animación implícita de 1 s.
                    // Esa animación vivía dentro de un TimelineView que redibuja 15 veces por segundo y la cortaban las
                    // transacciones del desplazamiento (`scrollTo` con animación): el arco se quedaba en el valor viejo.
                    Circle().trim(from: 0, to: done ? 1 : Self.ringFraction(remaining: remaining, total: total,
                                                                            running: running && !done,
                                                                            since: context.date.timeIntervalSince(receivedAt)))
                        .stroke(tint, style: StrokeStyle(lineWidth: width, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                        .padding(Self.ring / 2 + Self.breathWidth / 2)
                        .transaction { $0.animation = nil }
                }
                clockFace(inhaling: Self.isInhaling(at: instant), tint: tint)
                .padding(.horizontal, Self.ring * 2)
            }
            .frame(width: diameter, height: diameter)
        }
        .onChange(of: remaining, initial: true) { receivedAt = Date() }
        // De naranja a menta en 0.3 s, sin escala.
        .animation(CenitMotion.animation(CenitMotion.tick, reduceMotion: reduceMotion), value: done)
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: done ? "\(value), \(String(localized: "listo para la serie"))"
                                 : remaining != nil ? String(localized: "\(value) quedan, \(captionAccessibility ?? caption)")
                                 : "\(value), \(caption)"))
        .accessibilityAddTraits(.isStaticText)
    }

    /// Las dos bandas tienen la misma altura. El centro del tiempo coincide con el del aro
    /// incluso si se oculta la respiración o la duración ocupa dos líneas.
    private func clockFace(inhaling: Bool, tint: Color) -> some View {
        let cue = Text(inhaling ? String(localized: "inhala") : String(localized: "exhala"))
            .cenitFont(.supporting, weight: .semibold)
            .foregroundStyle(clockScheme == .dark ? tint : CenitColor.label)
            .opacity(done || reduceMotion || !running ? 0 : 1)
            .lineLimit(1)
        let detail = Text(done ? String(localized: "listo para la serie") : caption)
            .cenitText(.meta, numeric: true)
            .multilineTextAlignment(.center)
            .lineLimit(2)
            .minimumScaleFactor(CenitShrink.standard)
            .padding(.horizontal, tight ? CenitSpacing.inline : CenitSpacing.cardPadding)
        return VStack(spacing: tight ? CenitSpacing.line : CenitSpacing.inline) {
            ZStack(alignment: .bottom) { detail.hidden(); cue }
            Text(verbatim: value)
                .cenitFont(benchMode ? .benchNumber : .stageNumber, numeric: true)
                .foregroundStyle(CenitColor.label)
                .lineLimit(1)
                .minimumScaleFactor(CenitShrink.number)
                .contentTransition(.identity)
                .transaction { $0.animation = nil }
            ZStack(alignment: .top) { cue.hidden(); detail }
        }
        .dynamicTypeSize(...(tight ? DynamicTypeSize.large : .xxLarge))
    }

    /// Lo que se ve del anillo `since` segundos después del último valor del modelo. Corre parejo hacia el siguiente segundo
    /// y nunca se adelanta más de uno (si el modelo deja de avanzar, se detiene ahí, no se vacía solo).
    static func ringFraction(remaining: Double, total: Double?, running: Bool, since: TimeInterval) -> Double {
        guard running, let total, total > 0 else { return min(1, max(0, remaining)) }
        let step = min(1, max(0, since)) / total
        return min(1, max(0, remaining - step))
    }

    /// De 0 (exhalado) a 1 (inhalado): sube en 4 s y baja en 6 s, con curva suave.
    static func isInhaling(at time: TimeInterval) -> Bool {
        time.truncatingRemainder(dividingBy: inhale + exhale) < inhale
    }

    static func breath(at time: TimeInterval) -> Double {
        let cycle = inhale + exhale
        let t = time.truncatingRemainder(dividingBy: cycle)
        let k = t < inhale ? t / inhale : 1 - (t - inhale) / exhale
        return 0.5 - 0.5 * cos(k * .pi)
    }
}

// MARK: - La serie que sigue, ajustable en el descanso

/// «Sigue · 45 × 10» bajo el reloj; «Cambiar» abre peso y reps a un paso, sin perder el descanso.
struct NextSetRow: View {
    let model: SessionModel
    let motion: Animation?
    /// `-cenitCambiar YES` (capturas): las pastillas de «Cambiar» ya abiertas.
    @State private var open = LaunchFlags.bool("cenitCambiar")

    private func nextLoad(_ line: String) -> Text {
        let prefix = Text("Sigue").foregroundStyle(CenitColor.secondaryLabel)
        let value = Text(verbatim: " \(line)").foregroundStyle(CenitColor.label).fontWeight(.semibold)
        return Text("\(prefix) \(value)")
    }

    var body: some View {
        if let ref = model.current, let spec = model.session.spec(ref), !spec.kind.isTimed,
           let ex = model.session.exercise(ref.slot) {
            let info = model.info(for: ex)
            let pair = info?.isPair == true && PairedDumbbells.shows(in: spec.kind, key: ex.exerciseID)
            let load = SessionText.upcomingLoad(weight: model.draftWeight, reps: model.draftReps, pair: pair,
                                                bodyweight: info?.isBodyweight ?? false, missing: model.weightMissing)
            VStack(alignment: .leading, spacing: CenitSpacing.item) {
                CenitAdaptiveRow(spacing: CenitSpacing.item) {
                    // Lo que viene se lee primero; «Sigue», en gris.
                    let line = SessionText.keepingUnits(load)
                    ViewThatFits(in: .horizontal) {
                        nextLoad(line).fixedSize()
                        nextLoad(line.replacingOccurrences(of: " · ", with: "\n"))
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .cenitFont(.supporting, numeric: true)
                    .contentTransition(.numericText())
                    .frame(maxWidth: .infinity, alignment: .leading)
                    Button { withAnimation(motion) { open.toggle() } } label: {
                        Text(open ? "Listo" : "Cambiar")
                    }
                    .buttonStyle(.cenitCapsule(.secondary, size: .filter))
                    .fixedSize()
                }
                if !open { NextWeightRow(model: model, motion: motion) }
                if open {
                    // Nunca se parten.
                    Group {
                        if model.currentFixedForm != nil {
                            weightNudges
                        } else {
                            ViewThatFits(in: .horizontal) {
                                HStack(spacing: CenitSpacing.group) { weightNudges; repNudges }
                                VStack(spacing: CenitSpacing.item) { weightNudges; repNudges }
                            }
                        }
                    }
                    .transition(.opacity)
                }
            }
            .padding(.top, CenitSpacing.group)
            .overlay(alignment: .top) { CenitSeparator() }
        }
    }

    /// El paso del peso de este ejercicio (2.5 kg si no se sabe).
    private var step: Double { model.weightControlKind.step }

    private var weightNudges: some View {
        HStack(spacing: CenitSpacing.item) {
            CapsuleButton(verbatim: MassText.string(-step, sign: true), role: .outline, size: .compact, fullWidth: true) {
                withAnimation(motion) { model.nudgeWeightControl(by: -step) }
            }
            CapsuleButton(verbatim: MassText.string(step, sign: true), role: .outline, size: .compact, fullWidth: true) {
                withAnimation(motion) { model.nudgeWeightControl(by: step) }
            }
        }
    }

    private var repNudges: some View {
        HStack(spacing: CenitSpacing.item) {
            CapsuleButton(verbatim: String(localized: "−1 rep"), role: .outline, size: .compact, fullWidth: true) {
                withAnimation(motion) { model.stepReps(by: -1) }
            }
            CapsuleButton(verbatim: String(localized: "+1 rep"), role: .outline, size: .compact, fullWidth: true) {
                withAnimation(motion) { model.stepReps(by: 1) }
            }
        }
    }
}

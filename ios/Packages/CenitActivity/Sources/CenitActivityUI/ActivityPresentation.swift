import CenitActivity
import CenitDesign
import SwiftUI

/// Convierte los atributos y el estado (datos) en lo que dibuja la placa (textos localizados).
///
/// Todo texto sale del catálogo de este módulo (`Resources/Localizable.xcstrings`, es base y en);
/// los números con `FormatStyle` y los tiempos con `Text(timerInterval:)`, que corren solos.
public struct ActivityPresentation {
    public typealias State = CenitActivityAttributes.ContentState

    public var attributes: CenitActivityAttributes
    public var state: State
    /// `true` dibuja los tiempos congelados en `frozenAt` (snapshots): la Live Activity real los deja correr.
    public var frozenAt: Date?

    public init(attributes: CenitActivityAttributes, state: State, frozenAt: Date? = nil) {
        self.attributes = attributes
        self.state = state
        self.frozenAt = frozenAt
    }

    // MARK: Qué se muestra

    /// El descanso por pulso, solo si hay lectura del reloj. Sin señal se muestra como descanso por tiempo.
    var pulse: (rest: State.Rest, heartRate: Int, goal: Int)? {
        guard state.phase == .resting, let rest = state.rest, rest.kind == .heartRate,
              let heartRate = rest.heartRate, let goal = rest.heartRateGoal else { return nil }
        return (rest, heartRate, goal)
    }

    /// El descanso por tiempo (o por pulso sin señal).
    var timedRest: State.Rest? {
        guard state.phase == .resting, let rest = state.rest, pulse == nil else { return nil }
        return rest
    }

    /// Kilos o libras (del estado, que sigue a los ajustes). Los pesos del estado vienen en kilos.
    var unit: UnitMass { state.shownUnit(attributes).unit }

    /// El color del tipo sobre la placa: siempre su valor oscuro.
    var accent: Color { attributes.trainingType.plateColor }

    /// BA: el avance de toda la sesión por número de series, para el circulito de la isla.
    var sessionProgress: Double {
        state.setsTotal > 0 ? min(max(Double(state.setsDone) / Double(state.setsTotal), 0), 1) : 0
    }

    /// En serie, el circulito avanza por las series del ejercicio de ahora (no de toda la sesión).
    var exerciseProgress: Double {
        state.setCount > 0 ? min(max(Double(state.exerciseSetsDone) / Double(state.setCount), 0), 1) : 0
    }

    enum CompactRest: Equatable {
        case timer(ClosedRange<Date>)
        case pulse(Double)
        case ready
    }

    var compactRest: CompactRest? {
        if state.restEnded == true, state.phase == .working { return .ready }
        if let pulse {
            let now = frozenAt ?? state.clockPausedAt ?? .now
            let start = pulse.rest.startedAt
            if let minimum = pulse.rest.minimumSeconds, minimum > 0 {
                let end = start.addingTimeInterval(Double(minimum))
                let reached = pulse.rest.minimumReached ?? (now >= end)
                if !reached { return .timer(start...end) }
            }
            let peak = pulse.rest.heartRatePeak ?? pulse.rest.heartRateSamples.first ?? pulse.heartRate
            let span = max(1, peak - pulse.goal)
            let fraction = Double(peak - pulse.heartRate) / Double(span)
            return .pulse(pulse.heartRate <= pulse.goal ? 1 : min(max(fraction, 0), 1))
        }
        if let interval = timedRest?.interval { return .timer(interval) }
        return nil
    }

    /// En la isla estrecha, el aro del pulso indica cuánto queda hasta el máximo de descanso.
    var compactPulseLimit: ClosedRange<Date>? {
        guard let pulse, let end = pulse.rest.endsAt else { return nil }
        let minimum = max(0, pulse.rest.minimumSeconds ?? 0)
        let start = pulse.rest.startedAt.addingTimeInterval(Double(minimum))
        guard end > start else { return nil }
        return start...end
    }

    var compactTimerIsLive: Bool { frozenAt == nil && state.clockPausedAt == nil }

    var compactTemplate: String? {
        if case .timer(let interval) = compactRest, compactTimerIsLive {
            return Self.clockTemplate(interval.upperBound.timeIntervalSince(interval.lowerBound))
        }
        return compactRest == nil && timedRest != nil ? bigTemplate : nil
    }

    private func compactClock(_ interval: ClosedRange<Date>) -> Text {
        if let at = frozenAt ?? state.clockPausedAt {
            return Self.durationText(interval.upperBound.timeIntervalSince(at).rounded(.up))
        }
        return Text(timerInterval: interval, countsDown: true, showsHours: false)
    }

    /// Avance de la serie para el anillo de la isla compacta y mínima (0 a 1).
    var setProgress: Double {
        state.setCount > 0 ? min(max(Double(state.exerciseSetsDone) / Double(state.setCount), 0), 1) : 0
    }

    // MARK: Números

    /// Un peso (en kilos) como número en la unidad que se muestra: "34" o "75".
    func number(_ kilograms: Double) -> String {
        CenitFormat.weight(kilograms, unit: unit)
    }

    /// "2 kg" o "5 lb".
    func mass(_ kilograms: Double) -> String {
        CenitFormat.mass(kilograms, unit: unit)
    }

    /// "32 × 10". En peso corporal: "Tu peso × 8", "+10 × 6" (lastre) o "−25 × 8" (ayuda), nunca "0 × 8".
    func load(_ load: State.Load) -> Text {
        Text("\(weightText(load.weight)) × \(load.reps)", bundle: .module)
    }

    /// El peso como se lee: el número, o en peso corporal "Tu peso", "+10" o "−25".
    func weightText(_ kilograms: Double) -> String {
        guard state.isBodyweight == true else { return number(kilograms) }
        if kilograms == 0 { return String(localized: "Tu peso", bundle: .module) }
        return (kilograms > 0 ? "+" : "−") + number(abs(kilograms))
    }

    /// Peso corporal sin lastre ni ayuda: el número grande dice «Tu peso» y no lleva unidad.
    private var isOwnWeight: Bool { state.isBodyweight == true && state.load.weight == 0 }

    // MARK: Relojes

    /// Tiempo de la sesión, que corre solo desde que empezó.
    var sessionClock: Text {
        // Congelado (snapshots) o en pausa: un número quieto, sin las pausas.
        if let at = frozenAt ?? state.clockPausedAt {
            return Text(Duration.seconds(state.sessionElapsed(attributes, at: at).rounded(.down))
                .formatted(.time(pattern: .minuteSecond)))
        }
        return Text(timerInterval: state.sessionClockStart(attributes)...Date.distantFuture, countsDown: false)
    }

    /// Cuenta regresiva del descanso, o hacia arriba si es manual.
    func restClock(_ rest: State.Rest) -> Text {
        if let frozenAt {
            let seconds = rest.endsAt.map { $0.timeIntervalSince(frozenAt) } ?? frozenAt.timeIntervalSince(rest.startedAt)
            return Text(Duration.seconds(max(seconds, 0).rounded()).formatted(.time(pattern: .minuteSecond)))
        }
        if let interval = rest.interval {
            // Sin horas, el temporizador no pide el ancho de «0:00:00» y en la isla compacta no se corta en «0:…».
            return Text(timerInterval: interval, countsDown: true, showsHours: false)
        }
        return Text(timerInterval: rest.startedAt...Date.distantFuture, countsDown: false, showsHours: false)
    }

    /// Lo que dura el descanso entero ("2:00"), si tiene fin.
    func restTotal(_ rest: State.Rest) -> Duration? {
        rest.interval.map { .seconds($0.upperBound.timeIntervalSince($0.lowerBound).rounded()) }
    }

    /// Plantilla de ancho de un reloj que corre solo: los dígitos en 0 (son de ancho fijo).
    /// Ver `TimerSafeText` en CenitDesign.
    static func clockTemplate(_ seconds: TimeInterval) -> String {
        let pattern: Duration.TimeFormatStyle.Pattern = seconds >= 3600 ? .hourMinuteSecond : .minuteSecond
        let text = Duration.seconds(max(seconds, 0)).formatted(.time(pattern: pattern))
        return String(text.map { $0.isNumber ? "0" : $0 })
    }

    /// Plantilla del reloj de la sesión. Con una hora de margen: sigue corriendo.
    var sessionClockTemplate: String? {
        guard frozenAt == nil, state.clockPausedAt == nil else { return nil }
        let elapsed = state.sessionElapsed(attributes, at: .now)
        return Self.clockTemplate(elapsed >= 50 * 60 ? 3600 : 600)
    }

    /// Plantilla del número grande, si es un temporizador.
    var bigTemplate: String? {
        guard frozenAt == nil, pulse == nil, let rest = timedRest else { return nil }
        // Al menos "00:00" (con "0:00" el reloj del descanso salía cortado, «0:…», en la pantalla bloqueada; el temporizador
        // del sistema pide más ancho que el texto quieto, y con +30 s puede pasar de 9:59).
        let span = rest.endsAt.map { $0.timeIntervalSince(rest.startedAt) } ?? 600
        return Self.clockTemplate(max(span, 600))
    }

    // MARK: Textos de la placa

    /// Lo que viene después del descanso: "sigue la serie 3", "sigue Elevaciones laterales" o "es lo último".
    private var nextLine: Text {
        switch state.next {
        case let .set(number, _, _): Text("sigue la serie \(number)", bundle: .module)
        case let .exercise(name, _, _): Text("sigue \(name)", bundle: .module)
        case .finish: Text("es lo último", bundle: .module)
        }
    }

    /// "Serie 2 de 3".
    private var setLabel: Text { Text("Serie \(state.set) de \(state.setCount)", bundle: .module) }

    private var activityStatusLine: Text? {
        if state.clockPausedAt != nil { return Text("En pausa", bundle: .module) }
        if timedRest?.usesPulseFallback == true { return Text("Por tiempo · sin pulso", bundle: .module) }
        if state.restEnded == true, state.phase == .working { return Text("Descanso listo", bundle: .module) }
        return nil
    }

    /// La línea bajo el nombre: "Serie 2 de 3 · antes 32 × 10 · sube 2 kg" en serie; "Descanso · sigue la serie 3" (o
    /// "Descanso por pulso · meta 112") en descanso.
    var line: Text {
        if let activityStatusLine { return activityStatusLine }
        if let pulse { return Text("Meta \(pulse.goal) lpm", bundle: .module) }
        if state.phase == .resting { return Text("Descanso · \(nextLine)", bundle: .module) }
        guard let last = state.lastTime else { return Text("\(setLabel) · primera vez", bundle: .module) }
        if let delta { return Text("\(setLabel) · antes \(load(last)) · \(delta)", bundle: .module) }
        return Text("\(setLabel) · antes \(load(last))", bundle: .module)
    }

    /// La línea en la isla, sin "Serie 2 de 3" ni "Descanso", que ya van junto a la cámara.
    var islandLine: Text {
        if let activityStatusLine { return activityStatusLine }
        if let pulse { return Text("meta \(pulse.goal) lpm", bundle: .module) }
        if state.phase == .resting { return nextLine }
        guard let last = state.lastTime else { return Text("primera vez", bundle: .module) }
        if let delta { return Text("antes \(load(last)) · \(delta)", bundle: .module) }
        return Text("antes \(load(last))", bundle: .module)
    }

    /// Isla, a la izquierda de la cámara: "Serie 2 de 3" o "Descanso".
    var phaseLabel: Text {
        state.phase == .working ? setLabel : Text("Descanso", bundle: .module)
    }

    var big: Text {
        if let pulse { return Text(pulse.heartRate.formatted(.number)) }
        if let rest = timedRest { return restClock(rest) }
        // Sin peso todavía: una raya, como la placa de la app, en lugar de un 0.
        if state.opensWeightKeypad { return Text(verbatim: "–") }
        return Text(weightText(state.load.weight))
    }

    /// "kg" o "lpm"; junto al tiempo del descanso, nada (la línea ya dice "Descanso").
    var bigUnit: Text? {
        if pulse != nil { return Text("lpm", bundle: .module) }
        if timedRest != nil || isOwnWeight { return nil }
        return Text(verbatim: unit.symbol)
    }

    /// "× 10", solo en serie.
    var reps: Text? {
        state.phase == .working ? Text("× \(state.load.reps)", bundle: .module) : nil
    }

    /// Lo que lee VoiceOver del número.
    var bigAccessibility: Text {
        if let pulse {
            return Text("Pulso \(pulse.heartRate) lpm, meta \(pulse.goal)", bundle: .module)
        }
        if let rest = timedRest {
            guard let total = restTotal(rest) else { return Text("Descanso: \(restClock(rest))", bundle: .module) }
            return Text("Descanso: quedan \(restClock(rest)) de \(CenitFormat.minutesSeconds(total))", bundle: .module)
        }
        return loadAccessibility
    }

    /// "34 kilos, 10 repeticiones".
    private var loadAccessibility: Text {
        if state.opensWeightKeypad { return Text("Sin peso todavía, \(state.load.reps) repeticiones", bundle: .module) }
        if isOwnWeight { return Text("Tu peso, \(state.load.reps) repeticiones", bundle: .module) }
        let weight = number(state.load.weight)
        return unit == .pounds
            ? Text("\(weight) libras, \(state.load.reps) repeticiones", bundle: .module)
            : Text("\(weight) kilos, \(state.load.reps) repeticiones", bundle: .module)
    }

    /// "sube 2 kg" o "sube 1 rep", en el color del tipo.
    private var delta: Text? {
        let text: Text? = switch state.delta {
        case .weight(let kg): Text("sube \(mass(kg))", bundle: .module)
        case .reps(let reps): Text("sube \(reps) reps", bundle: .module)
        case nil: nil
        }
        return text?.fontWeight(.semibold).foregroundStyle(accent)
    }

    /// La barra: el descanso por tiempo (que corre solo), la bajada del pulso del pico a la meta, o las series hechas.
    var progress: ActivityPlateContent.Progress {
        if let pulse {
            var samples = pulse.rest.heartRateSamples
            if samples.last != pulse.heartRate { samples.append(pulse.heartRate) }
            let elapsed: Text
            if let at = frozenAt ?? state.clockPausedAt {
                elapsed = Self.durationText(at.timeIntervalSince(pulse.rest.startedAt))
            } else {
                elapsed = Text(timerInterval: pulse.rest.startedAt...Date.distantFuture, countsDown: false, showsHours: false)
            }
            let minimum = pulse.rest.minimumSeconds.map { Self.durationText(Double($0)) }
            let now = frozenAt ?? state.clockPausedAt ?? .now
            let waitsForPulse = pulse.rest.minimumSeconds.map { minimum in
                let reached = pulse.rest.minimumReached ?? (now.timeIntervalSince(pulse.rest.startedAt) >= Double(minimum))
                return reached && pulse.heartRate > pulse.goal
            } ?? false
            let clockLabel: Text
            if waitsForPulse {
                clockLabel = Text("Esperando pulso", bundle: .module)
            } else if let minimum {
                clockLabel = Text("Van \(elapsed) · mínimo \(minimum)", bundle: .module)
            } else {
                clockLabel = Text("Van \(elapsed)", bundle: .module)
            }
            let peak = pulse.rest.heartRatePeak ?? samples.first ?? pulse.heartRate
            return .pulse(samples: samples, goal: pulse.goal, peak: peak, elapsed: elapsed,
                          minimum: minimum, clockLabel: clockLabel, waitsForPulse: waitsForPulse)
        }
        if let rest = timedRest {
            guard let interval = rest.interval else { return .fraction(0) }
            if let at = state.clockPausedAt ?? frozenAt {
                return .fraction(at.timeIntervalSince(interval.lowerBound)
                                 / interval.upperBound.timeIntervalSince(interval.lowerBound))
            }
            return .timer(interval)
        }
        return .fraction(state.setsTotal > 0 ? Double(state.setsDone) / Double(state.setsTotal) : 0)
    }

    private static func durationText(_ seconds: TimeInterval) -> Text {
        Text(Duration.seconds(max(0, seconds).rounded(.down)).formatted(.time(pattern: .minuteSecond)))
    }

    /// La figura del ejercicio, del juego chico de la extensión (encuadre cerrado). Nil: el pictograma de respaldo.
    var artwork: ExerciseArtwork? { ExerciseArtwork.activityFigure(for: state.exerciseKey) }

    // MARK: Botones

    /// Los botones, en su orden: en descanso "−30 s" · "Saltar descanso" · "+30 s"; en serie "Saltar serie" · "Hecha".
    var actions: [CenitActivityAction] {
        state.phase == .working ? [.skipSet, .completeSet] : [.shortenRest, .skipRest, .extendRest]
    }

    /// El botón principal, blanco, es el del ejercicio de ahora: en serie «Hecha · 34 × 10» (o «Elige el peso»); en descanso
    /// «Saltar descanso», que lleva a la serie que sigue.
    var primaryAction: CenitActivityAction { state.phase == .working ? .completeSet : .skipRest }

    /// En la isla expandida (más angosta y con menos alto que la pantalla bloqueada) va solo el principal, a lo ancho:
    /// con dos o tres botones el de en medio se cortaba y el del ejercicio no se veía.
    var islandActions: [CenitActivityAction] { [primaryAction] }

    /// Lo que dice cada botón (nunca solo "Saltar").
    func label(_ action: CenitActivityAction) -> Text {
        switch action {
        case .completeSet:
            if state.opensWeightKeypad { return Text("Elige el peso", bundle: .module) }
            guard state.load.weight > 0 || state.isBodyweight == true else { return Text("Hecha", bundle: .module) }
            return Text("Hecha · \(load(state.load))", bundle: .module)
        case .skipSet: return Text("Saltar serie", bundle: .module)
        case .skipRest: return Text("Saltar descanso", bundle: .module)
        case .extendRest: return Text("+30 s", bundle: .module)
        case .shortenRest: return Text("−30 s", bundle: .module)
        }
    }

    /// VoiceOver del botón "Elige el peso": dice que abre Cénit.
    var chooseWeightAccessibility: Text {
        Text("Abrir Curlift para elegir el peso de la serie \(state.set)", bundle: .module)
    }

    /// VoiceOver: la acción completa ("Marcar la serie 2 hecha: 34 kilos por 10", "Saltar descanso").
    func accessibility(_ action: CenitActivityAction) -> Text {
        let weight = number(state.load.weight)
        switch action {
        case .completeSet:
            if isOwnWeight {
                return Text("Marcar la serie \(state.set) hecha: tu peso por \(state.load.reps)", bundle: .module)
            }
            return unit == .pounds
                ? Text("Marcar la serie \(state.set) hecha: \(weight) libras por \(state.load.reps)", bundle: .module)
                : Text("Marcar la serie \(state.set) hecha: \(weight) kilos por \(state.load.reps)", bundle: .module)
        case .skipSet: return Text("Saltar la serie \(state.set)", bundle: .module)
        case .skipRest: return Text("Saltar descanso", bundle: .module)
        case .extendRest: return Text("Agregar 30 segundos al descanso", bundle: .module)
        case .shortenRest: return Text("Quitar 30 segundos al descanso", bundle: .module)
        }
    }

    // MARK: Isla compacta y mínima

    /// En la isla compacta, la serie que toca. La carga queda en las vistas con espacio para leerla.
    var compactBig: Text {
        switch compactRest {
        case .timer(let interval): return compactClock(interval)
        case .pulse: return big
        case .ready: return Text(verbatim: "")
        case nil: return timedRest != nil ? big : Text(state.set.formatted())
        }
    }

    /// Glifo de la isla compacta.
    var compactGlyph: ActivityCompactTrailing.Glyph {
        compactRest == .ready ? .ready : .none
    }

    /// Lo que lee VoiceOver en la isla compacta y mínima.
    var compactAccessibility: Text {
        if compactRest == .ready {
            return Text("Se acabó el descanso", bundle: .module)
        }
        if let pulse {
            if case .timer(let interval) = compactRest {
                return Text("Quedan \(compactClock(interval)) del descanso mínimo", bundle: .module)
            }
            return Text("\(state.exercise), descanso por pulso: \(pulse.heartRate) lpm, meta \(pulse.goal)", bundle: .module)
        }
        if let rest = timedRest {
            if rest.usesPulseFallback == true {
                return Text("Por tiempo · sin pulso", bundle: .module) + Text(verbatim: ". ") + restClock(rest)
            }
            return Text("\(state.exercise), descanso: quedan \(restClock(rest))", bundle: .module)
        }
        return Text("\(state.exercise), serie \(state.set) de \(state.setCount): \(load(state.load))", bundle: .module)
    }

    // MARK: Placa

    public var plate: ActivityPlateContent {
        ActivityPlateContent(
            artwork: artwork,
            exercise: state.exercise,
            line: line,
            islandLine: islandLine,
            islandShortLine: activityStatusLine == nil && state.phase == .working ? delta : nil,
            big: big,
            bigTemplate: bigTemplate,
            unit: bigUnit,
            reps: reps,
            bigIsAccent: state.phase == .resting,
            bigAccessibility: bigAccessibility,
            progress: progress,
            phaseLabel: phaseLabel,
            sessionClock: sessionClock,
            sessionClockTemplate: sessionClockTemplate
        )
    }

    /// El catálogo de textos de este módulo (para las pruebas).
    static var catalog: Bundle { .module }
}

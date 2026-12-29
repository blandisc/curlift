import SwiftUI
import CenitCore
import CenitDesign

// El descanso vivo de Ajustes («Señálalo»): lo que dice de cada manera de descansar y su ejemplo acelerado. Los tiempos
// salen de `RestDurations`; el pulso (160 → 112) es un ejemplo.

/// De qué serie es el descanso que se ve.
enum RestSample: Hashable, CaseIterable {
    case warmup, work, heavy, long

    /// Las tres que se eligen debajo del dibujo: la pesada y la larga descansan lo mismo.
    static let choices: [RestSample] = [.warmup, .work, .heavy]

    static func of(_ spec: SetSpec) -> RestSample {
        switch RestCategory.of(kind: spec.kind, reps: spec.kind.isTimed ? nil : spec.reps, rpe: spec.targetRPE) {
        case .warmup: .warmup
        case .heavy: .heavy
        case .work: !spec.kind.isTimed && (spec.reps ?? 0) >= RestDurations.longSetReps ? .long : .work
        }
    }

    var seconds: Int {
        let times = RestDurations.standard
        return switch self {
        case .warmup: times.automaticSeconds(.warmup)
        case .work: times.automaticSeconds(.work)
        case .heavy: times.automaticSeconds(.heavy)
        case .long: times.automaticSeconds(.work, reps: RestDurations.longSetReps)
        }
    }

    /// Lo que dice el dibujo.
    var name: String {
        switch self {
        case .warmup: String(localized: "Calentamiento")
        case .work: String(localized: "Normal")
        case .heavy: String(localized: "Pesada", comment: "Ajustes, descanso: una serie pesada")
        case .long: String(localized: "Larga", comment: "Ajustes, descanso: una serie de 10 reps o más")
        }
    }

    /// Lo que dice su opción.
    var choiceName: String { self == .heavy ? String(localized: "Pesada o larga", comment: "Ajustes, descanso: 3:00") : name }

    func matches(_ choice: RestSample) -> Bool { self == choice || (self == .long && choice == .heavy) }
}

/// Las cuatro maneras de descansar.
enum RestMode: Hashable, CaseIterable {
    case automatic, fixed, pulse, manual

    init(_ setting: RestSetting) {
        switch setting {
        case .automatic: self = .automatic
        case .fixed: self = .fixed
        case .manual: self = .manual
        case .heartRateBelow, .heartRateRecovery, .heartRateZone: self = .pulse
        }
    }

    var figure: RestDial.Figure {
        switch self {
        case .automatic, .fixed: .ring
        case .pulse: .curve
        case .manual: .open
        }
    }
}

/// Lo que se lee en el dibujo en un momento.
struct RestReading: Hashable {
    var progress: Double
    var number: String
    var caption: String

    /// El aro entero de cada manera: 3:00 en automático, 10:00 en fijo y un minuto en manual. La curva abarca 2:30.
    static let ringSeconds = Double(RestDurations.standard.automaticSeconds(.heavy))
    static let fixedSeconds = Double(RestSetting.fixedRange.upperBound)
    static let curveSeconds = 150.0
    static let openSeconds = 60.0
    /// Donde descansa el dibujo de Manual.
    static let openRest = 90
    static let minimum = RestDurations.standard.minimumSeconds(.work)
    /// 112: 30 % menos que el pico del ejemplo.
    static let exampleGoal = goal(of: .defaultRecovery)

    /// El pulso al que se da por listo en el ejemplo, dentro de lo que cabe en la curva.
    static func goal(of setting: RestSetting) -> Int {
        switch setting {
        case .heartRateBelow(let bpm): min(max(bpm, 105), 150)
        case .heartRateRecovery(let drop): Int((RestDialGeometry.peak * (1 - drop)).rounded())
        default: Int((RestDialGeometry.peak * 0.7).rounded())
        }
    }

    /// Lo que dura el descanso que se ve.
    static func total(_ setting: RestSetting, sample: RestSample) -> Int {
        switch RestMode(setting) {
        case .automatic: sample.seconds
        case .fixed: if case .fixed(let seconds) = setting { seconds } else { sample.seconds }
        case .pulse: minimum
        case .manual: openRest
        }
    }

    /// La foto quieta: ya dice todo sin moverse.
    static func still(_ setting: RestSetting, sample: RestSample) -> RestReading {
        let total = total(setting, sample: sample)
        switch setting {
        case .automatic, .fixed:
            return at(0, of: total, setting: setting, sample: sample)
        case .manual:
            return RestReading(progress: 0.5, number: SettingsText.clock(total), caption: noLimit)
        case .heartRateRecovery(let drop):
            let percent = (-drop).formatted(.percent.precision(.fractionLength(0)).locale(AppLanguage.locale))
            return RestReading(progress: Double(total) / curveSeconds, number: percent.replacing("-", with: "−"),
                               caption: String(localized: "desde tu pico", comment: "Ajustes, descanso por pulso: −30 % desde tu pico"))
        case .heartRateBelow(let bpm):
            return RestReading(progress: Double(total) / curveSeconds, number: bpm.formatted(), caption: String(localized: "lpm"))
        case .heartRateZone(let zone):
            return RestReading(progress: Double(total) / curveSeconds, number: zone.formatted(),
                               caption: String(localized: "zona", comment: "Ajustes, descanso por pulso: 1 zona"))
        }
    }

    /// A los `elapsed` segundos de un descanso de `total`.
    static func at(_ elapsed: Double, of total: Int, setting: RestSetting, sample: RestSample) -> RestReading {
        let left = max(Double(total) - elapsed, 0)
        switch RestMode(setting) {
        case .automatic:
            return RestReading(progress: left / ringSeconds, number: SettingsText.clock(Int(left.rounded(.up))), caption: sample.name)
        case .fixed:
            return RestReading(progress: left / fixedSeconds, number: SettingsText.clock(Int(left.rounded(.up))), caption: everySet)
        case .pulse:
            let bpm = Int(RestDialGeometry.pulse(at: elapsed).rounded())
            return RestReading(progress: elapsed / curveSeconds, number: bpm.formatted(),
                               caption: String(localized: "lpm") + " · " + SettingsText.clock(Int(elapsed)))
        case .manual:
            return RestReading(progress: (elapsed / openSeconds).truncatingRemainder(dividingBy: 1),
                               number: SettingsText.clock(Int(elapsed)), caption: noLimit)
        }
    }

    /// Terminó: el aro se cierra en verde; la curva se queda en su mínimo.
    static func ready(_ setting: RestSetting, sample: RestSample) -> RestReading {
        let pulse = RestMode(setting) == .pulse
        return RestReading(progress: pulse ? Double(minimum) / curveSeconds : 1, number: String(localized: LocalizedStringResource("Listo (descanso)", defaultValue: "Listo", comment: "Ajustes: terminó el descanso del ejemplo")),
                           caption: pulse ? String(localized: "ya puedes seguir", comment: "Ajustes: terminó el descanso por pulso")
                               : still(setting, sample: sample).caption)
    }

    private static var everySet: String { String(localized: "todas igual", comment: "Ajustes, descanso fijo: todas las series igual") }
    private static var noLimit: String { String(localized: "sin límite", comment: "Ajustes, descanso manual") }
}

/// El ejemplo que se mueve. Una sola fuente: el dibujo, las opciones y las condiciones leen de aquí. Lo último que se toca
/// gana: cada cambio cancela lo que iba corriendo y sigue desde donde se ve.
@MainActor
@Observable
final class RestExample {
    private(set) var setting: RestSetting
    /// La serie que se ve; quieto, la próxima tuya.
    private(set) var sample: RestSample
    private(set) var isReady = false
    /// Por dónde va el ejemplo, en segundos de descanso; nil cuando está quieto. Lo mueve el reloj de la pantalla, cuadro a
    /// cuadro, y se detiene con él.
    private(set) var elapsed: Double?
    private(set) var shakes = 0
    @ObservationIgnored private var natural: RestSample
    @ObservationIgnored private var task: Task<Void, Never>?
    @ObservationIgnored private let clock = FrameClock()

    /// 13 ms por segundo de descanso; en fijo, manual y pulso, una vuelta de 1.4 a 4.2 s.
    static let pace = 0.013
    static let pulseTour = 4.2, openTour = 3.6
    static let leadIn = 0.34, readyPause = 0.62, openingPause = 0.56
    static let finishTour = 0.52, finishPulseTour = 0.3, finishPause = 1.7
    /// De dónde arranca «Probar» en la curva: la mitad del mínimo.
    static let finishFrom = 60.0

    init(setting: RestSetting = .defaultRecovery, sample: RestSample = .work) {
        self.setting = setting
        self.sample = sample
        natural = sample
    }

    var mode: RestMode { RestMode(setting) }
    var total: Int { RestReading.total(setting, sample: sample) }

    var reading: RestReading {
        if isReady { return .ready(setting, sample: sample) }
        if let elapsed { return .at(elapsed, of: total, setting: setting, sample: sample) }
        return .still(setting, sample: sample)
    }

    /// Las dos condiciones de «Por pulso», de 0 a 1: cuánto bajó y cuánto del mínimo pasó. Quieto, las dos cumplidas.
    var conditions: (pulse: Double, time: Double) {
        guard !isReady, let elapsed else { return (1, 1) }
        let goal = Double(RestReading.goal(of: setting))
        let dropped = (RestDialGeometry.peak - RestDialGeometry.pulse(at: elapsed)) / (RestDialGeometry.peak - goal)
        return (min(max(dropped, 0), 1), min(elapsed / Double(total), 1))
    }

    /// Lo que ya estaba guardado al abrir, sin moverse.
    func adopt(_ setting: RestSetting, natural: RestSample) {
        guard setting != self.setting || natural != self.natural else { return }
        self.natural = natural
        guard task == nil else { self.setting = setting; return }
        self.setting = setting
        sample = natural
    }

    /// Eligió otra manera (se dibuja la nueva y da una vuelta) u otro tiempo fijo (solo se mueve el aro).
    /// `save` guarda el ajuste dentro de la misma animación: con dos seguidas, la pantalla se acomodaba dos veces por toque.
    func choose(_ setting: RestSetting, reduceMotion: Bool, save: () -> Void = {}) {
        let sameMode = RestMode(setting) == mode
        cancel()
        withAnimation(CenitMotion.animation(sameMode ? CenitMotion.settle : CenitMotion.travel, reduceMotion: reduceMotion)) {
            self.setting = setting
            rest()
            save()
        }
        guard !sameMode, !reduceMotion else { return }
        play(after: Self.openingPause)
    }

    /// Ver una de las tres series de Automático.
    func show(_ sample: RestSample, reduceMotion: Bool) {
        cancel()
        withAnimation(CenitMotion.animation(CenitMotion.settle, reduceMotion: reduceMotion)) {
            rest()
            self.sample = sample
        }
    }

    /// Una vuelta acelerada, y se queda quieto.
    func play(after delay: Double = 0) {
        cancel()
        task = Task { [weak self] in
            guard await Self.wait(delay) else { return }
            await self?.tour()
        }
    }

    /// «Probar»: lo que falta se acaba en medio segundo y ahí llega el aviso.
    func finish(shakes: Bool, reduceMotion: Bool, onEnd: @escaping @MainActor () -> Void) {
        cancel()
        let pulse = mode == .pulse
        withAnimation(CenitMotion.animation(CenitMotion.settle, reduceMotion: reduceMotion)) {
            rest()
            if !reduceMotion { elapsed = pulse ? Self.finishFrom : 0 }
        }
        task = Task { [weak self] in
            if !reduceMotion {
                if pulse { guard await Self.wait(Self.leadIn) else { return } }
                guard let self else { return }
                let tour = pulse ? Self.finishPulseTour : Self.finishTour // la curva ya gastó tiempo en regresar
                start(from: pulse ? Self.finishFrom : 0, duration: tour)
                guard await Self.wait(tour) else { return }
            }
            guard let self else { return }
            end(reduceMotion: reduceMotion)
            if shakes { self.shakes += 1 }
            onEnd()
            guard await Self.wait(Self.finishPause) else { return }
            settle(reduceMotion: reduceMotion)
        }
    }

    /// Se fue de la pantalla: nada sigue corriendo.
    func stop() {
        cancel()
        rest()
    }

    private func tour(reduceMotion: Bool = false) async {
        let stages: [RestSample] = mode == .automatic ? RestSample.choices : [sample]
        for stage in stages {
            withAnimation(CenitMotion.animation(CenitMotion.settle, reduceMotion: reduceMotion)) {
                isReady = false
                sample = stage
                elapsed = 0
            }
            guard await Self.wait(Self.leadIn) else { return }
            let duration = tourDuration
            start(from: 0, duration: duration)
            guard await Self.wait(duration) else { return }
            guard mode != .manual else { break }
            end(reduceMotion: reduceMotion)
            guard await Self.wait(Self.readyPause) else { return }
        }
        settle(reduceMotion: reduceMotion)
    }

    private var tourDuration: Double {
        switch mode {
        case .automatic: Double(total) * Self.pace
        case .fixed: min(1.4 + Double(total) * 0.009, Self.openTour)
        case .pulse: Self.pulseTour
        case .manual: Self.openTour
        }
    }

    private func start(from: Double, duration: Double) {
        let to = Double(total)
        clock.run(for: Self.stretched(duration)) { [weak self] fraction in self?.elapsed = from + (to - from) * fraction }
    }

    private func end(reduceMotion: Bool) {
        withAnimation(CenitMotion.animation(CenitMotion.tick, reduceMotion: reduceMotion)) {
            clock.stop()
            elapsed = nil
            isReady = true
        }
    }

    private func settle(reduceMotion: Bool) {
        withAnimation(CenitMotion.animation(CenitMotion.settle, reduceMotion: reduceMotion)) { rest() }
        task = nil
    }

    private func rest() {
        clock.stop()
        elapsed = nil
        isReady = false
        sample = natural
    }

    private func cancel() {
        task?.cancel()
        task = nil
        clock.stop() // o seguiría escribiendo por dónde va encima de lo que empieza
    }

    private static func wait(_ seconds: Double) async -> Bool {
        guard seconds > 0 else { return !Task.isCancelled }
        try? await Task.sleep(for: .seconds(stretched(seconds)))
        return !Task.isCancelled
    }

    private static func stretched(_ seconds: Double) -> Double {
        #if DEBUG
        seconds * max(CenitMotion.slowdown, 1) // sin `-cenitLento` vale 0
        #else
        seconds
        #endif
    }
}

/// El reloj de la pantalla: avisa en cada cuadro qué parte del tramo va, de 0 a 1.
@MainActor
private final class FrameClock: NSObject {
    private var link: CADisplayLink?
    private var start: CFTimeInterval = 0
    private var duration: Double = 1
    private var update: ((Double) -> Void)?

    func run(for duration: Double, update: @escaping (Double) -> Void) {
        stop()
        start = CACurrentMediaTime()
        self.duration = max(duration, 0.001)
        self.update = update
        let link = CADisplayLink(target: self, selector: #selector(frame))
        link.add(to: .main, forMode: .common) // también mientras se desliza la pantalla
        self.link = link
    }

    func stop() {
        link?.invalidate()
        link = nil
        update = nil
    }

    @objc private func frame(_ link: CADisplayLink) {
        let fraction = min(max((link.targetTimestamp - start) / duration, 0), 1)
        update?(fraction)
        if fraction >= 1 { stop() }
    }
}

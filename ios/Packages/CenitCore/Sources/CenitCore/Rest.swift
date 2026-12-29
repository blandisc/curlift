import Foundation

/// Modo de descanso que elige la persona (y la hoja de descanso de la sesión v10).
public enum RestSetting: Codable, Hashable, Sendable {
    /// Por tipo de serie: 60 s calentamiento, 2:00 trabajo, 3:00 pesadas o de 10 reps o más (3:30 si son las dos cosas).
    case automatic
    /// Siempre el mismo tiempo, en pasos de 15 s (usa `RestSetting.fixed(rounding:)`).
    case fixed(seconds: Int)
    /// Sin temporizador: cuenta hacia arriba y la persona decide.
    case manual
    /// Listo cuando el pulso baja de un número (por ejemplo, 110 lpm).
    case heartRateBelow(bpm: Int)
    /// Listo cuando el pulso baja una fracción desde el pico de la serie (0.30 = −30 %). Recomendado por defecto con reloj.
    case heartRateRecovery(drop: Double)
    /// Listo al volver a una zona de Salud (por ejemplo, la zona 1).
    case heartRateZone(zone: Int)

    public static let fixedStep = 15
    public static let fixedRange = 15...600
    /// −30 % desde el pico.
    public static let defaultRecovery = RestSetting.heartRateRecovery(drop: 0.30)

    /// Tiempo fijo redondeado al paso de 15 s y acotado a 0:15–10:00.
    public static func fixed(rounding seconds: Int) -> RestSetting {
        let steps = (Double(seconds) / Double(fixedStep)).rounded()
        let value = Int(steps) * fixedStep
        return .fixed(seconds: min(fixedRange.upperBound, max(fixedRange.lowerBound, value)))
    }

    /// Usa la frecuencia cardiaca (necesita reloj).
    public var usesHeartRate: Bool {
        switch self {
        case .heartRateBelow, .heartRateRecovery, .heartRateZone: true
        case .automatic, .fixed, .manual: false
        }
    }
}

/// Hasta dónde aplica un cambio de modo hecho en la hoja.
public enum RestScope: String, Codable, CaseIterable, Sendable {
    case thisSet, thisExercise, always
}

/// Preferencias de descanso: la de la serie gana a la del ejercicio, y esa a la general.
public struct RestPreferences: Codable, Hashable, Sendable {
    public var always: RestSetting
    /// Por id de ejercicio del catálogo.
    public var byExercise: [String: RestSetting]
    public var bySet: [SetRef: RestSetting]

    public init(always: RestSetting = .automatic, byExercise: [String: RestSetting] = [:], bySet: [SetRef: RestSetting] = [:]) {
        self.always = always
        self.byExercise = byExercise
        self.bySet = bySet
    }

    public func setting(for set: SetRef, exerciseID: String) -> RestSetting {
        bySet[set] ?? byExercise[exerciseID] ?? always
    }

    public mutating func apply(_ setting: RestSetting, scope: RestScope, set: SetRef, exerciseID: String) {
        switch scope {
        case .thisSet: bySet[set] = setting
        case .thisExercise:
            byExercise[exerciseID] = setting
            bySet[set] = nil
        case .always:
            always = setting
            byExercise = [:]
            bySet = [:]
        }
    }
}

/// Qué tan pesada fue la serie, para el modo automático y para los mínimos.
public enum RestCategory: String, Codable, CaseIterable, Sendable {
    case warmup, work, heavy

    /// Pesada: 5 reps o menos, o RPE 8 o más. El calentamiento nunca es pesado.
    public static func of(kind: SetKind, reps: Int?, rpe: Double?) -> RestCategory {
        if kind == .warmup { return .warmup }
        if let reps, reps > 0, reps <= RestDurations.heavyRepThreshold { return .heavy }
        if let rpe, rpe >= RestDurations.heavyRPEThreshold { return .heavy }
        return .work
    }
}

extension RestCategory: CodingKeyRepresentable {}

/// Tiempos por categoría. Configurables, salvo la regla dura: el mínimo de una serie pesada en modo FC
/// nunca baja del tiempo automático de pesadas.
public struct RestDurations: Codable, Hashable, Sendable {
    public static let heavyRepThreshold = 5
    public static let heavyRPEThreshold = 8.0

    public var automatic: [RestCategory: Int]
    /// Mínimo con FC: antes de esto no termina aunque el pulso ya haya bajado.
    public var heartRateMinimum: [RestCategory: Int]
    /// Máximo con FC: si el pulso no baja, a este tiempo se da por terminado.
    public var heartRateMaximum: [RestCategory: Int]

    public init(automatic: [RestCategory: Int] = [.warmup: 60, .work: 120, .heavy: 180],
                heartRateMinimum: [RestCategory: Int] = [.warmup: 30, .work: 120, .heavy: 120],
                heartRateMaximum: [RestCategory: Int] = [.warmup: 180, .work: 210, .heavy: 240]) {
        self.automatic = automatic
        self.heartRateMinimum = heartRateMinimum
        self.heartRateMaximum = heartRateMaximum
    }

    public static let standard = RestDurations()

    /// Lo mínimo que descansa una serie pesada con FC, aunque se configure menos.
    public static let heavyFloorSeconds = 120

    public func automaticSeconds(_ category: RestCategory) -> Int {
        automatic[category] ?? Self.standard.automatic[category]!
    }

    /// Desde cuántas reps una serie es larga: con 2:00 casi nunca alcanza para repetirlas (docs/motor/banco.md).
    public static let longSetReps = 10
    /// El descanso automático de una serie larga: 3:00, o 3:30 si además fue pesada.
    public static let longSetSeconds = 180, longHeavySetSeconds = 210

    /// El tiempo automático según el tipo y las reps que salieron.
    public func automaticSeconds(_ category: RestCategory, reps: Int?) -> Int {
        let base = automaticSeconds(category)
        guard category != .warmup, let reps, reps >= Self.longSetReps else { return base }
        return max(base, category == .heavy ? Self.longHeavySetSeconds : Self.longSetSeconds)
    }

    public func minimumSeconds(_ category: RestCategory) -> Int {
        let value = heartRateMinimum[category] ?? Self.standard.heartRateMinimum[category]!
        // Regla dura: con FC, una serie pesada nunca descansa menos de 2:00.
        return category == .heavy ? max(value, Self.heavyFloorSeconds) : value
    }

    public func maximumSeconds(_ category: RestCategory) -> Int {
        max(heartRateMaximum[category] ?? Self.standard.heartRateMaximum[category]!, minimumSeconds(category))
    }
}

/// La meta de pulso de un descanso por FC.
public enum HeartRateTarget: Codable, Hashable, Sendable {
    case below(bpm: Int)
    case recovery(drop: Double)
    case zone(Int)
}

/// Zonas de FC de Salud: `upperBounds[0]` es el techo de la zona 1, y así.
public struct HeartRateZones: Codable, Hashable, Sendable {
    public var upperBounds: [Double]

    public init(upperBounds: [Double]) { self.upperBounds = upperBounds }

    public func upperBound(of zone: Int) -> Double? {
        upperBounds.indices.contains(zone - 1) ? upperBounds[zone - 1] : nil
    }
    /// La zona (1 a 5) de un pulso. Nil sin zonas.
    public func zone(of bpm: Double) -> Int? {
        guard !upperBounds.isEmpty else { return nil }
        let index = upperBounds.firstIndex { bpm <= $0 } ?? upperBounds.count
        return min(index + 1, 5)
    }
}

/// Lo que pasa entre una serie y la siguiente.
public enum RestPlan: Codable, Hashable, Sendable {
    /// Sin descanso.
    case none(RestSkipReason)
    /// Cuenta regresiva (automático o fijo).
    case timer(seconds: Int, category: RestCategory)
    /// Manual: cuenta hacia arriba sin meta.
    case open
    /// Por FC, con mínimo, máximo y el tiempo automático por si se pierde la señal.
    case heartRate(target: HeartRateTarget, minimumSeconds: Int, maximumSeconds: Int, fallbackSeconds: Int, category: RestCategory)

    /// Segundos que se muestran antes de empezar ("Después descansas 2:00"): el tiempo del temporizador
    /// o, con FC, el mínimo. Nil si no hay descanso o es manual.
    public var displaySeconds: Int? {
        switch self {
        case .timer(let seconds, _): seconds
        case .heartRate(_, let minimum, _, _, _): minimum
        case .none, .open: nil
        }
    }

    /// "+30 s": alarga el temporizador; con FC, el mínimo, el máximo y el tiempo de respaldo. Manual no cambia.
    public func extended(by seconds: Int) -> RestPlan {
        switch self {
        case .timer(let total, let category):
            .timer(seconds: total + seconds, category: category)
        case .heartRate(let target, let minimum, let maximum, let fallback, let category):
            .heartRate(target: target, minimumSeconds: minimum + seconds, maximumSeconds: maximum + seconds,
                       fallbackSeconds: fallback + seconds, category: category)
        case .none, .open:
            self
        }
    }

    /// "+30 s" y "−30 s": sumar es `extended(by)`; quitar nunca baja de «ya». Por tiempo, el total no baja de lo
    /// transcurrido (quitar 30 cuando faltan 10 termina el descanso). Por pulso se mueve el mínimo, sin bajar de lo
    /// transcurrido, y el máximo y el respaldo se recorren lo mismo (tampoco bajan de lo transcurrido); si el mínimo ya
    /// pasó, no cambia nada (`canShorten(elapsed)` es falso y el botón se apaga).
    public func adjusted(by seconds: Int, elapsed: TimeInterval) -> RestPlan {
        guard seconds < 0 else { return extended(by: seconds) }
        let now = Int(max(0, elapsed).rounded(.up))
        switch self {
        case .timer(let total, let category):
            guard canShorten(elapsed: elapsed) else { return self }
            return .timer(seconds: max(total + seconds, min(total, now), Self.floor(category)), category: category)
        case .heartRate(let target, let minimum, let maximum, let fallback, let category):
            guard canShorten(elapsed: elapsed) else { return self }
            let shift = minimum - max(minimum + seconds, now, Self.floor(category))
            return .heartRate(target: target, minimumSeconds: minimum - shift, maximumSeconds: max(maximum - shift, now),
                              fallbackSeconds: max(fallback - shift, min(fallback, now)), category: category)
        case .none, .open:
            return self
        }
    }

    /// Si "−30 s" todavía puede quitar algo: por tiempo, mientras falte; por pulso, mientras no pase el mínimo. Una serie
    /// pesada nunca baja de 2:00 (decisión de producto): ahí el botón se apaga.
    public func canShorten(elapsed: TimeInterval) -> Bool {
        switch self {
        case .timer(let total, let category): Double(total) > elapsed && total > Self.floor(category)
        case .heartRate(_, let minimum, _, _, let category): Double(minimum) > elapsed && minimum > Self.floor(category)
        case .none, .open: false
        }
    }

    /// Lo menos que "−30 s" puede dejar: 2:00 en una serie pesada; en las demás, nada.
    static func floor(_ category: RestCategory) -> Int {
        category == .heavy ? RestDurations.heavyFloorSeconds : 0
    }
}

public enum RestSkipReason: String, Codable, Sendable {
    /// Entre los tramos de un drop.
    case drop
    /// De A a B en una superserie.
    case superset
    /// No queda nada después.
    case sessionEnd
}

public enum RestEngine {
    /// El descanso que corresponde después de una serie, según su tipo, reps, RPE y el modo elegido.
    /// `planned`: las reps que tocaban. Si tocaban 12 y salieron 9, la serie sigue siendo larga.
    public static func plan(after kind: SetKind, reps: Int?, planned: Int? = nil, rpe: Double?, setting: RestSetting,
                            durations: RestDurations = .standard) -> RestPlan {
        let category = RestCategory.of(kind: kind, reps: reps, rpe: rpe)
        let automatic = durations.automaticSeconds(category, reps: kind.isTimed ? nil : max(reps ?? 0, planned ?? 0))
        func heartRate(_ target: HeartRateTarget) -> RestPlan {
            .heartRate(target: target, minimumSeconds: durations.minimumSeconds(category),
                       maximumSeconds: durations.maximumSeconds(category), fallbackSeconds: automatic, category: category)
        }
        switch setting {
        case .automatic: return .timer(seconds: automatic, category: category)
        case .fixed(let seconds): return .timer(seconds: seconds, category: category)
        case .manual: return .open
        case .heartRateBelow(let bpm): return heartRate(.below(bpm: bpm))
        case .heartRateRecovery(let drop): return heartRate(.recovery(drop: drop))
        case .heartRateZone(let zone): return heartRate(.zone(zone))
        }
    }
}

/// Dónde va un descanso en este momento.
public struct RestStatus: Codable, Hashable, Sendable {
    public enum Phase: String, Codable, Sendable {
        /// Sin descanso o manual (nunca termina solo).
        case noRest, open
        /// Temporizador corriendo o terminado.
        case counting, timerDone
        /// Esperando que baje el pulso.
        case waitingForHeartRate
        /// El pulso ya bajó, pero falta el mínimo (serie pesada u otro mínimo).
        case waitingForMinimum
        case heartRateReached
        /// El pulso no bajó y se llegó al máximo.
        case maximumReached
        /// Sin señal del reloj: se usa el tiempo automático.
        case fallbackCounting, fallbackDone
    }

    public var phase: Phase
    public var isFinished: Bool
    /// Segundos que faltan. Nil si depende del pulso (no se sabe) o es manual.
    public var remaining: TimeInterval?
    /// Pulso meta, si aplica (por ejemplo, 112 para −30 % desde 160).
    public var targetHeartRate: Double?
}

public enum RestClock {
    /// Función pura: dado el plan, el tiempo transcurrido, el pulso actual y el pico de la serie,
    /// dice si el descanso terminó y cuánto falta. Si falta la lectura (o el pico, o la zona), vuelve al tiempo automático.
    public static func status(_ plan: RestPlan, elapsed: TimeInterval, heartRate: Double? = nil, peak: Double? = nil,
                              zones: HeartRateZones? = nil) -> RestStatus {
        switch plan {
        case .none:
            return RestStatus(phase: .noRest, isFinished: true, remaining: 0, targetHeartRate: nil)
        case .open:
            return RestStatus(phase: .open, isFinished: false, remaining: nil, targetHeartRate: nil)
        case .timer(let seconds, _):
            let left = max(0, Double(seconds) - elapsed)
            return RestStatus(phase: left > 0 ? .counting : .timerDone, isFinished: left == 0, remaining: left, targetHeartRate: nil)
        case .heartRate(let target, let minimum, let maximum, let fallback, _):
            let threshold: Double? = switch target {
            case .below(let bpm): Double(bpm)
            case .recovery(let drop): peak.map { $0 * (1 - drop) }
            case .zone(let zone): zones?.upperBound(of: zone)
            }
            guard let threshold, let heartRate else {
                let left = max(0, Double(fallback) - elapsed)
                return RestStatus(phase: left > 0 ? .fallbackCounting : .fallbackDone, isFinished: left == 0,
                                  remaining: left, targetHeartRate: threshold)
            }
            if elapsed >= Double(maximum) {
                return RestStatus(phase: .maximumReached, isFinished: true, remaining: 0, targetHeartRate: threshold)
            }
            guard heartRate <= threshold else {
                return RestStatus(phase: .waitingForHeartRate, isFinished: false, remaining: nil, targetHeartRate: threshold)
            }
            let left = max(0, Double(minimum) - elapsed)
            return RestStatus(phase: left > 0 ? .waitingForMinimum : .heartRateReached, isFinished: left == 0,
                              remaining: left, targetHeartRate: threshold)
        }
    }
}

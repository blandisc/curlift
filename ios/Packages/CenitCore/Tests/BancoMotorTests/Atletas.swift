import CenitCore
import Foundation

/// Quién entrena.
enum Profile: String, CaseIterable {
    case beginner = "Principiante", intermediate = "Intermedio", advanced = "Avanzado"
    case irregular = "Falta seguido", poorSleep = "Duerme mal", noEffort = "No registra esfuerzo"

    /// Fuerza que puede ganar en un año. Principiante 30–50 % (Steele et al. 2022, RQES, 14,690 personas); intermedio
    /// 7.5–12.5 % (Latella et al. 2020, primer año compitiendo); avanzado ~2 % al año (la misma línea, después).
    var yearlyGain: Double {
        switch self {
        case .beginner: 0.40
        case .advanced: 0.02
        default: 0.10
        }
    }
    var logsEffort: Double { self == .noEffort ? 0 : 0.8 }
    var skips: Double { self == .irregular ? 0.35 : 0.05 }
    var badNights: Double { self == .poorSleep ? 0.45 : 0.05 }
}

/// Un ejercicio con su equipo de verdad: los saltos de peso que existen importan tanto como la regla.
struct Lift: Sendable {
    var name: String
    var curve: RepCurve
    var equipment: LoadEquipment
    var increment: Double
    /// 1RM total de alguien intermedio (con barra).
    var oneRepMax: Double
    var isCompound: Bool
    var bar: Double { equipment.barWeight ?? 0 }

    static let bench = Lift(name: "Press banca (barra)", curve: .bench, equipment: .standardBarbell, increment: 2.5, oneRepMax: 90, isCompound: true)
    static let pulldown = Lift(name: "Jalón (polea)", curve: .general, equipment: .stack(step: 5, minimum: 5, maximum: 120), increment: 5, oneRepMax: 80, isCompound: true)
    static let legPress = Lift(name: "Prensa (máquina)", curve: .legPress, equipment: .stack(step: 5, minimum: 5, maximum: 400), increment: 5, oneRepMax: 200, isCompound: true)
    static let dumbbellPress = Lift(name: "Press con mancuernas", curve: .general, equipment: .standardDumbbells, increment: 2, oneRepMax: 36, isCompound: true)
    static let curl = Lift(name: "Curl con mancuernas", curve: .general, equipment: .standardDumbbells, increment: 2, oneRepMax: 20, isCompound: false)

    static let raise = Lift(name: "Elevación con mancuernas", curve: .general, equipment: .standardDumbbells, increment: 2, oneRepMax: 16, isCompound: false)

    /// Para ajustar se usan tres; para calificar, los cinco (tres que el ajuste nunca vio) con otras personas.
    static let tuning = [bench, pulldown, raise]
    static let grading = [bench, pulldown, legPress, dumbbellPress, curl]
}

/// Una persona con un ejercicio: su fuerza de verdad, que el motor nunca ve.
struct Athlete {
    let profile: Profile
    let lift: Lift
    var dice: Dice
    /// 1RM total de hoy, sin el ruido del día.
    var strength: Double
    let curveZ: Double
    let fatigability: Double
    let gainRate: Double
    let reserveBias: Double
    let dayVariation: Double
    var fast = 0.0, slow = 0.0
    private var peakStrength: Double
    private var weeks = 0.0

    init(profile: Profile, lift: Lift, seed: UInt64, dayVariation: Double = Published.dayVariation) {
        self.profile = profile
        self.lift = lift
        self.dayVariation = dayVariation
        dice = Dice(seed)
        let level = switch profile { case .beginner: 0.65; case .advanced: 1.35; default: 1.0 }
        strength = lift.oneRepMax * level * exp(0.15 * dice.normal())
        curveZ = max(-2, min(2, dice.normal()))
        fatigability = exp(0.3 * dice.normal())
        gainRate = exp(0.4 * dice.normal())
        reserveBias = 0.4 * dice.normal()
        peakStrength = strength
    }

    /// Reps que le salen ahora con ese peso anotado (sin barra), con el cansancio que trae.
    func capacity(_ weight: Double, strength today: Double) -> Double {
        lift.curve.reps(at: (weight + lift.bar) / today, z: curveZ) * max(0, 1 - fast - slow)
    }

    mutating func tire(reps: Double, reserve: Double) {
        let load = pow(max(reps, 0.5) / 10, Recovery.exponent) * Recovery.effort(reserve: reserve) * fatigability
        fast += min(0.95, Recovery.fast * load) * (1 - fast)
        slow += min(0.95, Recovery.slow * load) * (1 - slow)
    }

    mutating func recover(seconds: Double) {
        fast *= exp(-seconds / Recovery.fastSeconds)
        slow *= exp(-seconds / Recovery.slowSeconds)
    }

    mutating func freshen() { fast = 0; slow = 0 }

    /// La fuerza de este día (ruido y sueño).
    mutating func today() -> Double {
        let slept = dice.unit() >= profile.badNights
        return strength * exp(dayVariation * dice.normal()) * (slept ? 1 : 1 - Published.poorSleep)
    }

    /// Días entre sesiones: pierde si dejó de entrenar.
    mutating func rest(days: Double) {
        strength *= 1 - Published.detraining(days: days)
    }

    /// Lo que gana con una sesión (dos por semana). Casi no depende de qué tan cerca del fallo (Robinson et al. 2024);
    /// solo si le sobran muchísimas reps el estímulo se queda corto (supuesto: de 1 con 4 en reserva a 0.4 con 10).
    mutating func adapt(meanReserve: Double, plateau: Bool = false) {
        weeks += 0.5
        guard !plateau else { return }
        let stimulus = meanReserve <= 4 ? 1 : max(0.4, 1 - (meanReserve - 4) * 0.1)
        // Curva que se aplana: la mayor parte de la ganancia del año llega al principio.
        let k = profile == .beginner ? 2.2 : 1.0
        let perSession = profile.yearlyGain * k * exp(-k * weeks / 52) / (1 - exp(-k)) / 104
        strength *= 1 + perSession * gainRate * stimulus
        // Lo perdido por faltar regresa más rápido de lo que costó ganarlo (supuesto: un quinto por sesión).
        if strength < peakStrength { strength += (peakStrength - strength) * 0.2 }
        peakStrength = max(peakStrength, strength)
    }
}

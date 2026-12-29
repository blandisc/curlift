import Foundation
import CenitCore

/// La serie de práctica y lo que cuenta con ella: cuánto se descansa, cuándo sube el peso y cómo se ve un récord. Sale del primer
/// día del programa elegido; el peso es de ejemplo. Nada de esto se guarda: ni en el historial, ni en récords, ni en Salud.
struct RecorridoExample: Equatable, Sendable {
    /// Una semana de la gráfica del récord.
    struct Week: Equatable, Sendable {
        /// El escalón donde va: 0 abajo, 2 el récord.
        enum Level: Int, Sendable { case start, step, record }
        let weight: Double
        let reps: Int
        let level: Level
    }

    /// Otro ejercicio del programa, para comparar su descanso.
    struct Other: Equatable, Sendable {
        let key: String
        /// Nil: con él no se descansa, es su pareja.
        let rest: Int?
    }

    let unit: MassUnit
    let key: String
    let sets: Int
    let range: ClosedRange<Int>
    /// Las que aún te saldrían al terminar.
    let reserve: Int?
    let rest: Int
    /// Va con otro ejercicio y se descansa después de los dos.
    let partner: Other?
    /// El primero del día con otro descanso.
    let compared: Other?
    /// El peso con el que empieza el ejemplo, en `unit`. Nil: sin peso.
    let base: Double?
    /// De cuánto en cuánto sube, en `unit`.
    let step: Double

    static let weights: ClosedRange<Double> = 1...300
    static let reps: ClosedRange<Int> = 1...30

    init?(program: Program, unit: MassUnit = WeightDisplay.unit) {
        guard let showcase = RecorridoShowcase.of(program.id), let day = program.days.first,
              day.exercises.indices.contains(showcase.practice) else { return nil }
        let exercise = day.exercises[showcase.practice]
        self.unit = unit
        key = exercise.exerciseKey
        sets = exercise.sets
        range = exercise.reps...max(exercise.reps, exercise.maxReps ?? exercise.reps)
        reserve = exercise.targetRIR.map { Int($0) }.flatMap { $0 > 0 ? $0 : nil }
        let rest = exercise.restSeconds ?? RestDurations.standard.automaticSeconds(.work)
        self.rest = rest
        partner = exercise.pair.flatMap { pair in
            day.exercises.first { $0.pair == pair && $0.exerciseKey != exercise.exerciseKey }
        }.map { Other(key: $0.exerciseKey, rest: nil) }
        compared = day.exercises.first { $0.restSeconds != nil && $0.restSeconds != rest }.map { Other(key: $0.exerciseKey, rest: $0.restSeconds) }
        let increment = Self.increment(of: exercise.rule)
        // Los pesos del ejemplo son los que existen en un gimnasio de cada unidad: de 5 en 5 libras, no 26.4.
        base = showcase.kilograms.map { unit == .pounds ? (unit.value($0) / Self.pounds.small).rounded() * Self.pounds.small : $0 }
        step = unit == .pounds ? (increment >= Self.pounds.from ? Self.pounds.large : Self.pounds.small) : increment
    }

    /// En libras, lo que sube: 5, o 10 en los que suben 5 kilos o más.
    private static let pounds: (small: Double, large: Double, from: Double) = (5, 10, 5)

    private static func increment(of rule: ProgressionRule) -> Double {
        switch rule {
        case .linear(let increment, _, _), .doubleProgression(_, _, let increment), .reserve(_, _, let increment): increment
        case .percentOfTrainingMax(_, let increment, _): increment
        }
    }

    var isWeightless: Bool { base == nil }
    var startReps: Int { Int((Double(range.lowerBound + range.upperBound) / 2).rounded()) }

    func weight(_ current: Double, by steps: Int) -> Double { min(max(current + Double(steps) * step, step), Self.weights.upperBound) }
    static func reps(_ current: Int, by steps: Int) -> Int { min(max(current + steps, reps.lowerBound), reps.upperBound) }

    /// Con pulso, lo máximo que se espera: 3:30 o, en las pesadas, 4:00.
    var pulseMaximum: Int { RestDurations.standard.heartRateMaximum[range.upperBound <= Self.heavyReps ? .heavy : .work] ?? rest }
    static var pulseMinimum: Int { RestDurations.standard.heartRateMinimum[.work] ?? 0 }
    private static let heavyReps = 5

    /// Ya llegaste arriba del rango: lo que sigue es más peso.
    func reachedTop(_ reps: Int) -> Bool { reps >= range.upperBound }

    /// Seis semanas de ejemplo, desde tu serie de práctica: mismo peso con más reps y, al llegar arriba, más peso.
    func weeks(weight: Double, reps: Int) -> [Week] {
        guard !isWeightless else {
            return [(0, Week.Level.start), (1, .start), (2, .step), (2, .step), (3, .step), (5, .record)].map {
                Week(weight: 0, reps: reps + $0.0, level: $0.1)
            }
        }
        let low = range.lowerBound, high = range.upperBound, middle = startReps
        var weeks = [Week(weight: weight, reps: reps, level: .start)]
        if min(max(reps, low), high) < high { weeks.append(Week(weight: weight, reps: high, level: .start)) }
        weeks += [low, middle].map { Week(weight: weight + step, reps: $0, level: .step) }
        if weeks.count < Self.before, middle != high {
            weeks.append(Week(weight: weight + step, reps: min(high - 1, middle + 1), level: .step))
        }
        while weeks.count < Self.before { weeks.insert(Week(weight: weight + step, reps: middle, level: .step), at: weeks.count - 1) }
        weeks = Array(weeks.prefix(Self.before - 1))
        weeks.append(Week(weight: weight + step, reps: high, level: .step))
        weeks.append(Week(weight: weight + 2 * step, reps: low, level: .record))
        return weeks
    }

    /// Las semanas antes del récord.
    private static let before = 5

    /// Cuánto es la primera subida, en porcentaje de todo lo que levantas (con barra, contándola).
    func increase(from weight: Double) -> (percent: Int, countsBar: Bool) {
        let bar = Self.withBar.contains { key.hasPrefix($0) }
        let extra = bar ? (unit == .pounds ? Self.bar.pounds : Self.bar.kilograms) : 0
        return (Int((step / (weight + extra) * 100).rounded()), bar)
    }

    /// Lo que sugería la guía de 2009 (ACSM): de 2 a 10 %.
    static let suggestedPercent = 10
    private static let bar: (kilograms: Double, pounds: Double) = (20, 45)
    private static let withBar = ["squat", "bench-press", "deadlift", "overhead-press", "barbell-", "hip-thrust", "romanian"]

    /// Las ligas no se ponen más pesadas: se cambia por una más dura.
    var usesBand: Bool { key.hasPrefix("band") }

    // MARK: Cómo se escribe

    /// «80 kg».
    func mass(_ weight: Double) -> String { MassText.string(unit.kilograms(weight), unit: unit) }
    /// «80».
    func number(_ weight: Double) -> String { weight.formatted(.number.precision(.fractionLength(0...1)).locale(AppLanguage.locale)) }
    /// «kg».
    var symbol: String { unit.unit.symbol }
    /// «80 kg × 10» o «12 reps».
    func note(weight: Double, reps: Int) -> String {
        isWeightless ? String(localized: "\(reps) reps") : "\(mass(weight)) × \(reps)"
    }
}

/// El pulso del ejemplo: baja como baja de verdad, rápido al principio y luego más lento. Llega a la meta pasado el mínimo.
enum RecorridoPulse {
    static let peak = 152
    /// La meta: 30 % abajo del pico (`RestPreferences`).
    static let goal = Int((Double(peak) * 0.7).rounded())
    /// Los segundos que tarda en llegar.
    static let length = 130.0
    private static let pace = 62.0

    static func beats(at second: Double) -> Int {
        let floor = exp(-length / pace), share = (exp(-second / pace) - floor) / (1 - floor)
        return Int((Double(goal) + Double(peak - goal) * share).rounded())
    }

    /// Lo que falta para la meta, de 1 a 0.
    static func remaining(at second: Double) -> Double { min(max(Double(beats(at: second) - goal) / Double(peak - goal), 0), 1) }
}

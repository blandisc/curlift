import Foundation
import Synchronization

/// Un disco del gimnasio. `pairs` es cuántos pares hay; nil significa que alcanzan.
public struct PlateStock: Codable, Hashable, Sendable {
    public var weight: Double
    public var pairs: Int?

    public init(weight: Double, pairs: Int? = nil) {
        self.weight = weight
        self.pairs = pairs
    }
}

/// Cómo redondear un peso a lo que existe.
public enum LoadRounding: String, Codable, Sendable {
    /// Al más cercano; en empate, hacia abajo (más seguro).
    case nearest
    case down
    case up
}

/// Lo que hay para cargar un ejercicio en el gimnasio activo. Define qué pesos existen.
///
/// Todo lo que entra y sale está en kilos. Un gimnasio en libras se describe con `.scaled(_, unit: .pounds)`: sus discos y
/// pasos están en libras, el redondeo se hace en libras y el resultado vuelve a kilos sin perder precisión
/// (135 lb → 61.23496995 kg; ver `WeightUnit`).
public enum LoadEquipment: Codable, Hashable, Sendable {
    /// Sin redondeo.
    case free
    /// Barra con discos por par. Los pesos son los discos, sin la barra: 0 es la barra sola y 20 son 10 por lado. `bar` solo
    /// sirve para el calentamiento.
    case barbell(bar: Double, plates: [PlateStock])
    /// Lista exacta de mancuernas o kettlebells disponibles.
    case dumbbells(available: [Double])
    /// Torre de máquina o cualquier carga en pasos fijos desde un mínimo.
    case stack(step: Double, minimum: Double, maximum: Double?)
    /// Lo mismo, con los pesos de `base` en otra unidad (un gimnasio en libras). Entra y sale en kilos.
    indirect case scaled(LoadEquipment, unit: WeightUnit)

    /// `base` en `unit`; en kilos es `base` tal cual.
    public static func inUnit(_ base: LoadEquipment, _ unit: WeightUnit) -> LoadEquipment {
        unit == .kilograms ? base : .scaled(base, unit: unit)
    }

    /// Barra olímpica de 20 kg con discos comunes (25 a 1.25), sin límite de pares.
    public static let standardBarbell = LoadEquipment.barbell(
        bar: 20, plates: [25, 20, 15, 10, 5, 2.5, 1.25].map { PlateStock(weight: $0) })

    /// Mancuernas de 2 en 2 kg, de 2 a 50.
    public static let standardDumbbells = LoadEquipment.dumbbells(available: stride(from: 2.0, through: 50, by: 2).map { $0 })

    /// Barra olímpica de 45 lb con discos de 45, 35, 25, 10, 5 y 2.5 lb (un gimnasio en Estados Unidos).
    public static let standardPoundBarbell = LoadEquipment.scaled(
        .barbell(bar: 45, plates: [45, 35, 25, 10, 5, 2.5].map { PlateStock(weight: $0) }), unit: .pounds)

    /// Mancuernas de 5 en 5 lb, de 5 a 120.
    public static let standardPoundDumbbells = LoadEquipment.scaled(
        .dumbbells(available: stride(from: 5.0, through: 120, by: 5).map { $0 }), unit: .pounds)

    /// El peso de la barra (kilos), si es barra con discos.
    public var barWeight: Double? {
        switch self {
        case .barbell(let bar, _): bar
        case .scaled(let base, let unit): base.barWeight.map(unit.kilograms)
        default: nil
        }
    }

    /// Cualquier peso existe (sin redondeo).
    public var isFree: Bool {
        switch self {
        case .free: true
        case .scaled(let base, _): base.isFree
        default: false
        }
    }

    /// Los pesos de cada barra ya calculados.
    private static let barbellCache = Mutex<[LoadEquipment: [Double]]>([:])

    /// Límite de cálculo para barras sin límite de pares.
    static let barbellCeiling = 500.0

    /// Todos los pesos que existen, ordenados. Nil cuando cualquier peso existe (`.free`) o la serie es infinita (`.stack` sin máximo).
    public var achievableWeights: [Double]? {
        switch self {
        case .free:
            return nil
        case .dumbbells(let available):
            return Array(Set(available.filter { $0 >= 0 })).sorted()
        case .stack(let step, let minimum, let maximum):
            guard let maximum, step > 0 else { return nil }
            return stride(from: minimum, through: maximum + 1e-9, by: step).map { Self.clean($0) }
        case .barbell(let bar, let plates):
            // Calcular las combinaciones de discos cuesta (hasta 500 kg en pasos de 10 g): se hace una vez por barra y se
            // guarda. Antes se rehacía en cada serie al planear una rutina (Entrenar se sentía lentísima).
            if let cached = Self.barbellCache.withLock({ $0[self] }) { return cached }
            let weights = Self.barbellWeights(bar: bar, plates: plates)
            Self.barbellCache.withLock { $0[self] = weights }
            return weights
        case .scaled(let base, let unit):
            return base.achievableWeights?.map(unit.kilograms)
        }
    }

    /// Redondea `weight` a un peso que existe.
    public func rounded(_ weight: Double, _ mode: LoadRounding = .nearest) -> Double {
        switch self {
        case .free:
            return weight
        case .scaled(let base, let unit):
            return unit.kilograms(base.rounded(unit.value(weight), mode))
        case .stack(let step, let minimum, let maximum) where maximum == nil:
            guard step > 0 else { return weight }
            let units = (weight - minimum) / step
            let n: Double = switch mode {
            case .down: (units + 1e-9).rounded(.down)
            case .up: (units - 1e-9).rounded(.up)
            case .nearest: Self.nearestUnits(units)
            }
            return Self.clean(minimum + max(0, n) * step)
        default:
            guard let all = achievableWeights, !all.isEmpty else { return weight }
            return Self.pick(weight, from: all, mode)
        }
    }

    /// El primer peso que existe estrictamente arriba de `weight`, o nil si no hay más.
    public func next(above weight: Double) -> Double? {
        switch self {
        case .free:
            return nil
        case .scaled(let base, let unit):
            return base.next(above: unit.value(weight)).map(unit.kilograms)
        case .stack(let step, _, let maximum) where maximum == nil:
            let up = rounded(weight + 1e-6, .up)
            return up > weight + 1e-9 ? up : Self.clean(up + step)
        default:
            return achievableWeights?.first { $0 > weight + 1e-9 }
        }
    }

    /// El primer peso que existe estrictamente abajo de `weight`, o nil si no hay.
    public func next(below weight: Double) -> Double? {
        switch self {
        case .free:
            return nil
        case .scaled(let base, let unit):
            return base.next(below: unit.value(weight)).map(unit.kilograms)
        case .stack(let step, let minimum, let maximum) where maximum == nil:
            let down = rounded(weight - 1e-6, .down)
            if down < weight - 1e-9 { return down >= minimum - 1e-9 ? down : nil }
            let lower = Self.clean(down - step)
            return lower >= minimum - 1e-9 ? lower : nil
        default:
            return achievableWeights?.last { $0 < weight - 1e-9 }
        }
    }

    // MARK: Privado

    private static func pick(_ weight: Double, from all: [Double], _ mode: LoadRounding) -> Double {
        let below = all.last { $0 <= weight + 1e-9 }
        let above = all.first { $0 >= weight - 1e-9 }
        switch mode {
        case .down: return below ?? all[0]
        case .up: return above ?? all[all.count - 1]
        case .nearest:
            guard let below else { return above! }
            guard let above else { return below }
            return (above - weight) < (weight - below) - 1e-9 ? above : below
        }
    }

    private static func nearestUnits(_ units: Double) -> Double {
        let down = units.rounded(.down)
        return units - down > 0.5 + 1e-9 ? down + 1 : down
    }

    /// Quita el ruido de punto flotante (a centésimas de kilo).
    static func clean(_ value: Double) -> Double { (value * 100).rounded() / 100 }

    /// Suma de pares de discos alcanzable, por mochila acotada en centésimas de kilo. Sin la barra: desde 0 (la barra sola).
    private static func barbellWeights(bar: Double, plates: [PlateStock]) -> [Double] {
        let ceiling = Int(barbellCeiling * 100)
        var reachable = [Bool](repeating: false, count: ceiling + 1)
        reachable[0] = true
        for plate in plates where plate.weight > 0 {
            let pairUnits = Int((plate.weight * 2 * 100).rounded())
            guard pairUnits > 0, pairUnits <= ceiling else { continue }
            guard let count = plate.pairs else {
                // Sin límite de pares: mochila no acotada, recorriendo hacia arriba para reusar el disco.
                for sum in 0...(ceiling - pairUnits) where reachable[sum] { reachable[sum + pairUnits] = true }
                continue
            }
            for _ in 0..<max(0, count) {
                var changed = false
                for sum in stride(from: ceiling - pairUnits, through: 0, by: -1) where reachable[sum] && !reachable[sum + pairUnits] {
                    reachable[sum + pairUnits] = true
                    changed = true
                }
                if !changed { break }
            }
        }
        return reachable.indices.filter { reachable[$0] }.map { clean(Double($0) / 100) }
    }
}

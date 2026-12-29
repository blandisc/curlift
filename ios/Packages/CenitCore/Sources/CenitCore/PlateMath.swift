import Foundation

/// Discos por lado: qué poner de cada lado de la barra para llegar a un peso con los discos del gimnasio activo. Usa los
/// menos discos posibles y respeta cuántos pares hay de cada uno.
public enum PlateMath {
    /// Los discos de un lado, del más pesado al más ligero, para cargar `total` en una barra de `bar` kilos (o todo en
    /// libras: la cuenta es la misma en cualquier unidad).
    /// Lista vacía: solo la barra. Nil: ese peso no se arma exacto con estos discos (o es menos que la barra).
    public static func perSide(total: Double, bar: Double, plates: [PlateStock]) -> [Double]? {
        let side = (total - bar) / 2
        guard side > -1e-9 else { return nil }
        let exact = units(side)
        guard exact > 0 else { return [] }
        let stock = plates.filter { $0.weight > 0 }.sorted { $0.weight > $1.weight }
        // Todo en múltiplos del máximo común divisor de los discos (1.25 kg = 125 centésimas): la mochila mide 72 en vez de
        // 9,000 y un peso que no es múltiplo se descarta sin buscar (la placa lo calcula en cada cambio de la regla).
        let scale = stock.map { units($0.weight) }.reduce(0, gcd)
        guard scale > 0, exact % scale == 0 else { return nil }
        let target = exact / scale
        // Mochila acotada que minimiza el número de discos: cada par del gimnasio da un disco por lado.
        var best = [Int?](repeating: nil, count: target + 1)
        var choice = [[Int]](repeating: [], count: target + 1)
        best[0] = 0
        for (index, plate) in stock.enumerated() {
            let size = units(plate.weight) / scale
            guard size > 0, size <= target else { continue }
            let available = min(plate.pairs ?? target / size, target / size)
            guard available > 0 else { continue }
            // Cada copia del disco se trata como un objeto aparte (de arriba abajo para no reusarla).
            for _ in 0..<available {
                var changed = false
                for sum in stride(from: target, through: size, by: -1) {
                    guard let previous = best[sum - size] else { continue }
                    let candidate = (choice[sum - size] + [index]).sorted()
                    // Menos discos; con los mismos, los más pesados (índices menores).
                    let better = best[sum].map { previous + 1 < $0 || (previous + 1 == $0 && candidate.lexicographicallyPrecedes(choice[sum])) } ?? true
                    if better {
                        best[sum] = previous + 1
                        choice[sum] = candidate
                        changed = true
                    }
                }
                if !changed { break }
            }
        }
        guard best[target] != nil else { return nil }
        return choice[target].map { stock[$0].weight }.sorted(by: >)
    }

    /// Lo mismo con un gimnasio en otra unidad: `total` en kilos (lo guardado), la barra y los discos en `unit`
    /// (los de un gimnasio en libras: 45, 35, 25…). Los discos que regresa están en `unit`.
    /// 61.23496995 kg (135 lb) en barra de 45 lb: [45] por lado.
    public static func perSide(total kilograms: Double, bar: Double, plates: [PlateStock], unit: WeightUnit) -> [Double]? {
        perSide(total: unit.value(kilograms), bar: bar, plates: plates)
    }

    /// Lo que se arma en la barra para un peso (la placa de la sesión): los discos de un lado y el total que dan. Si el peso
    /// no se arma exacto, el más cercano que sí (en empate, el más ligero); si es menos que la barra, la barra sola. Todo en
    /// la unidad de los discos (`total` y `bar` incluidos). Nil sin discos o con un peso que no tiene sentido.
    public static func loading(total: Double, bar: Double, plates: [PlateStock]) -> PlateLoading? {
        guard total.isFinite, bar >= 0 else { return nil }
        if let exact = perSide(total: total, bar: bar, plates: plates) {
            return PlateLoading(perSide: exact, total: total, isExact: true)
        }
        guard total > bar else { return PlateLoading(perSide: [], total: bar, isExact: total == bar) }
        let stock = plates.filter { $0.weight > 0 }
        let scale = stock.map { units($0.weight) }.reduce(0, gcd)
        guard scale > 0 else { return nil }
        // Los pesos que sí podrían salir (múltiplos del disco más chico por lado) se prueban del más cercano al más lejano;
        // en empate, el más ligero. Como mucho 40 a cada lado.
        let side = Double(units((total - bar) / 2))
        let below = Int((side / Double(scale)).rounded(.down))
        let candidates = ((below - 40)...(below + 41)).filter { $0 >= 0 }
            .sorted { a, b in
                let da = abs(Double(a * scale) - side), db = abs(Double(b * scale) - side)
                return da != db ? da < db : a < b
            }
        for candidate in candidates {
            let sum = bar + Double(candidate * scale) / 100 * 2
            if let found = perSide(total: sum, bar: bar, plates: plates) {
                return PlateLoading(perSide: found, total: sum, isExact: false)
            }
        }
        return nil
    }

    /// Lo mismo con el peso guardado (kilos) y los discos y la barra en `unit` (los del gimnasio).
    public static func loading(total kilograms: Double, bar: Double, plates: [PlateStock], unit: WeightUnit) -> PlateLoading? {
        loading(total: (unit.value(kilograms) * 100).rounded() / 100, bar: bar, plates: plates)
    }

    /// Centésimas (de kilo o de libra), para sumar sin ruido de punto flotante.
    static func units(_ kilograms: Double) -> Int { Int((kilograms * 100).rounded()) }

    static func gcd(_ a: Int, _ b: Int) -> Int { b == 0 ? abs(a) : gcd(b, a % b) }
}

/// Lo que va en la barra: los discos de un lado (del más pesado al más ligero), el total que dan y si es el peso pedido.
public struct PlateLoading: Hashable, Sendable {
    public var perSide: [Double]
    public var total: Double
    public var isExact: Bool

    public init(perSide: [Double], total: Double, isExact: Bool) {
        self.perSide = perSide
        self.total = total
        self.isExact = isExact
    }
}

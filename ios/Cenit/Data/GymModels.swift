import Foundation
import SwiftData
import Synchronization
import CenitCore

// Gimnasios y discos. Cada gimnasio dice qué hay: barras, discos con cuántos pares, mancuernas, el incremento de poleas y
// máquinas, y si hay lastre. Uno está activo y de él sale el redondeo de toda la app: `LoadKind.equipment` lee
// `ActiveGym.setup` (la sesión, la progresión, el programa, el calentamiento sugerido y los reemplazos).
//
// Sin gimnasios guardados manda `GymSetup.standard(for:)` en la unidad elegida: en kilos es justo lo que la app usaba antes
// (barra de 20 con discos de 25 a 1.25 sin límite, mancuernas de 2 a 50 de 2 en 2 y máquinas de 2.5 en 2.5); en libras,
// barra de 45 con discos de 45, 35, 25, 10, 5 y 2.5, mancuernas de 5 a 120 de 5 en 5 y máquinas de 5 en 5.
//
// **Cada gimnasio define sus discos en su unidad** (`Gym.unit`): un gimnasio en libras guarda 45, 35, 25… y el redondeo
// se hace en libras (`LoadEquipment.scaled`); lo que sale del redondeo se guarda en kilos sin perder precisión
// (135 lb → 61.23496995 kg). Un gimnasio nuevo toma la unidad elegida en Ajustes.

/// Un gimnasio. Toda propiedad tiene valor por defecto (listo para CloudKit).
@Model
final class Gym {
    /// Identificador estable (el modelo no usa `@Attribute(.unique)`: CloudKit no lo admite).
    var id: String = UUID().uuidString
    var name: String = ""
    var createdAt: Date = Date.now
    /// El gimnasio activo. Solo uno lo es (`GymStore.activate`).
    var isActive: Bool = false
    /// Las barras (`[GymBar]` en JSON). La primera es la de los ejercicios con barra.
    var barsData: Data?
    /// Los discos (`[GymPlate]` en JSON), del más pesado al más ligero.
    var platesData: Data?
    /// Mancuernas: de cuánto a cuánto y de cuánto en cuánto (kg).
    var dumbbellMinimum: Double = 2
    var dumbbellMaximum: Double = 50
    var dumbbellStep: Double = 2
    /// Incremento de las poleas y las máquinas (kg).
    var machineStep: Double = 2.5
    /// Hay cinturón o chaleco de lastre: dominadas y fondos pueden llevar peso.
    var hasWeightBelt: Bool = true
    /// En qué unidad están sus discos, barras, mancuernas y máquinas (`MassUnit`). Los gimnasios de antes: kilos.
    var unitRaw: String = MassUnit.kilograms.rawValue

    init(name: String, setup: GymSetup = .standard) {
        self.name = name
        apply(setup)
    }

    var unit: MassUnit {
        get { MassUnit(rawValue: unitRaw) ?? .kilograms }
        set { unitRaw = newValue.rawValue }
    }

    var bars: [GymBar] {
        get { barsData.flatMap { try? JSONDecoder().decode([GymBar].self, from: $0) } ?? GymBar.defaults(unit) }
        set { barsData = try? JSONEncoder().encode(newValue) }
    }

    var plates: [GymPlate] {
        get { platesData.flatMap { try? JSONDecoder().decode([GymPlate].self, from: $0) } ?? GymPlate.defaults(unit) }
        set { platesData = try? JSONEncoder().encode(newValue.sorted { $0.weight > $1.weight }) }
    }

    /// Las mancuernas que hay, de la más ligera a la más pesada.
    var dumbbells: [Double] {
        guard dumbbellStep > 0, dumbbellMaximum >= dumbbellMinimum else { return [] }
        return stride(from: dumbbellMinimum, through: dumbbellMaximum + 1e-9, by: dumbbellStep).map { ($0 * 100).rounded() / 100 }
    }

    /// Lo que hay, como valor (para el redondeo), en la unidad del gimnasio.
    var setup: GymSetup {
        GymSetup(bar: bars.first?.weight ?? GymSetup.standard(for: unit).bar,
                 plates: plates.filter(\.isAvailable).map { PlateStock(weight: $0.weight, pairs: $0.pairs) },
                 dumbbells: dumbbells, machineStep: machineStep, hasWeightBelt: hasWeightBelt, unit: unit)
    }

    /// Copia lo que hay de un valor (gimnasio nuevo, o cambiar la unidad de sus discos), con su unidad.
    func apply(_ setup: GymSetup) {
        unit = setup.unit
        bars = [GymBar(kind: .olympic, weight: setup.bar)]
        plates = GymPlate.defaults(setup.unit).map { plate in
            let stock = setup.plates.first { abs($0.weight - plate.weight) < 1e-9 }
            return GymPlate(weight: plate.weight, isAvailable: stock != nil, pairs: stock?.pairs)
        }
        dumbbellMinimum = setup.dumbbells.first ?? (setup.unit == .pounds ? 5 : 2)
        dumbbellMaximum = setup.dumbbells.last ?? (setup.unit == .pounds ? 120 : 50)
        if setup.dumbbells.count > 1 { dumbbellStep = setup.dumbbells[1] - setup.dumbbells[0] }
        machineStep = setup.machineStep
        hasWeightBelt = setup.hasWeightBelt
    }
}

/// Una barra del gimnasio.
struct GymBar: Codable, Hashable, Identifiable, Sendable {
    enum Kind: String, Codable, CaseIterable, Sendable {
        case olympic, ez, technique, custom
    }

    var id = UUID()
    var kind: Kind
    /// Nombre que escribió la persona (solo `custom`).
    var customName: String = ""
    var weight: Double

    /// Olímpica de 20 kg (o de 45 lb).
    static func defaults(_ unit: MassUnit = .kilograms) -> [GymBar] { [GymBar(kind: .olympic, weight: standardWeight(.olympic, unit: unit))] }

    /// El peso habitual de cada tipo de barra, en `unit`.
    static func standardWeight(_ kind: Kind, unit: MassUnit = .kilograms) -> Double {
        switch (kind, unit) {
        case (.olympic, .kilograms): 20
        case (.ez, .kilograms): 10
        case (.technique, .kilograms), (.custom, .kilograms): 15
        case (.olympic, .pounds): 45
        case (.ez, .pounds): 25
        case (.technique, .pounds), (.custom, .pounds): 35
        }
    }

    var localizedName: String {
        switch kind {
        case .olympic: String(localized: "Olímpica", comment: "Barra olímpica")
        case .ez: String(localized: "Z", comment: "Barra Z (EZ)")
        case .technique: String(localized: "Técnica", comment: "Barra de técnica")
        case .custom: customName.isEmpty ? String(localized: "Barra") : customName
        }
    }
}

/// Un disco del gimnasio: si lo hay y cuántos pares (nil: alcanzan).
struct GymPlate: Codable, Hashable, Identifiable, Sendable {
    var weight: Double
    var isAvailable: Bool = true
    var pairs: Int?

    var id: Double { weight }

    /// Los discos del diseño: de 25 a 1.25 kg; en libras, los de un gimnasio en Estados Unidos (45 a 2.5 lb).
    static func defaults(_ unit: MassUnit = .kilograms) -> [GymPlate] { GymSetup.plateWeights(unit).map { GymPlate(weight: $0) } }
}

/// Lo que hay en un gimnasio, como valor `Sendable`: de aquí sale el `LoadEquipment` de cada tipo de carga.
/// Los números están en `unit` (la del gimnasio); `equipment(for:)` y `step(for:)` entregan kilos.
struct GymSetup: Hashable, Sendable {
    var bar: Double
    var plates: [PlateStock]
    var dumbbells: [Double]
    var machineStep: Double
    var hasWeightBelt: Bool
    var unit: MassUnit = .kilograms

    /// Lo de siempre: barra de 20 con discos de 25 a 1.25 sin límite, mancuernas de 2 a 50 de 2 en 2, máquinas de 2.5 en
    /// 2.5 y lastre. Es exactamente el redondeo que la app usaba antes de Gimnasios y discos.
    static let standard = GymSetup(bar: 20, plates: plateWeights(.kilograms).map { PlateStock(weight: $0) },
                                   dumbbells: stride(from: 2.0, through: 50, by: 2).map { $0 }, machineStep: 2.5,
                                   hasWeightBelt: true)

    /// Lo estándar en libras: barra de 45 con discos de 45, 35, 25, 10, 5 y 2.5 sin límite, mancuernas de 5 a 120 de 5 en
    /// 5, máquinas de 5 en 5 y lastre.
    static let standardPounds = GymSetup(bar: 45, plates: plateWeights(.pounds).map { PlateStock(weight: $0) },
                                         dumbbells: stride(from: 5.0, through: 120, by: 5).map { $0 }, machineStep: 5,
                                         hasWeightBelt: true, unit: .pounds)

    static func standard(for unit: MassUnit) -> GymSetup { unit == .pounds ? standardPounds : standard }

    /// Los discos que se ofrecen en Gimnasios y discos, del más pesado al más ligero.
    static func plateWeights(_ unit: MassUnit) -> [Double] {
        unit == .pounds ? [45, 35, 25, 10, 5, 2.5] : [25, 20, 15, 10, 5, 2.5, 1.25]
    }

    /// Los tipos de carga que se pueden hacer aquí: la barra si hay discos, las mancuernas si hay mancuernas. Máquinas,
    /// poleas y peso corporal siempre (Gimnasios y discos no dice si faltan).
    var availableLoads: Set<LoadKind> {
        var loads: Set<LoadKind> = [.machine, .cable, .bodyweight]
        if !plates.isEmpty { loads.insert(.barbell) }
        if !dumbbells.isEmpty { loads.insert(.dumbbells) }
        return loads
    }

    /// El paso del lastre (dominadas y fondos): 2.5 kg o 5 lb.
    private var beltStep: Double { unit == .pounds ? 5 : 2.5 }
    /// Lo más que ayuda una máquina asistida (kilos, en negativo).
    static let maxAssist: Double = 150

    /// Lo que existe para un tipo de carga (entra y sale en kilos).
    func equipment(for kind: LoadKind) -> LoadEquipment {
        let base: LoadEquipment = switch kind {
        case .barbell: .barbell(bar: bar, plates: plates)
        case .dumbbells: dumbbells.isEmpty ? .free : .dumbbells(available: dumbbells)
        case .cable, .machine: .stack(step: machineStep, minimum: 0, maximum: nil)
        // Con tu peso: la ayuda va en negativo (−25) y el lastre en positivo; sin cinturón de lastre, el máximo es tu peso.
        case .bodyweight: .stack(step: beltStep, minimum: -Self.maxAssist, maximum: hasWeightBelt ? nil : 0)
        }
        return .inUnit(base, unit)
    }

    /// Paso de la regla de peso, en kilos: el par de discos más ligero en barra, el salto de las mancuernas, el incremento
    /// de máquina (en libras: 5 lb = 2.26796185 kg).
    func step(for kind: LoadKind) -> Double {
        let value: Double = switch kind {
        case .barbell: (plates.map(\.weight).min()).map { $0 * 2 } ?? beltStep
        case .dumbbells: dumbbells.count > 1 ? dumbbells[1] - dumbbells[0] : (unit == .pounds ? 5 : 2)
        case .cable, .machine: machineStep
        case .bodyweight: beltStep
        }
        return unit.kilograms(value)
    }
}

/// El gimnasio activo, para el redondeo de toda la app. Se publica al abrir la app y cada vez que cambia el gimnasio o lo
/// que hay en él (`GymStore.publish`). Las pruebas lo aíslan con `ActiveGym.$scope.withValue(ActiveGym.Box()) { … }`.
enum ActiveGym {
    final class Box: Sendable {
        let value: Mutex<GymSetup>
        init(_ setup: GymSetup = .standard) { value = Mutex(setup) }
    }

    /// Un gimnasio activo propio de una tarea (pruebas en paralelo).
    @TaskLocal static var scope: Box?
    private static let shared = Box()

    static var setup: GymSetup { (scope ?? shared).value.withLock { $0 } }

    static func publish(_ setup: GymSetup) {
        (scope ?? shared).value.withLock { $0 = setup }
    }
}

/// Crear, elegir y borrar gimnasios.
@MainActor
enum GymStore {
    static func gyms(in context: ModelContext) -> [Gym] {
        (try? context.fetch(FetchDescriptor<Gym>(sortBy: [SortDescriptor(\.createdAt)]))) ?? []
    }

    static func active(in context: ModelContext) -> Gym? {
        let all = gyms(in: context)
        return all.first(where: \.isActive) ?? all.first
    }

    /// Lo que hay en el gimnasio activo (o lo estándar en la unidad elegida si no hay gimnasios).
    static func setup(in context: ModelContext) -> GymSetup { active(in: context)?.setup ?? .standard(for: WeightDisplay.unit) }

    /// Avisa al redondeo de la app.
    static func publish(context: ModelContext) {
        ActiveGym.publish(setup(in: context))
    }

    static func activate(_ gym: Gym, context: ModelContext) {
        for other in gyms(in: context) { other.isActive = other === gym }
        context.saveOrReport()
        publish(context: context)
    }

    /// "+ Nuevo": un gimnasio con lo estándar en la unidad elegida, ya activo.
    @discardableResult
    static func create(name: String, context: ModelContext, now: Date = .now, unit: MassUnit = WeightDisplay.unit) -> Gym {
        let gym = Gym(name: name.trimmingCharacters(in: .whitespacesAndNewlines), setup: .standard(for: unit))
        gym.createdAt = now
        context.insert(gym)
        activate(gym, context: context)
        return gym
    }

    static func delete(_ gym: Gym, context: ModelContext) {
        let wasActive = gym.isActive
        context.delete(gym)
        context.saveOrReport()
        if wasActive, let next = gyms(in: context).first { next.isActive = true }
        context.saveOrReport()
        publish(context: context)
    }

    /// Los dos gimnasios del diseño: "Del centro" (activo; sin discos de 1.25, mancuernas de 2 a 40, barra olímpica y Z) y
    /// "Casa" (pocos discos, mancuernas de 2.5 a 25 y sin lastre). Para la demo y las pruebas. En libras (`-cenitUnits lb`),
    /// los mismos en un gimnasio de Estados Unidos: "Del centro" con barra de 45 y Z de 25, discos de 45 a 2.5 y mancuernas
    /// de 5 a 100; "Casa" con barra de 35, pocos discos y mancuernas de 5 a 55.
    /// - Parameter publish: avisar al redondeo. La demo no lo hace: la app publica al terminar de prepararla (así
    ///   recorrer las demos en las pruebas no cambia el gimnasio de las demás).
    @discardableResult
    static func seedCanvas(in context: ModelContext, now: Date, publish: Bool = true,
                           unit: MassUnit = .kilograms) -> (center: Gym, home: Gym) {
        let pounds = unit == .pounds
        let center = Gym(name: String(localized: "Del centro", comment: "Nombre del gimnasio de ejemplo"), setup: .standard(for: unit))
        center.createdAt = now.addingTimeInterval(-86_400 * 200)
        center.bars = pounds ? [GymBar(kind: .olympic, weight: 45), GymBar(kind: .ez, weight: 25)]
            : [GymBar(kind: .olympic, weight: 20), GymBar(kind: .ez, weight: 10)]
        center.plates = GymPlate.defaults(unit).map { GymPlate(weight: $0.weight, isAvailable: pounds || $0.weight >= 2.5) }
        center.dumbbellMinimum = pounds ? 5 : 2
        center.dumbbellMaximum = pounds ? 100 : 40
        center.dumbbellStep = pounds ? 5 : 2
        center.isActive = true
        let home = Gym(name: String(localized: "Casa", comment: "Nombre del gimnasio de ejemplo"), setup: .standard(for: unit))
        home.createdAt = now.addingTimeInterval(-86_400 * 100)
        home.bars = [GymBar(kind: .olympic, weight: pounds ? 35 : 15)]
        let homePairs: [Double: Int] = pounds ? [45: 1, 25: 2, 10: 2, 5: 2] : [20: 1, 10: 2, 5: 2, 2.5: 2]
        home.plates = GymPlate.defaults(unit).map { plate in
            homePairs[plate.weight].map { GymPlate(weight: plate.weight, pairs: $0) } ?? GymPlate(weight: plate.weight, isAvailable: false)
        }
        home.dumbbellMinimum = pounds ? 5 : 2.5
        home.dumbbellMaximum = pounds ? 55 : 25
        home.dumbbellStep = pounds ? 5 : 2.5
        home.machineStep = pounds ? 10 : 5
        home.hasWeightBelt = false
        context.insert(center)
        context.insert(home)
        context.saveOrReport()
        if publish { self.publish(context: context) }
        return (center, home)
    }
}

enum GymSchema {
    static let models: [any PersistentModel.Type] = [Gym.self, UserProfile.self, AppSettings.self]
}

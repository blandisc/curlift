import Foundation
import SwiftData
import Synchronization
import Observation
import CenitCore
import CenitDesign

// Tú y Ajustes: el perfil y los ajustes de la app. Viven con los datos (y pasan a CloudKit con ellos); toda propiedad tiene
// valor por defecto. Hay uno de cada uno (`current(in)`).

/// "Tu nombre": nombre, foto, fecha de nacimiento, estatura, peso y objetivo.
@Model
final class UserProfile {
    var name: String = ""
    @Attribute(.externalStorage) var photoData: Data?
    var birthDate: Date?
    /// Estatura en centímetros y peso en kilos. Se usan para calorías y pulso. Con Apple Salud conectada vienen de Salud
    /// (`HealthProfileSync`) mientras el usuario no los cambie aquí.
    var heightCentimeters: Double?
    var bodyMassKilograms: Double?
    /// El objetivo (`TrainingFocus`). Nil: sin elegir.
    /// Es el mismo "¿Qué buscas?" de Antes de empezar (`InicioV1`): los dos leen y escriben este.
    var focusRaw: String?

    init() {}

    var focus: TrainingFocus? {
        get { focusRaw.flatMap(TrainingFocus.init(rawValue:)) }
        set { focusRaw = newValue?.rawValue }
    }

    /// La inicial del avatar de los encabezados (la primera letra del nombre). Vacía sin nombre: el avatar muestra el
    /// ícono de persona. La usan `TuAvatar` y cualquier pantalla que muestre al usuario.
    static func initial(of profile: UserProfile?) -> String {
        guard let name = profile?.name.trimmingCharacters(in: .whitespacesAndNewlines), let first = name.first else { return "" }
        return String(first).uppercased()
    }

    @MainActor
    static func current(in context: ModelContext) -> UserProfile {
        if let found = try? context.fetch(FetchDescriptor<UserProfile>()).first { return found }
        let created = UserProfile()
        context.insert(created)
        return created
    }
}

/// El objetivo de Tú (y de "¿Qué buscas?" en Antes de empezar).
enum TrainingFocus: String, CaseIterable, Identifiable, Sendable {
    case strength, muscle, health

    var id: String { rawValue }

    var localizedName: String {
        switch self {
        case .strength: String(localized: "Fuerza", comment: "Objetivo")
        case .muscle: String(localized: "Músculo", comment: "Objetivo")
        case .health: String(localized: "Salud y constancia", comment: "Objetivo")
        }
    }

    var detail: String {
        switch self {
        case .strength: String(localized: "Levantar más en los básicos")
        case .muscle: String(localized: "Más volumen, de 8 a 12 reps")
        case .health: String(localized: "Moverte seguido, sin complicarte")
        }
    }
}

/// Kilos o libras: `WeightUnit` de CenitCore (lo guardado siempre está en kilos; ver allá y `WeightDisplay`).
typealias MassUnit = WeightUnit

extension WeightUnit {
    /// La unidad de Foundation, para formatear con `Measurement` y para el entorno (`\.weightUnit`).
    var unit: UnitMass { self == .pounds ? .pounds : .kilograms }

    /// La de la región: libras en Estados Unidos, kilos en lo demás.
    static func regional(_ locale: Locale = .autoupdatingCurrent) -> MassUnit {
        locale.measurementSystem == .us ? .pounds : .kilograms
    }

    /// `-cenitUnits lb | kg` (demos y capturas): fuerza la unidad.
    static var launchOverride: MassUnit? {
        switch LaunchFlags.string("cenitUnits")?.lowercased() {
        case "lb", "lbs", "pounds", "libras": .pounds
        case "kg", "kilograms", "kilos": .kilograms
        default: nil
        }
    }
}

/// Ajustes de la app (pantalla Ajustes). El descanso por omisión y el calentamiento sugerido viven en `Preferences`,
/// que la sesión ya usa.
@Model
final class AppSettings {
    var massUnitRaw: String = MassUnit.kilograms.rawValue
    /// Sonido y vibración al terminar el descanso.
    var restEndSound: Bool = true
    var restEndVibration: Bool = true
    /// La pantalla no se apaga durante la sesión.
    var keepScreenOn: Bool = true
    /// Recordatorio diario para entrenar, en minutos desde la medianoche (7:00 = 420).
    var reminderEnabled: Bool = false
    var reminderMinutes: Int = 420

    init() {}

    var massUnit: MassUnit {
        get { MassUnit(rawValue: massUnitRaw) ?? .kilograms }
        set { massUnitRaw = newValue.rawValue }
    }

    /// El único; si no existe, se crea con la unidad de la región.
    @MainActor
    static func current(in context: ModelContext) -> AppSettings {
        if let found = try? context.fetch(FetchDescriptor<AppSettings>()).first { return found }
        let created = AppSettings()
        created.massUnit = .regional()
        context.insert(created)
        return created
    }
}

/// La unidad que se muestra en toda la app. **Una sola fuente: `AppSettings.massUnit`.** `UnitSettingsRoot` la publica
/// aquí (para el texto que se arma fuera de las vistas: `SessionText`, `FichaModel`, la Live Activity…) y en el entorno de
/// SwiftUI (`\.weightUnit`, que leen los componentes de CenitDesign). Leerla dentro de un `body` lo vuelve a dibujar
/// cuando cambia (`Observable`). Las pruebas la aíslan con `WeightDisplay.$scope.withValue(WeightDisplay.Box(.pounds))`.
enum WeightDisplay {
    final class Box: Observable, Sendable {
        private let registrar = ObservationRegistrar()
        private let storage: Mutex<MassUnit>

        init(_ unit: MassUnit = .kilograms) { storage = Mutex(unit) }

        var unit: MassUnit {
            registrar.access(self, keyPath: \.unit)
            return storage.withLock { $0 }
        }

        func set(_ unit: MassUnit) {
            guard storage.withLock({ $0 }) != unit else { return }
            registrar.withMutation(of: self, keyPath: \.unit) { storage.withLock { $0 = unit } }
        }
    }

    /// Una unidad propia de una tarea (pruebas en paralelo).
    @TaskLocal static var scope: Box?
    private static let shared = Box(MassUnit.launchOverride ?? .regional())

    static var unit: MassUnit { (scope ?? shared).unit }

    static func publish(_ unit: MassUnit) { (scope ?? shared).set(unit) }
}

/// Pesos en la unidad que se muestra, con `Measurement` y `FormatStyle` (`CenitFormat`). **Lo que entra es kilos**
/// (lo guardado); lo que sale, en `unit` (por omisión, la de `WeightDisplay`).
enum MassText {
    /// "20 kg", "135 lb"; con `sign`, "+10 kg" (lastre).
    static func string(_ kilograms: Double, unit: MassUnit = WeightDisplay.unit, sign: Bool = false,
                       locale: Locale = .autoupdatingCurrent) -> String {
        CenitFormat.mass(kilograms, unit: unit.unit, sign: sign, locale: locale)
    }

    /// El peso de una serie con su unidad: «ayuda 25 kg», «+10 kg», «34 kg»; `nil` con solo tu peso (van solo las reps). El
    /// formato compartido con el reloj (`BodyLoadFormat`).
    static func load(_ kilograms: Double, bodyweight: Bool, unit: MassUnit = WeightDisplay.unit,
                     locale: Locale = .autoupdatingCurrent) -> String? {
        BodyLoadFormat.mass(kilograms, unit: unit.unit, bodyweight: bodyweight, locale: locale)
    }

    /// Como `load`, pero con solo tu peso dice «tu peso».
    static func loadLabel(_ kilograms: Double, bodyweight: Bool, unit: MassUnit = WeightDisplay.unit,
                          locale: Locale = .autoupdatingCurrent) -> String {
        BodyLoadFormat.label(kilograms, unit: unit.unit, bodyweight: bodyweight, locale: locale)
    }

    /// Solo el número ("34", "135"; con `sign`, "+10").
    static func number(_ kilograms: Double, unit: MassUnit = WeightDisplay.unit, sign: Bool = false,
                       locale: Locale = .autoupdatingCurrent) -> String {
        CenitFormat.weight(kilograms, unit: unit.unit, sign: sign, locale: locale)
    }

    /// Un peso redondeado a entero en la unidad que se muestra ("92 lb", no "92.6 lb"): para lo estimado (el 1RM).
    static func whole(_ kilograms: Double, unit: MassUnit = WeightDisplay.unit, locale: Locale = .autoupdatingCurrent) -> String {
        string(unit.kilograms(unit.value(kilograms).rounded()), unit: unit, locale: locale)
    }

    /// Solo el número, redondeado a entero en la unidad que se muestra ("92").
    static func wholeNumber(_ kilograms: Double, unit: MassUnit = WeightDisplay.unit, locale: Locale = .autoupdatingCurrent) -> String {
        number(unit.kilograms(unit.value(kilograms).rounded()), unit: unit, locale: locale)
    }

    /// Lo escrito en la unidad que se muestra (teclado, campo), en kilos para guardar, sin redondear.
    static func kilograms(_ shown: Double, unit: MassUnit = WeightDisplay.unit) -> Double { unit.kilograms(shown) }

    /// Lo escrito en un campo que mostraba `current`: si es el mismo número que se veía (132.3 lb de 60 kg), se queda lo
    /// guardado (60 kg, sobre los discos); si cambió, el número nuevo en kilos.
    static func edited(_ shown: Double, current kilograms: Double, unit: MassUnit = WeightDisplay.unit,
                       plates: MassUnit = ActiveGym.setup.unit) -> Double {
        shown == self.shown(kilograms, unit: unit, plates: plates) ? kilograms : unit.kilograms(shown)
    }

    /// Kilos en la unidad que se muestra (para editar un número), limpio en esa unidad: con discos en otra unidad, a una
    /// décima (60 kg con discos de kilos y la app en libras: 132.3, no 132.27735).
    static func shown(_ kilograms: Double, unit: MassUnit = WeightDisplay.unit, plates: MassUnit = ActiveGym.setup.unit) -> Double {
        unit.displayValue(kilograms, plates: plates)
    }

    /// Un valor que **ya está en `unit`** (los discos de un gimnasio en libras: 45, 2.5): "45 lb", "1.25 kg".
    static func native(_ value: Double, unit: MassUnit, locale: Locale = .autoupdatingCurrent) -> String {
        Measurement(value: value, unit: unit.unit).formatted(
            .measurement(width: .abbreviated, usage: .asProvided, numberFormatStyle: .number.precision(.fractionLength(0...2)))
            .locale(locale))
    }

    /// Solo el número de un valor que ya está en su unidad ("45", "1.25").
    static func nativeNumber(_ value: Double, locale: Locale = .autoupdatingCurrent) -> String {
        value.formatted(.number.precision(.fractionLength(0...2)).locale(locale))
    }

    /// El incremento de una regla ("+2.5 kg"). Las reglas guardan kilos; en libras se muestra como se siente en un gimnasio
    /// en libras, de 2.5 en 2.5 lb (2.5 kg → "+5 lb", 5 kg → "+10 lb"), porque el peso de la sesión se redondea a esos discos.
    static func increment(_ kilograms: Double, unit: MassUnit = WeightDisplay.unit, locale: Locale = .autoupdatingCurrent) -> String {
        guard unit == .pounds else { return string(kilograms, unit: unit, sign: true, locale: locale) }
        let pounds = max(2.5, (unit.value(kilograms) / 2.5).rounded() * 2.5)
        return string(unit.kilograms(pounds), unit: unit, sign: true, locale: locale)
    }

    /// Lo levantado en una sesión: "8.4 t" en kilos; en libras, "18,520 lb" (no hay toneladas cortas en el gimnasio).
    static func volume(_ kilograms: Double, unit: MassUnit = WeightDisplay.unit, locale: Locale = .autoupdatingCurrent) -> String {
        if unit == .pounds { return whole(kilograms, unit: unit, locale: locale) }
        return Measurement(value: kilograms / 1000, unit: UnitMass.metricTons)
            .formatted(.measurement(width: .abbreviated, usage: .asProvided, numberFormatStyle: .number.precision(.fractionLength(1)))
                .locale(locale))
    }

    /// El símbolo ("kg", "lb").
    static func symbol(_ unit: MassUnit = WeightDisplay.unit) -> String { CenitFormat.symbol(unit.unit) }
}

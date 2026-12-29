import SwiftUI
import SwiftData
import CenitCore
import CenitDesign

// Lo que enseñan la zona del Inicio y sus hojas, ya calculado. La ficha y su hoja leen de aquí: por eso dicen el mismo número.

// MARK: - Tu peso, por semana

/// Tu peso como el promedio de cada semana: un día de más o de menos no lo mueve. El número grande es el de esta semana y el cambio
/// es contra la primera, con los mismos redondeos que se leen.
struct HoyWeeklyWeight: Equatable {
    struct Week: Equatable {
        /// El lunes.
        var start: Date
        /// En kilos, ya redondeado a una décima de la unidad que se ve.
        var kilograms: Double
    }

    /// De la más vieja a la más nueva; siempre hay una.
    let weeks: [Week]
    /// La escala nunca abarca menos de 3 kg: medio kilo se ve como medio kilo.
    static let least = 3.0

    init?(_ readings: [BodyMassReading], now: Date, unit: MassUnit = WeightDisplay.unit) {
        let calendar = WeekPlan.calendar
        let byWeek = Dictionary(grouping: readings.filter { $0.date <= now }) { calendar.dateInterval(of: .weekOfYear, for: $0.date)?.start ?? $0.date }
        weeks = byWeek.sorted { $0.key < $1.key }.map { start, all in
            let average = all.reduce(0) { $0 + $1.kilograms } / Double(all.count)
            return Week(start: start, kilograms: unit.kilograms((unit.value(average) * 10).rounded() / 10))
        }
        if weeks.isEmpty { return nil }
    }

    var latest: Double { weeks[weeks.count - 1].kilograms }
    var first: Double { weeks[0].kilograms }
    /// Nil con una sola semana: todavía no hay contra qué comparar.
    var change: Double? { weeks.count > 1 ? latest - first : nil }

    var low: Double { weeks.map(\.kilograms).min() ?? 0 }
    var high: Double { weeks.map(\.kilograms).max() ?? 0 }
    /// Lo que abarca la gráfica.
    var scale: ClosedRange<Double> {
        let middle = (low + high) / 2, half = max(Self.least, high - low) / 2
        return (middle - half)...(middle + half)
    }

    /// El lugar de cada semana (0 a 1) y su valor.
    var places: [(at: CGFloat, value: Double)] {
        let span = max(1, weeks[weeks.count - 1].start.timeIntervalSince(weeks[0].start))
        return weeks.map { (weeks.count > 1 ? CGFloat($0.start.timeIntervalSince(weeks[0].start) / span) : 1, $0.kilograms) }
    }

    /// «−1.2 desde sep», «Igual desde sep»; con una sola semana, «Esta semana».
    func changed(since: String, unit: Bool = false) -> String {
        guard let change else { return String(localized: "Esta semana") }
        guard abs(change) >= BodyWeightData.sameWeight else { return String(localized: "Igual \(since)", comment: "Tu peso sin cambio: Igual desde sep") }
        return "\(unit ? MassText.string(change, sign: true) : MassText.number(change, sign: true)) \(since)"
    }

    var since: String { String(localized: "desde \(BodyWeightData.month(weeks[0].start))", comment: "Inicio, muy corto bajo un número: desde sep, desde 7 dic") }

    /// «Semana del 14 dic».
    func week(_ index: Int) -> String {
        String(localized: "Semana del \(HoyStrengthCard.day(weeks[min(max(0, index), weeks.count - 1)].start))", comment: "Tu peso, al recorrer la gráfica: Semana del 14 dic")
    }
}

// MARK: - Sin datos

/// Qué va a aparecer en cada lugar cuando todavía no hay nada. Las fichas nunca se cambian por una bienvenida ni enseñan un
/// cero.
enum HoyEmpty {
    static var marks: String { String(localized: "Aparecen al anotar tus pesos", comment: "Tus marcas en el Inicio, sin ejercicios con peso todavía") }
    static var marksLong: String { String(localized: "Cada ejercicio con peso que anotes aparece aquí, con su línea y sus récords.", comment: "La hoja de Tus marcas, sin ejercicios con peso todavía") }
    static var weight: String { String(localized: "Anota tu peso o conecta Salud") }
    static var series: String { String(localized: "Lo que entrenes esta semana aparece aquí.") }
    static var history: String { String(localized: "Cada día que entrenes aparece aquí", comment: "Historial en el Inicio y en su hoja, sin entrenamientos todavía") }
    /// En la franja, en un tercio del ancho.
    static var days: String { String(localized: "Tus días aparecen aquí", comment: "El historial en la franja del Inicio, sin entrenamientos todavía") }
}

// MARK: - Todo junto

/// Lo que enseñan la zona y sus hojas.
@MainActor
struct HoyFacts {
    let now: Date
    let panorama: HoyPanorama
    let series: HoySeries
    /// Esta semana, con el entrenamiento abierto.
    let week: [HoyPatchDay]
    let weight: HoyWeeklyWeight?
    let weightLoaded: Bool
    let inSession: Bool
    let routines: [Routine]
    let workouts: [Workout]
    /// El programa que sigues y la semana en que vas.
    let program: HoyProgress.ProgramTile?
    let programID: String?
    /// La rutina de hoy y la que sigue.
    let todayKey: String?
    let next: (key: String, label: String)?

    var said: (number: String, detail: String) { panorama.weekSaid(inSession: inSession) }

    func mark(_ id: String) -> HoyLiftMark? { panorama.marks.first { $0.id == id } }
    /// Los récords de un ejercicio, del más nuevo al más viejo.
    func records(_ id: String) -> [HoyPanorama.Record] { panorama.records.filter { $0.exercise == id } }
    /// El récord más reciente de todos: el único que va en dorado.
    func isLatest(_ record: HoyPanorama.Record?) -> Bool { record != nil && record?.id == panorama.records.first?.id }

    /// «Récord hoy», «Récord 12 dic»; sin récords, «Desde 14 sep»; con un solo día, ese día.
    func when(_ mark: HoyLiftMark) -> String {
        guard let record = records(mark.id).first else {
            if mark.isSingle, let only = mark.points.first { return short(only.date).sentenceCased }
            return String(localized: "Desde \(HoyStrengthCard.day(mark.points.first?.date ?? now))", comment: "Tus marcas, sin récord en ese ejercicio: Desde 14 sep")
        }
        return String(localized: "Récord \(short(record.date))", comment: "Tus marcas, bajo el nombre: Récord hoy, Récord 12 dic")
    }

    /// «hoy», «ayer», «12 dic».
    func short(_ date: Date) -> String {
        let calendar = WeekPlan.calendar
        let days = calendar.dateComponents([.day], from: calendar.startOfDay(for: date), to: calendar.startOfDay(for: now)).day ?? 0
        return days <= 0 ? String(localized: "hoy", comment: "Récord de hoy") : days == 1 ? String(localized: "ayer", comment: "Récord de ayer") : HoyStrengthCard.day(date)
    }

    /// «Hoy», «Ayer», «Jueves 24 dic».
    func long(_ date: Date) -> String {
        let calendar = WeekPlan.calendar
        let days = calendar.dateComponents([.day], from: calendar.startOfDay(for: date), to: calendar.startOfDay(for: now)).day ?? 0
        return days <= 0 ? String(localized: "Hoy") : days == 1 ? String(localized: "Ayer") : HoyDaySheet.title(date)
    }

    func routine(_ key: String) -> Routine? { routines.first { $0.key == key } }

    /// Los músculos que tu semana trae, del que más al que menos: nadie lee un cero.
    var muscles: [HoySeries.Row] { series.rows.filter { $0.total > 0 }.reversed() }
}

extension HoyLiftMark {
    /// Lo que cambió, con su unidad; «Igual» si no se movió. Con un solo día, «Primera vez», o «Solo un día» si ya lo hacías antes.
    func change(to value: Double) -> String {
        if isSingle {
            return hasOlder ? String(localized: "Solo un día", comment: "Tus marcas: lo hiciste una vez en tres meses, y antes también")
                : String(localized: "Primera vez", comment: "Tus marcas: un ejercicio con un solo día registrado")
        }
        guard let changed = changed(to: value) else { return String(localized: "Igual", comment: "Tus marcas: el peso no cambió") }
        return "\(changed) \(symbol)"
    }

    /// El lugar de cada sesión (0 a 1) y su valor. `last`: lo que vale hoy mientras el récord nuevo sube.
    func places(last: Double? = nil) -> [(at: CGFloat, value: Double)] {
        guard let start = points.first?.date, let end = points.last?.date else { return [] }
        let span = end.timeIntervalSince(start)
        var places = points.map { (at: span > 0 ? CGFloat($0.date.timeIntervalSince(start) / span) : 1, value: $0.value) }
        if let last { places[places.count - 1].value = last }
        return places
    }

    /// Una repetición pesa en la gráfica lo que un kilo.
    var spread: Double { max(1, (points.map(\.value).max() ?? 0) - first) }
}

/// Lo que hacen las hojas y no es abrir otra: lo pone el Inicio.
@MainActor
struct HoyStageActions {
    var start: (Routine) -> Void = { _ in }
    var resume: () -> Void = {}
    /// Empuja una pantalla de Entrenar.
    var push: (EntrenarRoute) -> Void = { _ in }
    var create: () -> Void = {}
    var bringPlan: () -> Void = {}
    /// Registrar un entrenamiento de otro día.
    var log: () -> Void = {}
    /// Tu cuerpo completo: grasa, IMC y Salud.
    var body: () -> Void = {}
    /// Tu fuerza completa y tu racha con su pausa.
    var strength: () -> Void = {}
    var streak: () -> Void = {}
    /// Tus series de cada semana, con la meta por músculo.
    var weekly: () -> Void = {}
    /// Elige un día de esta semana en las tarjetas de arriba.
    var show: (Date) -> Void = { _ in }
}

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
    /// La última medición para Anotar peso, sin promediar ni redondear.
    let lastReading: Double
    /// La escala nunca abarca menos de 3 kg: medio kilo se ve como medio kilo.
    static let least = 3.0

    init?(_ readings: [BodyMassReading], now: Date, unit: MassUnit = WeightDisplay.unit) {
        let calendar = WeekPlan.calendar
        let available = readings.filter { $0.date <= now }
        guard let last = available.max(by: { $0.date < $1.date }) else { return nil }
        lastReading = last.kilograms
        let byWeek = Dictionary(grouping: available) { calendar.dateInterval(of: .weekOfYear, for: $0.date)?.start ?? $0.date }
        weeks = byWeek.sorted { $0.key < $1.key }.map { start, all in
            let average = all.reduce(0) { $0 + $1.kilograms } / Double(all.count)
            return Week(start: start, kilograms: unit.kilograms((unit.value(average) * 10).rounded() / 10))
        }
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
    var canLogWeight: Bool { weightLoaded || weight != nil }
    let inSession: Bool
    let routines: [Routine]
    let workouts: [Workout]
    /// El programa que sigues y la semana en que vas.
    let program: HoyProgress.ProgramTile?
    let programID: String?
    /// La rutina de hoy y la que sigue.
    let todayKey: String?
    let next: (key: String, label: String)?

    // Una vez por instantánea, al primer uso. El historial largo no retrasa la portada.
    private let sheets = SheetData()
    var snapshot: ObjectIdentifier { ObjectIdentifier(sheets) }

    // Un bloque por cuadro. Solo datos de esta instantánea, nunca vistas ni consultas nuevas.
    func prepareSheets(whileIdle idle: () -> Bool) async {
        guard !sheets.prepared else { return }
        func ready() async -> Bool {
            await HoyFrame.next()
            return !Task.isCancelled && idle()
        }
        guard await ready() else { return }
        _ = weightPoints
        guard await ready() else { return }
        _ = said
        _ = parts
        guard await ready() else { return }
        _ = grouped
        for mark in panorama.marks {
            guard await ready() else { return }
            _ = points(mark)
            _ = positions(mark)
        }
        if sheets.months == nil {
            guard await ready() else { return }
            let next = HoyMonth.batch(self)
            while sheets.months == nil {
                guard await ready() else { return }
                sheets.months = next()
            }
        }
        sheets.prepared = true
    }
    @MainActor private final class SheetData {
        var prepared = false
        var months: [HoyMonth]?
        var said: (number: String, detail: String)?
        var weightPoints: [HoyChart.Point]?
        var parts: [Part]?
        var grouped: [String: [HoyPanorama.Record]]?
        var points: [String: [HoyChart.Point]] = [:]
        var positions: [String: [Date: Int]] = [:]
    }

    struct Part: Identifiable {
        var title: String
        var days: [HoyPatchDay]
        var id: String { title }
    }

    var months: [HoyMonth] {
        if let value = sheets.months { return value }
        let value = HoyMonth.all(self)
        sheets.months = value
        return value
    }

    var said: (number: String, detail: String) {
        if let value = sheets.said { return value }
        let value = panorama.weekSaid(inSession: inSession)
        sheets.said = value
        return value
    }

    var weightPoints: [HoyChart.Point] {
        if let value = sheets.weightPoints { return value }
        let value = weight?.weeks.map { HoyChart.Point(date: $0.start, value: $0.kilograms) } ?? []
        sheets.weightPoints = value
        return value
    }

    var parts: [Part] {
        if let value = sheets.parts { return value }
        let days = week.filter { !$0.isEmpty }
        let value = [Part(title: String(localized: "Hecho", comment: "Tu semana: lo ya entrenado"), days: days.filter { !$0.isAhead }),
                Part(title: String(localized: "Hoy"), days: days.filter { $0.isAhead && $0.isToday }),
                Part(title: String(localized: "Falta", comment: "Tu semana: lo que viene"), days: days.filter { $0.isAhead && !$0.isToday })].filter { !$0.days.isEmpty }
        sheets.parts = value
        return value
    }

    var grouped: [String: [HoyPanorama.Record]] {
        if let value = sheets.grouped { return value }
        let value = Dictionary(grouping: panorama.records, by: \.exercise)
        sheets.grouped = value
        return value
    }

    func points(_ mark: HoyLiftMark) -> [HoyChart.Point] {
        if let value = sheets.points[mark.id] { return value }
        let gold = records(mark.id).first?.date
        let value = mark.points.map { HoyChart.Point(date: $0.date, value: $0.value, isRecord: $0.isRecord, isGold: $0.date == gold) }
        sheets.points[mark.id] = value
        return value
    }

    func positions(_ mark: HoyLiftMark) -> [Date: Int] {
        if let value = sheets.positions[mark.id] { return value }
        let value = Dictionary(mark.points.enumerated().map { ($1.date, $0) }, uniquingKeysWith: { first, _ in first })
        sheets.positions[mark.id] = value
        return value
    }

    func mark(_ id: String) -> HoyLiftMark? { panorama.marks.first { $0.id == id } }
    /// Los récords de un ejercicio, del más nuevo al más viejo.
    func records(_ id: String) -> [HoyPanorama.Record] { grouped[id] ?? [] }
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
    var muscles: [HoySeries.Row] { series.byVolume }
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
    private var extent: Double { (points.map(\.value).max() ?? 0) - low }
    var spread: Double { max(1, extent) }

    func lineFrame(in row: CGRect, scale: Double) -> CGRect {
        let span = extent
        let height = row.height * CGFloat(span / max(1, span, scale))
        return CGRect(x: row.minX, y: span == 0 ? row.midY : row.maxY - height, width: row.width, height: height)
    }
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
    /// Elige un día de esta semana en las tarjetas de arriba.
    var show: (Date) -> Void = { _ in }
}

import Foundation
import SwiftData
import SwiftUI
import CenitCore
import CenitDesign
import CenitInsights

/// Lo que muestra Tu progreso, calculado de lo guardado. La lógica pura vive en `CenitCore` (`StrengthTrend`,
/// `RecordTimeline`, `WeeklySetAverage`, `ProgressPeriod`); aquí se juntan los datos y se arma el texto.
@MainActor
struct ProgresoData {
    /// "Tu fuerza": press banca, sentadilla, peso muerto y dominadas (los que tengan marca).
    static let strengthLifts = ["bench-press", "squat", "deadlift", "pull-up"]
    /// Tu fuerza en dominadas cuenta el cuerpo (biomecánica: la carga es el cuerpo más el lastre). Un peso de referencia fijo,
    /// para que cambiar de peso no mueva tu fuerza y no haya que esperar a Salud.
    nonisolated static let strengthBodyLoad = ["pull-up": 75.0]
    /// Récords recientes que caben.
    static let recentCount = 3
    /// Semanas de "Series por semana".
    static let weeklyWeeks = 12

    let now: Date
    let period: ProgressPeriod
    let start: Date
    let firstDate: Date?
    let sessionCount: Int
    let strength: StrengthTrend
    let records: [RecordTimeline<PersistentIdentifier, TrainingType>.Highlight]
    /// Cuántos récords hay en el periodo: todos, no los que caben en `records` (la tarjeta decía «2 en 3 meses» y su ficha
    /// «3 este mes»). La tarjeta, su ficha y Tus récords dicen este número.
    let recordCount: Int
    /// Los de hoy, todos (`records` trae uno por sesión).
    let todayRecords: [RecordTimeline<PersistentIdentifier, TrainingType>.Highlight]
    let latestHighlight: RecordTimeline<PersistentIdentifier, TrainingType>.Highlight?
    let weekly: WeeklySetAverage<MuscleRegion>
    /// Las series de las 12 semanas de antes de estas, alineadas con `weeklyColumns`.
    let weeklyPrevious: [Double]
    /// "Series por semana": las de las últimas 12 semanas (la última es la en curso). No depende del periodo.
    let weeklyTotals: WeeklySetTotals
    let goal: Int
    /// Nombre (en el idioma de la app) y si es con lastre, por id de ejercicio.
    private let exercises: [String: (name: String, bodyweight: Bool, pair: Bool)]
    /// El ejercicio de "Tu fuerza" que lleva más sesiones sin mejorar (`StagnationRule`), para la frase de abajo. Nil si
    /// ninguno está estancado.
    let stagnation: StagnationInsightInput?

    init(now: Date, period: ProgressPeriod, workouts: [Workout], goal: Int) {
        let calendar = WeekPlan.calendar
        let finished = workouts.filter { $0.endedAt != nil && $0.startedAt <= now }.sorted { $0.startedAt < $1.startedAt }
        let values = WorkoutDigest.values(of: finished)
        let logged = values.map(\.logged)
        // Nombre, lastre y músculo de cada ejercicio con series (del catálogo, una sola lectura).
        let keys = Set(values.lazy.flatMap(\.sets).compactMap(\.exerciseKey))
        let catalog = finished.first?.modelContext.flatMap { try? $0.fetch(FetchDescriptor<Exercise>()) } ?? []
        var exercises: [String: (name: String, bodyweight: Bool, pair: Bool)] = [:]
        var muscles: [String: MuscleRegion] = [:]
        for exercise in catalog where keys.contains(exercise.key) && exercises[exercise.key] == nil {
            exercises[exercise.key] = (exercise.localizedName, exercise.isBodyweight, PairedDumbbells.isPair(exercise))
            muscles[exercise.key] = exercise.muscle.region
        }
        self.now = now
        self.period = period
        self.goal = goal
        self.exercises = exercises
        sessionCount = finished.count
        firstDate = finished.first?.startedAt
        start = period.start(endingAt: now, firstDate: firstDate, calendar: calendar)
        strength = StrengthTrend(workouts: logged, lifts: Self.strengthLifts, start: start, end: now, step: period.sampleStep,
                                 calendar: calendar, bodyLoad: Self.strengthBodyLoad)
        let timeline = WorkoutDigest.timeline(of: finished)
        records = timeline.recent(since: start, limit: Self.recentCount)
        let monthStart = calendar.dateInterval(of: .month, for: now)?.start ?? now
        let monthly = timeline.highlights(since: monthStart)
        recordCount = timeline.highlights(since: start).count
        let today = calendar.startOfDay(for: now)
        todayRecords = monthly.filter { $0.date >= today }
        // Si el último récord es de otro mes, pedir solo su fecha. En un empate conservar el orden de highlights.
        latestHighlight = monthly.first ?? timeline.entries.last.flatMap { timeline.highlights(since: $0.date).first }
        weekly = WeeklySetAverage(workouts: logged, muscles: MuscleRegion.allCases, start: start, end: now) { muscles[$0] }
        // La misma selección que Series por músculo, también para movilidad y series sin ejercicio.
        let tracked = Set(catalog.lazy.filter { keys.contains($0.key) && !$0.seriesShares.isEmpty }.map(\.key))
        let counted = values.filter { $0.startedAt < now }.map { value in
            var workout = value
            workout.sets.removeAll { set in
                guard let key = set.exerciseKey else { return true }
                return !tracked.contains(key)
            }
            return workout.logged
        }
        weeklyTotals = WeeklySetTotals(workouts: counted, weeks: Self.weeklyWeeks, today: now, calendar: calendar)
        // Las mismas semanas del periodo anterior, para comparar.
        let both = WeeklySetTotals(workouts: counted, weeks: Self.weeklyWeeks * 2, today: now, calendar: calendar)
        weeklyPrevious = both.weeks.prefix(Self.weeklyWeeks).map { Double($0.sets) }
        let index = ExerciseHistoryIndex(workouts: finished)
        let stalled = strength.lifts.compactMap { key in StagnationRule.current(index.logs(key), of: key, now: now).map { (key, $0) } }
            .max { ($0.1.sessions, $0.1.lastImprovement) < ($1.1.sessions, $1.1.lastImprovement) }
        stagnation = stalled.map { key, value in
            StagnationInsightInput(exercise: exercises[key]?.name ?? key, stagnation: value, isBodyweight: exercises[key]?.bodyweight ?? false)
        }
    }

    /// Una sesión guardada como la lee `CenitCore`: sus series en el orden en que se hicieron.
    static func logged(_ workout: Workout) -> LoggedWorkout<PersistentIdentifier, TrainingType> {
        WorkoutDigest.value(of: workout).logged
    }

    /// Varias sesiones de una vez (lo guardado sale de `WorkoutDigest`, sin volver a leer cada serie).
    static func logged(_ workouts: [Workout]) -> [LoggedWorkout<PersistentIdentifier, TrainingType>] {
        WorkoutDigest.logged(workouts)
    }

    func name(of exerciseID: String) -> String { exercises[exerciseID]?.name ?? exerciseID }
    func isBodyweight(_ exerciseID: String) -> Bool { exercises[exerciseID]?.bodyweight ?? false }

    // MARK: Cabecera

    /// "Desde marzo de 2024 · 214 sesiones".
    var headerLine: String {
        guard let firstDate else { return String(localized: "Todavía no hay sesiones") }
        let since = firstDate.formatted(.dateTime.month(.wide).year())
        return String(localized: "Desde \(since) · \(sessionCount) sesiones", comment: "Progreso: desde cuándo y cuántas sesiones")
    }

    // MARK: Récords

    /// "23 récords en 3 meses", en la tarjeta (VoiceOver) y arriba de su ficha. Nil sin ninguno.
    var recordsLine: String? { recordCount > 0 ? String(localized: "\(recordCount) récords en 3 meses") : nil }

    // MARK: Tu fuerza

    /// "+12 %".
    var strengthNumber: String {
        guard let change = strength.change else { return String(localized: "–", comment: "Sin dato de Salud") }
        return change.formatted(.percent.precision(.fractionLength(0)).sign(strategy: .always(includingZero: false)))
    }

    /// " en 3 meses", " en un año", " desde marzo de 2024".
    var periodSpan: String {
        switch period {
        case .month: String(localized: "en un mes", comment: "Tu fuerza +12 % en un mes")
        case .threeMonths: String(localized: "en 3 meses", comment: "Tu fuerza +12 % en 3 meses")
        case .year: String(localized: "en un año", comment: "Tu fuerza +12 % en un año")
        case .all:
            String(localized: "desde \(start.formatted(.dateTime.month(.wide).year()))", comment: "Tu fuerza +40 % desde marzo de 2024")
        }
    }

    /// Desde cuándo se mide el cambio: «en 3 meses» solo cuando hay tres meses; si empezaste después, desde qué día.
    var strengthSpan: String {
        guard period == .threeMonths, let first = strength.points.first?.date,
              let full = WeekPlan.calendar.date(byAdding: .weekOfYear, value: -Self.fullWeeks, to: now), first > full else { return periodSpan }
        return String(localized: "desde el \(first.formatted(.dateTime.day().month(.abbreviated)))")
    }

    /// Semanas de curva desde las que ya son «3 meses».
    static let fullWeeks = 11

    /// "Promedio de cuánto subieron tus marcas en press banca, sentadilla, peso muerto y dominadas."
    var strengthSentence: String {
        guard !strength.lifts.isEmpty else {
            return String(localized: "Aparece cuando tengas marcas de press banca, sentadilla, peso muerto o dominadas.")
        }
        let names = strength.lifts.map { name(of: $0).lowercased(with: .autoupdatingCurrent) }.formatted(.list(type: .and))
        return String(localized: "Promedio de cuánto subieron tus marcas en \(names).", comment: "Tu fuerza: qué promedia")
    }

    /// El `aria-label` del diseño: "Tu fuerza subió 12 por ciento en 3 meses".
    var strengthAccessibility: String {
        guard let change = strength.change else { return strengthSentence }
        let percent = abs(change).formatted(.percent.precision(.fractionLength(0)))
        if change > 0.005 { return String(localized: "Tu fuerza subió \(percent) \(strengthSpan)") }
        if change < -0.005 { return String(localized: "Tu fuerza bajó \(percent) \(strengthSpan)") }
        return String(localized: "Tu fuerza se mantuvo \(strengthSpan)")
    }

    /// La curva como índice: el punto de partida vale 100 ("julio = 100"), así se lee en % sin ejes.
    var strengthIndex: [Double] {
        guard let first = strength.points.first?.value, first > 0 else { return [] }
        return strength.points.map { $0.value / first * 100 }
    }

    /// El mes del punto de partida, a media frase: "julio", "July".
    var strengthStartMonth: String {
        (strength.points.first?.date ?? start).formatted(.dateTime.month(.wide)).dateInSentence
    }

    /// "desde julio" (Cómo vas): el mes del punto de partida.
    var sinceStart: String {
        String(localized: "desde \(strengthStartMonth)", comment: "Tu fuerza +19 % desde julio")
    }

    /// La raya de partida: "julio = 100".
    var baselineLabel: String {
        String(localized: "\(strengthStartMonth) = 100", comment: "La raya de partida de Tu fuerza: julio = 100").sentenceCased
    }

    /// El punto de hoy: "119 hoy".
    var endLabel: String? {
        guard let last = strengthIndex.last else { return nil }
        return String(localized: "\(Int(last.rounded())) hoy", comment: "El punto de hoy en Tu fuerza: 119 hoy")
    }

    // MARK: Series de cada semana

    /// "promedio 46" (las semanas completas).
    var weeklyAverageText: String? {
        weeklyTotals.average.map { String(localized: "promedio \(Int($0.rounded()))", comment: "Series por semana: promedio 46") }
    }

    /// Hacen falta dos semanas con series para comparar: con una, la gráfica era una barra y once ceros.
    var comparesWeeklySets: Bool { weeklyTotals.weeks.count { $0.sets > 0 } > 1 }

    /// Las columnas: solo la semana en curso lleva su cifra al abrir.
    var weeklyColumns: [WeekColumns.Week] {
        let weeks = weeklyTotals.weeks
        return weeks.enumerated().map { index, week in
            let state: WeekColumns.State = index == weeks.count - 1 ? .current : .past
            let date = week.start.formatted(.dateTime.day().month(.abbreviated))
            let label = state == .current
                ? String(localized: "Esta semana, en curso: \(week.sets) series", comment: "VoiceOver de la semana en curso")
                : String(localized: "Semana del \(date): \(week.sets) series", comment: "VoiceOver de una semana: Semana del 12 oct: 46 series")
            return WeekColumns.Week(id: index, value: Double(week.sets), valueText: week.sets.formatted(), state: state,
                                    accessibilityLabel: label)
        }
    }

    /// Bajo las columnas: los meses donde empiezan y "Esta semana".
    func weeklyAxis(from firstWeek: Int) -> [String] {
        var months: [String] = []
        for week in weeklyTotals.weeks.dropFirst(firstWeek).dropLast() {
            let month = week.start.formatted(.dateTime.month(.abbreviated)).sentenceCased
            if months.last != month { months.append(month) }
        }
        return Array(months.suffix(3)) + [String(localized: "Esta semana")]
    }

    /// Las fechas bajo la curva: los meses (o los años) y "hoy" al final.
    var curveLabels: [String] {
        let calendar = WeekPlan.calendar
        guard let first = strength.points.first?.date else { return [] }
        var months: [Date] = [first]
        var cursor = calendar.date(from: calendar.dateComponents([.year, .month], from: first)) ?? first
        // El mes de hoy no lleva etiqueta: ahí va "hoy".
        let thisMonth = calendar.date(from: calendar.dateComponents([.year, .month], from: now)) ?? now
        while let next = calendar.date(byAdding: .month, value: 1, to: cursor), next < thisMonth {
            months.append(next)
            cursor = next
        }
        var labels: [String]
        switch period {
        case .month, .threeMonths:
            labels = months.map { $0.formatted(.dateTime.month(.wide)).sentenceCased }
        case .year, .all:
            let spanMonths = months.count
            if spanMonths > 18 {
                var years: [Int] = []
                for date in months {
                    let year = calendar.component(.year, from: date)
                    if !years.contains(year) { years.append(year) }
                }
                labels = years.map { String($0) }
            } else {
                labels = months.enumerated().filter { $0.offset % 3 == 0 }.map { $0.element.formatted(.dateTime.month(.abbreviated)).sentenceCased }
            }
        }
        // "hoy" ocupa el lugar del último si está muy cerca.
        if labels.count > 4 { labels = Array(labels.prefix(4)) }
        return labels + [String(localized: "hoy")]
    }

    // MARK: Récords recientes

    /// «100 kg · 6 reps», «2× 34 kg · 10 reps».
    func mark(_ performance: SetPerformance, of exerciseID: String) -> String {
        FinText.performance(performance, bodyweight: isBodyweight(exerciseID), pair: exercises[exerciseID]?.pair ?? false)
    }

    func value(_ record: RecordTimeline<PersistentIdentifier, TrainingType>.Highlight) -> String {
        mark(record.performance, of: record.exerciseID)
    }

    /// "hoy", "hace 4 días".
    func when(_ date: Date) -> String {
        let calendar = WeekPlan.calendar
        let days = calendar.dateComponents([.day], from: calendar.startOfDay(for: date), to: calendar.startOfDay(for: now)).day ?? 0
        if days <= 0 { return String(localized: "hoy", comment: "Récord de hoy") }
        if days == 1 { return String(localized: "ayer", comment: "Récord de ayer") }
        if days < 7 { return String(localized: "hace \(days) días", comment: "Récord de hace unos días") }
        return date.formatted(.dateTime.day().month(.abbreviated))
    }

    func recordAccessibility(_ record: RecordTimeline<PersistentIdentifier, TrainingType>.Highlight) -> String {
        String(localized: "Récord: \(name(of: record.exerciseID)), \(value(record)), \(when(record.date))",
               comment: "VoiceOver de un récord reciente")
    }

    // MARK: Series por semana

    /// "Promedio de los últimos 3 meses. La raya es el mínimo útil."
    var weeklySubtitle: String {
        switch period {
        case .month: String(localized: "Promedio del último mes. La raya es el mínimo útil.")
        case .threeMonths: String(localized: "Promedio de los últimos 3 meses. La raya es el mínimo útil.")
        case .year: String(localized: "Promedio del último año. La raya es el mínimo útil.")
        case .all: String(localized: "Promedio de todo tu historial. La raya es el mínimo útil.")
        }
    }

    /// Lo que llena la barra entera.
    var weeklyScale: Double {
        max(Double(goal * 2), weekly.rows.map(\.perWeek).max() ?? 0)
    }

    var weeklyRows: [GoalBars.Row] {
        weekly.rows.map { row in
            GoalBars.Row(id: row.muscle.rawValue, title: row.muscle.localizedName, value: row.perWeek,
                         valueText: Self.perWeek(row.perWeek), type: row.muscle.trainingType)
        }
    }

    /// El promedio por semana: entero desde 1 ("11"); debajo, con un decimal ("0.3"), para que una barra con relleno
    /// nunca diga 0.
    static func perWeek(_ value: Double) -> String {
        value > 0 && value < 0.95
            ? value.formatted(.number.precision(.fractionLength(1)))
            : value.formatted(.number.precision(.fractionLength(0)))
    }

    /// "Pecho 11, espalda 14, … Mínimo útil, 10 series."
    var weeklyAccessibility: String {
        let rows = weekly.rows.map { "\($0.muscle.localizedName) \(Self.perWeek($0.perWeek))" }.formatted(.list(type: .and))
        return String(localized: "Series por semana: \(rows). Mínimo útil, \(goal) series.", comment: "VoiceOver de las series por semana")
    }
}

extension MuscleRegion {
    /// El color de su barra en "Series por semana": el tipo de entrenamiento que la trabaja.
    var trainingType: TrainingType {
        switch self {
        case .chest, .shoulders: .empuje
        case .back, .arms: .tiron
        case .legs: .pierna
        case .core: .full
        }
    }
}

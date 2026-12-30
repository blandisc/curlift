import SwiftUI
import SwiftData
import CenitCore
import CenitDesign

/// El filtro de Tus récords.
enum RecordsFilter: String, CaseIterable, Hashable {
    case all, thisMonth, byExercise

    var title: Text {
        switch self {
        case .all: Text("Todos")
        case .thisMonth: Text("Este mes")
        case .byExercise: Text("Por ejercicio")
        }
    }
}

/// Lo que muestra Tus récords. Las filas salen de `RecordTimeline` (nada se guarda: corregir o borrar una sesión los
/// recalcula).
@MainActor
struct RecordsData {
    typealias Highlight = RecordTimeline<PersistentIdentifier, TrainingType>.Highlight

    /// Un ejercicio con sus récords (Por ejercicio).
    struct Group: Identifiable {
        var exerciseID: String
        var name: String
        var records: [Highlight]
        var id: String { exerciseID }
    }

    let now: Date
    let period: ProgressPeriod
    let start: Date
    /// Los récords del periodo, de lo más nuevo a lo más viejo (uno por ejercicio en cada sesión).
    let all: [Highlight]
    /// Solo un ejercicio (desde la Ficha). Nil: todos.
    let exerciseKey: String?
    private let exercises: [String: (name: String, bodyweight: Bool, pair: Bool)]

    init(workouts: [Workout], period: ProgressPeriod, now: Date, exerciseKey: String? = nil) {
        let calendar = WeekPlan.calendar
        let finished = workouts.filter { $0.endedAt != nil && $0.startedAt <= now }.sorted { $0.startedAt < $1.startedAt }
        var exercises: [String: (name: String, bodyweight: Bool, pair: Bool)] = [:]
        let keys = Set(WorkoutDigest.values(of: finished).lazy.flatMap(\.sets).compactMap(\.exerciseKey))
        let catalog = finished.first?.modelContext.flatMap { try? $0.fetch(FetchDescriptor<Exercise>()) } ?? []
        for exercise in catalog where keys.contains(exercise.key) && exercises[exercise.key] == nil {
            exercises[exercise.key] = (exercise.localizedName, exercise.isBodyweight, PairedDumbbells.isPair(exercise))
        }
        self.now = now
        self.period = period
        self.exerciseKey = exerciseKey
        self.exercises = exercises
        start = period.start(endingAt: now, firstDate: finished.first?.startedAt, calendar: calendar)
        let highlights = WorkoutDigest.timeline(of: finished).highlights(since: start)
        all = exerciseKey.map { key in highlights.filter { $0.exerciseID == key } } ?? highlights
    }

    /// Las filas de un filtro (Todos o Este mes).
    func rows(_ filter: RecordsFilter, calendar: Calendar = WeekPlan.calendar) -> [Highlight] {
        guard filter == .thisMonth else { return all }
        let month = calendar.date(from: calendar.dateComponents([.year, .month], from: now)) ?? now
        return all.filter { $0.date >= month }
    }

    /// Por ejercicio: un grupo por ejercicio, el del récord más nuevo primero.
    var groups: [Group] {
        var result: [Group] = []
        for record in all {
            if let index = result.firstIndex(where: { $0.exerciseID == record.exerciseID }) {
                result[index].records.append(record)
            } else {
                result.append(Group(exerciseID: record.exerciseID, name: name(of: record.exerciseID), records: [record]))
            }
        }
        return result
    }

    func name(of exerciseID: String) -> String { exercises[exerciseID]?.name ?? exerciseID }
    func isBodyweight(_ exerciseID: String) -> Bool { exercises[exerciseID]?.bodyweight ?? false }

    /// "23 récords en 3 meses · el último, hoy".
    var subtitle: String {
        guard let latest = all.first else { return String(localized: "Sin récords en este periodo") }
        return String(localized: "\(all.count) récords \(span) · el último, \(when(latest.date).dateInSentence)",
                      comment: "Tus récords: cuántos en el periodo y cuándo fue el último")
    }

    /// "en 3 meses", "desde marzo de 2024".
    var span: String {
        switch period {
        case .month: String(localized: "en un mes", comment: "Tu fuerza +12 % en un mes")
        case .threeMonths: String(localized: "en 3 meses", comment: "Tu fuerza +12 % en 3 meses")
        case .year: String(localized: "en un año", comment: "Tu fuerza +12 % en un año")
        case .all:
            String(localized: "desde \(start.formatted(.dateTime.month(.wide).year()))", comment: "Tu fuerza +40 % desde marzo de 2024")
        }
    }

    /// «100 kg · 6 reps», «2× 34 kg · 10 reps».
    func value(_ record: Highlight) -> String { mark(record.performance, of: record.exerciseID) }

    private func mark(_ performance: SetPerformance, of exerciseID: String) -> String {
        FinText.performance(performance, bodyweight: isBodyweight(exerciseID), pair: exercises[exerciseID]?.pair ?? false)
    }

    /// La marca sin partirse: si no cabe, baja completa («2× 32 kg · 10 reps»).
    private func together(_ performance: SetPerformance, of exerciseID: String) -> String {
        mark(performance, of: exerciseID).replacingOccurrences(of: " ", with: "\u{00A0}")
    }

    /// "Hoy", "Ayer", "19 oct".
    func when(_ date: Date, calendar: Calendar = WeekPlan.calendar) -> String {
        let days = calendar.dateComponents([.day], from: calendar.startOfDay(for: date), to: calendar.startOfDay(for: now)).day ?? 0
        if days <= 0 { return String(localized: "Hoy") }
        if days == 1 { return String(localized: "Ayer") }
        return date.formatted(.dateTime.day().month(.abbreviated))
    }

    /// "Hoy · antes 97.5 × 6".
    func detail(_ record: Highlight) -> String {
        String(localized: "\(when(record.date)) · antes \(together(record.previous, of: record.exerciseID))",
               comment: "Tus récords: cuándo y la marca de antes")
    }

    /// "Antes 97.5 × 6" (Por ejercicio: la fecha va de título).
    func before(_ record: Highlight) -> String {
        String(localized: "Antes \(together(record.previous, of: record.exerciseID))")
    }

    func accessibility(_ record: Highlight) -> String {
        String(localized: "Récord: \(name(of: record.exerciseID)), \(value(record)), \(when(record.date)); antes \(mark(record.previous, of: record.exerciseID))",
               comment: "VoiceOver de una fila de Tus récords")
    }
}

/// Tus récords: desde "Todos" en Progreso (con su periodo) y desde la Ficha (solo ese ejercicio). Filtro Todos, Este mes y
/// Por ejercicio; cada fila con el punto de récord y su halo en el color del tipo (la identidad, una sola vez), la fecha, el
/// "antes" y el valor en la etiqueta, como el dato de un récord en `CenitListRow` (`emphasizesValue`). Tocar una abre la
/// Ficha.
struct RecordsView: View {
    var period: ProgressPeriod = .threeMonths
    /// Solo un ejercicio (desde la Ficha): sin filtro.
    var exerciseKey: String?
    var onBack: () -> Void
    /// Tocar un récord. Nil: las filas no se tocan (desde la Ficha de ese mismo ejercicio).
    var onOpen: ((String) -> Void)?
    /// Tocar un récord abre la sesión donde pasó; la ficha queda en el menú de mantener
    /// presionado. Nil: tocar abre la ficha, como antes.
    var onOpenSession: ((PersistentIdentifier) -> Void)?

    @Environment(AppModel.self) private var app
    @Environment(\.dynamicTypeSize) private var typeSize
    @Query(filter: #Predicate<Workout> { $0.endedAt != nil }, sort: \Workout.startedAt) private var workouts: [Workout]
    @State private var filter: RecordsFilter = .all

    var body: some View {
        let data = RecordsData(workouts: workouts, period: period, now: app.now, exerciseKey: exerciseKey)
        // Pantalla empujada: atrás, título y subtítulo (el del ejercicio, desde la Ficha) en su encabezado; debajo, el
        // filtro y las filas a 24 entre sí.
        CenitDetailScreen(Text("Tus récords"),
                          subtitle: Text(exerciseKey.map { "\(data.name(of: $0)) · \(data.subtitle)" } ?? data.subtitle),
                          backLabel: Text("Atrás"), onBack: onBack) {
            VStack(alignment: .leading, spacing: CenitSpacing.stack) {
                if exerciseKey == nil {
                    ReadableOptions(selection: $filter.animation(nil), options: RecordsFilter.allCases.map { .init($0, title: $0.title) })
                        .accessibilityLabel(Text("Filtro"))
                }
                if filter == .byExercise, exerciseKey == nil {
                    // Por ejercicio sin récords también dice que está vacío (antes quedaba en blanco).
                    if data.groups.isEmpty {
                        CenitEmptyState(systemImage: "trophy", title: Text("Sin récords en este periodo"))
                    }
                    ForEach(data.groups) { group in
                        VStack(alignment: .leading, spacing: 0) {
                            Text(group.name)
                                .cenitText(.cardTitle)
                                .accessibilityAddTraits(.isHeader)
                                .padding(.horizontal, CenitSpacing.inline)
                                .padding(.bottom, CenitSpacing.inline)
                            rows(group.records, data: data, grouped: true)
                        }
                    }
                } else {
                    let rows = data.rows(exerciseKey == nil ? filter : .all)
                    if rows.isEmpty {
                        CenitEmptyState(systemImage: "trophy",
                                        title: Text(filter == .thisMonth ? "Este mes todavía no hay récords" : "Sin récords en este periodo"))
                    }
                    self.rows(rows, data: data, grouped: false)
                }
            }
        }
        .miniBarClearance()
    }

    private func rows(_ records: [RecordsData.Highlight], data: RecordsData, grouped: Bool) -> some View {
        LazyVStack(spacing: 0) {
            ForEach(Array(records.enumerated()), id: \.offset) { index, record in
                row(record, data: data, grouped: grouped)
                    .overlay(alignment: .top) {
                        if index > 0 { CenitSeparator() }
                    }
            }
        }
    }

    @ViewBuilder
    private func row(_ record: RecordsData.Highlight, data: RecordsData, grouped: Bool) -> some View {
        let label = HStack(spacing: CenitSpacing.group) {
            SetDot(.done, isRecord: true, size: .large)
                .frame(width: Self.dotColumn)
            let name = Text(grouped ? data.when(record.date) : data.name(of: record.exerciseID)).cenitText(.bodyText)
            let value = Text(HoyReachableRecord.keepingUnits(data.value(record))).cenitText(.rowNumber)
            let previous = TrainingSummaryText(grouped ? data.before(record) : data.detail(record)).cenitText(.meta, numeric: true)
            ViewThatFits(in: .horizontal) {
                if !typeSize.isAccessibilitySize {
                    HStack(spacing: CenitSpacing.group) {
                        VStack(alignment: .leading, spacing: CenitSpacing.line) {
                            name
                            previous
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        value.fixedSize()
                    }
                }
                VStack(alignment: .leading, spacing: CenitSpacing.line) {
                    name
                    value
                    previous
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .fixedSize(horizontal: false, vertical: true)
        }
        .cenitListRow()
        .padding(.horizontal, CenitSpacing.inline)
        .contentShape(Rectangle())
        .trainingType(record.kind)
        if let onOpenSession {
            Button { onOpenSession(record.workoutID) } label: { label }
                .buttonStyle(.plain)
                .contextMenu {
                    if let onOpen {
                        Button { onOpen(record.exerciseID) } label: { Label("Ver el ejercicio", systemImage: "figure.strengthtraining.traditional") }
                    }
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text(data.accessibility(record)))
                .accessibilityHint(Text("Abre la sesión donde lo hiciste"))
                .accessibilityAddTraits(.isButton)
        } else if let onOpen {
            Button { onOpen(record.exerciseID) } label: { label }
                .buttonStyle(.plain)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text(data.accessibility(record)))
                .accessibilityHint(Text("Abre la ficha del ejercicio"))
                .accessibilityAddTraits(.isButton)
        } else {
            label
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text(data.accessibility(record)))
        }
    }

    /// La columna del punto.
    private static let dotColumn: CGFloat = 24
}

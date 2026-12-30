import SwiftUI
import SwiftData
import CenitCore
import CenitDesign

/// Historial v2: todas tus sesiones por mes, con su tipo, duración, series y récords (halo dorado del tema, hasta tres y
/// "+N"). Tocar una abre la Sesión pasada, encima, en todos los teléfonos y posturas (ninguna pantalla se parte en dos).
struct HistorialView: View {
    var onBack: () -> Void
    /// Ya no se usa: la sesión pasada la empuja el propio Historial (así sobrevive abrir o cerrar el iPhone Duo).
    var onOpen: (PersistentIdentifier) -> Void

    @Environment(\.modelContext) private var context
    @Environment(AppModel.self) private var app
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.miniBarHeight) private var miniBarHeight
    @Query(filter: #Predicate<Workout> { $0.endedAt != nil }, sort: \Workout.startedAt) private var workouts: [Workout]
    @Query private var routines: [Routine]
    @Query private var exercises: [Exercise]

    @State private var baseMemo = RenderMemo<HistorialData.Base.Key, HistorialData.Base>()
    @State private var searching = false
    /// "Registrar una sesión" abierta.
    @State private var logging = false
    @State private var loggedID: PersistentIdentifier?
    @State private var query = ""
    /// La sesión abierta, empujada. Sobrevive abrir, cerrar o girar el iPhone Duo.
    @State private var pushed: PersistentIdentifier?
    @State private var openedDemo = false
    private var healthRequests: WatchHealthRequests { .shared }

    /// La columna del día (la inicial y el número), a lo ancho de un toque.
    static let dayColumn: CGFloat = CenitButtonHeight.minTapTarget
    /// El punto del tipo junto al nombre.
    static let typeDot: CGFloat = 10
    /// Halos de récord que caben en la fila; los demás van como "+N" (como las figuras: tres y "+N").
    static let maxHalos = 3

    var body: some View {
        // Escribir en el buscador solo filtra: el historial se lee una vez y se vuelve a leer cuando algo se guarda.
        let base = baseMemo.value(for: .init(saves: ModelSaves.revision, workouts: workouts.count, routines: routines.count,
                                             exercises: exercises.count)) {
            HistorialData.Base(workouts: workouts, routines: routines, exercises: exercises)
        }
        let data = HistorialData(base: base, query: query, now: app.now)
        list(data)
            .modifier(ColumnSearch(text: $query, isPresented: $searching, prompt: Text("Buscar rutina o ejercicio")))
        .navigationDestination(item: $pushed) { id in
            if let workout = workouts.first(where: { $0.persistentModelID == id }) {
                ClosesItself { close in PastSessionView(workout: workout, onBack: close, onDeleted: close) }
                    .miniBarClearance()
            }
        }
        .cenitPushedPage()
        .foregroundStyle(CenitColor.label)
    }

    // MARK: Lista

    /// La receta de pantalla empujada: atrás y buscar arriba, "Historial" con los totales y un mes por sección.
    private func list(_ data: HistorialData) -> some View {
        CenitDetailScreen(Text("Historial"), subtitle: Text(verbatim: HoyReachableRecord.keepingUnits(data.totals)), backLabel: Text("Atrás"), onBack: onBack) {
            // Una sesión que hiciste y no anotaste.
            RoundIconButton(Text("Registrar una sesión"), systemImage: "plus") { logging = true }
        } content: {
            if HealthDeletionQueue.shared.failed {
                ImportNotice(text: Text("Quedó pendiente borrar un entrenamiento de Salud.")) {
                    Button("Reintentar") {
                        Task { await HealthDeletionQueue.shared.retry(in: context, health: HealthServices.health) }
                    }
                    .buttonStyle(.cenitCapsule(.secondary, size: .compact))
                }
            }
            // Lo que el reloj no pudo borrar o mover en Salud se dice (nada se queda a medias sin avisar).
            ForEach(healthRequests.notices) { notice in
                ImportNotice(text: Text(WatchHealthRequests.line(notice))) {
                    Button("Entendido") { healthRequests.dismiss(notice) }
                        .buttonStyle(.cenitCapsule(.secondary, size: .compact))
                }
            }
            if data.groups.isEmpty {
                // Frases cortas sin punto; el ícono dice cuál de los dos vacíos es.
                if query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    CenitEmptyState(systemImage: "clock", title: Text("Todavía no hay sesiones"))
                    CapsuleButton("Registrar una sesión", role: .secondary, size: .compact) { logging = true }
                } else {
                    CenitEmptyState(systemImage: "magnifyingglass", title: Text("Nada con ese nombre"))
                }
            }
            ForEach(data.groups, id: \.start) { group in
                month(group, data: data)
            }
        }
        .safeAreaPadding(.bottom, miniBarHeight)
        .sheet(isPresented: $logging, onDismiss: {
            guard let id = loggedID else { return }
            loggedID = nil
            opened(id)
        }) {
            LogForgottenSheet(now: app.now) { loggedID = $0 }
        }
        .task { healthRequests.expire() }
        .task {
            // `-cenitScreen historial-registrar`: con la hoja abierta (después de que la pantalla llega).
            guard DemoScreen.fromLaunchArguments() == .historialRegistrar, !openedDemo else { return }
            openedDemo = true
            do { try await Task.sleep(for: .milliseconds(800)) } catch { return }
            logging = true
        }
    }

    /// La sesión recién registrada se abre con Editar.
    private func opened(_ id: PersistentIdentifier) {
        // La nueva sesión aún no tiene ejercicios y puede quedar fuera del filtro.
        query = ""
        searching = false
        app.editsPastSession = id
        pushed = id
    }

    private func month(_ group: HistoryGroup<HistorialData.Item>, data: HistorialData) -> some View {
        // Cada mes con la raya y el ícono de las secciones de Entrenar.
        CenitSection(Text(data.monthName(group.start)), icon: "calendar") {
            LazyVStack(alignment: .leading, spacing: 0) {
                ForEach(group.items) { item in
                    row(item, data: data)
                }
            }
        } trailing: {
            TrainingSummaryText(HistorialData.summaryLine(sessions: group.items.count, duration: group.items.reduce(0) { $0 + $1.duration }))
                .cenitText(.meta, numeric: true)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func row(_ item: HistorialData.Item, data: HistorialData) -> some View {
        Button {
            pushed = item.id
        } label: {
            HStack(spacing: CenitSpacing.group) {
                if typeSize.isAccessibilitySize {
                    VStack(alignment: .leading, spacing: CenitSpacing.inline) {
                        Text(item.shortDate).cenitText(.meta, numeric: true)
                        name(item)
                        meta(item)
                        halos(item)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                } else {
                    VStack(spacing: CenitSpacing.line) {
                        Text(item.initial).cenitText(.chartLabel)
                        Text(item.day).cenitText(.rowNumber)
                    }
                    .frame(minWidth: Self.dayColumn)
                    VStack(alignment: .leading, spacing: CenitSpacing.line) {
                        name(item)
                        meta(item)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    halos(item)
                }
                Image(systemName: "chevron.right")
                    .cenitIcon(.chevron)
                    .foregroundStyle(CenitColor.tertiaryLabel)
                    .accessibilityHidden(true)
            }
            .cenitListRow()
            .padding(.horizontal, CenitSpacing.inline)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(item.accessibilityLabel))
        .accessibilityAddTraits(.isButton)
        .accessibilityIdentifier("historial.sesion")
    }

    private func name(_ item: HistorialData.Item) -> some View {
        HStack(spacing: CenitSpacing.item) {
            TypeDot(item.type, filled: true, diameter: Self.typeDot)
            Text(item.name).cenitFont(.bodyText).fixedSize(horizontal: false, vertical: true)
        }
    }

    private func meta(_ item: HistorialData.Item) -> some View {
        TrainingSummaryText(item.meta).cenitText(.meta, numeric: true)
    }

    /// Los récords de la sesión en el dorado del tema Récords: el color del tipo ya lo dice el punto junto al nombre (una
    /// cosa se marca una vez). Hasta tres halos; los demás, "+N" en gris.
    @ViewBuilder
    private func halos(_ item: HistorialData.Item) -> some View {
        if item.records > 0 {
            HStack(spacing: CenitSpacing.line) {
                ForEach(0..<min(item.records, Self.maxHalos), id: \.self) { _ in RecordHaloDot() }
                if item.records > Self.maxHalos {
                    Text(verbatim: "+\(item.records - Self.maxHalos)")
                        .cenitText(.meta, numeric: true)
                        .padding(.leading, CenitSpacing.line)
                }
            }
            .padding(.trailing, CenitSpacing.line)
        }
    }
}

/// Lo que muestra el Historial, calculado de lo guardado: las sesiones por mes (`HistoryGrouping`), los récords de cada
/// una (`RecordTimeline`, contra todo lo anterior) y los totales.
@MainActor
struct HistorialData {
    struct Item: Identifiable {
        let id: PersistentIdentifier
        let date: Date
        let name: String
        let type: TrainingType
        let duration: TimeInterval
        let sets: Int
        let records: Int

        @MainActor var initial: String { HoyData.dayInitial(date) }
        var day: String { date.formatted(.dateTime.day()) }
        var minutes: Int { Int((duration / 60).rounded()) }
        /// "56 min · 19 series".
        var meta: String { String(localized: "\(minutes) min · \(sets) series", comment: "Historial: minutos y series de una sesión") }
        /// "jue 22": la fecha corta con letra muy grande.
        var shortDate: String { date.formatted(.dateTime.weekday(.abbreviated).day()) }
        @MainActor var accessibilityLabel: String {
            let day = PastSession.dayLine(date)
            return records > 0
                ? String(localized: "\(day), \(name), \(meta), \(records) récords", comment: "VoiceOver de una sesión del Historial")
                : String(localized: "\(day), \(name), \(meta)", comment: "VoiceOver de una sesión del Historial sin récords")
        }
    }

    let items: [Item]
    let groups: [HistoryGroup<Item>]
    /// "214 sesiones · 186 horas" (de todo el historial, aunque se busque).
    let totals: String
    private let currentYear: Int

    /// Lo que no cambia al escribir en el buscador.
    @MainActor
    struct Base {
        struct Key: Equatable {
            var saves: Int
            var workouts: Int
            var routines: Int
            var exercises: Int
        }

        let all: [Item]
        /// Los ejercicios de cada sesión, en el orden de `all`.
        let exerciseKeys: [Set<String>]
        let names: [(key: String, name: String, nameEN: String)]
        let totals: String

        init(workouts: [Workout], routines: [Routine], exercises: [Exercise] = []) {
            let logged = ProgresoData.logged(workouts)
            let counts = WorkoutDigest.timeline(of: workouts).recordCounts
            all = zip(workouts, logged).map { workout, log in
                Item(id: workout.persistentModelID, date: workout.startedAt, name: PastSession.displayName(of: workout, routines: routines),
                     type: workout.trainingType, duration: log.duration, sets: log.workingSets, records: counts[log.id] ?? 0)
            }
            exerciseKeys = logged.map { Set($0.sets.map(\.exerciseID)) }
            names = exercises.map { ($0.key, $0.name, $0.nameEN) }
            let hours = all.reduce(0) { $0 + $1.duration } / 3600
            totals = String(localized: "\(all.count) sesiones · \(Int(hours.rounded())) horas", comment: "Historial: totales")
        }
    }

    init(workouts: [Workout], routines: [Routine], query: String, now: Date, exercises: [Exercise] = []) {
        self.init(base: Base(workouts: workouts, routines: routines, exercises: exercises), query: query, now: now)
    }

    init(base: Base, query: String, now: Date) {
        let text = query.trimmingCharacters(in: .whitespacesAndNewlines)
        if text.isEmpty {
            items = base.all
        } else {
            let matches = Set(base.names.lazy.filter {
                $0.name.localizedStandardContains(text) || $0.nameEN.localizedStandardContains(text)
            }.map(\.key))
            items = zip(base.all, base.exerciseKeys).compactMap { item, keys in
                item.name.localizedStandardContains(text) || !keys.isDisjoint(with: matches) ? item : nil
            }
        }
        groups = HistoryGrouping.byMonth(items, date: \.date, calendar: WeekPlan.calendar)
        totals = base.totals
        currentYear = WeekPlan.calendar.component(.year, from: now)
    }

    /// "Octubre" o, de otro año, "Septiembre de 2025".
    func monthName(_ date: Date) -> String {
        let year = WeekPlan.calendar.component(.year, from: date)
        let style: Date.FormatStyle = year == currentYear ? .dateTime.month(.wide) : .dateTime.month(.wide).year()
        return date.formatted(style).sentenceCased
    }

    /// "14 sesiones · 12 h".
    static func summaryLine(sessions: Int, duration: TimeInterval) -> String {
        String(localized: "\(sessions) sesiones · \(Int((duration / 3600).rounded())) h", comment: "Historial: sesiones y horas de un mes")
    }
}

/// El récord en una fila del Historial: punto de 8 con su halo de 1 a 2 pt, en el dorado del tema Récords
/// (`CenitColor.Topic.records`), el mismo de la fila de Récords en Cómo vas.
struct RecordHaloDot: View {
    static let dot: CGFloat = 8
    static let gap: CGFloat = 2
    static let ring: CGFloat = 1

    var body: some View {
        Circle()
            .fill(CenitColor.Topic.records.color)
            .frame(width: Self.dot, height: Self.dot)
            .overlay {
                Circle().stroke(CenitColor.Topic.records.color, lineWidth: Self.ring).padding(-(Self.gap + Self.ring / 2))
            }
            .padding(Self.gap + Self.ring)
            .accessibilityHidden(true)
    }
}

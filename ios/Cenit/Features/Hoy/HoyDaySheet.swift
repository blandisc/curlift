import SwiftUI
import SwiftData
import CenitCore
import CenitDesign

/// Un día del historial: la hoja mide lo que trae, una tarjeta por sesión como la del Historial; tocarla abre la Sesión
/// pasada.
///
/// Tocar otro día lo elige; deslizar la semana pasa a la anterior o la siguiente. Si falta entrenar, muestra la rutina prevista.
struct HoyDaySheet: View {
    let now: Date
    let workouts: [Workout]
    let routines: [Routine]
    var program: EnrolledProgram?
    var onOpen: (PersistentIdentifier) -> Void
    var onStart: (Routine) -> Void
    @Query(sort: \DaySwap.createdAt) private var swaps: [DaySwap]

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var day: Date
    @State private var logging = false
    @State private var loggedID: PersistentIdentifier?
    @Environment(AppModel.self) private var app

    init(day: Date, now: Date, workouts: [Workout], routines: [Routine], program: EnrolledProgram? = nil,
         onStart: @escaping (Routine) -> Void, onOpen: @escaping (PersistentIdentifier) -> Void) {
        self.now = now
        self.workouts = workouts
        self.routines = routines
        self.program = program
        self.onStart = onStart
        self.onOpen = onOpen
        _day = State(initialValue: day)
    }

    var body: some View {
        let calendar = WeekPlan.calendar
        let offset = Self.weekOffset(of: day, now: now)
        let data = HoyData(now: now, routines: routines, workouts: workouts, program: program, weekOffset: offset, swaps: swaps.map(\.value))
        let names = Dictionary(routines.map { ($0.key, $0.localizedName) }, uniquingKeysWith: { a, _ in a })
        let selected = data.days.firstIndex { calendar.isDate($0.date, inSameDayAs: day) }
        let sessions = workouts.filter { calendar.isDate($0.startedAt, inSameDayAs: day) }.sorted { $0.startedAt < $1.startedAt }
        let routine = selected.flatMap { data.routine(data.days[$0].routineKey) }
        let action = Self.action(day, now: now, empty: sessions.isEmpty, planned: routine != nil)
        // Sale encima de Racha: usa el mismo ancho.
        HoySheetScreen(title: Text(verbatim: Self.title(day)), staysBelowCamera: true, trailing: { EmptyView() }) {
            VStack(alignment: .leading, spacing: CenitSpacing.group) {
                CenitWeekStrip(days: spokenDays(data, names: names, selected: selected, sessions: sessions.count), selected: selected,
                               onSelect: { index in
                                   guard data.days.indices.contains(index) else { return }
                                   withAnimation(glide) { day = data.days[index].date }
                               },
                               onSwipe: { step in move(weeks: step) })
                    .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                VStack(alignment: .leading, spacing: CenitSpacing.item) {
                    if sessions.isEmpty {
                        if let routine, action == .start || action == .preview {
                            Text(verbatim: routine.localizedName).cenitText(.rowTitle).fixedSize(horizontal: false, vertical: true)
                            if action == .start {
                                CapsuleButton(fullWidth: true) { onStart(routine) } label: { Text("Empezar") }
                            }
                        } else {
                            CenitEmptyNote(Text(verbatim: Self.restLine(day, now: now)))
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                    }
                    ForEach(sessions) { workout in
                        session(workout)
                    }
                    if action == .log {
                        CapsuleButton("Registrar en este día", role: .secondary, fullWidth: true) { logging = true }
                    }
                }
                // Otro día: lo de antes se quita y lo nuevo aparece, sin encimarse, como en la tarjeta de Inicio.
                .modifier(HoyTurn(id: "\(day)", leaves: HoyDayTurn.leaves(reduceMotion: reduceMotion)))
            }
        } footer: { EmptyView() }
        .sheet(isPresented: $logging, onDismiss: {
            if let id = loggedID {
                loggedID = nil
                app.editsPastSession = id
                onOpen(id)
            }
        }) {
            LogForgottenSheet(now: now, day: day) { loggedID = $0 }
        }
    }

    private func spokenDays(_ data: HoyData, names: [String: String], selected: Int?, sessions: Int) -> [CenitWeekDay] {
        var days = HoyView.weekDays(data, names: names)
        if let selected {
            let done = data.days.filter { $0.kind == .done }.count
            days[selected].accessibilityLabel += ". " + String(localized: "Días entrenados esa semana: \(done) · Sesiones del día: \(sessions)")
        }
        return days
    }

    private var glide: Animation? { CenitMotion.animation(CenitWeekStrip.glide, reduceMotion: reduceMotion) }

    enum Action { case start, preview, log, none }

    static func action(_ day: Date, now: Date, empty: Bool, planned: Bool) -> Action {
        let calendar = WeekPlan.calendar
        if day < calendar.startOfDay(for: now) { return .log }
        guard empty && planned else { return .none }
        return calendar.isDate(day, inSameDayAs: now) ? .start : .preview
    }

    /// Al pasar de semana se conserva el día elegido.
    private func move(weeks step: Int) {
        guard let moved = WeekPlan.calendar.date(byAdding: .weekOfYear, value: step, to: day) else { return }
        withAnimation(glide) { day = moved }
    }

    /// Cuántas semanas antes de la de hoy está la de `day` (0: esta semana; -1: la pasada).
    static func weekOffset(of day: Date, now: Date) -> Int {
        let calendar = WeekPlan.calendar
        guard let shown = calendar.dateInterval(of: .weekOfYear, for: day)?.start,
              let current = calendar.dateInterval(of: .weekOfYear, for: now)?.start else { return 0 }
        return calendar.dateComponents([.weekOfYear], from: current, to: shown).weekOfYear ?? 0
    }

    /// Un día sin sesión: "Descansaste este día." u hoy, "Aún no entrenas hoy.".
    static func restLine(_ day: Date, now: Date) -> String {
        if WeekPlan.calendar.compare(day, to: now, toGranularity: .day) == .orderedDescending { return String(localized: "Descanso") }
        return WeekPlan.calendar.isDate(day, inSameDayAs: now)
            ? String(localized: "Aún no entrenas hoy.", comment: "Hoja de un día del historial: hoy, sin sesión")
            : String(localized: "Descansaste este día.", comment: "Hoja de un día del historial: un día sin sesión")
    }

    /// "Martes 20 oct".
    static func title(_ day: Date) -> String {
        day.formatted(.dateTime.weekday(.wide).day().month(.abbreviated)).replacingOccurrences(of: ",", with: "").sentenceCased
    }

    /// La tarjeta de una sesión, como la fila del Historial: la rutina con su punto, minutos · series · volumen,
    /// sus récords en dorado y la flecha.
    private func session(_ workout: Workout) -> some View {
        let summary = PastSession.summary(of: workout, all: workouts, routines: routines)
        let minutes = Int((PastSession.duration(of: workout) / 60).rounded())
        let meta = [String(localized: "\(minutes) min"), String(localized: "\(summary.workingSetsDone) series"),
                    MassText.volume(summary.volume)].joined(separator: " · ")
        let records = summary.highlights.count
        return Button { onOpen(workout.persistentModelID) } label: {
            // La semana de arriba ya dice el día: la tarjeta empieza con la rutina.
            HStack(spacing: CenitSpacing.group) {
                VStack(alignment: .leading, spacing: CenitSpacing.line) {
                    HStack(spacing: CenitSpacing.item) {
                        TypeDot(workout.trainingType, filled: true, diameter: Self.typeDot)
                        Text(verbatim: PastSession.displayName(of: workout, routines: routines)).cenitFont(.bodyText).lineLimit(2)
                    }
                    Text(verbatim: meta).cenitText(.meta, numeric: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                if records > 0 {
                    HStack(spacing: CenitSpacing.line) {
                        ForEach(0..<min(records, Self.maxHalos), id: \.self) { _ in RecordHaloDot() }
                        if records > Self.maxHalos {
                            Text(verbatim: "+\(records - Self.maxHalos)").cenitText(.meta, numeric: true)
                        }
                    }
                }
                Image(systemName: "chevron.right").cenitIcon(.chevron).foregroundStyle(CenitColor.tertiaryLabel)
            }
            .padding(CenitSpacing.group)
            .background(CenitFill(), in: RoundedRectangle(cornerRadius: CenitRadius.row, style: .continuous))
            .contentShape(Rectangle())
        }
        .buttonStyle(.cenitPress)
        .accessibilityHint(Text("Abre la sesión"))
    }

    static let typeDot: CGFloat = 8
    static let maxHalos = 3
}

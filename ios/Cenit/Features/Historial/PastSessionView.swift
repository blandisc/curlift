import SwiftUI
import SwiftData
import CenitCore
import CenitDesign
import CenitInsights

/// Sesión pasada v1: el mismo resumen del Fin con atrás, la fecha completa y ···, y "Repetir esta sesión". El ··· abre la
/// hoja con Repetir, Editar, Compartir y Borrar (en rojo, con confirmación).
struct PastSessionView: View {
    let workout: Workout
    var showsBack = true
    var onBack: () -> Void = {}
    /// Después de borrarla (para volver al Historial o elegir otra).
    var onDeleted: () -> Void = {}

    @Environment(AppModel.self) private var app
    @Environment(\.modelContext) private var context
    @Query(filter: #Predicate<Workout> { $0.endedAt != nil }, sort: \Workout.startedAt) private var workouts: [Workout]
    @Query private var routines: [Routine]
    @Query private var programs: [EnrolledProgram]

    @State private var sheet: PastSessionSheet?
    /// Lo que se hace al cerrar el menú (las hojas no se apilan: primero se cierra una y luego se abre la otra).
    @State private var pending: PastSessionAction?
    private enum DeleteRequest { case session, lastSet, blank }
    @State private var request: DeleteRequest?
    @State private var confirmingDelete = false
    @State private var confirmingEmpty = false
    /// Se cerró Editar y la sesión sigue sin series (una registrada vacía a la que no se le agregó nada).
    @State private var confirmingBlank = false
    /// Editar estuvo abierta (al cerrarse se revisa si la sesión quedó vacía).
    @State private var editWasOpen = false
    @State private var openedDemo = false
    /// Lo que Salud dice de ese rango (traza, zonas y, si el entrenamiento no guardó cifras, las de Salud).
    @State private var report: HealthReport?
    /// Lo que pasa en Salud al borrar (se pregunta antes de mostrar la hoja).
    @State private var removal: HealthRemovalPlan = .nothing
    /// La frase del resumen que escribió el modelo (la plantilla se pinta antes, sin esperar).
    @State private var modelInsight: InsightText?

    var body: some View {
        if workout.modelContext != nil, !workout.isDeleted { content }
    }

    private var content: some View {
        let summary = displayedSummary
        let range = PastSession.healthRange(of: workout)
        let bodyweight = PastSession.bodyweightIDs(of: workout)
        let pairs = PastSession.pairIDs(of: workout)
        let origins = PastSession.watchOrigins(of: workout)
        let insightInput = WorkoutInsightInput(summary: summary, previous: PastSession.previous(of: workout, all: workouts))
        return FinView(summary: summary, routineKey: workout.routineKey, mode: .past, effort: workout.effort,
                trace: report?.trace ?? [], zones: report?.zones,
                bodyweightIDs: bodyweight, pairIDs: pairs,
                watchSlots: PastSession.watchSlots(origins),
                insight: (modelInsight ?? InsightServices.current.workoutSummaryTemplate(insightInput)).text,
                comparison: InsightServices.current.workoutComparison(insightInput), previousVolume: insightInput.previous?.volume,
                trainingMax: FinTrainingMax.rows(PastSession.trainingMaxUpdates(of: workout, programs: programs)) { key in
                    summary.exercises.first { $0.exerciseID == key }?.name
                },
                note: workout.notes ?? "",
                exerciseNotes: PastSession.exerciseNotes(of: workout),
                onEffort: setEffort, onNote: setNote, onSave: {},
                onBack: onBack, onMenu: { sheet = .menu }, onRepeat: repeatSession, showsBack: showsBack)
            .trainingType(workout.trainingType)
            .ownHeader()
            .sheet(item: $sheet, onDismiss: runPending) { sheet in
                switch sheet {
                case .menu:
                    PastSessionMenu(title: summary.routineName, date: PastSession.dayLine(workout.startedAt),
                                    shareText: PastSession.shareText(summary, bodyweightIDs: bodyweight, pairIDs: pairs)) { action in
                        pending = action
                        self.sheet = nil
                    }
                    .trainingType(workout.trainingType)
                case .edit:
                    PastSetsSheet(workout: workout, summary: summary, bodyweightIDs: bodyweight, pairIDs: pairs, origins: origins) {
                        pending = .emptied
                        self.sheet = nil
                    }
                        .trainingType(workout.trainingType)
                case .share:
                    ShareSessionSheet(summary: summary, routineKey: workout.routineKey,
                                      comparison: InsightServices.current.workoutComparison(insightInput), previousVolume: insightInput.previous?.volume,
                                      bodyweightIDs: bodyweight, pairIDs: pairs)
                        .trainingType(workout.trainingType)
                }
            }
            // La confirmación de Cénit (receta `cenitConfirm`) en vez del diálogo del sistema; el que cancela se dice como acción.
            .cenitConfirm(isPresented: $confirmingDelete, title: Text("¿Borrar esta sesión?"),
                          message: Text(PastSession.deleteMessage(removal)),
                          confirm: Text(PastSession.deleteConfirm(removal)), cancel: Text("Conservar la sesión"), onConfirm: delete)
            // Una sesión sin series contaría como día entrenado.
            .cenitConfirm(isPresented: $confirmingEmpty, title: Text("Era la última serie"),
                          message: emptyMessage(Text("¿Borrar también la sesión? Si la dejas, queda en tu historial sin series.")),
                          confirm: Text(PastSession.deleteConfirm(removal)), cancel: Text("Dejarla vacía"), onConfirm: delete)
            .cenitConfirm(isPresented: $confirmingBlank, title: Text("La sesión está vacía"),
                          message: emptyMessage(Text("¿Borrarla? Si la dejas, cuenta como un día entrenado sin series.")),
                          confirm: Text(PastSession.deleteConfirm(removal)), cancel: Text("Dejarla vacía"), onConfirm: delete)
            .onAppear(perform: openDemo)
            .onChange(of: sheet) { _, shown in if shown == .edit { editWasOpen = true } }
            .task(id: range) {
                report = nil
                let result = await HealthServices.health.report(for: range)
                if !Task.isCancelled { report = result }
            }
            .task(id: request) {
                guard let request else { return }
                let plan = await PastSession.removalPlan(of: workout)
                guard !Task.isCancelled else { return }
                self.request = nil
                guard sheet == nil else { return }
                removal = plan
                switch request {
                case .session: confirmingDelete = true
                case .lastSet: confirmingEmpty = true
                case .blank: confirmingBlank = true
                }
            }
            .task(id: insightInput) {
                modelInsight = nil
                let result = await InsightServices.current.workoutSummary(insightInput)
                if !Task.isCancelled { modelInsight = result }
            }
    }

    private func emptyMessage(_ message: Text) -> Text {
        guard removal != .nothing else { return message }
        return Text("\(message)\n\n\(Text(PastSession.deleteMessage(removal)))")
    }

    /// El resumen guardado; si el entrenamiento no guardó cifras de Salud (el reloj sincronizó después), las de Salud.
    private var displayedSummary: WorkoutSummary {
        var summary = PastSession.summary(of: workout, all: workouts, routines: routines)
        if summary.health == nil, HealthServices.mode == .healthKit { summary.health = report?.health }
        return summary
    }

    /// La nota de la sesión pasada, editable aquí mismo.
    private func setNote(_ text: String) {
        let note = WorkoutNote.clean(text)
        guard workout.notes != note else { return }
        workout.notes = note
        context.saveOrReport()
    }

    private func setEffort(_ level: EffortLevel) {
        guard workout.effort != level else { return }
        workout.effort = level
        guard context.saveOrReport() else { return }
        let workout = workout
        Task { @MainActor in await PastSession.updateHealthEffort(of: workout) }
    }

    private func repeatSession() {
        app.repeatSession(workout, context: context)
    }

    private func runPending() {
        let closedEdit = editWasOpen
        editWasOpen = false
        guard let action = pending else {
            // Editar se cerró con la sesión sin ninguna serie.
            if closedEdit, !workout.isDeleted, PastSession.isEmpty(workout) { request = .blank }
            return
        }
        pending = nil
        switch action {
        case .repeatSession: repeatSession()
        case .edit: sheet = .edit
        case .share: sheet = .share
        case .delete: request = .session
        case .emptied: request = .lastSet
        }
    }

    private func delete() {
        if PastSession.delete(workout, context: context, plan: removal) { onDeleted() }
    }

    /// `-cenitScreen sesion-pasada-menu`: abre con la hoja ··· arriba.
    private func openDemo() {
        guard !openedDemo else { return }
        openedDemo = true
        // Recién registrada a mano, abre Editar para llenarla.
        if app.editsPastSession == workout.persistentModelID {
            app.editsPastSession = nil
            sheet = .edit
            return
        }
        switch DemoScreen.fromLaunchArguments() {
        case .sesionPasadaMenu: sheet = .menu
        case .sesionPasadaEditar: sheet = .edit
        default: break
        }
    }
}

enum PastSessionSheet: String, Identifiable {
    case menu, edit, share
    var id: String { rawValue }
}

enum PastSessionAction {
    case repeatSession, edit, share, delete
    /// Se borró la última serie en Editar.
    case emptied
}

/// La hoja ··· de una sesión pasada: la rutina y su día, y cuatro acciones; borrar en rojo.
struct PastSessionMenu: View {
    let title: String
    let date: String
    let shareText: String
    var onAction: (PastSessionAction) -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        CenitSheetScreen(Text(title), subtitle: Text(date), pinned: true) {
            HoySheetClose { dismiss() }
        } content: {
            VStack(spacing: 0) {
                ActionRow(systemImage: "arrow.counterclockwise", title: Text("Repetir esta sesión"),
                          subtitle: Text("Empieza hoy con los mismos ejercicios")) { onAction(.repeatSession) }
                ActionRow(systemImage: "pencil", title: Text("Editar"), subtitle: Text("Series, ejercicios y hora")) { onAction(.edit) }
                ActionRow(systemImage: "square.and.arrow.up", title: Text("Compartir"), subtitle: Text("Como texto o como imagen")) {
                    onAction(.share)
                }
                ActionRow(systemImage: "trash", title: Text("Borrar la sesión"), subtitle: Text("Se quita de tu historial y tus récords"),
                          role: .destructive) { onAction(.delete) }
            }
        } footer: { EmptyView() }
    }
}

/// "Editar" una sesión pasada: las series hechas por ejercicio; tocar una abre la misma edición de la sesión
/// (`DoneSetEditor`) y el cambio se guarda con origen `manual` (o revisada, si la contó el reloj). Las que contó el reloj
/// llevan el relojito antes del valor y, al abrirlas, "La contó tu reloj" (o "· revisada").
struct PastSetsSheet: View {
    let workout: Workout
    let summary: WorkoutSummary
    let bodyweightIDs: Set<String>
    var pairIDs: Set<String> = []
    @State private var corrected: SetRef?
    var origins: [SetRef: PastSession.WatchOrigin] = [:]

    /// Al borrar la última serie: la sesión se queda sin series y se pregunta si se borra también.
    var onEmptied: () -> Void = {}

    @Environment(\.modelContext) private var context
    @Query(sort: \Workout.startedAt) private var workouts: [Workout]
    @Environment(AppModel.self) private var app
    @Environment(\.dismiss) private var dismiss
    @State private var confirmingDiscard = false
    @State private var editing: SetRef?
    @State private var addition: PastSession.Addition?
    /// Agregar ejercicio abierto.
    @State private var addingExercise = false
    /// El ejercicio que se va a borrar (pregunta antes).
    @State private var deleting: ExerciseSummary?
    /// La hora mientras se corrige (Editar → Hora); "Guardar hora" la pasa al entrenamiento.
    @State private var start: Date?
    @State private var end: Date?

    var body: some View {
        Group {
            if let addition {
                newSetEditor(addition)
            } else if let ref = editing, let exercise = summary.exercises.first(where: { $0.slot == ref.slot }),
               let set = exercise.sets.first(where: { $0.ref == ref }) {
                editor(ref: ref, exercise: exercise, set: set)
            } else {
                list
            }
        }
        .sheet(isPresented: $addingExercise) { addExerciseSheet }
        .cenitConfirm(isPresented: Binding(get: { deleting != nil }, set: { if !$0 { deleting = nil } }),
                      title: Text("¿Borrar \(deleting?.name ?? "") de esta sesión?", comment: "Sesión pasada: borrar un ejercicio"),
                      message: Text("Se quitan sus series de tu historial y tus récords. No se puede deshacer."),
                      confirm: Text("Borrar el ejercicio"), cancel: Text("Conservar el ejercicio")) {
            if let slot = deleting?.slot { deleteExercise(slot) }
        }
    }

    /// La sesión con sus series para tocar una (sin una abierta).
    private var list: some View {
        CenitSheetScreen(Text("Editar sesión"),
                         subtitle: shownExercises.isEmpty ? Text("Agrega lo que hiciste") : Text("Toca una serie para corregirla"),
                         fit: .large, background: CenitColor.background, showsFooter: timeChanged, pinned: true) {
            HoySheetClose {
                if timeChanged { confirmingDiscard = true } else { dismiss() }
            }
        } content: {
            if corrected != nil {
                Text("Serie actualizada en Curlift. Los pesos y las repeticiones no se envían a Salud.")
                    .cenitText(.supporting)
            }
            time
            ForEach(shownExercises, id: \.slot) { exercise in
                VStack(alignment: .leading, spacing: CenitSpacing.inline) {
                    exerciseHeader(exercise)
                    SeparatedRows {
                        ForEach(exercise.sets.filter { $0.status == .done }, id: \.ref) { set in
                            row(exercise: exercise, set: set)
                        }
                        addSetRow(exercise)
                    }
                }
                // Borrar la última serie cierra la hoja. Primero se resuelve la hora del pie.
                .disabled(timeChanged)
            }
            ActionRow(systemImage: "plus", title: Text("Agregar ejercicio"), subtitle: Text("De tu biblioteca o uno nuevo")) {
                addingExercise = true
            }
            .disabled(timeChanged)
        } footer: {
            if timeChanged {
                Button("Guardar hora", action: saveTime)
                    .buttonStyle(.cenitCapsule(.secondary, size: .compact))
            }
        }
        .interactiveDismissDisabled(timeChanged)
        .cenitConfirm(isPresented: $confirmingDiscard, title: Text("¿Descartar los cambios?"),
                      confirm: Text("Descartar"), cancel: Text("Seguir editando")) { dismiss() }
    }

    /// Los ejercicios con alguna serie hecha, en el orden de la sesión.
    private var shownExercises: [ExerciseSummary] {
        summary.exercises.filter { $0.sets.contains { $0.status == .done } }
    }

    // MARK: Agregar y borrar

    /// El nombre del ejercicio y, a la derecha, borrarlo (el toque mide 44).
    private func exerciseHeader(_ exercise: ExerciseSummary) -> some View {
        HStack(spacing: CenitSpacing.item) {
            Text(exercise.name).cenitFont(.rowTitle).accessibilityAddTraits(.isHeader)
                .frame(maxWidth: .infinity, alignment: .leading)
            Button { deleting = exercise } label: {
                Image(systemName: "trash")
                    .cenitIcon(.inRow)
                    .foregroundStyle(CenitColor.secondaryLabel)
                    .frame(width: CenitButtonHeight.minTapTarget, height: CenitButtonHeight.minTapTarget)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Text("Borrar \(exercise.name)", comment: "Sesión pasada: botón para borrar un ejercicio"))
        }
    }

    /// "+ Agregar serie": otra igual a la última, y se abre su hoja para corregirla.
    private func addSetRow(_ exercise: ExerciseSummary) -> some View {
        Button {
            addition = PastSession.draftSet(to: exercise.slot, of: workout)
        } label: {
            HStack(spacing: CenitSpacing.group) {
                Image(systemName: "plus").cenitIcon(.inRow).accessibilityHidden(true)
                Text("Agregar serie").cenitFont(.bodyText)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .foregroundStyle(CenitColor.label)
            .cenitListRow()
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text("Agregar serie a \(exercise.name)", comment: "Sesión pasada: agregar una serie a un ejercicio"))
    }

    /// Agregar ejercicio de la sesión, con su buscador y "Crear «…»". Llega con una serie y se abre su hoja.
    private var addExerciseSheet: some View {
        let start = workout.startedAt
        let last = shownExercises.last?.name.inSentence
        return AddExerciseSheet(
            loadCatalog: { SessionStore.catalog(in: context, history: TrainingHistory(context: context, before: start)) },
            excluded: Set(shownExercises.map(\.exerciseID)), type: workout.trainingType,
            subtitle: last.map { String(localized: "Va después de \($0)") } ?? String(localized: "El primero de esta sesión"),
            onAdd: { addition = PastSession.draftExercise(key: $0, of: workout, context: context) },
            onCreate: { draft in
                guard draft.canSave else { return }
                addition = PastSession.draftExercise(draft, of: workout)
            })
            .trainingType(workout.trainingType)
    }

    private func newSetEditor(_ draft: PastSession.Addition) -> some View {
        let spec = draft.spec
        let title = spec.kind == .warmup ? Text("Calentamiento \(draft.number)") : Text("Serie \(draft.number)")
        return DoneSetEditor(title: title, subtitle: Text("\(draft.name) · nueva"),
                             weight: spec.weight, reps: spec.reps ?? 0, effort: nil, kind: spec.kind, seconds: spec.seconds,
                             side: spec.side, isBodyweight: draft.bodyweight, isPair: draft.pair,
                             pairPerSide: PairedDumbbells.bothHandsPerLeg.contains(draft.key), loadKind: draft.load, repRange: nil, large: true,
                             onSave: { change in
                                 guard let ref = PastSession.saveAddition(draft, change: change, to: workout, context: context) else { return }
                                 corrected = ref
                                 addition = nil
                             }, onDelete: { addition = nil })
    }

    private func deleteExercise(_ slot: String) {
        PastSession.deleteExercise(slot, of: workout, context: context)
        deleting = nil
        if PastSession.isEmpty(workout) { onEmptied() }
    }

    // MARK: Hora

    private var shownStart: Date { start ?? workout.startedAt }
    private var shownEnd: Date { max(end ?? workout.endedAt ?? workout.startedAt, shownStart) }
    private var timeChanged: Bool { shownStart != workout.startedAt || shownEnd != (workout.endedAt ?? workout.startedAt) }

    /// "Hora": cuándo empezó y cuándo terminó, con el selector del sistema. Guardar recalcula la duración y, si el
    /// entrenamiento de Salud es de Cénit, también lo cambia allá.
    private var time: some View {
        VStack(alignment: .leading, spacing: CenitSpacing.inline) {
            Text("Hora").cenitFont(.rowTitle).accessibilityAddTraits(.isHeader)
            SeparatedRows {
                // Mover "Empezó" mueve la sesión entera; lo que duró se conserva (sin pasar de ahora).
                timeRow(Text("Empezó"), selection: Binding(get: { shownStart }, set: { moved in
                    let duration = shownEnd.timeIntervalSince(shownStart)
                    start = moved
                    end = min(moved.addingTimeInterval(duration), max(moved, app.clock.now))
                }), range: Date.distantPast...app.clock.now)
                timeRow(Text("Terminó"), selection: Binding(get: { shownEnd }, set: { end = $0 }), range: shownStart...max(shownStart, app.clock.now))
            }
            Text(PastSession.durationLine(from: shownStart, to: shownEnd))
                .cenitText(.meta, numeric: true)
            // Si se encima con otra sesión, avisa; igual se puede guardar.
            if timeChanged, let other = overlapping {
                Text("Se encima con \(other.routineName) (\(other.startedAt.formatted(date: .omitted, time: .shortened)))")
                    .cenitFont(.meta, weight: .semibold)
                    .foregroundStyle(CenitColor.Progress.due.color)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    /// Otra sesión terminada que se cruza con la hora que se está corrigiendo.
    private var overlapping: Workout? {
        workouts.first { other in
            guard other.persistentModelID != workout.persistentModelID, let otherEnd = other.endedAt else { return false }
            return other.startedAt < shownEnd && otherEnd > shownStart
        }
    }

    private func timeRow(_ title: Text, selection: Binding<Date>, range: ClosedRange<Date>) -> some View {
        HistoryField(label: title) {
            DatePicker(selection: selection, in: range, displayedComponents: [.date, .hourAndMinute]) { title }
                .labelsHidden()
        }
        // El mismo relleno que las series de abajo: las filas de una hoja miden igual.
        .cenitListRow()
    }

    private func saveTime() {
        let workout = workout
        let context = context
        let before = PastSession.setTime(of: workout, start: shownStart, end: shownEnd, context: context)
        guard let before else { return }
        start = nil
        end = nil
        Task { @MainActor in await PastSession.updateHealthTime(of: workout, from: before, context: context) }
    }

    static func setTitle(_ set: SetSummary, in exercise: ExerciseSummary) -> String {
        let warmup = set.kind == .warmup
        let number = exercise.sets.count { $0.ref.index <= set.ref.index && ($0.kind == .warmup) == warmup }
        return warmup ? String(localized: "Calentamiento \(number)") : String(localized: "Serie \(number)")
    }

    private func row(exercise: ExerciseSummary, set: SetSummary) -> some View {
        Button { editing = set.ref } label: {
            HStack(spacing: CenitSpacing.group) {
                let title = Text(Self.setTitle(set, in: exercise))
                HistoryField(label: title) {
                    HStack(spacing: WatchCountedGlyph.spacing) {
                        if origins[set.ref] != nil { WatchCountedGlyph() }
                        Text(value(set, exercise: exercise))
                    }
                    .cenitText(.supporting, numeric: true)
                }
                Image(systemName: "chevron.right")
                    .cenitIcon(.chevron)
                    .foregroundStyle(CenitColor.tertiaryLabel)
                    .accessibilityHidden(true)
            }
            .cenitListRow()
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityValue(origins[set.ref].map { Text(PastSession.watchLine($0)) } ?? Text(verbatim: ""))
    }

    private func value(_ set: SetSummary, exercise: ExerciseSummary) -> String {
        if set.kind.isTimed { return SessionText.timed(set.seconds ?? 0, weight: set.performance?.weight ?? 0) }
        guard let performance = set.performance else { return "" }
        let text = FinText.performance(performance, bodyweight: bodyweightIDs.contains(exercise.exerciseID), pair: PairedDumbbells.shows(in: set.kind, key: exercise.exerciseID) && pairIDs.contains(exercise.exerciseID))
        // Unilateral (T4-B): "por lado", o el lado que se hizo.
        return set.kind == .unilateral ? SessionText.perSide(text, side: set.side ?? .both) : text
    }

    private func editor(ref: SetRef, exercise: ExerciseSummary, set: SetSummary) -> some View {
        let stored = PastSession.workoutSet(for: ref, in: workout)
        let load = stored?.exercise?.loadKind ?? .barbell
        let subtitle = origins[ref].map { Text(PastSession.watchLine($0)) }
            ?? Text("\(exercise.name) · hecha")
        return DoneSetEditor(title: Text(Self.setTitle(set, in: exercise)), subtitle: subtitle,
                             weight: set.performance?.weight ?? 0, reps: set.performance?.reps ?? 0,
                             effort: stored?.rpe.map { EffortLevel(rpe: $0) }, kind: set.kind, seconds: set.seconds,
                             dropSegments: stored?.dropSegments ?? [], side: stored?.side ?? .both,
                             isBodyweight: bodyweightIDs.contains(exercise.exerciseID),
                             isPair: pairIDs.contains(exercise.exerciseID),
                             pairPerSide: PairedDumbbells.bothHandsPerLeg.contains(exercise.exerciseID), loadKind: load, repRange: nil, large: true,
                             onSave: { change in
                                 guard PastSession.editSet(ref, of: workout, change, context: context) else { return }
                                 corrected = ref
                                 editing = nil
                             },
                             onDelete: {
                                 let last = summary.exercises.flatMap(\.sets).filter { $0.status == .done }.count <= 1
                                 PastSession.deleteSet(ref, of: workout, context: context)
                                 corrected = nil
                                 editing = nil
                                 if last { onEmptied() }
                             })
            .id(ref)
    }
}

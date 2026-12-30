import SwiftUI
import SwiftData
import CenitCore
import CenitDesign
import CenitImport

/// "Revisa tu plan": los días leídos, cada ejercicio reconocido, para confirmar ("¿Es este?") o nuevo, editar antes de
/// guardar, cómo sube y Guardar. Nada entra sin pasar por aquí.
struct ImportReviewStep: View {
    @Bindable var model: ImportModel
    let programSink: any ProgramSink
    var onSaved: (ImportSaveResult) -> Void

    @Environment(\.modelContext) private var context
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var editing: UUID?
    /// Los días que se abrieron para ver sus ejercicios.
    @State private var openDays: Set<UUID> = []
    @AccessibilityFocusState private var focusedQuestion: UUID?
    @State private var showsProgression = false
    @State private var didSave = false
    @State private var replacement: ProgramReplacement?
    @State private var confirmedRunID: String?
    @State private var saveError = false
    /// Cómo se quiso guardar la última vez (rutinas o programa), para que "Reintentar" haga lo mismo.
    @State private var lastSaveAsProgram = false
    /// Cuántas sesiones del archivo son nuevas y cuántas ya estaban en Cénit.
    @State private var duplicates: (new: Int, existing: Int)?
    @State private var historyUnavailable = false
    @State private var historyChanged = false
    @Environment(\.dismiss) private var dismiss

    static func historyAction(new: Int, includesRoutines: Bool) -> String {
        switch (new, includesRoutines) {
        case (0, false): return String(localized: "Cerrar")
        case (0, true): return String(localized: "Guardar las rutinas")
        case (1, false): return String(localized: "Guardar 1 sesión")
        case (1, true): return String(localized: "Guardar rutinas y 1 sesión")
        case (_, false): return String(localized: "Guardar \(new) sesiones")
        case (_, true): return String(localized: "Guardar rutinas y \(new) sesiones")
        }
    }

    static func pendingItems(_ review: ImportReview) -> [ImportReview.Item] {
        review.days.flatMap(\.items).filter { $0.needsDecision || $0.hasProblem }
    }

    var body: some View {
        if let review = model.review {
            content(review)
                .sheet(item: Binding(get: { editing.map(EditTarget.init) }, set: { editing = $0?.id })) { target in
                    ImportExerciseSheet(model: model, itemID: target.id, draft: review)
                }
                .sheet(item: $replacement, onDismiss: {
                    guard let confirmedRunID else { return }
                    self.confirmedRunID = nil
                    save(asProgram: true, replacingRunID: confirmedRunID)
                }) { current in
                    CenitConfirmSheet(title: Text("¿Cambiar de programa?"),
                                      message: Text("Terminará «\(current.name)». Las rutinas que creó se quedarán sin días asignados. Tu historial se conserva."),
                                      confirm: Text("Cambiar a este programa"), cancel: Text("Seguir con el mío"), role: .normal) {
                        confirmedRunID = current.runID
                    }
                }
                .sheet(isPresented: $showsProgression) { ProgressionSheet(review: review) }
        }
    }

    private struct EditTarget: Identifiable { let id: UUID }

    private func content(_ review: ImportReview) -> some View {
        let pending = Self.pendingItems(review)
        let historyOnly = review.days.isEmpty && !review.plan.history.isEmpty
        let checkingHistory = !review.plan.history.isEmpty && duplicates == nil
        let summary = pending.isEmpty ? (checkingHistory ? "" : ImportText.pendingSummary(review))
            : String(localized: "Ejercicios por revisar: \(pending.count).")
        return VStack(alignment: .leading, spacing: CenitSpacing.stack) {
            ImportTitle(title: model.isShared ? Text("La rutina que te pasaron") : (historyOnly ? Text("Revisa tu historial") : Text("Revisa tu plan")),
                        subtitle: Text(verbatim: HoyReachableRecord.keepingUnits("\(ImportText.readSummary(review)) \(summary)")))
            // Una rutina que te pasaron ya dice de dónde viene en el título.
            if !model.isShared { originCard(review) }
            // Lo que falta se contesta aquí, una pregunta a la vez; los días quedan plegados debajo.
            if let first = pending.first { questionCard(first, count: pending.count, review: review) }
            if let duplicates, let line = ImportText.duplicates(new: duplicates.new, existing: duplicates.existing) {
                TrainingSummaryText(line).cenitText(.meta, numeric: true)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, CenitSpacing.inline)
            }
            if !review.plan.issues.isEmpty { issues(review.plan.issues) }
            if !review.days.isEmpty {
                VStack(spacing: CenitSpacing.item) {
                    ForEach(review.days) { day in dayView(day, review: review) }
                }
            }
            if review.exerciseCount > 0 { progressionRow(review) }
            saveButtons(review)
        }
        // Con VoiceOver, al contestar la lectura pasa a la pregunta que sigue en vez de perderse.
        .onChange(of: pending.first?.id) { _, next in focusedQuestion = next }
        .animation(CenitMotion.animation(CenitMotion.tick, reduceMotion: reduceMotion), value: pending.first?.id)
        // Qué pasó, que lo importado sigue aquí y el arreglo ("Reintentar"), nunca un "OK" mudo.
        .alert(Text("No se guardó la importación"), isPresented: $saveError) {
            Button("Reintentar") { save(asProgram: lastSaveAsProgram) }
            Button("Seguir revisando", role: .cancel) {}
        } message: {
            Text("No se pudo escribir en este iPhone. Lo que importaste sigue aquí: vuelve a intentarlo.")
        }
        .alert(Text("Cambió tu historial. Revisa el nuevo recuento antes de guardar."), isPresented: $historyChanged) {
            Button("Seguir revisando", role: .cancel) {}
        }
        .task(id: review.plan.history) { refreshCount(review) }
    }

    private func refreshCount(_ review: ImportReview) {
        do {
            duplicates = try ImportDuplicates.split(review.plan.history, in: context)
            historyUnavailable = false
        } catch {
            duplicates = nil
            historyUnavailable = true
        }
    }

    private func originCard(_ review: ImportReview) -> some View {
        VStack(alignment: .leading, spacing: CenitSpacing.inline) {
            TrainingSummaryText(ImportText.originTitle(review.plan.origin)).cenitText(.meta)
            TrainingSummaryText(ImportText.planLine(review)).cenitText(.supporting, numeric: true)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(CenitSpacing.cardPadding)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(CenitColor.fill, in: RoundedRectangle(cornerRadius: CenitRadius.row, style: .continuous))
        .accessibilityElement(children: .combine)
    }

    private func issues(_ issues: [ImportIssue]) -> some View {
        DisclosureGroup {
            VStack(alignment: .leading, spacing: CenitSpacing.item) {
                ForEach(Array(issues.enumerated()), id: \.offset) { _, issue in
                    Text(ImportText.issue(issue))
                        .cenitFont(.meta)
                        .foregroundStyle(issue.severity == .error ? CenitColor.label : CenitColor.secondaryLabel)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            .padding(.top, CenitSpacing.item)
        } label: {
            TrainingSummaryText(String(localized: "Para revisar · \(issues.count)")).cenitFont(.supporting, weight: .semibold)
                .frame(minHeight: CenitButtonHeight.minTapTarget)
        }
        .tint(CenitColor.secondaryLabel)
        .padding(.horizontal, CenitSpacing.inline)
    }

    // MARK: Días

    /// Un día plegado: su nombre, cuánto trae y sus figuras. Tocarlo enseña los ejercicios y el tipo del día.
    private func dayView(_ day: ImportReview.Day, review: ImportReview) -> some View {
        let type = TrainingType(rawValue: day.type.rawValue) ?? .full
        let isOpen = openDays.contains(day.id)
        return VStack(alignment: .leading, spacing: CenitSpacing.item) {
            Button {
                withAnimation(CenitMotion.animation(CenitMotion.tick, reduceMotion: reduceMotion)) { _ = openDays.formSymmetricDifference([day.id]) }
            } label: {
                HStack(spacing: CenitSpacing.group) {
                    VStack(alignment: .leading, spacing: CenitSpacing.line) {
                        dayTitle(day)
                        TrainingSummaryText(day.items.isEmpty ? String(localized: "Este día no trae ejercicios: no se guarda") : ImportText.dayLine(day))
                            .cenitText(.meta, numeric: true)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    if !isOpen, !typeSize.isAccessibilitySize {
                        HStack(spacing: Self.figureOverlap) {
                            ForEach(day.items.prefix(Self.figureCount)) { item in ExerciseImage(size: .stack, artwork: Figures.of(item.artworkKey)) }
                        }
                        .accessibilityHidden(true)
                    }
                    Image(systemName: "chevron.down").cenitIcon(.chevron).foregroundStyle(CenitColor.tertiaryLabel)
                        .rotationEffect(.degrees(isOpen ? 180 : 0))
                        .accessibilityHidden(true)
                }
                .frame(minHeight: CenitButtonHeight.minTapTarget)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityElement(children: .combine)
            .accessibilityValue(isOpen ? Text("Abierto") : Text("Cerrado"))
            // El tipo se confirma sin abrir el día.
            if isOpen || day.typeNeedsConfirmation { typeMenu(day, type: type) }
            if isOpen { ForEach(day.items) { item in row(item, review: review) } }
        }
        .padding(CenitSpacing.cardPadding)
        .background(CenitColor.fill, in: RoundedRectangle(cornerRadius: CenitRadius.card, style: .continuous))
        .trainingType(type)
    }

    /// Las figuras que asoman en un día plegado.
    private static let figureCount = 3
    private static let figureOverlap: CGFloat = -12

    // MARK: Una pregunta a la vez

    private func questionCard(_ item: ImportReview.Item, count: Int, review: ImportReview) -> some View {
        let origin = review.plan.origin
        let day = review.days.first { $0.items.contains { $0.id == item.id } }
        return VStack(alignment: .leading, spacing: CenitSpacing.cardPadding) {
            Text(count == 1 ? String(localized: "Falta 1 respuesta") : String(localized: "Faltan \(count) respuestas"))
                .cenitFont(.meta, weight: .semibold, numeric: true)
                .contentTransition(.numericText())
            HStack(spacing: CenitSpacing.cardPadding) {
                if item.state != .new { ExerciseImage(size: .top, artwork: Figures.of(item.artworkKey)) }
                VStack(alignment: .leading, spacing: CenitSpacing.line) {
                    Text(verbatim: review.displayName(item)).cenitText(.sectionTitle)
                    Text(ImportText.question(item, origin: origin)).cenitText(.supporting)
                }
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityElement(children: .combine)
                .accessibilityFocused($focusedQuestion, equals: item.id)
            }
            let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: CenitSpacing.item)) : AnyLayout(HStackLayout(spacing: CenitSpacing.item))
            layout {
                if item.needsDecision {
                    Button { model.review?.accept(item.id) } label: {
                        if item.state == .confirm { Text("Sí, es ese") } else { Text("Crear") }
                    }
                    .buttonStyle(.cenitCapsule(.primary, size: .primary, fullWidth: true, wraps: true))
                    .accessibilityHint(item.state == .confirm ? Text("Usa \(review.displayName(item))") : Text("Crea el ejercicio"))
                }
                Button { editing = item.id } label: { item.needsDecision ? Text("Es otro") : Text("Editar") }
                    .buttonStyle(.cenitCapsule(item.needsDecision ? .secondary : .primary, size: .primary, fullWidth: true, wraps: true))
            }
        }
        .padding(CenitSpacing.cardPadding)
        .background(CenitColor.fill, in: RoundedRectangle(cornerRadius: CenitRadius.card, style: .continuous))
        .trainingType(day.flatMap { TrainingType(rawValue: $0.type.rawValue) } ?? .full)
        .id(item.id)
        .transition(reduceMotion ? .opacity : .asymmetric(insertion: .move(edge: .trailing).combined(with: .opacity), removal: .opacity))
        .sensoryFeedback(.selection, trigger: count)
    }

    private func dayTitle(_ day: ImportReview.Day) -> some View {
        Group {
            if case .csv = model.review?.plan.origin { Text(verbatim: day.displayName) }
            else if model.isShared { Text(verbatim: day.displayName) }
            else { TrainingSummaryText(String(localized: "Día \(day.number) · \(day.displayName)")) }
        }
        .cenitText(.rowTitle)
        .fixedSize(horizontal: false, vertical: true)
    }

    private func typeMenu(_ day: ImportReview.Day, type: TrainingType) -> some View {
        Menu {
            Picker(selection: Binding(get: { day.type }, set: { model.review?.setType(day.id, $0) })) {
                ForEach(ImportedTrainingType.allCases, id: \.self) { value in
                    Text(verbatim: (TrainingType(rawValue: value.rawValue) ?? .full).name).tag(value)
                }
            } label: { Text("Tipo") }
        } label: {
            HStack(spacing: CenitSpacing.inline) {
                TypeDot(type, filled: true, diameter: Self.dotDiameter)
                Text(verbatim: type.name)
                if day.typeNeedsConfirmation { Text("· confirma") }
            }
            .cenitText(.supporting)
            .frame(minHeight: CenitButtonHeight.compact)
            .contentShape(Rectangle())
        }
        .accessibilityLabel(Text("Tipo: \(type.name)"))
        .accessibilityValue(day.typeNeedsConfirmation ? Text("Confirma") : Text(verbatim: ""))
        .accessibilityHint(Text("Cambia el tipo de este día"))
    }

    /// El punto del tipo junto al menú de cada día.
    private static let dotDiameter: CGFloat = 10

    private func row(_ item: ImportReview.Item, review: ImportReview) -> some View {
        let attention = item.state != .ok || item.hasProblem
        return VStack(alignment: .leading, spacing: CenitSpacing.item) {
            Button { editing = item.id } label: {
                HStack(spacing: CenitSpacing.group) {
                    if item.state == .new {
                        Circle().strokeBorder(CenitColor.tertiaryLabel, lineWidth: CenitStroke.hairline)
                            .frame(width: CenitButtonHeight.round, height: CenitButtonHeight.round)
                    } else {
                        ExerciseImage(size: .row, artwork: Figures.of(item.artworkKey))
                    }
                    VStack(alignment: .leading, spacing: CenitSpacing.line) {
                        Text(verbatim: review.displayName(item)).cenitText(.bodyText).fixedSize(horizontal: false, vertical: true)
                        Text(ImportText.setsLine(item.exercise)).cenitText(.meta, numeric: true)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    if attention { stateLabel(item) }
                }
                .frame(minHeight: CenitButtonHeight.minTapTarget)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityElement(children: .combine)
            .accessibilityHint(Text("Edita el ejercicio"))
        }
        .cenitListRow()
    }

    private func stateLabel(_ item: ImportReview.Item) -> some View {
        Group {
            if item.hasProblem { Text("Falta") }
            else if item.state == .confirm { Text("Confirma") }
            else { Text("Nuevo") }
        }
        .cenitFont(.meta)
        .foregroundStyle(CenitColor.label)
    }

    // MARK: Cómo sube y guardar

    private func progressionRow(_ review: ImportReview) -> some View {
        Button { showsProgression = true } label: {
            HStack(spacing: CenitSpacing.item) {
                VStack(alignment: .leading, spacing: CenitSpacing.line) {
                    Text("Cómo sube").cenitText(.bodyText)
                    Text(ImportText.progressionSummary(review)).cenitText(.meta)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                if let increment = ImportText.increment(review) {
                    Text(increment).cenitText(.supporting, numeric: true)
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
        .accessibilityElement(children: .combine)
    }

    private func saveButtons(_ review: ImportReview) -> some View {
        VStack(spacing: CenitSpacing.item) {
            if review.plan.program != nil {
                Button("Guardar como programa") { save(asProgram: true) }
                    .buttonStyle(.cenitCapsule(.primary, size: .primary, fullWidth: true, wraps: true))
                    .disabled(!review.canSave)
                Button { save(asProgram: false) } label: {
                    Text("Guardar solo las rutinas").cenitText(.supporting, weight: .semibold)
                        .frame(maxWidth: .infinity, minHeight: CenitButtonHeight.compact)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .disabled(!review.canSave)
            } else if !review.plan.history.isEmpty {
                if let duplicates {
                    let includesRoutines = review.exerciseCount > 0
                    Button {
                        if duplicates.new == 0 && !includesRoutines {
                            refreshCount(review)
                            if self.duplicates?.new == 0 { dismiss.closingKeyboard() }
                            else if !historyUnavailable { historyChanged = true }
                        }
                        else { save(asProgram: false) }
                    } label: {
                        Text(Self.historyAction(new: duplicates.new, includesRoutines: includesRoutines))
                    }
                    .buttonStyle(.cenitCapsule(.primary, size: .primary, fullWidth: true, wraps: true))
                    .disabled(!review.canSave)
                } else if historyUnavailable {
                    Text("No se pudo leer tu historial para comprobar sesiones repetidas.").cenitText(.supporting)
                    Button("Reintentar") { refreshCount(review) }
                        .buttonStyle(.cenitCapsule(.secondary, size: .primary, fullWidth: true, wraps: true))
                } else {
                    ProgressView()
                }
            } else {
                Button { save(asProgram: false) } label: {
                    model.isShared ? Text("Guardar la rutina") : Text("Guardar las rutinas")
                }
                .buttonStyle(.cenitCapsule(.primary, size: .primary, fullWidth: true, wraps: true))
                .disabled(!review.canSave)
            }
            if let blocker = ImportText.saveBlocker(review) {
                Text(blocker)
                    .cenitText(.meta, numeric: true)
                    .frame(maxWidth: .infinity)
                    .multilineTextAlignment(.center)
            }
        }
    }

    private func save(asProgram: Bool, replacingRunID: String? = nil) {
        guard !didSave, let review = model.review, review.plan.history.isEmpty || duplicates != nil else { return }
        lastSaveAsProgram = asProgram
        do {
            if let result = try model.save(context: context, programSink: programSink, asProgram: asProgram, now: .now,
                                           reviewedNewSessions: duplicates?.new, replacingRunID: replacingRunID) {
                didSave = true
                onSaved(result)
            }
        } catch let warning as ProgramReplacement {
            replacement = warning
        } catch ImportDuplicates.ValidationError.historyChanged {
            refreshCount(review)
            historyChanged = !historyUnavailable
        } catch ImportDuplicates.ValidationError.unavailable {
            duplicates = nil
            historyUnavailable = true
        } catch {
            // Lo que alcanzó a prepararse se quita, para que «Reintentar» no lo repita.
            context.rollback()
            saveError = true
        }
    }
}

// MARK: - Editar un ejercicio

/// Tocar un ejercicio de la revisión: qué ejercicio es (de la biblioteca o nuevo), sus series y quitarlo.
private struct ImportExerciseSheet: View {
    @Bindable var model: ImportModel
    let itemID: UUID
    @Environment(\.dismiss) private var dismiss
    @State private var search = ""
    @State private var newName = ""
    @State private var sets = 3
    @State private var reps = 10
    @State private var seconds = 45
    @State private var weight = 0.0
    @State private var loaded = false
    /// "Crear con detalles": Nuevo ejercicio v1 con el nombre escrito.
    @State private var creatingDetails = false

    @State private var draft: ImportReview

    init(model: ImportModel, itemID: UUID, draft: ImportReview) {
        self.model = model
        self.itemID = itemID
        _draft = State(initialValue: draft)
    }

    private var item: ImportReview.Item? { draft.days.flatMap(\.items).first { $0.id == itemID } }

    var body: some View {
        if let item {
            CenitSheetScreen(Text(verbatim: draft.displayName(item)), fit: .large, background: CenitColor.background, pinned: true) {
                HoySheetClose { dismiss.closingKeyboard() }
            } content: {
                Text(writtenLine(item)).cenitText(.supporting).fixedSize(horizontal: false, vertical: true)
                plan(item)
                identity(item, review: draft)
                SeparatedRows {
                    ActionRow(systemImage: "trash", title: Text("Quitar del plan"), role: .destructive) {
                        model.review?.remove(itemID)
                        dismiss.closingKeyboard()
                    }
                }
                if item.needsDecision {
                    Text("Elige una opción para confirmar el ejercicio.").cenitText(.supporting)
                }
            } footer: {
                Button("Listo") { apply(item); dismiss.closingKeyboard() }
                    .buttonStyle(.cenitCapsule(.primary, size: .primary, fullWidth: true, wraps: true))
                    .disabled(item.needsDecision)
            }
            .onAppear(perform: load)
        }
    }

    private func writtenLine(_ item: ImportReview.Item) -> String {
        if model.isShared { return item.exercise.name }
        if case .csv = model.review?.plan.origin { return String(localized: "El archivo dice «\(item.exercise.name)»") }
        return String(localized: "Tu IA escribió «\(item.exercise.name)»")
    }

    private var isTimed: Bool { item?.exercise.workingSets.first?.kind.isTimed == true }

    private func load() {
        guard !loaded, let item else { return }
        loaded = true
        let first = item.exercise.workingSets.first
        sets = max(1, item.exercise.workingSets.count)
        reps = first?.reps ?? item.exercise.repRange?.min ?? 10
        if item.missingReps { reps = max(1, min(100, reps)) }
        seconds = first?.seconds ?? 45
        weight = first?.weight ?? 0
        if case .create(let name) = item.resolution { newName = name } else { newName = item.exercise.name }
    }

    private func apply(_ item: ImportReview.Item) {
        // Solo la elección final se propaga a las coincidencias de otros días.
        switch item.resolution {
        case .library(let key):
            model.review?.choose(itemID, key: key)
        case .create:
            let name = newName.trimmingCharacters(in: .whitespacesAndNewlines)
            model.review?.create(itemID, name: name.isEmpty ? item.exercise.name : name)
        case .pending: return
        }
        model.review?.applyEditor(itemID, count: sets, reps: reps, seconds: seconds, weight: weight)
    }

    private func plan(_ item: ImportReview.Item) -> some View {
        VStack(alignment: .leading, spacing: CenitSpacing.group) {
            // El título del grupo no repite la primera fila ("Series" sobre "Series").
            Text("Series y peso").cenitText(.rowTitle).accessibilityAddTraits(.isHeader)
            stepperRow(Text("Series")) {
                CenitStepper(Text("Series"), value: $sets, in: 1...20, step: 1) { $0.formatted() }
            }
            if isTimed {
                stepperRow(Text("Segundos")) {
                    CenitStepper(Text("Segundos"), value: $seconds, in: 5...600, step: 5) { SessionText.seconds($0) }
                }
            }
            if !isTimed || item.missingReps {
                let label = item.missingReps ? Text("Solo las reps que faltan") : Text("Reps")
                stepperRow(label) {
                    CenitStepper(label, value: $reps, in: 1...100, step: 1) { $0.formatted() }
                }
            }
            stepperRow(Text("Peso")) {
                // En la unidad elegida (de 2.5 en 2.5 kg o de 5 en 5 lb); se guarda en kilos. Un plan en libras se respeta:
                // 225 lb leídas siguen siendo 225 lb.
                let unit = WeightDisplay.unit
                let shown = Binding<Double>(get: { MassText.shown(weight, unit: unit) }, set: { weight = MassText.edited($0, current: weight, unit: unit) })
                CenitStepper(Text("Peso"), value: shown, in: 0...(unit == .pounds ? 1100 : 500), step: unit == .pounds ? 5 : 2.5) { value in
                    value > 0 ? MassText.native(value, unit: unit) : String(localized: "Sin peso")
                }
            }
        }
    }

    private func stepperRow<Control: View>(_ title: Text, @ViewBuilder control: () -> Control) -> some View {
        ViewThatFits(in: .horizontal) {
            HStack { title.cenitText(.bodyText); Spacer(minLength: CenitSpacing.group); control() }
            VStack(alignment: .leading, spacing: CenitSpacing.item) { title.cenitText(.bodyText); control() }
        }
    }

    private func identity(_ item: ImportReview.Item, review: ImportReview) -> some View {
        let query = ExerciseMatcher.normalize(search)
        let suggested = review.entry(item.suggestedKey)
        let selectedKey: String? = if case .library(let key) = item.resolution { key } else { nil }
        let candidates = review.library
            .filter { query.isEmpty ? $0.key != suggested?.key && $0.key != selectedKey : ExerciseMatcher.normalize("\($0.name) \($0.nameEN)").contains(query) }
            .prefix(query.isEmpty ? 6 : 30)
        let name = newName.isEmpty ? item.exercise.name : newName
        let existing = review.existingExercise(named: name)
        let creating: Bool = if case .create = item.resolution { true } else { false }
        return VStack(alignment: .leading, spacing: CenitSpacing.group) {
            Text("Es este ejercicio").cenitText(.rowTitle).accessibilityAddTraits(.isHeader)
            SearchField(text: $search, prompt: Text("Buscar en la biblioteca"))
            SeparatedRows {
                if let suggested, query.isEmpty {
                    libraryRow(suggested, selected: selectedKey == suggested.key, subtitle: Text("Sugerido"))
                }
                if query.isEmpty, selectedKey != suggested?.key, let selected = review.entry(selectedKey) {
                    libraryRow(selected, selected: true, subtitle: nil)
                }
                ForEach(Array(candidates)) { entry in
                    libraryRow(entry, selected: selectedKey == entry.key, subtitle: nil)
                }
                if existing == nil {
                    RadioRow(Text("Crear «\(name)»"), subtitle: Text("Ejercicio nuevo en tu biblioteca"), isOn: creating) {
                        draft.create(itemID, name: name)
                    } leading: {
                        Image(systemName: "plus").cenitIcon(.inRow)
                            .frame(width: CenitButtonHeight.filter, height: CenitButtonHeight.filter)
                            .background(CenitColor.fill, in: Circle())
                    }
                }
            }
            TextField(text: $newName, prompt: Text("Nombre del ejercicio nuevo")) { Text("Nombre del ejercicio nuevo") }
                .cenitFont(.bodyText)
                .padding(.horizontal, CenitSpacing.controlPadding)
                .frame(minHeight: CenitButtonHeight.compact)
                .background(CenitColor.fill, in: Capsule())
                .submitLabel(.done)
            Button { creatingDetails = true } label: {
                Label { Text("Crear con músculos, equipo y foto") } icon: { Image(systemName: "square.and.pencil") }
                    .cenitFont(.supporting, weight: .semibold)
                    .frame(minHeight: CenitButtonHeight.minTapTarget)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .foregroundStyle(CenitColor.label)
            .padding(.horizontal, CenitSpacing.inline)
            .disabled(existing != nil)
            .fullScreenCover(isPresented: $creatingDetails) {
                ExerciseFormView(target: .create(name: name)) { exercise in
                    model.review?.include(exercise.libraryValue, for: itemID)
                    draft.adopt(exercise.libraryValue, for: itemID)
                }
            }
        }
    }

    private func libraryRow(_ entry: LibraryExercise, selected: Bool, subtitle: Text?) -> some View {
        RadioRow(Text(verbatim: AppLanguage.pick(es: entry.name, en: entry.nameEN)), subtitle: subtitle, isOn: selected) {
            draft.choose(itemID, key: entry.key)
        }
    }
}

// MARK: - Cómo sube

/// La regla de cada ejercicio, como quedó leída. Se cambia después en Editar rutina.
private struct ProgressionSheet: View {
    @Environment(\.dismiss) private var dismiss
    let review: ImportReview

    var body: some View {
        CenitSheetScreen(Text("Cómo sube"), subtitle: Text("Las reglas son fijas y explicables. Cámbialas después en Editar rutina."),
                         fit: .large, background: CenitColor.background, pinned: true) {
            HoySheetClose { dismiss.closingKeyboard() }
        } content: {
            ForEach(review.days) { day in
                VStack(alignment: .leading, spacing: CenitSpacing.item) {
                    Text(verbatim: day.displayName).cenitText(.rowTitle).accessibilityAddTraits(.isHeader)
                    SeparatedRows {
                        ForEach(day.items) { item in
                            HStack(alignment: .firstTextBaseline) {
                                Text(verbatim: review.displayName(item)).cenitText(.bodyText).frame(maxWidth: .infinity, alignment: .leading)
                                Text(ImportText.progressionName(item.exercise, loadStep: step(item, review)))
                                    .cenitText(.meta)
                                    .multilineTextAlignment(.trailing)
                            }
                            .cenitListRow()
                            .accessibilityElement(children: .combine)
                        }
                    }
                }
            }
        } footer: { EmptyView() }
    }

    private func step(_ item: ImportReview.Item, _ review: ImportReview) -> Double {
        if case .library(let key) = item.resolution, let entry = review.entry(key) { return (LoadKind(rawValue: entry.load) ?? .barbell).step }
        return LoadKind.barbell.step
    }
}

import SwiftUI
import SwiftData
import CenitCore
import CenitDesign

/// Editar rutina v2: nombre, tipo, días (la fila y la hoja de `DiasRutinaV1`), ejercicios (agregar, quitar, ordenar,
/// superseries y series con su tipo), cómo sube, descanso y nota. "Listo" guarda en SwiftData (y quita a las otras rutinas
/// los días que pasaron a esta) y Hoy y Entrenar se actualizan solos; "Cancelar" no cambia nada, tampoco en las otras
/// rutinas. Con `.new` es "Crear rutina".
struct RoutineEditorView: View {
    let target: RoutineEditorTarget

    @Environment(AppModel.self) private var app
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Environment(\.horizontalSizeClass) private var sizeClass
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var draft = RoutineDraft()
    @State private var original = RoutineDraft()
    @State private var loaded = false
    @State private var open: UUID?
    @State private var addsExercise = false
    @State private var confirmsDiscard = false
    @State private var saveFailed = false
    @State private var confirmsDelete = false
    /// La hoja de días abierta, con quién tiene cada día al abrirla.
    @State private var daysSheet: RoutineDays?
    /// "Cómo sube" abierto para un ejercicio de la rutina.
    @State private var progressionItem: ProgressionTarget?
    @FocusState private var focusesName: Bool

    private var routine: Routine? {
        guard case .edit(let key) = target else { return nil }
        return try? context.fetch(FetchDescriptor<Routine>(predicate: #Predicate { $0.key == key })).first
    }

    /// Otra rutina ya se llama igual (sin distinguir mayúsculas ni acentos).
    private var repeatsName: Bool {
        let name = RoutineDraft.normalized(draft.name)
        guard !name.isEmpty else { return false }
        let others = (try? context.fetch(FetchDescriptor<Routine>())) ?? []
        return others.contains { $0.key != draft.key && RoutineDraft.normalized($0.localizedName) == name }
    }

    var body: some View {
        ScrollViewReader { proxy in
        ScrollView {
            VStack(alignment: .leading, spacing: CenitSpacing.stack) {
                nameAndType
                if draft.items.isEmpty {
                    Text("Puedes guardar la rutina vacía y agregar ejercicios después.").cenitText(.supporting)
                }
                exercises
                footer.id("fondo")
            }
            .padding(.horizontal, CenitSpacing.screenMargin)
            .padding(.bottom, CenitSpacing.screenBottom)
            .frame(maxWidth: sizeClass == .regular ? RoutinesView.regularWidth : .infinity)
            .frame(maxWidth: .infinity)
        }
        .safeAreaInset(edge: .top, spacing: 0) {
            VStack(spacing: CenitSpacing.inline) {
                header
                if let row = draft.brokenRow {
                    Text("Falta el ejercicio de la fila \(row). No se puede guardar la rutina.").cenitText(.supporting)
                } else if saveFailed {
                    Text("No se pudo guardar tu último cambio.").cenitText(.supporting)
                }
            }
            .padding(.horizontal, CenitSpacing.screenMargin)
            .padding(.vertical, CenitSpacing.item)
            .frame(maxWidth: sizeClass == .regular ? RoutinesView.regularWidth : .infinity)
            .frame(maxWidth: .infinity)
            .background { CenitGroundTop().clipped().ignoresSafeArea(edges: .top).allowsHitTesting(false) }
        }
        .scrollIndicators(.hidden)
        .scrollDismissesKeyboard(.interactively)
        .defaultScrollAnchor(DemoClock.scrollTarget == "fondo" ? .bottom : .top)
        .task {
            guard let target = DemoClock.scrollTarget else { return }
            try? await Task.sleep(for: .milliseconds(300))
            proxy.scrollTo(target == "fondo" ? "fondo" : target, anchor: target == "fondo" ? .bottom : .top)
        }
        }
        // Fondo neutro, como Ficha y Ajustes (§4): el color del tipo va en sus puntos y en el selector, no en la pantalla.
        .cenitBalancedEdges()
        .cenitScreenBackground(ground: true)
        .foregroundStyle(CenitColor.label)
        .trainingType(draft.type)
        .animation(motion, value: open)
        .animation(motion, value: draft.items.map(\.id))
        .transaction(value: loaded) { $0.disablesAnimations = true }
        .interactiveDismissDisabled(draft != original)
        .onAppear(perform: load)
        .sheet(isPresented: $addsExercise) { addSheet }
        .sheet(item: $progressionItem) { target in progressionSheet(target.id) }
        .sheet(isPresented: Binding { daysSheet != nil } set: { if !$0 { daysSheet = nil } }) { daysSheetView }
        // Las confirmaciones con la hoja de Cénit; el que cancela dice qué conservas.
        .cenitConfirm(isPresented: $confirmsDiscard, title: Text("¿Descartar los cambios?"),
                      confirm: Text("Descartar"), cancel: Text("Seguir editando")) { dismiss.closingKeyboard() }
        .cenitConfirm(isPresented: $confirmsDelete, title: Text("¿Borrar esta rutina?"),
                      message: Text(routine.map { RoutineDeletion.message(RoutineDeletion.impact(of: $0, context: context)) } ?? ""),
                      confirm: Text("Borrar rutina"), cancel: Text("Conservar la rutina")) { deleteRoutine() }
    }

    /// Borrar desde el editor (decisión: el diseño no lo dibuja; va al final, con el botón destructivo del sistema v3).
    /// Quita la rutina de sus días y del programa, y cierra el editor.
    private func deleteRoutine() {
        guard let routine else { return }
        RoutineDeletion.delete(routine, context: context)
        dismiss.closingKeyboard()
    }

    private var motion: Animation? { CenitMotion.animation(CenitMotion.tick, reduceMotion: reduceMotion) }

    private func load() {
        guard !loaded else { return }
        loaded = true
        if let routine {
            draft = RoutineDraft(routine: routine)
        } else {
            draft = target.newDraft(context: context, now: app.now)
            focusesName = true
        }
        original = draft
        // `-cenitScreen editar-rutina`: abierto el segundo ejercicio, como el diseño.
        switch DemoScreen.fromLaunchArguments() {
        case .editarRutina: if draft.items.indices.contains(1) { open = draft.items[1].id }
        // `-cenitScreen dias-rutina` y `dias-rutina-cambio`: la hoja de días abierta (en el cambio, con el lunes de Pierna).
        case .diasRutina: daysSheet = RoutineDays(routineKey: draft.key, selected: draft.weekdays, context: context)
        case .diasRutinaCambio: daysSheet = RoutineDays(routineKey: draft.key, selected: draft.weekdays.union([1]), context: context)
        // `-cenitScreen sube`: Cómo sube del press inclinado, con la doble progresión de 8 a 10 del diseño.
        case .sube:
            if draft.items.indices.contains(1) {
                open = draft.items[1].id
                draft.items[1].progression = .doubleProgression(minReps: 8, maxReps: 10, increment: draft.items[1].loadKind.step)
                draft.items[1].repRange = 8...10
                original = draft
                progressionItem = ProgressionTarget(id: draft.items[1].id)
            }
        default:
            #if DEBUG
            // `-cenitEscenario amrap-editor`: abierto el ejercicio, para ver el tipo de cada serie.
            if DebugScenario.current == .amrapEditor, let first = draft.items.first { open = first.id }
            #endif
            break
        }
    }

    // MARK: Cómo sube

    @ViewBuilder
    private func progressionSheet(_ id: UUID) -> some View {
        if let index = draft.items.firstIndex(where: { $0.id == id }) {
            let item = draft.items[index]
            let key = item.exerciseKey
            let exercise = try? context.fetch(FetchDescriptor<Exercise>(predicate: #Predicate { $0.key == key })).first
            let last = TrainingHistory(context: context, before: app.now).outcomes(of: key).last
            let estimate = last.flatMap { OneRepMax.estimate(sets: $0.sets.map { EffortSet($0) })?.trainingMax }
                .map { (($0 / item.loadKind.step).rounded()) * item.loadKind.step }
            RoutineProgressionSheet(name: item.name, loadKind: item.loadKind,
                             currentWeight: item.workingSets.first(where: { !$0.kind.isTimed })?.weight,
                             choice: ProgressionChoice(item: item, fallback: exercise?.progression, estimatedTrainingMax: estimate)) { choice in
                guard let index = draft.items.firstIndex(where: { $0.id == id }) else { return }
                choice.apply(to: &draft.items[index])
            }
            .trainingType(draft.type)
        }
    }

    // MARK: Cabecera

    private var isEditing: Bool {
        if case .edit = target { return true }
        return false
    }

    private var header: some View {
        TrainingEditorHeader(title: Text(isEditing ? "Editar rutina" : "Nueva rutina"),
                             action: Text("Guardar"), enabled: draft.canSave, nameFocused: focusesName, singleLineGap: CenitSpacing.item,
                             cancel: {
            guard draft != original else { dismiss.closingKeyboard(); return }
            UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
            confirmsDiscard = true
        }, save: save)
    }

    private func save() {
        let existing = routine
        guard target.commit(draft, into: existing, context: context, now: app.now) else {
            saveFailed = true
            return
        }
        dismiss.closingKeyboard()
    }

    // MARK: Nombre, tipo y días

    private var nameAndType: some View {
        VStack(alignment: .leading, spacing: CenitSpacing.group) {
            HStack(alignment: .center, spacing: CenitSpacing.item) {
                TextField(text: $draft.name, prompt: Text("Nombre de la rutina"), axis: .vertical) { Text("Nombre de la rutina") }
                    .cenitFont(.screenTitle)
                    .focused($focusesName)
                    .submitLabel(.done)
                    // Varias líneas solo para que un nombre largo se acomode: Intro (✓) cierra el teclado, no abre otra línea.
                    .onChange(of: draft.name) { _, name in
                        guard name.contains(where: \.isNewline) else { return }
                        draft.name = name.filter { !$0.isNewline }
                        focusesName = false
                    }
                Image(systemName: "pencil")
                    .cenitIcon(.inButton)
                    .foregroundStyle(CenitColor.tertiaryLabel)
                    .accessibilityHidden(true)
            }
            .padding(.bottom, CenitSpacing.item)
            .overlay(alignment: .bottom) {
                Rectangle().fill(CenitColor.separator).frame(height: CenitStroke.hairline)
            }
            // Avisa, sin impedir "Listo".
            if repeatsName {
                Text("Ya tienes una rutina con este nombre")
                    .cenitFont(.meta, weight: .semibold)
                    .foregroundStyle(CenitColor.Progress.due.color)
                    .transition(.opacity)
            }
            VStack(alignment: .leading, spacing: CenitSpacing.item) {
                Text("Tipo de entrenamiento").cenitText(.meta)
                TypeSelector(selection: $draft.type)
                    // Elegir el tipo cierra el teclado del nombre (se quedaba tapando el editor).
                    .onChange(of: draft.type) { focusesName = false }
                    // Cinco columnas: el nombre crece hasta XXXL y no más.
                    .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
            }
            daysRow
        }
        .padding(.horizontal, CenitSpacing.inline)
    }

    /// La fila "Días" (mismo patrón que "Cómo sube" y "Descanso"): abre la hoja "Días de <rutina>".
    private var daysRow: some View {
        Button {
            focusesName = false
            daysSheet = RoutineDays(routineKey: draft.key, selected: draft.weekdays, context: context)
        } label: {
            let layout = typeSize.isAccessibilitySize
                ? AnyLayout(VStackLayout(alignment: .leading, spacing: CenitSpacing.inline))
                : AnyLayout(HStackLayout(spacing: CenitSpacing.item))
            HStack(spacing: CenitSpacing.item) {
                layout {
                    Text("Días").cenitFont(.bodyText)
                    if !typeSize.isAccessibilitySize { Spacer(minLength: CenitSpacing.item) }
                    Text(RoutineDays.value(draft.weekdays))
                        .accessibilityLabel(Text(RoutineDays.spoken(draft.weekdays)))
                        .cenitFont(.bodyText)
                        .foregroundStyle(CenitColor.secondaryLabel)
                        .multilineTextAlignment(typeSize.isAccessibilitySize ? .leading : .trailing)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                Image(systemName: "chevron.right")
                    .cenitIcon(.chevron)
                    .foregroundStyle(CenitColor.tertiaryLabel)
                    .accessibilityHidden(true)
            }
            .cenitListRow()
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .overlay(alignment: .top) { Rectangle().fill(CenitColor.separator).frame(height: Self.separator) }
        .overlay(alignment: .bottom) { Rectangle().fill(CenitColor.separator).frame(height: Self.separator) }
        .accessibilityElement(children: .combine)
        .accessibilityHint(Text("Elegir qué días toca"))
    }

    /// Las líneas de arriba y abajo de la fila "Días" (media línea, como las de las hojas).
    private static let separator: CGFloat = CenitStroke.separator

    private var daysSheetView: some View {
        RoutineDaysSheet(routineName: draft.trimmedName, days: daysSheet ?? RoutineDays(others: [], selected: draft.weekdays)) {
            draft.weekdays = $0
        }
        .trainingType(draft.type)
    }

    // MARK: Ejercicios

    private struct Group: Identifiable {
        var id: UUID { items.first?.id ?? UUID() }
        var superset: Int?
        var items: [RoutineDraft.DraftItem]
    }

    private var groups: [Group] {
        var result: [Group] = []
        for item in draft.items {
            if let group = item.supersetGroup, var last = result.last, last.superset == group {
                last.items.append(item)
                result[result.count - 1] = last
            } else {
                result.append(Group(superset: item.supersetGroup, items: [item]))
            }
        }
        return result
    }

    private var exercises: some View {
        VStack(alignment: .leading, spacing: CenitSpacing.item) {
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .firstTextBaseline) { exercisesTitle; Spacer(minLength: CenitSpacing.item); summary }
                VStack(alignment: .leading, spacing: CenitSpacing.line) { exercisesTitle; summary }
            }
            .padding(EdgeInsets(top: 0, leading: CenitSpacing.inline, bottom: CenitSpacing.inline, trailing: CenitSpacing.inline))
            if draft.items.isEmpty {
                Text("Todavía no hay ejercicios")
                    .cenitText(.supporting)
                    .padding(.horizontal, CenitSpacing.inline)
            }
            let groups = groups
            ForEach(Array(groups.enumerated()), id: \.element.id) { index, group in
                VStack(alignment: .leading, spacing: 0) {
                    if let superset = group.superset {
                        // El nombre de un grupo de filas va en meta; "Separar" se toca en 44.
                        HStack {
                            TrainingSummaryText(String(localized: "Superserie · sin descanso entre ellos"))
                            Spacer(minLength: CenitSpacing.item)
                            Button("Separar") { draft.separate(group: superset) }
                                .buttonStyle(.plain)
                                .fontWeight(.semibold)
                                .foregroundStyle(CenitColor.label)
                                .frame(minHeight: CenitButtonHeight.minTapTarget)
                                .contentShape(Rectangle())
                        }
                        .cenitText(.meta)
                        .padding(.horizontal, CenitSpacing.rowPadding)
                    }
                    ForEach(group.items) { item in itemView(item) }
                }
                .padding(.top, group.superset != nil ? CenitSpacing.inline : 0)
                .padding(.bottom, group.superset != nil ? CenitSpacing.inline : 0)
                .background {
                    // Sin tinte: el grupo se ve por un contorno neutro (un relleno gris taparía el círculo del número).
                    if group.superset != nil {
                        RoundedRectangle(cornerRadius: CenitRadius.row, style: .continuous)
                            .strokeBorder(CenitColor.separator, lineWidth: CenitStroke.outline)
                    }
                }
                // Entre dos ejercicios (o grupos) sueltos, el botón chico que los une; ya no hay que adivinar el gesto.
                if index + 1 < groups.count, let last = group.items.last {
                    joinButton(after: last)
                }
            }
        }
    }

    /// "Unir en superserie": une el último ejercicio de arriba con el de abajo (y su superserie, si ya tiene).
    private func joinButton(after item: RoutineDraft.DraftItem) -> some View {
        Button { draft.joinWithNext(item.id) } label: {
            // Chico y callado: un enlace gris entre las filas, que se toca en 44 de alto.
            Label { Text("Unir en superserie") } icon: { Image(systemName: CenitSymbol.superset) }
                .cenitFont(.meta, weight: .semibold)
                .foregroundStyle(CenitColor.secondaryLabel)
                .frame(maxWidth: .infinity, minHeight: CenitButtonHeight.minTapTarget)
                .contentShape(Rectangle())
        }
        .buttonStyle(.cenitPress)
        .accessibilityHint(Text("Sin descanso entre los dos ejercicios"))
    }

    private var exercisesTitle: some View {
        Text("Ejercicios").cenitText(.sectionTitle).accessibilityAddTraits(.isHeader)
    }

    private var summary: some View {
        TrainingSummaryText(draft.summary).cenitText(.supporting, numeric: true)
    }

    @ViewBuilder
    private func itemView(_ item: RoutineDraft.DraftItem) -> some View {
        let isOpen = open == item.id
        let number = (draft.items.firstIndex { $0.id == item.id } ?? 0) + 1
        VStack(alignment: .leading, spacing: 0) {
            Button {
                // El teclado del nombre se cierra: si no, el ejercicio se abre debajo de él.
                focusesName = false
                open = isOpen ? nil : item.id
            } label: {
                HStack(spacing: CenitSpacing.group) {
                    // Como en el detalle de la rutina: el número chico y la figura en gris sobre un círculo neutro.
                    Text(number.formatted())
                        .cenitFont(.meta, numeric: true)
                        .foregroundStyle(CenitColor.tertiaryLabel)
                        .frame(width: RoutineDetailView.numberColumn, alignment: .leading)
                    ZStack {
                        Circle().fill(CenitColor.fill)
                        if let artwork = Figures.of(item.exerciseKey) {
                            ExerciseArtworkSilhouette(artwork, framing: .open, color: CenitColor.secondaryLabel).padding(CenitSpacing.item)
                        } else {
                            OwnExercisePictogram(key: item.exerciseKey).padding(CenitSpacing.inline)
                        }
                    }
                    .frame(width: RoutineDetailView.figure, height: RoutineDetailView.figure)
                    VStack(alignment: .leading, spacing: CenitSpacing.line) {
                        // Abierto ya se ve por su tarjeta: el nombre no cambia de peso (una cosa se marca una vez).
                        Text(item.name).cenitFont(.bodyText).fixedSize(horizontal: false, vertical: true)
                        TrainingSummaryText(RoutineDraft.planLine(item)).cenitText(.meta, numeric: true)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    if !typeSize.isAccessibilitySize, item.sets.count <= 6 {
                        HStack(spacing: CenitSpacing.inline) {
                            ForEach(item.sets) { set in PlannedSetDot(RoutineDetailData.dotKind(set.kind)) }
                        }
                    }
                    Image(systemName: "equal")
                        .cenitIcon(.inButton)
                        .foregroundStyle(CenitColor.tertiaryLabel)
                        .frame(minWidth: CenitButtonHeight.minTapTarget, minHeight: CenitButtonHeight.compact)
                        .contentShape(Rectangle())
                        .draggable(item.id.uuidString)
                        .accessibilityHidden(true)
                }
                .padding(CenitSpacing.item)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .contextMenu { menu(item) }
            // Quitar un ejercicio deslizando la fila a la izquierda (como Mail).
            .cenitSwipeToRemove { draft.remove(item.id) }
            .accessibilityElement(children: .combine)
            .accessibilityHint(Text(isOpen ? "Cerrar las series" : "Ver y cambiar las series"))
            .accessibilityAction(named: Text("Subir")) { draft.move(item.id, by: -1) }
            .accessibilityAction(named: Text("Bajar")) { draft.move(item.id, by: 1) }
            .accessibilityAction(named: Text("Quitar")) { draft.remove(item.id) }
            if isOpen, draft.items.contains(where: { $0.id == item.id }) {
                // Por id y no por índice: al quitar un ejercicio el índice viejo ya no existe.
                ItemEditor(item: Binding(get: { draft.items.first { $0.id == item.id } ?? item },
                                         set: { new in
                                             if let i = draft.items.firstIndex(where: { $0.id == item.id }) { draft.items[i] = new }
                                         }),
                           restsInSuperset: draft.restsInSuperset(item.id),
                           onKind: { draft.setKind($0, item: item.id, set: $1) },
                           onAddSet: { draft.addSet(to: item.id) },
                           onProgression: { progressionItem = ProgressionTarget(id: item.id) })
                    .padding(EdgeInsets(top: CenitSpacing.inline, leading: CenitSpacing.item, bottom: CenitSpacing.item, trailing: CenitSpacing.item))
                    .transition(.opacity)
            }
        }
        // La misma sangría abierto o cerrado: el número y el nombre no brincan 4 al abrir.
        .padding(EdgeInsets(top: isOpen ? CenitSpacing.item : 0, leading: CenitSpacing.inline,
                            bottom: isOpen ? CenitSpacing.item : 0, trailing: CenitSpacing.inline))
        .background {
            // Tarjeta neutra, no la placa teñida del tipo.
            if isOpen {
                Color.clear.cenitRaisedCard()
            }
        }
        .dropDestination(for: String.self) { ids, _ in
            guard let raw = ids.first, let id = UUID(uuidString: raw) else { return false }
            draft.move(id, to: item.id)
            return true
        }
    }

    @ViewBuilder
    private func menu(_ item: RoutineDraft.DraftItem) -> some View {
        let index = draft.items.firstIndex { $0.id == item.id } ?? 0
        if index + 1 < draft.items.count {
            Button { draft.joinWithNext(item.id) } label: { Label("Unir en superserie con el siguiente", systemImage: CenitSymbol.superset) }
        }
        if index > 0 {
            Button { draft.move(item.id, by: -1) } label: { Label("Subir", systemImage: "arrow.up") }
        }
        if index + 1 < draft.items.count {
            Button { draft.move(item.id, by: 1) } label: { Label("Bajar", systemImage: "arrow.down") }
        }
        Button(role: .destructive) { draft.remove(item.id) } label: { Label("Quitar", systemImage: "trash") }
    }

    // MARK: Agregar

    private var footer: some View {
        VStack(spacing: CenitSpacing.item) {
            Button { focusesName = false; addsExercise = true } label: {
                Label { Text("Agregar ejercicio") } icon: { Image(systemName: "plus") }
            }
            .buttonStyle(.cenitCapsule(.secondary, size: .primary, fullWidth: true))
            if !draft.isNew {
                Button("Borrar rutina") { confirmsDelete = true }
                    .buttonStyle(.cenitCapsule(.destructive, size: .primary, fullWidth: true))
                    .padding(.top, CenitSpacing.stack)
            }
        }
        .frame(maxWidth: .infinity)
    }

    private var addSheet: some View {
        let last = draft.items.last?.name.inSentence
        let history = TrainingHistory(context: context, before: app.now)
        return AddExerciseSheet(
            loadCatalog: { SessionStore.catalog(in: context, history: history) },
            excluded: Set(draft.items.map(\.exerciseKey)), type: draft.type,
            subtitle: last.map { String(localized: "Va después de \($0)") } ?? String(localized: "El primero de la rutina"),
            onAdd: { key in
                guard let exercise = try? context.fetch(FetchDescriptor<Exercise>(predicate: #Predicate { $0.key == key })).first else { return }
                draft.add(exercise, last: history.lastTop(of: key))
            },
            // Lo que no está se crea aquí y entra a la rutina.
            onCreate: { new in
                guard new.canSave else { return }
                draft.add(new.create(in: context, now: app.now), last: nil)
            },
            keepsOpen: true)
            .trainingType(draft.type)
    }
}

// MARK: - Series de un ejercicio

/// Lo de dentro de un ejercicio abierto: una fila por serie (peso, reps y tipo), "Agregar serie", cómo sube, descanso y nota.
private struct ItemEditor: View {
    @Binding var item: RoutineDraft.DraftItem
    let restsInSuperset: Bool
    var onKind: (SetKind, UUID) -> Void
    var onAddSet: () -> Void
    var onProgression: () -> Void

    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var choosingKind: UUID?

    /// Columnas del diseño: 28 para el punto, 64 para el tipo.
    private static let dotColumn: CGFloat = 28
    private static let kindColumn: CGFloat = 64
    /// El círculo vacío de "Agregar serie" (una serie por agregar).
    private static let addDot: CGFloat = 10

    private var showsWeight: Bool {
        item.measure == .weightAndTime || item.sets.contains { !$0.kind.isTimed || $0.weight > 0 }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: CenitSpacing.group) {
            VStack(alignment: .leading, spacing: CenitSpacing.line) {
                if !typeSize.isAccessibilitySize, !item.sets.isEmpty {
                    HStack(spacing: CenitSpacing.item) {
                        Color.clear.frame(width: Self.dotColumn, height: 0)
                        if showsWeight { Text("Peso").frame(maxWidth: .infinity, alignment: .leading) }
                        Group {
                            if item.sets.allSatisfy({ $0.kind.isTimed }) { Text("Tiempo") }
                            else if item.sets.contains(where: { $0.kind.isTimed }) {
                                Text(verbatim: "\(String(localized: "Reps")) / s")
                            }
                            else { Text("Reps") }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        typeColumn { Text("Tipo") }
                    }
                    .cenitText(.chartLabel)
                    .padding(.bottom, CenitSpacing.inline)
                    .accessibilityHidden(true)
                }
                ForEach($item.sets) { $set in
                    setRow($set)
                        .contextMenu {
                            Button(role: .destructive) { item.sets.removeAll { $0.id == set.id } } label: {
                                Label("Quitar serie", systemImage: "trash")
                            }
                        }
                        .accessibilityAction(named: Text("Quitar serie")) { item.sets.removeAll { $0.id == set.id } }
                }
                Button(action: onAddSet) {
                    HStack(spacing: CenitSpacing.item) {
                        Circle().strokeBorder(CenitColor.tertiaryLabel, lineWidth: CenitStroke.hairline)
                            .frame(width: Self.addDot, height: Self.addDot)
                            .frame(width: Self.dotColumn)
                        Text("Agregar serie").cenitFont(.chip)
                    }
                    .frame(minHeight: CenitButtonHeight.compact)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
            VStack(spacing: 0) {
                optionRow(Text("Cómo sube"), value: Text(RoutineDraft.progressionName(item.progression, loadKind: item.loadKind,
                                                                                     manual: item.isManualProgression)),
                          action: onProgression)
                restRow
                noteRow
            }
        }
    }

    // MARK: Una serie

    // Todas las filas reservan el ancho del tipo más largo de este ejercicio.
    private func typeColumn<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        ZStack(alignment: .trailing) {
            HStack(spacing: CenitSpacing.inline) {
                ZStack {
                    ForEach(Set(item.sets.map(\.kind)).sorted { $0.rawValue < $1.rawValue }, id: \.self) { kind in
                        Text(RoutineDraft.kindName(kind)).cenitFont(.meta, weight: .semibold)
                    }
                }
                Image(systemName: "chevron.right").cenitIcon(.chevron)
            }
            .fixedSize()
            .hidden()
            .accessibilityHidden(true)
            content()
        }
        .frame(minWidth: Self.kindColumn, alignment: .trailing)
        .fixedSize(horizontal: true, vertical: false)
    }

    @ViewBuilder
    private func setRow(_ set: Binding<RoutineDraft.DraftSet>) -> some View {
        let dot = PlannedSetDot(RoutineDetailData.dotKind(set.wrappedValue.kind), size: .editor).frame(width: Self.dotColumn)
        if typeSize.isAccessibilitySize {
            VStack(alignment: .leading, spacing: CenitSpacing.item) {
                HStack(spacing: CenitSpacing.item) { dot; kindMenu(set) }
                fields(set)
            }
            .padding(.vertical, CenitSpacing.item)
        } else {
            HStack(spacing: CenitSpacing.item) {
                dot
                fields(set)
                typeColumn { kindMenu(set) }
            }
            .frame(minHeight: CenitButtonHeight.compact)
        }
    }

    @ViewBuilder
    private func fields(_ set: Binding<RoutineDraft.DraftSet>) -> some View {
        if set.wrappedValue.kind.isTimed {
            if item.measure == .weightAndTime || set.wrappedValue.weight > 0 {
                weightField(set.weight)
            } else if showsWeight {
                Color.clear.frame(maxWidth: .infinity, maxHeight: 0)
            }
            // Al menos 5 s (T1-B): un 0 no se queda.
            field(value: Binding(get: { set.wrappedValue.seconds },
                                 set: { set.wrappedValue.seconds = max(RoutineDraft.DraftSet.minimumSeconds, $0) }),
                  unit: Text("s"), label: Text("Segundos"), decimal: false)
        } else {
            weightField(set.weight)
            field(value: set.reps, unit: nil, label: Text("Reps"), decimal: false)
        }
    }

    /// El peso se escribe en la unidad elegida (kilos o libras) y se guarda en kilos, sin redondear (135 lb → 61.23496995).
    private func weightField(_ kilograms: Binding<Double>) -> some View {
        let shown = Binding<Double>(get: { MassText.shown(kilograms.wrappedValue) },
                                    set: { kilograms.wrappedValue = MassText.edited($0, current: kilograms.wrappedValue) })
        // Con tu peso, el peso lleva signo (−25 es la ayuda de la máquina, +10 el lastre) y el teclado trae el «−».
        let signed = item.isBodyweight
        return CapsuleNumberField(text: MassText.number(kilograms.wrappedValue, sign: signed && kilograms.wrappedValue != 0),
                                  unit: Text(verbatim: MassText.symbol()), label: Text("Peso")) {
            TextField(value: shown, format: FloatingPointFormatStyle<Double>.number.precision(.fractionLength(0...2))) { Text("Peso") }
                .keyboardType(signed ? .numbersAndPunctuation : .decimalPad)
        }
    }

    private func field(value: Binding<Double>, unit: Text?, label: Text, decimal: Bool) -> some View {
        CapsuleNumberField(text: CenitFormat.number(value.wrappedValue), unit: unit, label: label) {
            TextField(value: value, format: FloatingPointFormatStyle<Double>.number.precision(.fractionLength(0...2))) { label }
                .keyboardType(.decimalPad)
        }
    }

    private func field(value: Binding<Int>, unit: Text?, label: Text, decimal: Bool) -> some View {
        CapsuleNumberField(text: value.wrappedValue.formatted(), unit: unit, label: label) {
            TextField(value: value, format: .number) { label }
                .keyboardType(.numberPad)
        }
    }

    private func kindMenu(_ set: Binding<RoutineDraft.DraftSet>) -> some View {
        Button { choosingKind = set.wrappedValue.id } label: {
            // Se ve tocable, con su flecha ("Normal ›"), como las otras opciones que abren un menú.
            HStack(spacing: CenitSpacing.inline) {
                Text(RoutineDraft.kindName(set.wrappedValue.kind))
                    .cenitFont(.meta, weight: .semibold)
                    .foregroundStyle(CenitColor.label)
                    .lineLimit(1)
                    .fixedSize()
                Image(systemName: "chevron.right")
                    .cenitIcon(.chevron)
                    .foregroundStyle(CenitColor.tertiaryLabel)
                    .accessibilityHidden(true)
            }
            .frame(minHeight: CenitButtonHeight.minTapTarget)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text("Tipo de serie: \(RoutineDraft.kindName(set.wrappedValue.kind))"))
        .sheet(isPresented: Binding(get: { choosingKind == set.wrappedValue.id }, set: { if !$0 { choosingKind = nil } })) {
            SetKindSheet(selected: set.wrappedValue.kind) { onKind($0, set.wrappedValue.id) }
        }
    }

    // MARK: Opciones

    private func optionRow(_ title: Text, value: Text, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            optionLabel(title, value: value, chevron: true)
        }
        .buttonStyle(.plain)
    }

    private func optionLabel(_ title: Text, value: Text, chevron: Bool) -> some View {
        HStack(spacing: CenitSpacing.item) {
            CenitAdaptiveRow(spacing: CenitSpacing.item) {
                title.cenitFont(.supporting)
                if !typeSize.isAccessibilitySize { Spacer(minLength: CenitSpacing.item) }
                value.cenitText(.supporting).multilineTextAlignment(typeSize.isAccessibilitySize ? .leading : .trailing)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if chevron {
                Image(systemName: "chevron.right")
                    .cenitIcon(.chevron)
                    .foregroundStyle(CenitColor.tertiaryLabel)
            }
        }
        .cenitListRow()
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }

    /// Los descansos que se eligen aquí (lo demás se afina en la hoja de descanso de la sesión).
    private static let restChoices: [RestSetting?] = [nil, .automatic, .fixed(seconds: 60), .fixed(seconds: 90), .fixed(seconds: 120),
                                                      .fixed(seconds: 180), .defaultRecovery, .manual]

    @ViewBuilder
    private var restRow: some View {
        if restsInSuperset {
            optionLabel(Text("Descanso"), value: Text("Ninguno: superserie"), chevron: false)
        } else {
            Menu {
                ForEach(Array(Self.restChoices.enumerated()), id: \.offset) { _, choice in
                    Button {
                        item.restSetting = choice
                    } label: {
                        if choice == item.restSetting { Label(Self.restName(choice), systemImage: "checkmark") }
                        else { Text(Self.restName(choice)) }
                    }
                }
            } label: {
                optionLabel(Text("Descanso"), value: Text(Self.restName(item.restSetting)), chevron: true)
            }
            .buttonStyle(.plain)
        }
    }

    static func restName(_ setting: RestSetting?) -> String {
        guard let setting else { return String(localized: "Como siempre") }
        if case .automatic = setting { return String(localized: "Automático") }
        return SessionText.restChip(setting, minimum: RestDurations().automaticSeconds(.work))
    }

    private var noteRow: some View {
        HStack(spacing: CenitSpacing.item) {
            Text("Nota").cenitFont(.supporting)
            TextField(text: $item.note, prompt: Text("Agregar")) { Text("Nota") }
                .cenitFont(.supporting)
                .multilineTextAlignment(.trailing)
                .foregroundStyle(CenitColor.secondaryLabel)
        }
        .cenitListRow()
    }
}

/// Un campo de número en cápsula de 36: el número en seminegrita y su unidad pegada ("32 kg"). Mientras se escribe,
/// la unidad se esconde (el número todavía no se guarda y no se sabe cuánto mide).
private struct CapsuleNumberField<Field: View>: View {
    let text: String
    let unit: Text?
    let label: Text
    @ViewBuilder let field: Field

    @FocusState private var focused: Bool

    var body: some View {
        ZStack(alignment: .leading) {
            field
                .focused($focused)
                // Al tocarlo, el número queda seleccionado: escribir 40 da 40, no "040".
                .onChange(of: focused) { _, isOn in
                    guard isOn else { return }
                    Task { @MainActor in
                        UIApplication.shared.sendAction(#selector(UIResponder.selectAll(_:)), to: nil, from: nil, for: nil)
                    }
                }
                // El teclado numérico no trae Intro: "Listo" lo cierra.
                .toolbar {
                    if focused {
                        ToolbarItemGroup(placement: .keyboard) {
                            Spacer()
                            Button("Listo") { focused = false }.fontWeight(.semibold)
                        }
                    }
                }
                .cenitFont(.rowNumber)
            if let unit, !focused {
                // La unidad va justo después del número: se mide con el mismo texto, oculto.
                HStack(alignment: .firstTextBaseline, spacing: CenitSpacing.line) {
                    Text(verbatim: text).cenitFont(.rowNumber).hidden()
                    unit.cenitText(.meta)
                }
                .allowsHitTesting(false)
                .accessibilityHidden(true)
            }
        }
        .padding(.horizontal, CenitSpacing.controlPadding)
        .frame(maxWidth: .infinity, minHeight: CenitButtonHeight.filter, alignment: .leading)
        .background(CenitColor.fill, in: Capsule())
        .frame(minHeight: CenitButtonHeight.minTapTarget)
        .contentShape(Rectangle())
        .onTapGesture { focused = true }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(label)
    }
}

/// El ejercicio de la rutina con "Cómo sube" abierto.
private struct ProgressionTarget: Identifiable {
    let id: UUID
}


/// La misma cabecera para crear o editar una rutina o un ejercicio.
struct TrainingEditorHeader: View {
    let title: Text
    let action: Text
    let enabled: Bool
    let nameFocused: Bool
    var singleLineGap: CGFloat = 0
    var cancelID: String?
    var saveID: String?
    let cancel: () -> Void
    let save: () -> Void
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let heading = title.cenitFont(.rowTitle).accessibilityAddTraits(.isHeader)
        ViewThatFits(in: .horizontal) {
            if !typeSize.isAccessibilitySize {
                HStack(spacing: CenitSpacing.group) {
                    cancelButton.fixedSize()
                    Spacer(minLength: 0)
                    heading.fixedSize()
                    Spacer(minLength: 0)
                    saveButton.fixedSize()
                }
                .padding(.bottom, singleLineGap)
            }
            VStack(alignment: .leading, spacing: CenitSpacing.item) {
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: CenitSpacing.item) {
                        cancelButton.fixedSize()
                        Spacer(minLength: 0)
                        saveButton.fixedSize()
                    }
                    VStack(alignment: .leading, spacing: CenitSpacing.item) {
                        cancelButton
                        saveButton
                    }
                }
                if !nameFocused || !typeSize.isAccessibilitySize {
                    heading.fixedSize(horizontal: false, vertical: true)
                        .padding(.horizontal, CenitSpacing.inline)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
        }
    }

    @ViewBuilder private var cancelButton: some View {
        let button = Button("Cancelar", action: cancel).buttonStyle(.cenitCapsule(.secondary, size: .compact))
        if let cancelID { button.accessibilityIdentifier(cancelID) } else { button }
    }

    @ViewBuilder private var saveButton: some View {
        let button = Button(action: save) { action }
            .buttonStyle(.cenitCapsule(.primary, size: .compact))
            .disabled(!enabled)
        if let saveID { button.accessibilityIdentifier(saveID) } else { button }
    }
}

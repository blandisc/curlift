import SwiftUI
import SwiftData
import CenitImport
import CenitCore
import CenitDesign

/// Plan de hoy: el anillo y la barra por ejercicio, la lista con sus puntos ("Empezar desde aquí" al tocar uno pendiente; se
/// arrastra del asa para cambiar el orden), "Agregar ejercicio" y los interruptores "Calentamiento sugerido" y "Modo banca"
/// (blanco y negro, nunca verde: manda el sistema v3).
struct PlanSheet: View {
    @Bindable var model: SessionModel

    @State private var chosen: String?
    @Environment(\.dismiss) private var dismiss
    @Environment(\.trainingType) private var type
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        CenitSheetScreen(background: CenitColor.background) {
            header
            PlanBar(model.session.exercises.map { ex in
                ActivityExerciseProgress(sets: ex.sets.count, done: doneCount(ex))
            })
            ReorderStack(items: model.session.blocks, onMove: { model.moveBlock(at: $0, to: $1) }) { block, lifted in
                VStack(spacing: 0) {
                    ForEach(block, id: \.self) { slot in
                        if let exercise = model.session.exercise(slot) { row(exercise, block: block) }
                    }
                }
                .reorderLift(lifted)
            }
            Button { model.destination = .addExercise } label: {
                HStack(spacing: CenitSpacing.group) {
                    Image(systemName: "plus")
                        .cenitIcon(.inButton)
                        .frame(width: CenitButtonHeight.round, height: CenitButtonHeight.round)
                        .overlay { Circle().strokeBorder(CenitColor.tertiaryLabel, style: StrokeStyle(lineWidth: CenitStroke.outline, dash: [3, 3])) } // diseño: libre — el punteado de 3 es el de lo pendiente
                    Text("Agregar ejercicio").cenitFont(.rowTitle)
                }
                .frame(maxWidth: .infinity, minHeight: CenitButtonHeight.minTapTarget, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            SeparatedRows {
                MonoToggle(Text("Calentamiento sugerido"), subtitle: Text("Series de aproximación antes de cada ejercicio pesado"),
                           isOn: Binding(get: { model.suggestedWarmup }, set: { model.setSuggestedWarmup($0) }))
                    .cenitListRow()
                MonoToggle(Text("Modo banca"), subtitle: Text("Números enormes y contraste máximo"),
                           isOn: Binding(get: { model.benchMode }, set: { model.setBenchMode($0) }))
                    .cenitListRow()
            }
        }
    }

    private var header: some View {
        HStack(spacing: CenitSpacing.stack) {
            CountRing(done: model.progress.done, total: model.progress.total)
            VStack(alignment: .leading, spacing: CenitSpacing.inline) {
                Text("Plan de hoy").cenitFont(.sectionTitle).accessibilityAddTraits(.isHeader)
                if model.pendingWorkCount == 1 {
                    Text("Queda una serie de trabajo pendiente").cenitText(.supporting)
                } else if model.pendingWorkCount > 1 {
                    Text("Quedan \(model.pendingWorkCount) series de trabajo pendientes").cenitText(.supporting)
                }
                // Cada número dice de qué es, sin la tilde de "aproximado" (se lee como código).
                TrainingSummaryText(String(localized: "Faltan unos \(model.remainingMinutes) min · llevas \(SessionText.clock(model.elapsed))"))
                    .cenitText(.supporting, numeric: true)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    // MARK: Filas

    private func doneCount(_ exercise: SessionExercise) -> Int {
        exercise.sets.indices.filter { model.session.status(of: SetRef(slot: exercise.id, index: $0)) == .done }.count
    }

    private enum RowState { case done, now, pending, skipped }

    private func state(_ exercise: SessionExercise) -> RowState {
        let statuses = exercise.sets.indices.map { model.session.status(of: SetRef(slot: exercise.id, index: $0)) }
        if statuses.contains(.current) { return .now }
        if statuses.allSatisfy({ $0 == .skipped }) { return .skipped }
        if statuses.allSatisfy({ $0 != .pending }) { return .done }
        return .pending
    }

    @ViewBuilder
    private func row(_ exercise: SessionExercise, block: [String]) -> some View {
        let state = state(exercise)
        let past = state == .done || state == .skipped
        VStack(alignment: .leading, spacing: CenitSpacing.item) {
            // Con letra de accesibilidad el nombre va debajo, a todo el ancho: a un lado de la figura y los puntos se partía.
            let layout = typeSize.isAccessibilitySize
                ? AnyLayout(VStackLayout(alignment: .leading, spacing: CenitSpacing.item))
                : AnyLayout(HStackLayout(spacing: CenitSpacing.group))
            layout {
                if typeSize.isAccessibilitySize {
                    HStack(spacing: CenitSpacing.group) {
                        figure(exercise, past: past)
                        Spacer(minLength: CenitSpacing.item)
                        marks(exercise)
                    }
                } else {
                    figure(exercise, past: past)
                }
                VStack(alignment: .leading, spacing: CenitSpacing.line) {
                    Text(exercise.name).cenitFont(.bodyText).cenitExerciseName()
                        .foregroundStyle(Color(dynamic: past ? CenitColor.Hex.secondaryLabel : CenitColor.Hex.label))
                    HStack(alignment: .firstTextBaseline, spacing: CenitSpacing.inline) {
                        // Lo hecho se reconoce por su palomita, la palabra y los puntos llenos, no por apagarse.
                        if state == .done {
                            Image(systemName: "checkmark").cenitIcon(.chevron)
                                .foregroundStyle(CenitColor.secondaryLabel).accessibilityHidden(true)
                        }
                        Text(subtitle(exercise, state: state, block: block))
                            .cenitFont(.supporting)
                            .foregroundStyle(state == .now ? AnyShapeStyle(TypeColor()) : AnyShapeStyle(CenitColor.secondaryLabel))
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                if !typeSize.isAccessibilitySize { marks(exercise) }
            }
            .cenitListRow()
            .contentShape(Rectangle())
            .onTapGesture {
                guard state == .pending else { return }
                withAnimation(CenitMotion.animation(CenitMotion.tick, reduceMotion: reduceMotion)) {
                    chosen = chosen == exercise.id ? nil : exercise.id
                }
            }
            if chosen == exercise.id, state == .pending {
                Button {
                    model.start(from: exercise.id)
                    chosen = nil
                    dismiss.closingKeyboard()
                } label: { Text("Empezar desde aquí") }
                    .buttonStyle(.cenitCapsule(.primary, size: .compact))
                    .padding(.leading, CenitButtonHeight.round + CenitSpacing.group) // diseño: libre — alinea el botón con el nombre de la fila (círculo + separación)
                    .padding(.bottom, CenitSpacing.item)
                    .transition(.opacity)
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityActions {
            // Solo en lo pendiente: en lo hecho, VoiceOver ofrecía una acción que no hacía nada.
            if state == .pending {
                Button("Empezar desde aquí") { model.start(from: exercise.id); dismiss.closingKeyboard() }
            }
            if block != model.session.blocks.first {
                Button("Subir") { model.moveBlock(block, by: -1) }
            }
            if block != model.session.blocks.last {
                Button("Bajar") { model.moveBlock(block, by: 1) }
            }
        }
    }

    /// Lo de ahora se marca una vez: "Ahora" en el color del tipo. Sin halo detrás de la figura ni negrita.
    private func figure(_ exercise: SessionExercise, past: Bool) -> some View {
        ExerciseThumb(size: .row, key: exercise.exerciseID, name: exercise.name)
            .opacity(past ? CenitAlpha.half : 1)
    }

    private func marks(_ exercise: SessionExercise) -> some View {
        HStack(spacing: CenitSpacing.group) {
            SetDotStrip(model: model, exercise: exercise)
            Image(systemName: "equal")
                .cenitIcon(.inButton)
                .foregroundStyle(CenitColor.tertiaryLabel)
                .accessibilityHidden(true)
        }
    }

    private func subtitle(_ exercise: SessionExercise, state: RowState, block: [String]) -> String {
        switch state {
        case .now: String(localized: "Ahora")
        case .done: String(localized: "Hecho")
        case .skipped: String(localized: "Saltado hoy")
        case .pending:
            block.count > 1 ? String(localized: "Superserie") : String(localized: "\(exercise.sets.count) series")
        }
    }
}

// MARK: - Agregar ejercicio

/// Agregar ejercicio: buscar en la biblioteca y agregarlo al final de hoy. Sin buscar, propone uno por grupo muscular,
/// primero los del tipo de la rutina ("Para lo que te falta hoy").
struct AddExerciseSheet: View {
    /// La biblioteca con su historial.
    let loadCatalog: () -> [CatalogEntry]
    /// Lo que ya está (no se propone).
    let excluded: Set<String>
    /// El tipo de la rutina: sus músculos van primero.
    let type: TrainingType
    let subtitle: String
    let onAdd: (String) -> Void
    /// Crear uno nuevo con lo que se buscó y agregarlo ya. Nil: no se ofrece.
    var onCreate: ((ExerciseDraft) -> Void)? = nil
    /// Al armar una rutina se agregan varios seguidos: la hoja no se cierra y lo agregado queda con su palomita.
    var keepsOpen = false

    @Query(filter: #Predicate<Exercise> { $0.isHidden }) private var hidden: [Exercise]
    @State private var query = ""
    /// Lo que ya estaba al abrir (con `keepsOpen` no cambia, para que lo recién agregado se quede a la vista).
    @State private var frozenExcluded: Set<String>?
    /// Lo agregado en esta hoja (con `keepsOpen`).
    @State private var added: [String] = []
    /// Zona, equipo y los tuyos: los mismos filtros que la Biblioteca.
    @State private var filter = ExerciseFilter()
    /// El paso corto de "Crear «…»" (músculo y equipo) abierto.
    @State private var creating = false
    @State private var newMuscle: MuscleGroup?
    @State private var newMeasure: ExerciseMeasure = .weightAndReps
    @State private var newEquipment: ExerciseDraft.Equipment = .dumbbell
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var catalog: [CatalogEntry] = []
    /// El buscador de la Biblioteca sobre este catálogo (nombres, sinónimos y músculo), hecho una vez al abrir.
    @State private var matcher: ExerciseMatcher?
    @Environment(\.dismiss) private var dismiss

    /// Desde la sesión: va al final de hoy.
    init(model: SessionModel) {
        let last = model.session.exercises.last?.name.inSentence
        self.init(loadCatalog: { model.catalog() }, excluded: Set(model.session.exercises.map(\.exerciseID)), type: model.type,
                  subtitle: last.map { String(localized: "Va después de \($0)") } ?? String(localized: "El primero de hoy"),
                  onAdd: { model.addExercise(key: $0) }, onCreate: { model.createExercise($0) })
    }

    init(loadCatalog: @escaping () -> [CatalogEntry], excluded: Set<String>, type: TrainingType, subtitle: String,
         onAdd: @escaping (String) -> Void, onCreate: ((ExerciseDraft) -> Void)? = nil, keepsOpen: Bool = false) {
        self.loadCatalog = loadCatalog
        self.excluded = excluded
        self.type = type
        self.subtitle = subtitle
        self.onAdd = onAdd
        self.onCreate = onCreate
        self.keepsOpen = keepsOpen
    }

    private var shownExcluded: Set<String> { frozenExcluded ?? excluded }

    var body: some View {
        Group {
            if keepsOpen {
                CenitSheetScreen(Text("Agregar ejercicio"), subtitle: Text(subtitle), fit: .large, background: CenitColor.background) {
                    choices
                } footer: {
                    CapsuleButton("Volver a la rutina", role: .secondary, fullWidth: true) {
                        dismiss.closingKeyboard()
                    }
                }
            } else {
                CenitSheetScreen(Text("Agregar ejercicio"), subtitle: Text(subtitle), fit: .large, background: CenitColor.background) {
                    choices
                }
            }
        }
        .onAppear {
            if keepsOpen, frozenExcluded == nil { frozenExcluded = excluded }
            if catalog.isEmpty {
                catalog = loadCatalog()
                matcher = Self.matcher(catalog)
            }
            // `-cenitScreen ses-agregar-crear`: buscado algo que no está, con el paso corto abierto.
            if DemoScreen.fromLaunchArguments() == .sesAgregarCrear, query.isEmpty { query = "Remo Kroc"; creating = true }
        }
    }

    /// Una fila: la figura del ejercicio (como en la rutina), su nombre y "+"; con `keepsOpen`, lo agregado queda con palomita.
    @ViewBuilder
    private var choices: some View {
        SearchField(text: $query, prompt: Text("Buscar"))
        ExerciseFilterBar(filter: $filter)
        let results = Self.results(catalog, query: query, excluded: shownExcluded, type: type, matcher: matcher, filter: filter)
        let hiddenMatch = !query.isEmpty && hidden.contains { ExerciseDraft.matches(query, exercise: $0) }
        let creatable = onCreate != nil && !hiddenMatch ? Self.creatableName(query, catalog: catalog) : nil
        if hiddenMatch {
            Text("Ese nombre ya existe. Añade la variante o revisa Ajustes › Ejercicios ocultos.").cenitText(.supporting)
        }
        // El rótulo solo encabeza filas; sin resultados no queda suelto sobre "Crear «…»" ni el estado vacío.
        if !results.isEmpty {
            Text(query.isEmpty && filter.isEmpty ? "Para lo que te falta hoy" : "En tu biblioteca")
                .cenitText(.meta)
        }
        if results.isEmpty, creatable == nil, !hiddenMatch {
            // Estado vacío con su receta: qué pasa y qué hacer. Sin nada escrito no es "Nada con ese nombre".
            let empty = Self.emptyState(query: query, filtered: !filter.isEmpty, libraryIsEmpty: catalog.isEmpty,
                                        canCreate: onCreate != nil)
            CenitEmptyState(systemImage: empty.icon, title: Text(empty.title), message: Text(empty.message))
        }
        // Lo que se buscó no está (o no es lo que se quiere): se crea aquí mismo y se agrega.
        if let creatable { createBlock(creatable) }
        SeparatedRows {
            ForEach(results, id: \.key) { entry in row(entry) }
        }
        // Sin buscar ni filtrar: debajo de las sugerencias, todo lo demás por músculo, los del tipo de la rutina primero
        // (antes solo salían 5 y de pecho casi nada).
        if query.trimmingCharacters(in: .whitespaces).isEmpty, filter.isEmpty {
            ForEach(Self.browse(catalog, excluded: shownExcluded.union(results.map(\.key)), type: type), id: \.muscle) { group in
                Text(group.muscle.localizedName).cenitText(.meta)
                SeparatedRows {
                    ForEach(group.entries, id: \.key) { entry in row(entry) }
                }
            }
        }
    }

    private func row(_ entry: CatalogEntry) -> some View {
        let isAdded = added.contains(entry.key)
        return HStack(spacing: CenitSpacing.rowInset) {
            ExerciseFigureBadge(key: entry.key)
            VStack(alignment: .leading, spacing: CenitSpacing.line) {
                Text(entry.name).cenitFont(.bodyText)
                Text(Self.meta(entry)).cenitText(.supporting)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .fixedSize(horizontal: false, vertical: true)
            if isAdded {
                Image(systemName: "checkmark").cenitIcon(.inButton).foregroundStyle(CenitColor.label)
                    .frame(width: CenitButtonHeight.minTapTarget, height: CenitButtonHeight.minTapTarget)
                    .accessibilityLabel(Text("Agregado"))
            } else {
                RoundIconButton(Text("Agregar \(entry.name)"), systemImage: "plus") {
                    onAdd(entry.key)
                    if keepsOpen { added.append(entry.key) } else { dismiss.closingKeyboard() }
                }
            }
        }
        .cenitListRow()
        .accessibilityElement(children: .contain)
    }

    /// Todo lo que no está en las sugerencias, por músculo: los del tipo de la rutina primero; dentro, lo que más has hecho y luego por nombre.
    static func browse(_ catalog: [CatalogEntry], excluded: Set<String>, type: TrainingType) -> [(muscle: MuscleGroup, entries: [CatalogEntry])] {
        let muscles = MuscleGroup.allCases.sorted { a, b in
            let ta = a.trainingType == type ? 0 : 1, tb = b.trainingType == type ? 0 : 1
            if ta != tb { return ta < tb }
            return MuscleGroup.allCases.firstIndex(of: a)! < MuscleGroup.allCases.firstIndex(of: b)!
        }
        return muscles.compactMap { muscle in
            let entries = catalog.filter { $0.muscle == muscle && !excluded.contains($0.key) }.sorted { a, b in
                if a.sessions != b.sessions { return a.sessions > b.sessions }
                return a.name.localizedStandardCompare(b.name) == .orderedAscending
            }
            return entries.isEmpty ? nil : (muscle, entries)
        }
    }

    // MARK: Crear

    /// "Crear «Remo Kroc»": una fila; al tocarla, el paso corto con el músculo y el equipo (se cambian después en su ficha).
    @ViewBuilder
    private func createBlock(_ name: String) -> some View {
        let motion = CenitMotion.animation(CenitMotion.tick, reduceMotion: reduceMotion)
        VStack(alignment: .leading, spacing: CenitSpacing.group) {
            Button {
                withAnimation(motion) { creating.toggle() }
            } label: {
                HStack(spacing: CenitSpacing.rowInset) {
                    Image(systemName: "plus.circle.fill").cenitIcon(.inButton).foregroundStyle(CenitColor.label)
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: CenitSpacing.line) {
                        Text("Crear «\(name)»", comment: "Agregar ejercicio: crear uno nuevo con lo que se buscó").cenitFont(.bodyText)
                        Text("Un ejercicio tuyo, nuevo en tu biblioteca").cenitText(.supporting)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .fixedSize(horizontal: false, vertical: true)
                    Image(systemName: creating ? "chevron.up" : "chevron.down").cenitIcon(.chevron)
                        .foregroundStyle(CenitColor.tertiaryLabel).accessibilityHidden(true)
                }
                .frame(minHeight: CenitButtonHeight.minTapTarget)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            if creating {
                Text("Cómo se mide").cenitText(.supporting)
                ReadableOptions(selection: $newMeasure,
                                options: ExerciseMeasure.allCases.map { .init($0, title: Text(ExerciseFormView.measureTitle($0))) })
                if newMeasure.carriesWeight {
                    Text("Equipo").cenitText(.supporting)
                    ReadableOptions(selection: $newEquipment,
                                    options: ExerciseDraft.Equipment.allCases.map { .init($0, title: Text($0.title)) })
                } else {
                    Text("Con tu peso").cenitText(.supporting)
                }
                muscleRow
                Text(ExerciseFormView.measureHint(newMeasure)).cenitText(.meta)
                Button {
                    var draft = Self.draft(name: name, muscle: chosenMuscle, equipment: newEquipment)
                    draft.measure = newMeasure
                    onCreate?(draft)
                    if keepsOpen {
                        catalog = loadCatalog()
                        matcher = Self.matcher(catalog)
                        if let created = catalog.first(where: { ExerciseDraft.sameName($0.name, name) }) {
                            added.append(created.key)
                        }
                        creating = false
                        query = ""
                        newMeasure = .weightAndReps
                        newEquipment = .dumbbell
                        newMuscle = nil
                    } else { dismiss.closingKeyboard() }
                } label: { Text("Crear y agregar") }
                    .buttonStyle(.cenitCapsule(.primary, size: .primary, fullWidth: true))
            }
        }
        .padding(CenitSpacing.cardPadding)
        .cenitRaisedCard()
    }

    /// El músculo de lo nuevo: el que se elige o el primero del tipo de la rutina.
    private var chosenMuscle: MuscleGroup { newMuscle ?? Self.defaultMuscle(for: type) }

    private var muscleRow: some View {
        CenitAdaptiveRow(spacing: CenitSpacing.item) {
            Text("Músculo").cenitText(.supporting).frame(maxWidth: .infinity, alignment: .leading)
            Menu {
                ForEach(MuscleGroup.allCases, id: \.self) { muscle in
                    Button {
                        newMuscle = muscle
                    } label: {
                        if muscle == chosenMuscle { Label(muscle.localizedName, systemImage: "checkmark") }
                        else { Text(muscle.localizedName) }
                    }
                }
            } label: {
                HStack(spacing: CenitSpacing.inline) {
                    Text(chosenMuscle.localizedName)
                        .cenitFont(.supporting, weight: .semibold)
                        .foregroundStyle(CenitColor.label)
                        .lineLimit(1).minimumScaleFactor(CenitShrink.standard)
                    Image(systemName: "chevron.up.chevron.down")
                        .cenitIcon(.chevron)
                        .foregroundStyle(CenitColor.tertiaryLabel)
                        .accessibilityHidden(true)
                }
                .frame(minHeight: CenitButtonHeight.minTapTarget)
                .contentShape(Rectangle())
            }
            .accessibilityLabel(Text("Músculo: \(chosenMuscle.localizedName)"))
        }
    }

    /// El estado vacío de Agregar ejercicio según por qué no hay filas (corrida de entrenar).
    static func emptyState(query: String, filtered: Bool, libraryIsEmpty: Bool, canCreate: Bool)
        -> (icon: String, title: String, message: String) {
        let write = canCreate ? String(localized: "Escribe su nombre arriba para crearlo", comment: "Agregar ejercicio: cómo crear uno")
            : String(localized: "Agrégalos en la Biblioteca", comment: "Agregar ejercicio: sin poder crear aquí")
        if !query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return ("magnifyingglass", String(localized: "Nada con ese nombre"), String(localized: "Prueba con otra palabra"))
        }
        if filtered {
            return ("line.3.horizontal.decrease", String(localized: "Nada con estos filtros", comment: "Agregar ejercicio: los filtros no dejan nada"),
                    String(localized: "Quita un filtro para ver más", comment: "Agregar ejercicio: los filtros no dejan nada"))
        }
        if libraryIsEmpty {
            return ("books.vertical", String(localized: "Tu biblioteca está vacía", comment: "Agregar ejercicio: sin ejercicios"), write)
        }
        return ("checkmark", String(localized: "Ya está todo en tu sesión", comment: "Agregar ejercicio: todos ya están hoy"), write)
    }

    /// Lo que se escribió, si se puede crear: con texto y sin un ejercicio que se llame exactamente así (sin acentos ni
    /// mayúsculas). Con uno que solo se parece ("Remo" y "Remo con barra"), sí se ofrece.
    static func creatableName(_ query: String, catalog: [CatalogEntry]) -> String? {
        let name = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty else { return nil }
        let exists = catalog.contains { entry in
            [entry.name, entry.nameES, entry.nameEN].contains { ExerciseDraft.sameName($0, name) }
        }
        return exists ? nil : name
    }

    /// El primer músculo del tipo de la rutina (pierna para pierna, pecho para empuje).
    static func defaultMuscle(for type: TrainingType) -> MuscleGroup {
        MuscleGroup.allCases.first { $0.trainingType == type } ?? .chest
    }

    /// Lo mínimo para crearlo; lo demás con los valores de Nuevo ejercicio (peso y reps, doble progresión, descanso automático).
    static func draft(name: String, muscle: MuscleGroup, equipment: ExerciseDraft.Equipment) -> ExerciseDraft {
        var draft = ExerciseDraft()
        draft.name = name
        draft.primary = muscle
        draft.equipment = equipment
        return draft
    }

    /// "Pecho · polea doble".
    static func meta(_ entry: CatalogEntry) -> String {
        let equipment = entry.equipment.lowercased(with: .autoupdatingCurrent)
        return equipment.isEmpty ? entry.muscle.localizedName : "\(entry.muscle.localizedName) · \(equipment)"
    }

    /// El mismo buscador que la Biblioteca: español, inglés, sinónimos, erratas y el músculo ("press de pecho").
    static func matcher(_ catalog: [CatalogEntry]) -> ExerciseMatcher {
        ExerciseMatcher(library: catalog.map { entry in
            LibraryExercise(key: entry.key, name: entry.nameES.isEmpty ? entry.name : entry.nameES, nameEN: entry.nameEN,
                            load: entry.loadKind.rawValue, tags: entry.muscle.searchWords)
        }, aliases: LibraryCatalog.allAliases)
    }

    /// Con texto: lo que encuentra el buscador de la Biblioteca, del más parecido al menos. Sin texto: uno por grupo
    /// muscular, primero los del tipo de la rutina; en cada grupo, lo que menos has hecho y que no sea variante de algo de hoy.
    static func results(_ catalog: [CatalogEntry], query: String, excluded: Set<String>, type: TrainingType, limit: Int = 5,
                        matcher: ExerciseMatcher? = nil, filter: ExerciseFilter = .init()) -> [CatalogEntry] {
        let available = catalog.filter { !excluded.contains($0.key) && filter.matches(muscle: $0.muscle, load: $0.loadKind, mine: $0.sessions > 0) }
        let text = query.trimmingCharacters(in: .whitespaces)
        if !text.isEmpty {
            let byKey = Dictionary(available.map { ($0.key, $0) }, uniquingKeysWith: { a, _ in a })
            return (matcher ?? Self.matcher(catalog)).search(text).compactMap { byKey[$0] }
        }
        // Con filtros y sin texto: todo lo que pasa, lo que más has hecho primero.
        if !filter.isEmpty {
            return available.sorted { a, b in
                if a.sessions != b.sessions { return a.sessions > b.sessions }
                return a.name.localizedStandardCompare(b.name) == .orderedAscending
            }
        }
        let todayNames = catalog.filter { excluded.contains($0.key) }.map(\.name)
        let muscles = MuscleGroup.allCases.sorted { a, b in
            let ta = a.trainingType == type ? 0 : 1, tb = b.trainingType == type ? 0 : 1
            if ta != tb { return ta < tb }
            return MuscleGroup.allCases.firstIndex(of: a)! < MuscleGroup.allCases.firstIndex(of: b)!
        }
        var picks: [CatalogEntry] = []
        for muscle in muscles {
            let best = available.filter { $0.muscle == muscle }.min { a, b in
                let va = todayNames.contains { CatalogAlternatives.isVariant(a.name, of: $0) } ? 1 : 0
                let vb = todayNames.contains { CatalogAlternatives.isVariant(b.name, of: $0) } ? 1 : 0
                if va != vb { return va < vb }
                if a.sessions != b.sessions { return a.sessions < b.sessions }
                return a.name < b.name
            }
            if let best { picks.append(best) }
            if picks.count == limit { break }
        }
        return picks
    }
}

// MARK: - Cambiar el orden

/// Una columna que se reordena: se mantiene presionada una fila, se levanta y se arrastra a otro lugar.
/// Al soltar llama `onMove(desde, hasta)`. El desplazamiento normal de la lista no se estorba (hace falta mantener).
/// El espacio de coordenadas de `ReorderStack`.
private let reorderSpace = "reordenar"

struct ReorderStack<Item: Hashable & Sendable, Row: View>: View {
    let items: [Item]
    var isEnabled = true
    /// Lo que se ve levantado aunque no se arrastre (la demo del diseño).
    var lifted: Item?
    let onMove: (Int, Int) -> Void
    @ViewBuilder let row: (Item, Bool) -> Row

    @State private var dragging: Item?
    @State private var offset: CGFloat = 0
    /// Los marcos de las filas. En una caja (no `@State` de valor) para no redibujar en cada medida.
    @State private var frames = FrameBox<Item>()
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        if #available(iOS 27, *) {
            nativeBody
        } else {
            handBuiltBody
        }
    }

    /// En iOS 27, el arrastre del sistema (`reorderable`): lo levanta, vibra y desplaza la lista iOS.
    @available(iOS 27, *)
    private var nativeBody: some View {
        VStack(spacing: 0) {
            ForEach(items, id: \.self) { item in
                row(item, lifted == item)
            }
            .reorderable()
        }
        .reorderContainer(for: Item.self, itemID: \.self, isEnabled: isEnabled) { difference in
            guard let source = difference.sources.first, let from = items.firstIndex(of: source) else { return }
            let before: Int? = switch difference.destination.position {
            case .before(let target): items.firstIndex(of: target)
            case .end: nil
            }
            let to = Self.finalIndex(from: from, before: before, count: items.count)
            if to != from { onMove(from, to) }
        }
    }

    /// Dónde queda lo que se movió: iOS dice "antes de tal" (o "al final"); `onMove` quiere la posición final.
    static func finalIndex(from: Int, before: Int?, count: Int) -> Int {
        guard let before else { return count - 1 }
        return before > from ? before - 1 : before
    }

    /// iOS 26: el arrastre hecho a mano (mantener, levantar y soltar).
    private var handBuiltBody: some View {
        VStack(spacing: 0) {
            ForEach(items, id: \.self) { item in
                row(item, dragging == item || lifted == item)
                    .onGeometryChange(for: CGRect.self) { $0.frame(in: .named(reorderSpace)) } action: { frames.values[item] = $0 }
                    .offset(y: dragging == item ? offset : 0)
                    .zIndex(dragging == item ? 1 : 0)
                    .gesture(drag(item), including: isEnabled ? .all : .subviews)
            }
        }
        .coordinateSpace(.named(reorderSpace))
        .sensoryFeedback(.selection, trigger: dragging)
    }

    private func drag(_ item: Item) -> some Gesture {
        LongPressGesture(minimumDuration: 0.25)
            .sequenced(before: DragGesture(minimumDistance: 0, coordinateSpace: .named(reorderSpace)))
            .onChanged { value in
                guard case .second(true, let drag) = value else { return }
                if dragging == nil { withAnimation(animation) { dragging = item } }
                offset = drag?.translation.height ?? 0
            }
            .onEnded { _ in
                defer { withAnimation(animation) { dragging = nil; offset = 0 } }
                guard let from = items.firstIndex(of: item), let frame = frames.values[item] else { return }
                let middle = frame.midY + offset
                let to = items.indices.min { a, b in
                    abs((frames.values[items[a]]?.midY ?? 0) - middle) < abs((frames.values[items[b]]?.midY ?? 0) - middle)
                } ?? from
                if to != from { onMove(from, to) }
            }
    }

    private var animation: Animation? { CenitMotion.animation(CenitMotion.tick, reduceMotion: reduceMotion) }
}

/// Caja de referencia para medidas que no deben redibujar la vista.
final class FrameBox<Key: Hashable> {
    var values: [Key: CGRect] = [:]
}

extension View {
    /// Lo que se arrastra se levanta: tarjeta, sombra y escala 1.03.
    func reorderLift(_ lifted: Bool) -> some View {
        modifier(ReorderLift(lifted: lifted))
    }
}

private struct ReorderLift: ViewModifier {
    let lifted: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content
            .background {
                if lifted {
                    RoundedRectangle(cornerRadius: CenitRadius.row, style: .continuous)
                        .fill(CenitColor.card)
                        .cenitShadow(.elevated)
                        .padding(.horizontal, -CenitSpacing.item) // diseño: libre — la tarjeta levantada sobresale 8 a cada lado de la fila
                }
            }
            .scaleEffect(lifted && !reduceMotion ? 1.03 : 1)
    }
}

/// La figura del ejercicio en gris sobre un círculo neutro, del tamaño de la fila de la rutina. Sin figura, el dibujo de su movimiento.
struct ExerciseFigureBadge: View {
    let key: String

    var body: some View {
        ZStack {
            Circle().fill(CenitColor.fill)
            if let artwork = Figures.of(key) {
                ExerciseArtworkSilhouette(artwork, framing: .open, color: CenitColor.secondaryLabel).padding(CenitSpacing.item)
            } else {
                OwnExercisePictogram(key: key).padding(CenitSpacing.inline)
            }
        }
        .frame(width: RoutineDetailView.figure, height: RoutineDetailView.figure)
        .accessibilityHidden(true)
    }
}

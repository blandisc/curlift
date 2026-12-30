import SwiftUI
import SwiftData
import CenitCore
import CenitDesign

/// La pestaña Biblioteca v4
/// - Programas: abre aquí. Por lo que necesitas; tocar uno abre su ficha, la misma del recorrido.
/// - Ejercicios: cuántos hay y cuántos son tuyos, "+" (Nuevo ejercicio), buscar, los que más haces y por músculo.
/// - Buscar: los tuyos primero, luego la biblioteca y "Crear «…»" (abre Nuevo ejercicio con ese nombre).
/// - Un músculo: atrás, buscar dentro, filtro por equipo y la lista con los tuyos primero.
/// - Cada ejercicio abre su ficha; deslizarlo a la izquierda (o mantenerlo presionado) da Agregar y Más.
/// En ancho regular la lista y la ficha van lado a lado (camino a iPhone Duo).
struct LibraryView: View {
    @Environment(AppModel.self) private var app
    @Environment(\.modelContext) private var context
    @Environment(\.horizontalSizeClass) private var sizeClass
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Query(sort: \Exercise.key) private var exercises: [Exercise]
    @Query(sort: \Workout.startedAt) private var workouts: [Workout]

    @Query(filter: #Predicate<EnrolledProgram> { $0.endedAt == nil }) private var activePrograms: [EnrolledProgram]

    @State private var shelf = LibraryShelf.programs
    /// Los programas que se ven: nil, todos.
    @State private var need: ProgramNeed?
    @State private var program: ProgramTarget?
    @State private var path: [LibraryGroup] = []
    @State private var query = ""
    /// Zona, equipo y los tuyos: los mismos filtros que Agregar ejercicio.
    @State private var filter = ExerciseFilter()
    @State private var searching = false
    @State private var actions = ExerciseActions()
    /// La ficha abierta: entra de lado en la pila en todos los teléfonos y posturas. Sobrevive abrir, cerrar o girar el Duo.
    @State private var ficha: FichaTarget?
    /// La fila deslizada.
    @State private var swiped: String?
    /// El ancho de «Los que más haces», para saber cuántas figuras caben.
    @State private var topWidth: CGFloat = 0
    /// La biblioteca calculada: se rehace solo si cambian los ejercicios, lo entrenado o el día, no al teclear en el
    /// buscador ni al abrir algo.
    @State private var memo = RenderMemo<LibraryData.Key, LibraryData>()

    init(ficha: FichaTarget? = nil) {
        _ficha = State(initialValue: ficha)
    }

    var body: some View {
        let live = app.session?.session
        let data = memo.value(for: LibraryData.Key(exercises: exercises, workouts: workouts, live: live, now: app.now)) {
            LibraryData(exercises: exercises, workouts: ExerciseHistoryIndex.counted(workouts, liveStart: live?.startedAt), now: app.now)
        }
        // Una sola columna, también con el Duo abierto (ninguna pantalla se parte en dos).
        stack(data)
        .exerciseActions(actions, origin: .library(path.last ?? .chest), onHidden: { hidden(key: $0) })
        .onAppear(perform: openDemo)
    }

    // MARK: Columnas

    private func stack(_ data: LibraryData) -> some View {
        NavigationStack(path: $path) {
            home(data)
                .modifier(LibraryScroll())
                .navigationDestination(for: LibraryGroup.self) { group in
                    GroupList(group: group, data: data, row: { entry in row(entry, data: data) })
                        .modifier(LibraryScroll())
                }
                .navigationDestination(item: $ficha) { target in
                    FichaView(key: target.key, origin: .library(target.group), reading: target.reading, onHidden: { hidden(key: $0) },
                              onBack: { ficha = nil })
                }
                .navigationDestination(item: $program) { target in
                    ProgramFichaView(program: target.program, atScience: target.atScience, onActive: openProgram, onStarted: openProgram)
                }
        }
    }

    /// El programa que sigues, en Entrenar.
    private func openProgram() {
        program = nil
        app.tab = .entrenar
        app.entrenarRoute = .program(nil)
    }

    // MARK: Inicio

    /// La raíz con el andamio de toda pestaña. Buscar es la búsqueda de iOS: abajo, al alcance del pulgar; al buscar, los
    /// resultados toman el lugar de Los que más haces y Por músculo.
    private func home(_ data: LibraryData) -> some View {
        CenitTabScreen {
            header(data)
        } content: {
            VStack(alignment: .leading, spacing: CenitSpacing.group) {
                SegmentedCapsule(selection: Binding(get: { shelf }, set: { value in
                    if value != shelf { query = ""; shelf = value }
                }), options: LibraryShelf.allCases.map { .init($0, title: $0.title) })
                switch shelf {
                case .programs:
                    LibraryPrograms(need: $need, query: query, activeID: activePrograms.first?.programID) { program = ProgramTarget(program: $0) }
                case .exercises: exercisesShelf(data)
                }
            }
        }
        .modifier(ColumnSearch(text: $query, isPresented: $searching, prompt: shelf.prompt))
        .autocorrectionDisabled()
        .textInputAutocapitalization(.never)
    }

    private func exercisesShelf(_ data: LibraryData) -> some View {
        VStack(alignment: .leading, spacing: filter.isEmpty && !searching && query.isEmpty ? CenitSpacing.controlPadding : CenitSpacing.group) {
            ExerciseFilterBar(filter: $filter)
            if searching || !query.isEmpty {
                searchView(data)
            } else if filter.isEmpty {
                VStack(alignment: .leading, spacing: CenitSpacing.block) {
                    if !data.top.isEmpty {
                        top(data).environment(\.cenitSectionRuleHidden, true)
                    }
                    groups(data).environment(\.cenitSectionRuleHidden, data.top.isEmpty)
                }
            } else {
                filteredList(data)
            }
        }
    }

    /// Con filtros puestos, la lista de lo que pasa en lugar de Los que más haces y Por músculo.
    private func filteredList(_ data: LibraryData) -> some View {
        let items = data.filtered(filter)
        return VStack(alignment: .leading, spacing: 0) {
            if filter.onlyMine { caption(Text("Solo los que ya hiciste o creaste")) }
            if items.isEmpty {
                CenitEmptyState(title: Text("Ningún ejercicio con esos filtros"), message: Text("Quita uno para ver más"))
                ClearLibraryFilters(filter: $filter)
            } else {
                caption(Text("\(items.count) ejercicios"))
                ForEach(items) { row($0, data: data) }
            }
        }
    }

    private func header(_ data: LibraryData) -> some View {
        CenitScreenHeader(Text("Biblioteca"), subtitle: shelf == .programs ? Text("\(ProgramCatalog.all.count) programas")
                          : data.createdCount > 0 ? Text("\(data.entries.count) ejercicios · \(data.createdCount) creados por ti")
                          : Text("\(data.entries.count) ejercicios")) {
            if shelf == .exercises { RoundIconButton(Text("Nuevo ejercicio"), systemImage: "plus") { actions.form = .create(name: "") } }
            TuAvatar()
        }
    }

    private func top(_ data: LibraryData) -> some View {
        // Las secciones de Entrenar, con su raya y su ícono.
        CenitSection(Text("Los que más haces"), icon: "flame") {
            // Las que caben con aire entre figura y figura (en la columna del Duo abierto, 3; en el iPhone, 4): nunca apretadas.
            let columns = typeSize.isAccessibilitySize ? 2 : Self.topColumns(width: topWidth)
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: CenitSpacing.group, alignment: .top),
                                     count: columns),
                      spacing: CenitSpacing.group) {
                ForEach(data.top.prefix(typeSize.isAccessibilitySize ? data.top.count : columns)) { entry in
                    Button { open(entry) } label: {
                        VStack(spacing: CenitSpacing.item) {
                            ExerciseImage(size: .top, isRecord: entry.isRecent, pose: entry.pose, artwork: entry.artwork,
                                          exerciseName: entry.name)
                            VStack(spacing: CenitSpacing.line) {
                                Text(entry.name).cenitFont(.meta, weight: .semibold)
                                    .multilineTextAlignment(.center)
                                if let best = LibraryText.best(entry) {
                                    Text(best).cenitText(.chartLabel, numeric: true)
                                }
                            }
                        }
                        .frame(maxWidth: .infinity)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .trainingType(entry.type)
                    .accessibilityElement(children: .combine)
                    .accessibilityHint(Text("Abre su ficha"))
                }
            }
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { topWidth = $0 }
        }
    }

    /// Cuántas figuras de «Los que más haces» caben con un aire de grupo entre ellas (de 2 a 4).
    static func topColumns(width: CGFloat) -> Int {
        let slot = ExerciseImage.Size.top.diameter + CenitSpacing.group // diseño: libre — cuenta cuántas caben; no dibuja una medida
        guard width > 0 else { return 4 }
        return min(4, max(2, Int((width + CenitSpacing.group) / slot))) // diseño: libre — la última columna no lleva hueco a su derecha
    }

    private func groups(_ data: LibraryData) -> some View {
        CenitSection(Text("Por músculo"), icon: "figure.strengthtraining.traditional") {
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: CenitSpacing.item),
                                     count: typeSize.isAccessibilitySize ? 1 : 2),
                      spacing: CenitSpacing.item) {
                ForEach(LibraryGroup.allCases) { group in
                    NavigationLink(value: group) { groupCard(group, data: data) }
                        .buttonStyle(.plain)
                }
            }
        }
    }

    private func groupCard(_ group: LibraryGroup, data: LibraryData) -> some View {
        let count = data.entries(in: group).count
        return CenitCard(tinted: true) {
            VStack(alignment: .leading, spacing: CenitSpacing.cardPadding) {
                ExerciseImageStack(data.faces(group), artworks: data.faceArtworks(group))
                VStack(alignment: .leading, spacing: CenitSpacing.line) {
                    Text(group.name).cenitText(.rowTitle)
                    Text("\(count) ejercicios").cenitText(.meta, numeric: true)
                }
            }
        }
        .trainingType(group.type)
        .contentShape(RoundedRectangle(cornerRadius: CenitRadius.card, style: .continuous))
        .accessibilityElement(children: .combine)
        .accessibilityHint(Text("Abre sus ejercicios"))
    }

    // MARK: Buscar

    @ViewBuilder
    private func searchView(_ data: LibraryData) -> some View {
        let text = query.trimmingCharacters(in: .whitespaces)
        if text.isEmpty, !filter.isEmpty {
            filteredList(data)
        } else if text.isEmpty {
            Text("Escribe el nombre en español o en inglés.")
                .cenitText(.supporting)
                .padding(.horizontal, CenitSpacing.inline)
        } else {
            let sections = data.searchSections(text, filter: filter)
            VStack(alignment: .leading, spacing: 0) {
                if !sections.mine.isEmpty {
                    caption(Text("Los que hiciste o creaste"))
                    ForEach(sections.mine) { row($0, data: data) }
                }
                if !sections.library.isEmpty {
                    caption(Text("En la biblioteca")).padding(.top, sections.mine.isEmpty ? 0 : CenitSpacing.group)
                    ForEach(sections.library) { row($0, data: data) }
                }
                if sections.mine.isEmpty && sections.library.isEmpty {
                    CenitEmptyState(systemImage: "magnifyingglass", title: Text("Nada con ese nombre"))
                    ClearLibraryFilters(filter: $filter)
                }
            }
            Button { actions.form = .create(name: text) } label: {
                HStack(spacing: CenitSpacing.group) {
                    Image(systemName: "plus")
                        .cenitIcon(.inButton)
                        .frame(width: ExerciseImage.Size.library.diameter, height: ExerciseImage.Size.library.diameter)
                        .overlay(Circle().strokeBorder(CenitColor.tertiaryLabel, lineWidth: CenitStroke.hairline))
                        .accessibilityHidden(true)
                    Text("Crear «\(text)»").cenitFont(.bodyText)
                    Spacer(minLength: 0)
                }
                .padding(.vertical, Self.createRowPadding)
                .padding(.horizontal, CenitSpacing.inline)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityHint(Text("Abre Nuevo ejercicio con ese nombre"))
        }
    }

    // MARK: Filas

    private func row(_ entry: LibraryEntry, data: LibraryData) -> some View {
        LibraryRow(entry: entry, now: data.now, swiped: $swiped, onOpen: { open(entry) },
                   onAdd: { closeSwipe(); actions.sheet = .addToRoutine(entry.key) },
                   onMore: { closeSwipe(); actions.sheet = .menu(entry.key) })
    }

    private func caption(_ text: Text) -> some View {
        text.cenitText(.meta)
            .padding(.horizontal, CenitSpacing.inline)
            .padding(.bottom, CenitSpacing.inline)
            .accessibilityAddTraits(.isHeader)
    }

    // MARK: Acciones

    private func open(_ entry: LibraryEntry) {
        if swiped != nil { closeSwipe(); return }
        guard ficha?.key != entry.key else { return }
        ficha = FichaTarget(key: entry.key, group: path.last ?? entry.group)
    }

    private func closeSwipe() {
        withAnimation(CenitMotion.animation(CenitMotion.tick, reduceMotion: reduceMotion)) { swiped = nil }
    }

    /// Ocultar desde la ficha o el menú: la ficha se cierra y el aviso con deshacer queda en la Biblioteca.
    private func hidden(key: String) {
        if ficha?.key == key { ficha = nil }
        let name = LibraryActions.exercise(key, in: context)?.localizedName.inSentence ?? ""
        actions.show(String(localized: "Ocultaste \(name)")) {
            LibraryActions.setHidden(false, key: key, context: context)
        }
    }

    /// "Crear «…»": 6 arriba y abajo, para que mida como una fila de la lista con su imagen de 48 (fuera de la escala a
    /// propósito: es una medida con nombre del componente).
    private static let createRowPadding: CGFloat = 6

    @State private var openedDemo = false

    private func openDemo() {
        guard !openedDemo, let demo = DemoScreen.fromLaunchArguments() else { return }
        openedDemo = true
        if [.bibliotecaMusculo, .bibliotecaDeslizar, .bibliotecaBuscar, .fichaBiblioteca, .fichaMenuBiblioteca, .nuevoEjercicio].contains(demo) { shelf = .exercises }
        #if DEBUG
        // `-cenitPrograma fuerza-3` y `-cenitCiencia YES`: la ficha de ese programa, en sus estudios.
        if demo == .biblioteca, let id = LaunchFlags.string("cenitPrograma").flatMap(ProgramCatalog.program) {
            program = ProgramTarget(program: id, atScience: LaunchFlags.bool("cenitCiencia"))
        }
        #endif
        // `-cenitFichaKey <clave>`: otra ficha (p. ej. un ejercicio que nunca has hecho, para el estado vacío).
        let incline = LaunchFlags.string("cenitFichaKey") ?? "incline-db-press"
        switch demo {
        case .bibliotecaMusculo: if path.isEmpty { path = [.chest] }
        case .bibliotecaDeslizar:
            if path.isEmpty { path = [.chest] }
            swiped = incline
        case .bibliotecaBuscar:
            searching = true
            query = String(localized: "press inc", comment: "Lo escrito en el buscador del canvas")
        case .fichaBiblioteca, .fichaMenuBiblioteca:
            if path.isEmpty { path = [.chest] }
            // En la misma pila: primero entra el músculo y luego su ficha.
            Task {
                try? await Task.sleep(for: .milliseconds(1500))
                ficha = FichaTarget(key: incline, group: .chest)
            }
        case .nuevoEjercicio:
            actions.form = .create(name: "")
        default: break
        }
    }
}

/// Lo que comparten la raíz y un músculo al desplazarse: el margen de la mini barra (dentro del NavigationStack no llega
/// solo), el ancla de las capturas, el teclado que se va al deslizar y sin barra de navegación.
private struct LibraryScroll: ViewModifier {
    @Environment(\.dockOverColumn) private var dockOverColumn

    func body(content: Content) -> some View {
        content
            .miniBarClearance()
            .defaultScrollAnchor(DemoClock.scrollTarget == "fondo" ? .bottom : .top)
            .scrollDismissesKeyboard(.interactively)
            // Si el dock tapa abajo, la barra de arriba se queda para llevar el buscador (sin su «atrás»: cada pantalla trae
            // el suyo).
            .toolbar(dockOverColumn ? .visible : .hidden, for: .navigationBar)
            .navigationBarBackButtonHidden()
    }
}

extension EnvironmentValues {
    /// El dock de iOS va abajo, encima de la columna de la lista (Duo abierto en vertical).
    @Entry var dockOverColumn = true
}

/// El buscador de una columna de lista: abajo, al alcance del pulgar; arriba solo cuando el dock de iOS ocupa abajo y lo
/// taparía.
struct ColumnSearch: ViewModifier {
    @Binding var text: String
    var isPresented: Binding<Bool>?
    var prompt: Text
    @Environment(\.dockOverColumn) private var dockOverColumn

    func body(content: Content) -> some View {
        let placement: SearchFieldPlacement = dockOverColumn ? .navigationBarDrawer(displayMode: .always) : .automatic
        Group {
            if let isPresented {
                content.searchable(text: $text, isPresented: isPresented, placement: placement, prompt: prompt)
            } else {
                content.searchable(text: $text, placement: placement, prompt: prompt)
            }
        }
        .toolbar(dockOverColumn ? .visible : .hidden, for: .navigationBar)
        .navigationBarBackButtonHidden()
        .toolbar {
            if !dockOverColumn { DefaultToolbarItem(kind: .search, placement: .bottomBar) }
        }
    }
}

/// La ficha que se abre desde la Biblioteca.
struct FichaTarget: Identifiable, Hashable {
    var key: String
    var group: LibraryGroup
    var id: String { key }

    // Ambos destinos comparten la lectura de esta apertura. Cambiar pestaña no cambia la ruta.
    let reading = FichaReading()

    static func == (lhs: Self, rhs: Self) -> Bool { lhs.key == rhs.key && lhs.group == rhs.group }

    func hash(into hasher: inout Hasher) {
        hasher.combine(key)
        hasher.combine(group)
    }
}

// MARK: - Un músculo

/// Sus ejercicios: atrás, el nombre y cuántos hay, buscar dentro, los filtros (equipo y los tuyos; la zona ya es el músculo)
/// y la lista con los tuyos primero.
private struct GroupList<Row: View>: View {
    let group: LibraryGroup
    let data: LibraryData
    @ViewBuilder let row: (LibraryEntry) -> Row

    @Environment(\.dismiss) private var dismiss
    @State private var filter = ExerciseFilter()
    @State private var query = ""

    var body: some View {
        let all = data.entries(in: group)
        let items = data.filtered(ExerciseFilter(zone: group, equipment: filter.equipment, onlyMine: filter.onlyMine), query: query)
        // La receta de pantalla empujada: atrás, el nombre del músculo y cuántos hay; el buscador, el filtro y la lista.
        CenitDetailScreen(Text(group.name), subtitle: Text("\(all.count) ejercicios · \(all.filter(\.isDone).count) que ya has hecho"),
                          backLabel: Text("Atrás"), onBack: { dismiss.closingKeyboard() }) {
            VStack(alignment: .leading, spacing: CenitSpacing.group) {
                ExerciseFilterBar(filter: $filter, showsZone: false)
                VStack(alignment: .leading, spacing: 0) {
                    if items.isEmpty {
                        if query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty, !filter.isEmpty {
                            CenitEmptyState(title: Text("Ningún ejercicio con esos filtros"), message: Text("Quita uno para ver más"))
                        } else {
                            CenitEmptyState(systemImage: "magnifyingglass", title: Text("Nada con ese nombre"))
                        }
                        ClearLibraryFilters(filter: $filter)
                    } else {
                        if items.contains(where: \.isMine) {
                            Text("Primero los que hiciste o creaste")
                                .cenitText(.meta)
                                .padding(.horizontal, CenitSpacing.inline)
                                .padding(.bottom, CenitSpacing.inline)
                        }
                        ForEach(items) { row($0) }
                    }
                }
            }
        }
        .modifier(ColumnSearch(text: $query, isPresented: nil, prompt: Text("Buscar en \(group.name.inSentence)")))
        .autocorrectionDisabled()
        .textInputAutocapitalization(.never)
    }
}

// MARK: - Filtros

/// Los filtros de Agregar ejercicio y de la Biblioteca: zona del cuerpo, equipo y solo los tuyos. Lo puesto va lleno (negro
/// en claro, blanco en oscuro); tocarlo de nuevo, o "Todas"/"Todo", lo quita.
struct ExerciseFilterBar: View {
    @Binding var filter: ExerciseFilter
    /// Dentro de un músculo la zona ya está puesta: no se ofrece.
    var showsZone = true

    // Tres cápsulas; Zona y Equipo abren su menú, Tuyos se prende y se apaga.
    var body: some View {
        // Si las tres no caben (columna angosta, letra grande), se deslizan en vez de partirse.
        ViewThatFits(in: .horizontal) {
            chips
            CenitCarousel { chips }
        }
        // Un toque suave al elegir un filtro, como en Hoy y en la sesión.
        .sensoryFeedback(.selection, trigger: filter)
    }

    private var chips: some View {
        HStack(spacing: CenitSpacing.item) {
            if showsZone {
                // El Picker de iOS dentro del menú: la palomita y el «seleccionado» de VoiceOver los pone el sistema.
                Menu {
                    Picker(selection: $filter.zone) {
                        Text("Todas").tag(LibraryGroup?.none)
                        ForEach(LibraryGroup.allCases) { group in
                            Text(group.name).tag(Optional(group))
                        }
                    } label: { Text("Zona del cuerpo") }
                    .pickerStyle(.inline)
                } label: { chip(Text(filter.zone?.name ?? String(localized: "Zona")), on: filter.zone != nil, menu: true) }
                .accessibilityLabel(Text("Zona del cuerpo"))
                .accessibilityValue(Text(filter.zone?.name ?? String(localized: "Todas")))
            }
            Menu {
                Picker(selection: $filter.equipment) {
                    Text("Todo").tag(LoadKind?.none)
                    ForEach(LoadKind.allCases, id: \.self) { load in
                        Text(load.libraryName).tag(Optional(load))
                    }
                } label: { Text("Equipo") }
                .pickerStyle(.inline)
            } label: { chip(Text(filter.equipment?.libraryName ?? String(localized: "Equipo")), on: filter.equipment != nil, menu: true) }
            .accessibilityLabel(Text("Equipo"))
            .accessibilityValue(Text(filter.equipment?.libraryName ?? String(localized: "Todo")))
            mineToggle
            Spacer(minLength: 0)
        }
    }

    private var mineToggle: some View {
        Button { filter.onlyMine.toggle() } label: { chip(Text("Tuyos"), on: filter.onlyMine) }
            .buttonStyle(.plain)
            .accessibilityHint(Text("Solo los que ya hiciste o creaste"))
            .accessibilityAddTraits(filter.onlyMine ? .isSelected : [])
    }

    private func chip(_ title: Text, on: Bool, menu: Bool = false) -> some View {
        HStack(spacing: CenitSpacing.inline) {
            // Nunca en dos renglones («Equip-ment» en la columna angosta del Duo abierto).
            title.lineLimit(1).fixedSize()
            if menu { Image(systemName: "chevron.down").cenitIcon(.chevron).accessibilityHidden(true) }
        }
        .cenitCapsuleLook(on ? .primary : .secondary, size: .filter)
    }
}

/// La consulta y el grupo de origen se conservan al quitar los filtros.
private struct ClearLibraryFilters: View {
    @Binding var filter: ExerciseFilter

    var body: some View {
        if !filter.isEmpty {
            Button("Quitar filtros") { filter = ExerciseFilter() }
                .buttonStyle(.cenitCapsule(.secondary, size: .compact))
        }
    }
}

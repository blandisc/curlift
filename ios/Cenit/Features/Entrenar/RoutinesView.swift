import SwiftUI
import SwiftData
import CenitCore
import CenitDesign
import CenitImport

/// Rutinas y programas, empujada desde "Ver todas" de Entrenar: sobre la página de las pantallas empujadas (sin el cielo de
/// Entrenar: aquí no hay logo de donde salga la luz), el título y el resumen; Crear rutina e Importar plan; tus rutinas con
/// sus siete días (Editar: arrastrar para ordenar); tu programa con Ver programa y Pausar; y Explorar programas, cada uno
/// con su escalera. Barra de navegación del sistema: regreso, Editar y +.
struct RoutinesView: View {
    var onRoutine: (String) -> Void = { _ in }
    /// Nil: el programa activo.
    var onProgram: (String?) -> Void = { _ in }
    var onExplore: () -> Void = {}

    /// Ancho de lectura en tamaño regular (iPad, iPhone Duo abierto); lo usan también las pantallas empujadas.
    static let regularWidth: CGFloat = CenitWidth.reading
    /// La escalera de un programa en Explorar.
    static let ladderWidth: CGFloat = 96
    static let exploreLadder = (height: CGFloat(44), gap: CGFloat(3), radius: CenitRadius.tick)
    /// La escalera de tu programa.
    static let programLadder = (height: CGFloat(52), gap: CenitSpacing.inline, radius: CGFloat(4), current: CGFloat(1.75))

    @Environment(AppModel.self) private var app
    @Environment(\.modelContext) private var context
    @Environment(\.horizontalSizeClass) private var sizeClass
    @Environment(\.cenitPageMargins) private var margins
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Query(sort: \Routine.createdAt) private var stored: [Routine]
    @Query(sort: \Workout.startedAt) private var workouts: [Workout]
    @Query(sort: \DaySwap.createdAt) private var swaps: [DaySwap]
    @Query(filter: #Predicate<EnrolledProgram> { $0.endedAt == nil }, sort: \EnrolledProgram.startedAt, order: .reverse)
    private var activePrograms: [EnrolledProgram]

    @State private var isEditing = false
    @State private var creating = false
    @State private var importing = false
    @State private var editor: RoutineEditorTarget?
    /// La rutina que se va a borrar, esperando la confirmación.
    @State private var deleting: Routine?
    @Environment(\.dismiss) private var dismiss
    /// Alto de una fila (72 con la letra normal; crece con Dynamic Type).
    @ScaledMetric(relativeTo: .body) private var rowHeight: CGFloat = 72

    @State private var listHeight: CGFloat = 0

    private var routines: [Routine] { Routine.ordered(stored) }

    var body: some View {
        let data = RoutinesData(routines: routines)
        ScrollViewReader { proxy in
        ScrollView {
            // Como las recetas: el encabezado a 12 del área segura, 24 a lo primero y 40 entre bloques. Antes el cielo de
            // Entrenar dejaba 72 entre el título y Crear rutina y una luz sin sol detrás.
            VStack(alignment: .leading, spacing: 0) {
                // El encabezado de toda pantalla empujada (sistema §5), en lugar de la barra del sistema; ordenar va en
                // un botón redondo y el "+" se fue (repetía Crear rutina, justo abajo).
                CenitPushedHeader(Text("Rutinas y programas"), subtitle: Text(verbatim: HoyReachableRecord.keepingUnits(data.summary)), backLabel: Text("Atrás"),
                                  onBack: { dismiss() }) {
                    RoundIconButton(Text(isEditing ? "Listo" : "Ordenar rutinas"),
                                    systemImage: isEditing ? "checkmark" : "arrow.up.arrow.down") {
                        withAnimation(CenitMotion.animation(CenitMotion.tick, reduceMotion: reduceMotion)) { isEditing.toggle() }
                    }
                    .disabled(routines.count < 2 && !isEditing)
                }
                .padding(.bottom, CenitSpacing.headerGap)
                .padding(margins)
                .frame(maxWidth: width, alignment: .leading)
                .frame(maxWidth: .infinity)
                VStack(alignment: .leading, spacing: CenitSpacing.block) {
                    routinesBlock(data)
                    if let active = activePrograms.first, let program = active.program {
                        programBlock(active, program: program)
                    }
                    exploreBlock
                    Color.clear.frame(height: CenitStroke.outline).id("fondo")
                }
                .padding(margins)
                .frame(maxWidth: width)
                .frame(maxWidth: .infinity)
            }
            .padding(.bottom, CenitSpacing.screenBottom)
        }
        .scrollIndicators(.hidden)
        .task {
            // `-cenitScroll fondo` (capturas): tu programa y Explorar.
            guard DemoClock.scrollTarget == "fondo" else { return }
            try? await Task.sleep(for: .milliseconds(400))
            proxy.scrollTo("fondo", anchor: .bottom)
        }
        }
        .cenitBalancedEdges()
        .cenitPushedPage()
        .foregroundStyle(CenitColor.label)
        .ownHeader()
        .fullScreenCover(isPresented: $creating) { RoutineEditorView(target: .new) }
        .fullScreenCover(item: $editor) { RoutineEditorView(target: $0) }
        .fullScreenCover(isPresented: $importing) {
            ImportFlowView(model: ImportModel(library: { [context] in LibraryExercise.all(in: context) }),
                           programSink: EnrollingProgramSink(now: app.now))
        }
        // La hoja de Cénit, con el botón que dice qué conservas.
        .cenitConfirm(isPresented: Binding { deleting != nil } set: { if !$0 { deleting = nil } },
                      title: Text("¿Borrar esta rutina?"),
                      message: Text(deleting.map { RoutineDeletion.message(RoutineDeletion.impact(of: $0, context: context)) } ?? ""),
                      confirm: Text("Borrar rutina"), cancel: Text("Conservar la rutina")) { [deleting] in
            // La rutina se toma al pintar: al confirmar, la hoja ya puso `deleting` en nil.
            if let deleting { RoutineDeletion.delete(deleting, context: context) }
        }
    }

    private var width: CGFloat { sizeClass == .regular ? Self.regularWidth : .infinity }

    // MARK: Tus rutinas

    private func routinesBlock(_ data: RoutinesData) -> some View {
        VStack(alignment: .leading, spacing: CenitSpacing.group) {
            let pair = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: CenitSpacing.group))
                : AnyLayout(HStackLayout(spacing: CenitSpacing.group))
            pair {
                RaisedCapsuleButton(symbol: "plus", title: "Crear rutina") { creating = true }
                RaisedCapsuleButton(symbol: "arrow.down.to.line", title: "Importar plan") { importing = true }
            }
            if routines.isEmpty {
                CenitEmptyState(systemImage: "list.bullet", title: Text("Todavía no tienes rutinas"),
                                message: Text("Crea una, importa tu plan o elige un programa."))
            } else {
                List {
                    ForEach(routines) { routine in
                        row(routine, data: data)
                            .listRowInsets(EdgeInsets(top: 0, leading: CenitSpacing.rowInset, bottom: 0, trailing: CenitSpacing.rowInset))
                            .listRowBackground(Color.clear)
                            .listRowSeparatorTint(CenitColor.separator)
                            .listRowSeparator(routine.key == routines.last?.key ? .hidden : .visible, edges: .bottom)
                            .alignmentGuide(.listRowSeparatorLeading) { _ in 0 }
                    }
                    .onMove(perform: move)
                }
                .listStyle(.plain)
                .scrollContentBackground(.hidden)
                .scrollDisabled(true)
                .environment(\.editMode, .constant(isEditing ? .active : .inactive))
                // Los nombres y horarios pueden ocupar varias líneas. La lista no tiene desplazamiento propio.
                .onScrollGeometryChange(for: CGFloat.self) { $0.contentSize.height } action: { _, height in
                    listHeight = height
                }
                .frame(height: max(listHeight, CGFloat(routines.count) * rowHeight))
                .padding(.vertical, CenitSpacing.inline)
                .cenitRaisedCard()
                .clipShape(RoundedRectangle(cornerRadius: CenitRadius.card, style: .continuous))
                // La lista se explica sola: la ayuda solo al ordenar.
                if isEditing {
                    Text("Arrastra para cambiar el orden")
                        .cenitText(.meta)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.horizontal, CenitSpacing.inline)
                        .transition(.opacity)
                }
            }
        }
    }

    private func row(_ routine: Routine, data: RoutinesData) -> some View {
        Button { if !isEditing { onRoutine(routine.key) } } label: {
            HStack(spacing: CenitSpacing.group) {
                RoutineThumb(routine: routine, size: ExerciseImage.Size.library.diameter, radius: CenitRadius.row)
                VStack(alignment: .leading, spacing: CenitSpacing.line) {
                    Text(routine.localizedName).cenitFont(.rowTitle).fixedSize(horizontal: false, vertical: true)
                    let boxes = CenitWeekBoxes(initials: RoutinesData.initials, on: Set(routine.weekdays.map { $0 - 1 }), type: routine.trainingType)
                    let schedule = TrainingSummaryText(data.schedule(routine, now: app.now)).cenitText(.meta, numeric: true)
                    ViewThatFits(in: .horizontal) {
                        if !typeSize.isAccessibilitySize {
                            HStack(spacing: CenitSpacing.item) {
                                boxes
                                schedule
                            }
                            .fixedSize()
                        }
                        VStack(alignment: .leading, spacing: CenitSpacing.inline) {
                            boxes
                            schedule.fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .frame(minHeight: rowHeight)
            .contentShape(Rectangle())
        }
        .buttonStyle(.cenitPress)
        .contextMenu {
            Button { editor = .edit(routine.key) } label: { Label("Editar rutina", systemImage: "pencil") }
            Button(role: .destructive) { deleting = routine } label: { Label("Borrar rutina", systemImage: "trash") }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(data.accessibility(routine)))
        .accessibilityHint(Text("Ver la rutina"))
        .accessibilityAddTraits(.isButton)
    }

    private func move(from source: IndexSet, to destination: Int) {
        var list = routines
        list.move(fromOffsets: source, toOffset: destination)
        Routine.saveOrder(list, context: context)
    }

    // MARK: Tu programa

    private func programBlock(_ enrolled: EnrolledProgram, program: Program) -> some View {
        let data = ProgramData(program: program, mode: .active(enrolled), now: app.now, routines: stored, workouts: workouts, exercises: [], swaps: swaps.map(\.value))
        return CenitSection(Text("Tu programa"), icon: "calendar.badge.checkmark") {
            CenitCard {
                VStack(alignment: .leading, spacing: CenitSpacing.cardGap) {
                    ViewThatFits(in: .horizontal) {
                        HStack(alignment: .firstTextBaseline) {
                            Text(data.name).cenitFont(.rowTitle).fixedSize(horizontal: false, vertical: true)
                            Spacer(minLength: CenitSpacing.item)
                            weekLine(data)
                        }
                        VStack(alignment: .leading, spacing: CenitSpacing.line) {
                            Text(data.name).cenitFont(.rowTitle)
                            weekLine(data)
                        }
                    }
                    CenitLadder(steps: data.ladder, height: Self.programLadder.height, gap: Self.programLadder.gap,
                                radius: Self.programLadder.radius, currentStroke: Self.programLadder.current)
                    Text(data.ladderSentence(long: false)).cenitText(.meta)
                        .fixedSize(horizontal: false, vertical: true)
                    HStack(spacing: CenitSpacing.item) {
                        chip(Text("Ver programa")) { onProgram(nil) }
                        if enrolled.pausedAt == nil {
                            chip(Text("Pausar")) { ProgramStore.setPaused(true, enrolled, context: context, now: app.now) }
                        } else {
                            chip(Text("Reanudar")) { ProgramStore.setPaused(false, enrolled, context: context, now: app.now) }
                        }
                    }
                }
            }
            .accessibilityElement(children: .contain)
        }
    }

    private func weekLine(_ data: ProgramData) -> some View {
        Text("Semana \(Text(verbatim: "\(data.status.currentWeek)").foregroundStyle(CenitColor.label).fontWeight(.bold)) de \(data.program.weeksCount)")
            .cenitText(.supporting, numeric: true)
    }

    private func chip(_ title: Text, action: @escaping () -> Void) -> some View {
        CapsuleButton(.secondary, size: .compact, fullWidth: true, action: action) { title }
    }

    // MARK: Explorar programas

    private var exploreBlock: some View {
        CenitSection(Text("Explorar programas"), icon: "sparkle.magnifyingglass", destination: Text("Ver todos"),
                     action: onExplore) {
            ForEach(ProgramSample.featured(excluding: activePrograms.first?.programID)) { sample in
                Button { onProgram(sample.id) } label: {
                    HStack(spacing: CenitSpacing.cardGap) {
                        CenitLadder(steps: sample.ladder, height: Self.exploreLadder.height, gap: Self.exploreLadder.gap,
                                    radius: Self.exploreLadder.radius)
                            .frame(width: Self.ladderWidth)
                        VStack(alignment: .leading, spacing: CenitSpacing.line) {
                            Text(sample.name).cenitFont(.rowTitle)
                            TrainingSummaryText(sample.meta).cenitText(.meta, numeric: true)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        Image(systemName: "chevron.right")
                            .cenitIcon(.chevron)
                            .foregroundStyle(CenitColor.tertiaryLabel)
                    }
                    .padding(CenitSpacing.cardPadding)
                    .cenitRaisedCard()
                    .contentShape(RoundedRectangle(cornerRadius: CenitRadius.card, style: .continuous))
                }
                .buttonStyle(.cenitPress)
                .accessibilityElement(children: .combine)
                .accessibilityHint(Text("Ver el programa"))
            }
        }
    }
}

/// Lo que muestra Rutinas y programas, calculado de las rutinas.
@MainActor
struct RoutinesData {
    let routines: [Routine]

    /// L, M, X, J, V, S, D.
    static var initials: [String] { (1...7).map { WeekPlan.initial($0) } }

    /// Los días de la semana que tienen rutina.
    var trainingDays: Int { Set(routines.flatMap(\.weekdays)).count }

    /// "6 rutinas · 5 días a la semana".
    var summary: String {
        let count = routines.count == 1 ? String(localized: "1 rutina") : String(localized: "\(routines.count) rutinas")
        let days = trainingDays == 1 ? String(localized: "1 día a la semana") : String(localized: "\(trainingDays) días a la semana")
        return "\(count) · \(days)"
    }

    static func nextWeekday(_ days: Set<Int>, from today: Int) -> Int? {
        (0..<7).map { (today - 1 + $0) % 7 + 1 }.first { days.contains($0) }
    }

    func schedule(_ routine: Routine, now: Date) -> String {
        guard let next = Self.nextWeekday(routine.weekdays, from: WeekPlan.mondayBasedWeekday(now)) else {
            return meta(routine)
        }
        return [meta(routine), RoutineDays.dayName(next)].joined(separator: " · ")
    }

    /// "55 min", "20 min · cuando quieras" (las rápidas sin día) o "50 min · sin día".
    func meta(_ routine: Routine) -> String {
        let minutes = String(localized: "\(routine.estimatedMinutes) min")
        guard routine.weekdays.isEmpty else { return minutes }
        return routine.trainingType == .rapido ? String(localized: "\(minutes) · cuando quieras")
            : String(localized: "\(minutes) · sin día")
    }

    /// "Tirón A, martes y sábado, 50 min".
    func accessibility(_ routine: Routine) -> String {
        let days = routine.weekdays.isEmpty ? nil : RoutineDays.spoken(routine.weekdays)
        return [routine.localizedName, days, meta(routine)].compactMap { $0 }.joined(separator: ", ")
    }
}

/// La imagen chica de una rutina: su foto o, sin ella, la abstracta de su tipo.
struct RoutineThumb: View {
    let routine: Routine
    var size: CGFloat
    var radius: CGFloat

    var body: some View {
        Image(routine.coverImage).resizable().scaledToFill()
        .frame(width: size, height: size)
        .cenitClip(RoundedRectangle(cornerRadius: radius, style: .continuous))
        .accessibilityHidden(true)
    }
}

/// Una cápsula con profundidad de 44 (Crear rutina, Importar plan).
struct RaisedCapsuleButton: View {
    let symbol: String
    let title: LocalizedStringKey
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: CenitSpacing.item) {
                Image(systemName: symbol).cenitIcon(.inRow)
                Text(title).cenitFont(.chip).lineLimit(1).minimumScaleFactor(CenitShrink.standard)
            }
            .padding(.horizontal, CenitSpacing.item)
            .frame(maxWidth: .infinity, minHeight: CenitButtonHeight.compact)
            .cenitRaisedCapsule()
            .contentShape(Capsule())
        }
        .buttonStyle(.cenitPress)
    }
}

/// Una tarjeta del lista de Explorar programas (Rutinas y programas) (sale del catálogo, `ProgramCatalog`).
struct ProgramSample: Identifiable {
    let id: String
    let name: String
    var meta: String
    let bars: [Double]
    let deloads: Set<Int>
    /// La escalera, sin avance.
    let ladder: [CenitLadder.Step]

    init(_ program: Program) {
        id = program.id
        name = program.name.resolved(english: AppLanguage.isEnglish)
        meta = ExploreData.carouselMeta(program)
        bars = ProgramProjector.weeklyLoad(program: program)
        deloads = Set(program.deloadWeeks.map { $0 - 1 })
        ladder = ProgramData.ladder(program, status: nil)
    }

    /// El programa activo, primero en el carrusel: "Semana 6 de 12 · 3 días".
    @MainActor
    init(active: EnrolledProgram, program: Program, workouts: [Workout], now: Date) {
        self.init(program)
        let status = ProgramStore.status(of: active, program: program, workouts: workouts, now: now)
        meta = active.pausedAt != nil ? String(localized: "En pausa · semana \(status.currentWeek) de \(program.weeksCount)")
            : String(localized: "Tu programa · semana \(status.currentWeek) de \(program.weeksCount)")
    }

    /// Los de la lista (`ProgramCatalog.featured`), sin el activo.
    static func featured(excluding activeID: String?) -> [ProgramSample] {
        ProgramCatalog.featured.filter { $0 != activeID }.compactMap(ProgramCatalog.program).map(ProgramSample.init)
    }
}

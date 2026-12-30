import SwiftUI
import SwiftData
import CenitCore
import CenitDesign

/// Escoger programa: la misma tarjeta del recorrido, una a la vez y deslizando de lado. Empieza en el que se te recomienda;
/// arriba, el grupo que quieres ver. Se llega desde «Cambiar», «Tu programa» y Rutinas. Todos a la vista, en Biblioteca.
struct ProgramDeckView: View {
    /// Ver el programa que ya sigues.
    let onActive: () -> Void
    let onStarted: () -> Void
    let onImport: () -> Void

    @Environment(AppModel.self) private var app
    @Environment(\.dismiss) private var dismiss
    @Environment(\.horizontalSizeClass) private var sizeClass
    @Environment(\.cenitPageMargins) private var margins
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ScaledMetric(relativeTo: .body) private var type: CGFloat = 1
    @Query(sort: \Routine.createdAt) private var routines: [Routine]
    @Query(sort: \Workout.startedAt) private var workouts: [Workout]
    @Query(filter: #Predicate<EnrolledProgram> { $0.endedAt == nil }) private var activePrograms: [EnrolledProgram]
    /// Lo que contó en «Antes de empezar» (qué busca y cuántos días).
    @Query private var profiles: [UserProfile]
    @Query private var onboarding: [OnboardingState]

    @State private var need: ProgramNeed?
    /// El de enfrente.
    @State private var front: String?
    @State private var opened: ProgramTarget?
    /// Se calcula al llegar: que no cambie de lugar mientras deslizas.
    @State private var pick: ExploreData?

    /// Lo que se asoma de la que sigue.
    private static let peek: CGFloat = 28
    /// Con letra grande la tarjeta crece hasta que se ven sus estudios y su botón: aquí la página baja, no hay que caber en la pantalla.
    private static let large: CGFloat = 1.3

    var body: some View {
        GeometryReader { proxy in
            let safe = proxy.safeAreaInsets
            let size = CGSize(width: proxy.size.width + safe.leading + safe.trailing, height: proxy.size.height + safe.top + safe.bottom)
            let frame = RecorridoFrame(size: size, safe: safe, margins: margins, type: type)
            let programs = programs, at = programs.firstIndex { $0.id == front } ?? 0
            CenitDetailScreen(Text("Programas"), subtitle: Text("\(at + 1) de \(programs.count)", comment: "Escoger programa: en cuál vas, 3 de 35"),
                              backLabel: Text("Atrás"), onBack: { dismiss() }) {
                groups
            } content: {
                VStack(alignment: .leading, spacing: CenitSpacing.stack) {
                    deck(programs, frame: frame, at: at)
                    if programs.indices.contains(at) {
                        details(programs[at])
                            .id(programs[at].id)
                            .transition(.opacity)
                    }
                }
                .animation(CenitMotion.animation(CenitMotion.tick, reduceMotion: reduceMotion), value: at)
            }
            .miniBarClearance()
        }
        .dynamicTypeSize(...RecorridoRoot.largest)
        .sensoryFeedback(.selection, trigger: front)
        .onAppear { if pick == nil { pick = recommendation } }
        .navigationDestination(item: $opened) { target in
            ProgramFichaView(program: target.program, atScience: target.atScience, onActive: onActive, onStarted: onStarted)
        }
    }

    private var recommendation: ExploreData {
        ExploreData(now: app.now, routines: routines, workouts: workouts, activeProgramID: activePrograms.first?.programID,
                    goal: profiles.first?.focus, daysPerWeek: onboarding.first?.daysPerWeek ?? 0)
    }

    /// Los del grupo, con el recomendado primero si está ahí.
    private var programs: [Program] {
        let all = need?.programs ?? ProgramNeed.allCases.flatMap(\.programs)
        guard let first = pick?.recommended, all.contains(where: { $0.id == first.id }) else { return all }
        return [first] + all.filter { $0.id != first.id }
    }

    /// El grupo que ves y, al final, traer el tuyo.
    private var groups: some View {
        Menu {
            Picker(selection: $need) {
                Text("Todos").tag(ProgramNeed?.none)
                ForEach(ProgramNeed.allCases) { Text(verbatim: $0.title).tag(Optional($0)) }
            } label: { Text("¿Qué necesitas?") }
            .pickerStyle(.inline)
            Button(action: onImport) { Label("Importar un plan", systemImage: "arrow.down.to.line") }
        } label: {
            HStack(spacing: CenitSpacing.inline) {
                Text(verbatim: need?.title ?? String(localized: "Todos")).lineLimit(1)
                Image(systemName: "chevron.down").cenitIcon(.chevron).accessibilityHidden(true)
            }
            .cenitCapsuleLook(need == nil ? .secondary : .primary, size: .filter)
            .cenitTouchTarget(height: CenitButtonHeight.filter)
        }
        .accessibilityLabel(Text("¿Qué necesitas?"))
        .accessibilityValue(Text(verbatim: need?.title ?? String(localized: "Todos")))
        .accessibilityIdentifier("programas.grupo")
        .onChange(of: need) { front = programs.first?.id }
    }

    private func deck(_ programs: [Program], frame: RecorridoFrame, at: Int) -> some View {
        let column = sizeClass == .regular ? min(frame.width, CenitWidth.form) : frame.width
        let width = programs.count > 1 ? column - Self.peek : column, height = frame.slot(.program).height * (frame.isLargeType ? Self.large : 1)
        let card = RecorridoFrame(size: CGSize(width: width, height: frame.size.height), safe: EdgeInsets(), margins: EdgeInsets(), type: type)
        return CenitCarousel(isLazy: true) {
            ForEach(Array(programs.enumerated()), id: \.element.id) { index, program in
                ProgramPlate(program: program, height: height, photoHeight: height) {
                    RecorridoProgramCard(frame: card, program: program, height: height, onOpen: { opened = .init(program: program) },
                                         onScience: { opened = .init(program: program, atScience: true) },
                                         onPractice: { opened = .init(program: program) }, action: "Ver el programa", moves: index == at)
                }
                .frame(width: max(0, width), height: height)
                .accessibilityElement(children: .contain)
                .accessibilityIdentifier("programas.tarjeta.\(program.id)")
            }
        }
        .scrollPosition(id: $front, anchor: .leading)
        .frame(height: height)
    }

    /// Lo mismo que dice su ficha, para decidir sin abrirla: para quién es, qué hace falta y cuándo no.
    private func details(_ program: Program) -> some View {
        let english = AppLanguage.isEnglish, guide = ProgramGuide.guide(program.id)
        return VStack(alignment: .leading, spacing: CenitSpacing.group) {
            if activePrograms.first?.programID == program.id {
                Text("Es el que sigues").cenitText(.supporting, weight: .semibold)
            } else if program.id == pick?.recommended?.id, let reason = pick?.recommendationReason, !reason.isEmpty {
                TrainingSummaryText(reason).cenitText(.supporting, weight: .semibold)
            }
            if let guide {
                Text(verbatim: guide.audience.resolved(english: english)).cenitText(.bodyText)
                Text(verbatim: guide.equipment.resolved(english: english)).cenitText(.supporting)
                if let notFor = guide.notFor {
                    VStack(alignment: .leading, spacing: CenitSpacing.line) {
                        Text("Escoge otro si").cenitText(.rowTitle)
                        Text(verbatim: notFor.resolved(english: english)).cenitText(.supporting)
                    }
                }
            }
        }
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, CenitSpacing.inline)
    }
}

/// El programa que se te recomienda y por qué.
@MainActor
struct ExploreData {
    let recommended: Program?
    /// "Para ti · usa tus rutinas Pierna, Tirón A y Empuje B".
    let recommendationReason: String

    /// - Parameters:
    ///   - goal, daysPerWeek: lo que contó en "Antes de empezar". Sin rutinas que enlazar, el recomendado es el de su
    ///     objetivo más cercano a sus días ("Para ti · entrenas 3 días y buscas fuerza").
    init(now: Date, routines: [Routine], workouts: [Workout], activeProgramID: String?,
         goal: TrainingFocus? = nil, daysPerWeek: Int = 0, catalog: [Program] = ProgramCatalog.all) {
        // Recomendado: el que usa más rutinas que ya tienes; si ninguno, el más cercano a tus días por semana.
        let keys = Set(routines.map(\.key))
        let candidates = catalog.filter { $0.id != activeProgramID }
        let linked = candidates.map { program in (program, program.days.filter { $0.routineKey.map(keys.contains) ?? false }) }
        let perWeek = daysPerWeek > 0 ? daysPerWeek : Self.sessionsPerWeek(workouts: workouts, now: now)
        if let best = linked.filter({ !$0.1.isEmpty }).max(by: { $0.1.count < $1.1.count }) {
            recommended = best.0
            let names = best.1.compactMap { day in routines.first { $0.key == day.routineKey }?.localizedName }
            recommendationReason = String(localized: "Para ti · usa tus rutinas \(names.formatted(.list(type: .and)))")
        } else if let goal, let best = Self.closest(candidates.filter { $0.goal == goal.programGoal }.nonEmpty ?? candidates,
                                                     days: max(1, perWeek)) {
            recommended = best
            recommendationReason = perWeek == 0 ? "" : String(localized: "Para ti · entrenas \(perWeek) días y buscas \(goal.sought)")
        } else if let best = Self.closest(candidates, days: max(1, perWeek)) {
            recommended = best
            recommendationReason = perWeek == 0 ? "" : String(localized: "Para ti · entrenas \(perWeek) días a la semana")
        } else {
            recommended = nil
            recommendationReason = ""
        }
    }

    /// El programa con los días por semana más cercanos (el primero del catálogo si empatan).
    static func closest(_ programs: [Program], days: Int) -> Program? {
        programs.min { abs($0.daysPerWeek - days) < abs($1.daysPerWeek - days) }
    }

    /// "4 días · 12 semanas · intermedio" (el carrusel de Entrenar).
    nonisolated static func carouselMeta(_ program: Program) -> String {
        let level = levelName(program.level).lowercased(with: .autoupdatingCurrent)
        return String(localized: "\(program.daysPerWeek) días · \(program.weeksCount) semanas · \(level)")
    }

    nonisolated static func levelName(_ level: ProgramLevel?) -> String {
        switch level {
        case .beginner: String(localized: "Principiante")
        case .intermediate: String(localized: "Intermedio")
        case .advanced: String(localized: "Avanzado")
        case nil: String(localized: "Todos los niveles")
        }
    }

    /// Sesiones por semana en las últimas cuatro semanas completas (redondeado).
    static func sessionsPerWeek(workouts: [Workout], now: Date) -> Int {
        guard let monday = WeekPlan.week(containing: now).first,
              let start = WeekPlan.calendar.date(byAdding: .weekOfYear, value: -4, to: monday) else { return 0 }
        let count = workouts.filter { $0.endedAt != nil && $0.startedAt >= start && $0.startedAt < monday }.count
        return Int((Double(count) / 4).rounded())
    }
}

private extension Array {
    var nonEmpty: Self? { isEmpty ? nil : self }
}

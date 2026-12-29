import SwiftUI
import SwiftData
import CenitCore
import CenitDesign
import CenitImport

/// A dónde lleva cada fila de Tú (tablero `TuMapa`).
enum TuRoute: Hashable {
    case goals, gyms, settings, hiddenExercises
    /// Tu asistente v1; `connect` abre la hoja del modelo externo al llegar.
    case assistant(connect: Bool)
    /// Chat con tu asistente v1 (desde Tu asistente → "Pregúntale").
    case chat
    case program(String?)
    case explore
    case routine(String)
    /// «Cómo usar Curlift»: la portada, o directo en un tema.
    case guide
    case guideTopic(String)
    case news
}

/// Las hojas de Tú: el perfil, el objetivo y Apple Salud.
enum TuSheet: String, Identifiable {
    case profile, focus, days, watch
    var id: String { rawValue }
}

/// Tú v2: lo tuyo y cómo funciona Cénit para ti. El perfil, tres cifras de lo guardado (sesiones, horas y tu mejor racha),
/// tu entrenamiento (metas, gimnasios, programa, objetivo) y Cénit (ajustes, Apple Salud y ayuda).
struct TuView: View {
    @Environment(AppModel.self) private var app
    @Environment(\.modelContext) private var context
    @Environment(\.horizontalSizeClass) private var sizeClass
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.openURL) private var openURL
    @Query(filter: #Predicate<Workout> { $0.endedAt != nil }, sort: \Workout.startedAt) private var workouts: [Workout]
    @Query private var goalsList: [WeeklyGoals]
    @Query(sort: \Gym.createdAt) private var gyms: [Gym]
    @Query private var profiles: [UserProfile]
    @Query(filter: #Predicate<EnrolledProgram> { $0.endedAt == nil }, sort: \EnrolledProgram.startedAt, order: .reverse)
    private var activePrograms: [EnrolledProgram]
    @Query private var onboardingStates: [OnboardingState]
    @Query(filter: #Predicate<AgentChangeRecord> { $0.statusRaw == "proposed" }) private var proposedChanges: [AgentChangeRecord]

    @State private var path: [TuRoute] = []
    @State private var sheet: TuSheet?
    @State private var importing = false
    /// Lo que falta en Salud se cuenta aquí, para que Ajustes abra ya con su renglón y nada se recorra.
    @State private var recovery: HealthRecoveryModel?
    /// Tu próxima serie, lista antes de tocar Ajustes: armarla ahí detenía la entrada unos cuadros.
    @State private var nextSet: NextSet?
    /// Cuando la hoja o el regreso ya acabaron de moverse.
    private static let settled = Duration.milliseconds(700)

    /// Ancho de lectura en tamaño regular: el de toda raíz de pestaña.
    static var regularWidth: CGFloat { CenitTabScreen<EmptyView, EmptyView>.readableWidth }

    private var profile: UserProfile? { profiles.first }

    var body: some View {
        NavigationStack(path: $path) {
            let data = TuData(now: app.now, workouts: workouts, goal: goalsList.first?.workouts, pauses: goalsList.first?.pauses ?? [])
            // El andamio de toda pestaña: el encabezado común, bloques a 40 y las filas en tarjetas con profundidad. Tu
            // credencial arriba, en lugar del título "Tú" y tu nombre debajo: tu nombre, tus cifras y tus últimas semanas;
            // los ajustes siguen abajo, igual.
            CenitTabScreen {
                credential(data)
            } content: {
                TuShortcuts { sheet = .watch } onSettings: { path.append(.settings) }
                training
                cenit
            }
            .defaultScrollAnchor(DemoClock.scrollTarget == "fondo" ? .bottom : .top)
            .miniBarClearance()
            .ownHeader()
            .navigationDestination(for: TuRoute.self) { route in
                destination(route).miniBarClearance()
            }
        }
        // Lo que se desplaza pasa por debajo de un tope limpio, no por debajo de la agarradera.
        .cenitSheetTopEdge()
        .sheet(item: $sheet) { sheet in
            switch sheet {
            case .profile: ProfileSheet(firstDate: data.firstDate)
            case .focus: FocusSheet()
            case .days: DaysPerWeekSheet(now: app.now)
            case .watch: WatchSheet()
            }
        }
        .fullScreenCover(isPresented: $importing) {
            ImportFlowView(model: ImportModel(library: { [context] in LibraryExercise.all(in: context) }),
                           programSink: EnrollingProgramSink(now: app.now))
        }
        .onAppear {
            if recovery == nil, HealthServices.store != nil { recovery = HealthRecoveryModel(context: context) }
            if !app.tuRoutes.isEmpty {
                path = app.tuRoutes
                app.tuRoutes = []
            }
            openDemo()
        }
        .task { await recovery?.load() }
        // Al abrir y cada vez que se regresa aquí (la rutina, el programa o el gimnasio la pueden cambiar).
        .task(id: path.isEmpty) {
            guard path.isEmpty else { return }
            nextSet = nil
            guard (try? await Task.sleep(for: Self.settled)) != nil else { return }
            nextSet = NextSet.load(in: context, now: app.now)
        }
    }

    private var data: TuData { TuData(now: app.now, workouts: workouts, goal: goalsList.first?.workouts, pauses: goalsList.first?.pauses ?? []) }

    @ViewBuilder
    private func destination(_ route: TuRoute) -> some View {
        switch route {
        case .goals: GoalsView(onBack: back)
        case .gyms: GymView(onBack: back)
        case .settings: SettingsView(onBack: back, onHidden: { path.append(.hiddenExercises) }, onGuide: { path.append(.guide) },
                                     onNews: { path.append(.news) }, recovery: recovery, prepared: nextSet)
        case .guide: GuideView(onBack: back) { path.append(.guideTopic($0.id)) }
        case .guideTopic(let id): GuideChapterView(topicID: id, onBack: back)
        case .news: NewsView(onBack: back, onGuide: { path.append(.guide) }) { path.append(.guideTopic($0)) }
        case .hiddenExercises: HiddenExercisesView(onBack: back)
        case .assistant(let connect): AssistantView(onBack: back, opensConnector: connect, onAsk: { path.append(.chat) })
        case .chat: ChatView(onBack: back)
        case .program(let id):
            ProgramScreen(programID: id, onRoutine: { path.append(.routine($0)) }, onExplore: { path.append(.explore) },
                        onStarted: { path = [.program(nil)] }, onGyms: { path.append(.gyms) })
        case .explore:
            ProgramDeckView(onActive: { path.append(.program(nil)) }, onStarted: { path = [.program(nil)] }, onImport: { importing = true })
        case .routine(let key):
            RoutineDetailView(routineKey: key)
        }
    }

    private func back() {
        if !path.isEmpty { path.removeLast() }
    }

    // MARK: Perfil

    /// La credencial: la marca, tu foto o inicial y tu nombre, tus tres cifras, tus últimas 12 semanas (encendidas si
    /// entrenaste) y desde cuándo. Tocarla abre tu perfil.
    private func credential(_ data: TuData) -> some View {
        // Sin nombre, el encabezado invita a ponerlo (no muestra "Tu nombre" como si fuera un dato).
        let hasName = profile?.name.isEmpty == false
        let name = hasName ? profile!.name : String(localized: "Pon tu nombre")
        let image = ProfilePhoto.image(profile?.photoData)
        let dates = workouts.filter { $0.endedAt != nil }.map(\.startedAt)
        let weeks = WeekStreak.counts(workouts: dates, weeks: Self.credentialWeeks, today: app.now, calendar: WeekPlan.calendar)
        return Button { sheet = .profile } label: {
            VStack(alignment: .leading, spacing: CenitSpacing.cardGap) {
                HStack {
                    Text(verbatim: "CURLIFT")
                        .cenitFont(.legend, weight: .bold)
                        .tracking(Self.markTracking)
                        .foregroundStyle(CenitColor.sun(for: WeekPlan.mondayBasedWeekday(app.now)))
                    Spacer(minLength: CenitSpacing.item)
                    Image(systemName: "chevron.right").cenitIcon(.chevron).foregroundStyle(CenitColor.tertiaryLabel)
                }
                HStack(spacing: CenitSpacing.group) {
                    InitialsAvatar(initials: hasName ? InitialsAvatar.initials(of: name) : "", image: image)
                    if hasName {
                        Text(name).cenitFont(.displayTitle).lineLimit(2).minimumScaleFactor(CenitShrink.standard)
                    } else {
                        Text(name).cenitFont(.supporting).foregroundStyle(CenitColor.secondaryLabel).lineLimit(2)
                    }
                }
                CenitAdaptiveRow(alignment: .top, spacing: CenitSpacing.stack, stackedSpacing: CenitSpacing.item) {
                    credentialFigure(data.sessionsValue, data.sessionsLabel)
                    credentialFigure(data.hoursValue, String(localized: "entrenando"))
                    credentialFigure(data.streakValue, String(localized: "tu mejor racha"))
                }
                HStack(spacing: CenitSpacing.line) {
                    ForEach(weeks.indices, id: \.self) { index in
                        RoundedRectangle(cornerRadius: CenitRadius.tick, style: .continuous)
                            .fill(weeks[index] > 0 ? CenitColor.Progress.due.color : CenitColor.Chart.track.color)
                            .frame(height: Self.weekHeight)
                    }
                }
                .accessibilityHidden(true)
                Text(verbatim: "\(data.sinceLine) · \(TuData.focusValue(profile?.focus))").cenitText(.meta)
            }
            .padding(CenitSpacing.cardPadding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background {
                // El momento de la pantalla: una luz del ámbar del sol en la esquina, sobre la tarjeta.
                RadialGradient(colors: [CenitColor.sun(for: WeekPlan.mondayBasedWeekday(app.now)).opacity(Self.glow), .clear],
                               center: .topTrailing, startRadius: 0, endRadius: Self.glowRadius)
                    .clipShape(RoundedRectangle(cornerRadius: CenitRadius.card, style: .continuous))
            }
            .cenitRaisedCard(cornerRadius: CenitRadius.card)
            .contentShape(Rectangle())
        }
        .buttonStyle(.cenitPress)
        // El mismo aire de arriba que un encabezado de pestaña, para que la tarjeta no quede bajo el tope.
        .padding(.top, CenitScreenHeader<EmptyView>.topInset)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(Text(verbatim: "\(name). \(data.accessibilitySummary)"))
        .accessibilityHint(Text("Abre tu perfil"))
    }

    private func credentialFigure(_ value: String, _ label: String) -> some View {
        VStack(alignment: .leading, spacing: CenitSpacing.line) {
            Text(verbatim: value).cenitFont(.dataNumber).lineLimit(1).minimumScaleFactor(CenitShrink.tight)
            Text(verbatim: label).cenitText(.meta).lineLimit(2)
        }
    }

    /// Las semanas de la credencial, su alto, el aire de la marca y la luz de la esquina.
    static let credentialWeeks = 12
    static let weekHeight: CGFloat = 20
    static let markTracking: CGFloat = 3
    static let glow: Double = 0.22
    static let glowRadius: CGFloat = 260

    // MARK: Filas

    private var training: some View {
        RowGroup(Text("Tu entrenamiento"), raised: true, icon: "dumbbell") {
            DisclosureRow(Text("Metas de la semana"), value: Text(TuData.goalsValue(goalsList.first))) { path.append(.goals) }
            DisclosureRow(Text("Días por semana"),
                          value: Text(TuData.daysValue(onboardingStates.first))
                              .accessibilityLabel(Text(TuData.spokenDays(onboardingStates.first)))) { sheet = .days }
            DisclosureRow(Text("Gimnasios y discos"), value: Text(TuData.gymsValue(gyms))) { path.append(.gyms) }
            DisclosureRow(Text("Programa"), value: Text(TuData.programValue(activePrograms.first))) {
                path.append(activePrograms.first == nil ? .explore : .program(nil))
            }
            DisclosureRow(Text("Objetivo"), value: Text(TuData.focusValue(profile?.focus))) { sheet = .focus }
        }
    }

    private var cenit: some View {
        RowGroup(Text(verbatim: "Curlift"), raised: true, icon: "gearshape") {
            DisclosureRow(Text("Tu asistente"), value: AssistantModel.pendingValue(proposedChanges.count).map { Text($0) }) {
                path.append(.assistant(connect: false))
            }
            DisclosureRow(Text("Ayuda y comentarios")) {
                guard let url = SupportMail.url else { path.append(.guide); return }
                // Sin una app de correo no se abre nada: la guía trae las respuestas y, al final, la dirección.
                openURL(url) { accepted in if !accepted { path.append(.guide) } }
            }
        }
    }

    /// `-cenitScreen metas | gimnasio | ajustes`: abre esa pantalla sobre Tú.
    private func openDemo() {
        guard path.isEmpty else { return }
        switch DemoScreen.fromLaunchArguments() {
        case .tuMetas: path = [.goals]
        case .tuGimnasio: path = [.gyms]
        case .tuAjustes: path = [.settings]
        case .guia: path = [.guide]
        case .guiaTema: path = [.guide, .guideTopic(LaunchFlags.string("cenitTema") ?? "empezar")]
        case .novedadesLugar: path = [.news]
        case .tuDias: sheet = .days
        case .asistente, .asistenteRevisar: path = [.assistant(connect: false)]
        case .claudeAjustes: path = [.settings]
        case .asistenteConectar: path = [.assistant(connect: true)]
        case .chatVacio, .chatConversacion: path = [.assistant(connect: false), .chat]
        default: break
        }
    }
}

/// "Ayuda y comentarios" abre un correo nuevo a soporte con el asunto y la versión. La dirección va en el Info.plist
/// (`CenitSupportEmail`); sin ella, o sin una app de correo, Tú abre «Cómo usar Curlift» en lugar de un correo sin destinatario.
enum SupportMail {
    static var address: String {
        (Bundle.main.object(forInfoDictionaryKey: "CenitSupportEmail") as? String ?? "").trimmingCharacters(in: .whitespaces)
    }

    /// El correo a soporte. Nil sin dirección configurada.
    static var url: URL? { url(address: address) }

    static func url(address: String) -> URL? {
        guard address.contains("@") else { return nil }
        let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? ""
        var components = URLComponents()
        components.scheme = "mailto"
        components.path = address
        components.queryItems = [URLQueryItem(name: "subject", value: String(localized: "Curlift \(version): ayuda y comentarios"))]
        return components.url
    }
}

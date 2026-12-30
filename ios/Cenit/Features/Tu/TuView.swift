import SwiftUI
import SwiftData
import CenitCore
import CenitDesign
import CenitImport

/// A dónde lleva cada fila de Tú (tablero `TuMapa`).
enum TuRoute: Hashable {
    case goals, gyms, hiddenExercises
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

/// Las hojas de Tú: el perfil, el objetivo y los días.
enum TuSheet: String, Identifiable {
    case profile, focus, days
    var id: String { rawValue }
}

/// La foto de Inicio abre directamente Ajustes.
struct TuView: View {
    @Environment(AppModel.self) private var app
    @Environment(\.modelContext) private var context
    @Environment(\.openURL) private var openURL
    @Query(filter: #Predicate<Workout> { $0.endedAt != nil }, sort: \Workout.startedAt) private var workouts: [Workout]
    @Query private var goalsList: [WeeklyGoals]
    @Query(sort: \Gym.createdAt) private var gyms: [Gym]
    @Query private var profiles: [UserProfile]
    @Query(filter: #Predicate<EnrolledProgram> { $0.endedAt == nil }, sort: \EnrolledProgram.startedAt, order: .reverse)
    private var activePrograms: [EnrolledProgram]
    @Query private var onboardingStates: [OnboardingState]
    @Query(filter: #Predicate<AgentChangeRecord> { $0.statusRaw == "proposed" }) private var proposedChanges: [AgentChangeRecord]

    @Environment(\.dismiss) private var dismiss
    @State private var path: [TuRoute] = []
    @State private var sheet: TuSheet?
    @State private var showsSupport = false
    @State private var importing = false
    /// Ancho de lectura en tamaño regular: el de toda raíz de pestaña.
    static var regularWidth: CGFloat { CenitTabScreen<EmptyView, EmptyView>.readableWidth }

    private var pendingCount: Int {
        let text = AssistantChangeText(context: context, now: app.now)
        return proposedChanges.compactMap(\.change).count { text.canReview($0) }
    }

    private var profile: UserProfile? { profiles.first }

    var body: some View {
        NavigationStack(path: $path) {
            let account = SettingsAccount(profile: profile, goals: goalsList.first, days: onboardingStates.first,
                                          gyms: gyms, program: activePrograms.first, pending: pendingCount,
                                          push: { path.append($0) }, present: { sheet = $0 }, support: contact)
            SettingsView(onBack: { dismiss() }, account: account)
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
            case .profile: ProfileSheet(stats: data, weeks: WeekStreak.counts(workouts: workouts.map(\.startedAt), weeks: 12, today: app.now, calendar: WeekPlan.calendar))
            case .focus: FocusSheet()
            case .days: DaysPerWeekSheet(now: app.now)
            }
        }
        .alert("No se pudo abrir el correo", isPresented: $showsSupport) {
            Button("Copiar") { UIPasteboard.general.string = SupportMail.address }
            Button("Abrir la guía") { path.append(.guide) }
            Button("Ahora no", role: .cancel) {}
        } message: {
            Text(verbatim: SupportMail.address)
        }
        .fullScreenCover(isPresented: $importing) {
            ImportFlowView(model: ImportModel(library: { [context] in LibraryExercise.all(in: context) }),
                           programSink: EnrollingProgramSink(now: app.now))
        }
        .onAppear {
            if !app.tuRoutes.isEmpty {
                path = app.tuRoutes
                app.tuRoutes = []
            }
            openDemo()
        }
    }

    private var data: TuData { TuData(now: app.now, workouts: workouts, goal: goalsList.first?.workouts, pauses: goalsList.first?.pauses ?? []) }

    @ViewBuilder
    private func destination(_ route: TuRoute) -> some View {
        switch route {
        case .goals: GoalsView(onBack: back)
        case .gyms: GymView(onBack: back)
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

    private func contact() {
        guard let url = SupportMail.url else { path.append(.guide); return }
        let open = LaunchFlags.bool("cenitSinCorreo") ? OpenURLAction { _ in .discarded } : openURL
        open(url) { accepted in
            if !accepted { showsSupport = true }
        }
    }

    /// `-cenitScreen metas | gimnasio | ajustes`: abre esa pantalla sobre Tú.
    private func openDemo() {
        guard path.isEmpty else { return }
        switch DemoScreen.fromLaunchArguments() {
        case .tuMetas: path = [.goals]
        case .tuGimnasio: path = [.gyms]
        case .guia: path = [.guide]
        case .guiaTema: path = [.guide, .guideTopic(LaunchFlags.string("cenitTema") ?? "empezar")]
        case .novedadesLugar: path = [.news]
        case .tuDias: sheet = .days
        case .asistente, .asistenteRevisar: path = [.assistant(connect: false)]
        case .asistenteConectar: path = [.assistant(connect: true)]
        case .chatVacio, .chatConversacion: path = [.assistant(connect: false), .chat]
        default: break
        }
    }
}

/// "Ayuda y comentarios" abre un correo nuevo a soporte con el asunto y la versión. La dirección va en el Info.plist
/// (`CenitSupportEmail`); sin ella se abre la guía. Si falla el correo, se ofrece copiar la dirección o abrir la guía.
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

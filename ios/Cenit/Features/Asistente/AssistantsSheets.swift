import SwiftUI
import CenitCore
import CenitDesign
import CenitConnect

// Claude y ChatGPT: la hoja de conectar, la de Ajustes y el «Hoy / Quedaría» de Por revisar. Nada de esto se ve mientras
// `AssistantServices.address` sea nil.

/// La solicitud que trae «cenit://conectar».
struct AssistantRequestID: Identifiable, Hashable { let id: String }

/// Los textos de Claude y ChatGPT.
@MainActor
enum AssistantText {
    /// El valor de la fila de Ajustes: «Claude», «Claude y ChatGPT» o «Sin conectar».
    static func connected(_ link: AssistantLink) -> String {
        if link.canStillRead { return String(localized: "Falta desconectar", comment: "Claude y ChatGPT: se pidió desconectar y el servicio aún no lo sabe") }
        let names = AssistantClient.allCases.filter { link.connection($0).map { !$0.isPending } == true }.map(\.name)
        if link.isChecking { return checking }
        guard !names.isEmpty else { return String(localized: "Sin conectar", comment: "Tu asistente: modelo externo") }
        return names.formatted(.list(type: .and).locale(AppLanguage.locale))
    }

    /// «hoy, 18:40», «ayer, 9:05», «15 oct, 20:10».
    static func moment(_ date: Date, now: Date, calendar: Calendar = .autoupdatingCurrent) -> String {
        let time = date.formatted(Date.FormatStyle(date: .omitted, time: .shortened).locale(AppLanguage.locale))
        let day: String
        if calendar.isDate(date, inSameDayAs: now) {
            day = String(localized: "hoy")
        } else if let yesterday = calendar.date(byAdding: .day, value: -1, to: now), calendar.isDate(date, inSameDayAs: yesterday) {
            day = String(localized: "ayer", comment: "Tu asistente: cuándo")
        } else {
            day = date.formatted(Date.FormatStyle().day().month(.abbreviated).locale(AppLanguage.locale)).replacingOccurrences(of: ".", with: "")
        }
        return "\(day), \(time)"
    }

    static func title(_ permission: AssistantPermission) -> Text {
        switch permission {
        case .routines: Text("Rutinas y planes")
        case .history: Text("Historial y récords")
        case .propose: Text("Proponer cambios")
        }
    }

    static func detail(_ permission: AssistantPermission) -> Text {
        switch permission {
        case .routines: Text("Qué te toca y cuándo")
        case .history: Text("Fechas, ejercicios, pesos y reps")
        case .propose: Text("Cada uno espera tu sí en Curlift")
        }
    }

    /// Con qué planes se puede conectar hoy un servicio propio (ayuda de Claude y de OpenAI).
    static func plans(_ client: AssistantClient) -> Text {
        switch client {
        case .claude: Text("Con cualquier plan")
        case .chatgpt: Text("Desde chatgpt.com")
        }
    }

    /// Lo mismo, completo, al ir a conectarlo.
    static func requirement(_ client: AssistantClient) -> Text {
        switch client {
        case .claude: Text("Funciona con cualquier plan de Claude. El gratis permite un solo conector.")
        case .chatgpt: Text("Funciona con ChatGPT Pro. En otros planes, depende de si aparece «Añadir servidor MCP personalizado».")
        }
    }

    /// Dónde se pega la dirección.
    static func whereToPaste(_ client: AssistantClient) -> Text {
        switch client {
        case .claude: Text("En claude.ai, abre Conectores, agrega uno personalizado y pega esta dirección:")
        case .chatgpt: Text("En chatgpt.com, abre Complementos › Añadir › «Añadir servidor MCP personalizado». Pega esta dirección:")
        }
    }

    /// Se dijo que sí y falta saber si quedó.
    static var checking: String { String(localized: "Comprobando…", comment: "Claude y ChatGPT: falta saber si quedó conectado") }

    /// Se canceló a la mitad y falta que el servicio confirme que no quedó.
    static var withdrawing: Text { Text("Quizá alcanzó a conectarse. Curlift lo desconecta solo en cuanto pueda, con la app abierta y con internet.") }

    /// Se pidió borrar todo y el servicio no lo ha confirmado.
    static var erasing: Text { Text("Tu asistente aún puede leerla. Conéctate a internet y toca «Reintentar». Mientras, puedes quitar Curlift en Claude o ChatGPT.") }

    static func isOffline(_ error: any Error) -> Bool { error as? AssistantServiceError == .offline }

    /// Qué pasó y qué hacer.
    static func message(_ error: any Error) -> String {
        switch error as? AssistantServiceError {
        case .offline: String(localized: "Sin internet. Revisa tu conexión y vuelve a intentarlo.")
        case .expired: String(localized: "Esa solicitud ya no sirve. Vuelve a empezar desde Claude o ChatGPT.")
        case .full: String(localized: "Por ahora no hay lugar para conectar más iPhone. Inténtalo otro día.")
        case .clock: String(localized: "La hora de tu iPhone no es la correcta. Ponla en automático y vuelve a intentarlo.")
        case .keychain: String(localized: "Tu iPhone no dejó guardar la llave de la copia. Desbloquéalo y vuelve a intentarlo.")
        case .gone, .busy, .unreadable, nil: String(localized: "El servicio de Curlift no contestó. Vuelve a intentarlo en un rato.")
        }
    }
}

// MARK: - Hoy y quedaría

/// Las dos versiones de un cambio, lado a lado; con letra grande, una debajo de otra.
struct ProposalCompare: View {
    let compare: AssistantChangeRow.Compare
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: CenitSpacing.group))
            : AnyLayout(HStackLayout(alignment: .top, spacing: CenitSpacing.group))
        VStack(alignment: .leading, spacing: CenitSpacing.group) {
            CenitSeparator()
            if compare.today == compare.after {
                column(Text("Ya te toca lo mismo", comment: "Por revisar: lo que propone el asistente es igual a lo de hoy"), compare.after)
            } else {
                layout {
                    column(Text("Hoy"), compare.today).foregroundStyle(CenitColor.secondaryLabel)
                    column(Text("Quedaría", comment: "Por revisar: cómo queda la rutina con el cambio"), compare.after)
                }
            }
        }
    }

    private func column(_ title: Text, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: CenitSpacing.line) {
            title.cenitFont(.meta).foregroundStyle(CenitColor.secondaryLabel)
            Text(value).cenitFont(.bodyText, numeric: true)
        }
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Conectar

/// «Claude quiere conectarse»: el código que la persona compara, qué se le permite y Face ID.
struct ConnectAssistantSheet: View {
    enum Source: Hashable {
        /// El enlace de la página abierta en este iPhone.
        case link(String)
        /// Las 8 letras de la página abierta en otra pantalla.
        case key(String)
        /// Quedó conectado con la app cerrada a la mitad: solo se dice, y ahí mismo se puede quitar.
        case arrived(AssistantRequest)
    }

    let source: Source
    let link: AssistantLink

    @Environment(\.dismiss) private var dismiss
    @State private var flow: ConnectFlow

    init(source: Source, link: AssistantLink = AssistantServices.link) {
        self.source = source
        self.link = link
        _flow = State(initialValue: ConnectFlow(source: source, link: link))
    }

    private var phase: ConnectFlow.Phase { flow.phase }

    /// Mientras se pregunta, los botones van al final del texto y no fijos abajo: nadie acepta sin haber pasado por lo que sale
    /// de su iPhone. Si todo cabe se ve igual; si no (Duo cerrado, letra grande), se desliza y ningún botón tapa el aviso. Ya
    /// aceptado, bajan y se quedan fijos: «No conectar» está a la vista mientras conecta.
    private var isAsking: Bool {
        if case .asking = phase { true } else { false }
    }

    var body: some View {
        CenitSheetScreen(title, subtitle: subtitle, fit: .contentKeepingHeight, showsFooter: !isAsking || flow.isSending, trailing: { EmptyView() }) {
            switch phase {
            case .loading:
                ProgressView().frame(maxWidth: .infinity, minHeight: CenitButtonHeight.primary)
            case .stopping:
                ProgressView().frame(maxWidth: .infinity, minHeight: CenitButtonHeight.primary)
            case .asking(let request):
                asking(request)
            case .done, .waiting, .stopped, .failed:
                EmptyView()
            }
        } footer: {
            footer
        }
        // `-cenitScroll fondo` (capturas): lo que sale de tu iPhone y los botones, con letra grande.
        .defaultScrollAnchor(DemoClock.scrollTarget == "fondo" ? .bottom : nil)
        .task(id: source) { await flow.load() }
        // Cerrarla sin contestar es «Ahora no»: termina sin conexión.
        .onDisappear { flow.closed() }
        // Mientras conecta no se baja con el dedo: la respuesta podría llegar a media bajada. Para eso está «No conectar».
        .interactiveDismissDisabled(flow.isWorking)
    }

    private var title: Text {
        switch phase {
        case .loading: Text("Conectar un asistente")
        case .asking(let request): Text("\(request.client.name) quiere conectarse")
        case .done(let request, _): Text("\(request.client.name) quedó conectado")
        case .stopping(let request), .waiting(let request): link.isErasing ? Text("Falta borrar la copia") : Text("Falta desconectar \(request.client.name)")
        case .stopped(let request): Text("\(request.client.name) quedó desconectado")
        case .failed: Text("No se pudo conectar")
        }
    }

    private var subtitle: Text? {
        switch phase {
        case .loading: Text("Buscando la solicitud…")
        case .asking: nil
        case .done(let request, _): Text("Vuelve a la página donde empezaste para terminar en \(request.client.name).")
        case .stopping, .waiting: link.isErasing ? AssistantText.erasing : AssistantText.withdrawing
        case .stopped: nil
        case .failed(let message): Text(message)
        }
    }

    private func asking(_ request: AssistantRequest) -> some View {
        // El aviso de privacidad se lee antes de confirmar.
        VStack(alignment: .leading, spacing: CenitSpacing.group) {
            VStack(alignment: .leading, spacing: CenitSpacing.inline) {
                Text("La página debe mostrar este mismo código").cenitText(.supporting)
                Text(verbatim: request.code)
                    .cenitText(.stageNumber)
                    // «4, 8, 2, 7», no «cuatro mil ochocientos veintisiete».
                    .accessibilityLabel(Text(verbatim: request.code.map(String.init).joined(separator: ", ")))
                // El código también coincide si alguien manda su propio enlace: lo que protege es este aviso, por eso va en blanco.
                Text("¿Alguien te mandó el enlace o la clave? Toca «Ahora no». Sigue solo si tú lo empezaste.").cenitFont(.supporting)
            }
            .fixedSize(horizontal: false, vertical: true)
            SeparatedRows {
                ForEach(AssistantPermission.allCases, id: \.self) { permission in
                    MonoToggle(AssistantText.title(permission), subtitle: AssistantText.detail(permission), isOn: binding(permission))
                        .cenitListRow()
                        // Al insistir vale lo que ya se mandó.
                        .disabled(flow.isWorking || link.isInDoubt(request) || (permission == .propose && !flow.allowed.contains(.routines)))
                }
            }
            Text("Curlift guarda una copia cifrada en línea. \(request.client.company) recibe lo que consulte \(request.client.name), incluidos nombres de rutinas y ejercicios. Con el historial puede recibir la hora y la duración de Apple Salud. No recibe pulso, calorías, notas ni fotos.")
                .cenitText(.supporting)
                .fixedSize(horizontal: false, vertical: true)
            if let problem = flow.problem {
                Text(problem).cenitFont(.supporting).foregroundStyle(CenitColor.destructive)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.updatesFrequently)
                if link.isInDoubt(request) {
                    Text("Quizá \(request.client.name) alcanzó a conectarse. Con «Ahora no» queda sin conexión.").cenitFont(.supporting)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            if !flow.isSending { VStack(spacing: CenitSpacing.item) { askingButtons(request) }.padding(.top, CenitSpacing.group) }
        }
    }

    @ViewBuilder private func askingButtons(_ request: AssistantRequest) -> some View {
        // «Conectando…» es una palabra: encoge en vez de partirse.
        CapsuleButton(.primary, fullWidth: true, wraps: !flow.isSending) { Task { await flow.connect() } } label: {
            if flow.isSending {
                HStack(spacing: CenitSpacing.item) {
                    ProgressView()
                    Text("Conectando…", comment: "Claude y ChatGPT: el sí va en camino")
                }
                .accessibilityElement(children: .combine)
            } else {
                Text(flow.allowed.isEmpty ? "Elige un permiso" : "Conectar con \(request.client.name)")
            }
        }
        .disabled(flow.allowed.isEmpty || flow.isWorking)
        CapsuleButton(.secondary, fullWidth: true) { decline() } label: { Text(flow.isSending ? "No conectar" : "Ahora no") }
            .disabled(flow.isWorking && !flow.isSending)
    }

    @ViewBuilder private var footer: some View {
        switch phase {
        case .loading:
            CapsuleButton(.secondary, fullWidth: true) { dismiss.closingKeyboard() } label: { Text("Ahora no") }
        case .asking(let request):
            VStack(spacing: CenitSpacing.item) { askingButtons(request) }
        case .done(let request, let reviewed):
            VStack(spacing: CenitSpacing.item) {
                CapsuleButton(.primary, fullWidth: true) { if flow.canClose { dismiss.closingKeyboard() } } label: { Text("Entendido") }
                if reviewed {
                    CapsuleButton(.destructive, fullWidth: true, wraps: true) { decline() } label: { Text("Desconectar \(request.client.name)") }
                }
            }
        case .waiting:
            VStack(spacing: CenitSpacing.item) {
                CapsuleButton(.primary, fullWidth: true) { decline() } label: { Text("Reintentar") }
                CapsuleButton(.secondary, fullWidth: true) { dismiss.closingKeyboard() } label: { Text("Entendido") }
            }
        case .stopping, .stopped, .failed:
            CapsuleButton(.primary, fullWidth: true) { dismiss.closingKeyboard() } label: { Text("Entendido") }
        }
    }

    private func decline() {
        Task { if await flow.decline() { dismiss.closingKeyboard() } }
    }

    /// Proponer enseña lo que hay hoy en la rutina: sin rutinas no va.
    private func binding(_ permission: AssistantPermission) -> Binding<Bool> {
        Binding { flow.allowed.contains(permission) } set: { on in
            if on { flow.allowed.insert(permission) } else { flow.allowed.remove(permission) }
            if !flow.allowed.contains(.routines) { flow.allowed.remove(.propose) }
        }
    }
}

/// Lo que decide la hoja de conectar, aparte de cómo se ve. **Un «no» manda siempre**: se guarda en el momento en que la
/// persona lo dice, y ninguna respuesta que llegue después lo cambia.
@MainActor
@Observable
final class ConnectFlow {
    enum Phase: Equatable {
        case loading
        case asking(AssistantRequest)
        /// `reviewed`: la respuesta se perdió y se supo al preguntar; aquí mismo se puede quitar.
        case done(AssistantRequest, reviewed: Bool)
        /// Se dijo que no con el sí ya aceptado: se está cortando.
        case stopping(AssistantRequest)
        /// No se pudo confirmar el corte: Curlift insiste solo.
        case waiting(AssistantRequest)
        case stopped(AssistantRequest)
        case failed(String)
    }

    private(set) var phase = Phase.loading
    var allowed = Set(AssistantPermission.allCases)
    /// Desde que se toca «Conectar», con Face ID incluido.
    private(set) var isWorking = false
    /// Ya pasó Face ID: el sí va en camino, o espera a que termine un borrado de antes.
    private(set) var isSending = false
    private(set) var problem: String?
    /// «Entendido» sale donde estaba «No conectar»: recién conectado, un toque que iba para el «no» no puede cerrar la hoja.
    var canClose: Bool { !isWorking }
    static let settling = Duration.milliseconds(500)
    /// La persona dijo que no, o la hoja ya se fue.
    @ObservationIgnored private var isOver = false
    @ObservationIgnored private let source: ConnectAssistantSheet.Source
    @ObservationIgnored private let link: AssistantLink

    init(source: ConnectAssistantSheet.Source, link: AssistantLink) {
        self.source = source
        self.link = link
    }

    func load() async {
        guard phase == .loading else { return }
        do {
            let request: AssistantRequest
            switch source {
            case .arrived(let known):
                phase = .done(known, reviewed: true)
                return
            case .link(let id): request = try await link.request(id: id)
            case .key(let key): request = try await link.request(key: key)
            }
            guard !Task.isCancelled, !isOver else { return try await link.reject(request) }
            phase = .asking(request)
        } catch {
            phase = .failed(AssistantText.message(error))
        }
    }

    func connect() async {
        guard case .asking(let request) = phase, !isWorking, !isOver else { return }
        isWorking = true
        defer { isWorking = false }
        problem = nil
        let owner = await AssistantServices.confirmsOwner(String(localized: "Conectar \(request.client.name) con tus entrenamientos", comment: "Face ID: para qué"))
        guard !isOver else { return }
        switch owner {
        case .no: return
        case .noPasscode:
            problem = String(localized: "Ponle un código a tu iPhone en Configuración para conectar un asistente.")
            return
        case .yes: break
        }
        isSending = true
        defer { isSending = false }
        do {
            let reviewed = try await link.approve(request, permissions: allowed, english: AppLanguage.isEnglish)
            guard !isOver else { return }
            phase = .done(request, reviewed: reviewed)
            // Medio segundo más sin poder cerrar, ni con el botón ni con el dedo.
            try? await Task.sleep(for: Self.settling)
        } catch {
            guard !isOver, !(error is CancellationError) else { return }
            if error as? AssistantServiceError == .expired, !link.isInDoubt(request) {
                phase = .failed(AssistantText.message(error))
            } else {
                problem = AssistantText.message(error)
            }
        }
    }

    /// «Ahora no», «No conectar», «Desconectar» y «Reintentar» el corte. Devuelve si la hoja ya se puede cerrar: sin nada
    /// mandado, al momento; si no, se queda hasta decir en qué terminó.
    func decline() async -> Bool {
        let request: AssistantRequest, sent: Bool
        switch phase {
        case .asking(let asked): (request, sent) = (asked, isSending || link.isInDoubt(asked))
        case .done(let known, _), .waiting(let known): (request, sent) = (known, true)
        case .loading, .stopping, .stopped, .failed: return true
        }
        isOver = true
        link.decline(request)
        // La hoja se cierra y `closed` le avisa a la página.
        guard sent else { return true }
        phase = .stopping(request)
        do {
            try await link.reject(request)
            phase = .stopped(request)
            return true
        } catch {
            phase = .waiting(request)
            return false
        }
    }

    /// La hoja se fue. Sin haber dicho que quedó conectado, eso es un no.
    func closed() {
        isOver = true
        guard case .asking(let request) = phase else { return }
        link.decline(request)
        Task { try? await link.reject(request) }
    }
}

// MARK: - Claude y ChatGPT (Ajustes)

/// Quién está conectado, qué tan al día está la copia y cómo quitarlo todo.
struct AssistantsSheet: View {
    var link: AssistantLink = AssistantServices.link

    @Environment(AppModel.self) private var app
    @State private var opened: AssistantClient?
    @State private var confirms = false
    @State private var working = false
    @State private var problem: String?

    /// En el Duo cerrado, «Desconectar» con la letra más grande se partía en «Desconec-tar».
    static let longestWord = DynamicTypeSize.accessibility3

    private var hasConnections: Bool { !link.connections.isEmpty }
    /// Mientras falta borrar la copia solo hay una cosa que hacer: insistir.
    private var isErasing: Bool { link.isErasing }

    var body: some View {
        SettingsDetailSheet(isErasing ? Text("Falta borrar la copia") : Text("Claude y ChatGPT"), showsFooter: hasConnections || isErasing) {
            SettingsDetailCard {
                subtitle.cenitText(.supporting).fixedSize(horizontal: false, vertical: true)
                if !isErasing {
                    SeparatedRows {
                        ForEach(AssistantClient.allCases) { client in
                            DisclosureRow(Text(verbatim: client.name), subtitle: link.connection(client) == nil ? AssistantText.plans(client) : used(client),
                                          value: status(client)) { opened = client }
                        }
                    }
                }
                if hasConnections, !isErasing {
                    Text("Lo que ya leyó tu asistente se queda en esa conversación. Bórralo ahí.").cenitText(.supporting)
                        .fixedSize(horizontal: false, vertical: true)
                }
                if let problem {
                    Text(problem).cenitFont(.supporting).foregroundStyle(CenitColor.destructive).fixedSize(horizontal: false, vertical: true)
                }
                if link.hasOrphan {
                    VStack(alignment: .leading, spacing: CenitSpacing.item) {
                        Text("Falta quitar una conexión anterior").cenitFont(.bodyText)
                        Text("Aún puede leer tu copia y Curlift no puede cortarla. Quita Curlift en Claude o ChatGPT. Si no, la copia se borra en 90 días.").cenitText(.supporting)
                        Button("Ya la quité") { link.forgetOrphan() }
                            .buttonStyle(.cenitCapsule(.secondary, size: .filter))
                    }
                    .fixedSize(horizontal: false, vertical: true)
                }
            }
        } footer: {
            SettingsDetailCard {
                if isErasing {
                    CapsuleButton(.primary, fullWidth: true) { Task { await disconnectAll(again: true) } } label: { if working { ProgressView() } else { Text("Reintentar") } }
                        .accessibilityLabel(Text("Reintentar"))
                        .disabled(working)
                } else {
                    CapsuleButton(.destructive, fullWidth: true, wraps: true) { confirms = true } label: { Text("Desconectar todo") }
                        .dynamicTypeSize(...Self.longestWord)
                        .disabled(working)
                }
            }
        }
        .sheet(item: $opened) { client in
            AssistantDetailSheet(client: client, link: link).environment(app)
        }
        .cenitConfirm(isPresented: $confirms, title: Text("¿Desconectar todo?"),
                      message: Text("Claude y ChatGPT dejan de ver tus entrenamientos y se borra la copia. En Curlift no se borra nada."),
                      confirm: Text("Desconectar todo"), cancel: Text("Mantener la conexión")) { Task { await disconnectAll() } }
        .task { await link.sync() }
        #if DEBUG
        // `-cenitClaude detalle | quitando | conectar` (capturas): la hoja de un asistente abierta.
        .task {
            guard let state = LaunchFlags.string("cenitClaude"), ["detalle", "quitando", "conectar"].contains(state) else { return }
            try? await Task.sleep(for: .milliseconds(700))
            opened = state == "conectar" ? .chatgpt : .claude
        }
        #endif
    }

    private var subtitle: Text {
        if link.isErasing { return AssistantText.erasing }
        guard hasConnections else { return Text("Pregunta por tu plan o historial. Tú apruebas cada cambio en Curlift.") }
        guard let copied = link.copiedAt else { return Text("Aún no hay una copia confirmada.") }
        return Text("Última copia: \(AssistantText.moment(copied, now: app.now))")
    }

    private func status(_ client: AssistantClient) -> Text {
        if link.isWithdrawing(client) { return Text("Por desconectar", comment: "Claude y ChatGPT: se pidió desconectar y el servicio aún no lo sabe") }
        if link.isChecking(client) { return Text(AssistantText.checking) }
        guard let connection = link.connection(client) else { return Text("Sin conectar", comment: "Tu asistente: modelo externo") }
        if link.isLeaving(connection) { return Text("Por desconectar", comment: "Claude y ChatGPT: se pidió desconectar y el servicio aún no lo sabe") }
        return connection.isPending ? Text("Falta terminar", comment: "Claude y ChatGPT: falta terminar en la página") : Text("Conectado")
    }

    private func used(_ client: AssistantClient) -> Text? {
        guard let used = link.connection(client)?.lastUsed else { return nil }
        let formatter = RelativeDateTimeFormatter()
        formatter.locale = AppLanguage.locale
        formatter.unitsStyle = .abbreviated
        guard app.now.timeIntervalSince(used) >= 60 else { return Text("Preguntó hace un momento") }
        return Text("Preguntó \(formatter.localizedString(for: used, relativeTo: app.now))")
    }

    private func disconnectAll(again: Bool = false) async {
        working = true
        defer { working = false }
        do {
            try await link.disconnectAll()
            problem = nil
        } catch {
            // Sin internet, el subtítulo ya dice qué pasa mientras. Si fue otra cosa (la hora del iPhone) o insistió, se dice.
            problem = !again && link.isErasing && AssistantText.isOffline(error) ? nil : AssistantText.message(error)
        }
    }
}

/// Un asistente: conectado, sus permisos y desconectarlo; sin conectar, cómo se conecta.
struct AssistantDetailSheet: View {
    let client: AssistantClient
    var link: AssistantLink = AssistantServices.link

    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var key = ""
    @State private var typed: String?
    @State private var copied = false
    /// Conectarlo otra vez (para darle un permiso que se le quitó): la dirección y el lugar para la clave.
    @State private var again = false
    @State private var removing: AssistantPermission?
    @State private var failed = false
    @State private var confirms = false
    @State private var working = false
    @State private var problem: String?

    /// Desde que se confirmó desconectar hasta que se cierra: nunca se ve la hoja de conectar en medio.
    @State private var isCutting = false

    enum Stage: Equatable {
        case checking, erasing, withdrawing
        case leaving(AssistantConnection), connected(AssistantConnection)
        case gone, instructions
    }

    /// Qué dice la hoja. Lo que falta cortar va primero: mientras el servicio no confirme, no está desconectado.
    static func stage(_ client: AssistantClient, link: AssistantLink, again: Bool = false, isCutting: Bool = false) -> Stage {
        if link.isErasing { return .erasing }
        if link.isWithdrawing(client) { return .withdrawing }
        if link.isChecking(client) { return .checking }
        if let connection = link.connection(client) {
            if link.isLeaving(connection) { return .leaving(connection) }
            if !again { return .connected(connection) }
        }
        return isCutting ? .gone : .instructions
    }

    var body: some View {
        if let typed {
            ConnectAssistantSheet(source: .key(typed), link: link)
        } else {
            switch Self.stage(client, link: link, again: again, isCutting: isCutting) {
            case .checking: checking
            case .erasing: leaving(AssistantText.erasing, title: Text("Falta borrar la copia")) { try await link.disconnectAll() }
            case .withdrawing: leaving(AssistantText.withdrawing) { try await link.finishWithdrawing() }
            case .leaving(let connection):
                leaving(Text("Aún puede leer tu copia. Conéctate a internet y toca «Reintentar», o quita Curlift en \(client.name).")) { try await link.disconnect(connection) }
            case .connected(let connection): connected(connection)
            case .gone: CenitSheetScreen(Text("\(client.name) quedó desconectado"), showsFooter: false, trailing: { EmptyView() }) { EmptyView() } footer: { EmptyView() }
            case .instructions: instructions
            }
        }
    }

    // MARK: Conectado

    private func connected(_ connection: AssistantConnection) -> some View {
        CenitSheetScreen(Text(verbatim: client.name),
                         subtitle: detail(connection)) {
            SeparatedRows {
                ForEach(connection.permissions, id: \.self) { permission in row(permission) }
            }
            if connection.permissions.count < AssistantPermission.allCases.count {
                DisclosureRow(Text("Conectarlo otra vez"), subtitle: Text("Para darle un permiso que le falta")) { again = true }
            }
            if let problem {
                Text(problem).cenitFont(.supporting).foregroundStyle(CenitColor.destructive).fixedSize(horizontal: false, vertical: true)
            }
        } footer: {
            CapsuleButton(.destructive, fullWidth: true, wraps: true) { confirms = true } label: { Text("Desconectar \(client.name)") }
                .dynamicTypeSize(...AssistantsSheet.longestWord)
        }
        .disabled(working)
        .cenitConfirm(isPresented: $confirms, title: Text("¿Desconectar \(client.name)?"),
                      message: Text("Deja de ver tus entrenamientos y ya no puede proponer cambios. En Curlift no se borra nada."),
                      confirm: Text("Desconectar \(client.name)"), cancel: Text("Mantener la conexión")) {
            Task { await cut { try await link.disconnect(connection) } }
        }
        .cenitConfirm(isPresented: Binding { removing != nil } set: { if !$0 { removing = nil } },
                      title: Text("¿Quitar este permiso?"), message: removalText(connection),
                      confirm: Text("Quitar"), cancel: Text("Dejarlo")) { [removing] in
            guard let removing else { return }
            Task {
                if disconnects(removing, from: connection) {
                    await cut { try await link.remove(removing, from: connection) }
                } else {
                    await run { try await link.remove(removing, from: connection) }
                }
            }
        }
    }

    /// Se aceptó y la app se cerró antes de saber si quedó.
    private var checking: some View {
        CenitSheetScreen(Text("Comprobando si \(client.name) quedó conectado"),
                         subtitle: Text("Curlift lo revisa solo, con la app abierta y con internet. Mientras, no se sube nada.")) {
            if let problem {
                Text(problem).cenitFont(.supporting).foregroundStyle(CenitColor.destructive).fixedSize(horizontal: false, vertical: true)
            }
        } footer: {
            VStack(spacing: CenitSpacing.item) {
                CapsuleButton(.primary, fullWidth: true) { dismiss.closingKeyboard() } label: { Text("Entendido") }
                CapsuleButton(.destructive, fullWidth: true, wraps: true) {
                    Task { await cut { try await link.withdraw() } }
                } label: { Text("Desconectar \(client.name)") }
            }
        }
        .disabled(working)
    }

    /// Se pidió desconectarlo y el servicio aún no lo sabe: sus permisos ya no se tocan, solo se insiste.
    private func leaving(_ subtitle: Text, title: Text? = nil, retry: @escaping () async throws -> Void) -> some View {
        CenitSheetScreen(title ?? Text("Falta desconectar \(client.name)"), subtitle: subtitle) {
            if let problem {
                Text(problem).cenitFont(.supporting).foregroundStyle(CenitColor.destructive).fixedSize(horizontal: false, vertical: true)
            }
        } footer: {
            CapsuleButton(.primary, fullWidth: true) {
                Task { await cut(again: true, retry) }
            } label: { if working { ProgressView() } else { Text("Reintentar") } }
            .accessibilityLabel(Text("Reintentar"))
        }
        .disabled(working)
    }

    private func detail(_ connection: AssistantConnection) -> Text {
        connection.isPending ? Text("Falta terminar en la página donde empezaste.") : Text("Lo que puede hacer")
    }

    private func disconnects(_ permission: AssistantPermission, from connection: AssistantConnection) -> Bool {
        connection.permissions.allSatisfy { $0 == permission || (permission == .routines && $0 == .propose) }
    }

    private func removalText(_ connection: AssistantConnection) -> Text {
        if let removing, disconnects(removing, from: connection) { return Text("Es lo último que puede hacer: \(client.name) queda desconectado.") }
        if removing == .routines, connection.permissions.contains(.propose) { return Text("Sin ver tus rutinas tampoco puede proponer cambios.") }
        return Text("\(client.name) deja de poder hacerlo ahora mismo.")
    }

    private func row(_ permission: AssistantPermission) -> some View {
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: CenitSpacing.item))
            : AnyLayout(HStackLayout(spacing: CenitSpacing.group))
        return layout {
            VStack(alignment: .leading, spacing: CenitSpacing.line) {
                AssistantText.title(permission).cenitFont(.bodyText)
                AssistantText.detail(permission).cenitText(.meta)
            }
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .combine)
            Button("Quitar") { removing = permission }
                .buttonStyle(.cenitCapsule(.secondary, size: .filter))
                .accessibilityLabel(Text("Quitar: \(AssistantText.title(permission))"))
        }
        .cenitListRow()
    }

    /// Corta y cierra la hoja solo si de verdad quedó cortado.
    private func cut(again: Bool = false, _ action: () async throws -> Void) async {
        isCutting = true
        await run(again: again, action)
        guard !failed else { return isCutting = false }
        dismiss.closingKeyboard()
    }

    private func run(again: Bool = false, _ action: () async throws -> Void) async {
        working = true
        defer { working = false }
        do {
            try await action()
            problem = nil
            failed = false
        } catch {
            failed = true
            // Si este quedó por desconectar y solo falta internet, ya lo dicen el subtítulo y su renglón. Lo demás se dice.
            let leaving = link.connection(client).map(link.isLeaving) == true
            let waits = !again && (link.isErasing || link.isWithdrawing(client) || leaving)
            problem = waits && AssistantText.isOffline(error) ? nil : AssistantText.message(error)
        }
    }

    // MARK: Sin conectar

    private var instructions: some View {
        // Con letra grande el botón apagado tapaba el campo de la clave: sale al escribirla.
        CenitSheetScreen(Text("Conectar \(client.name)"), subtitle: AssistantText.requirement(client), fit: .large, showsFooter: !typeSize.isAccessibilitySize || !key.isEmpty,
                         trailing: { EmptyView() }) {
            VStack(alignment: .leading, spacing: CenitSpacing.item) {
                AssistantText.whereToPaste(client).cenitFont(.bodyText)
                    .fixedSize(horizontal: false, vertical: true)
                field {
                    Text(verbatim: link.address ?? "").cenitFont(.bodyText)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .textSelection(.enabled)
                    Button(copied ? "Copiada" : "Copiar") {
                        UIPasteboard.general.string = link.address
                        copied = true
                    }
                    .buttonStyle(.cenitCapsule(.outline, size: .filter))
                }
            }
            VStack(alignment: .leading, spacing: CenitSpacing.item) {
                if client == .chatgpt {
                    Text("Revisa el riesgo y marca la casilla. Toca «Crear como complemento» y luego «Continuar a Curlift».")
                        .cenitFont(.bodyText).fixedSize(horizontal: false, vertical: true)
                }
                Text("Se abre una página. En este iPhone, toca «Abrir Curlift». En otra pantalla, escanea su código QR o escribe aquí la clave:").cenitFont(.bodyText)
                    .fixedSize(horizontal: false, vertical: true)
                field {
                    TextField(String(localized: "ABCD EFGH", comment: "Claude y ChatGPT: ejemplo de la clave de la página"), text: $key)
                        .cenitFont(.bodyText)
                        .textInputAutocapitalization(.characters)
                        .autocorrectionDisabled()
                        .keyboardType(.asciiCapable)
                        .submitLabel(.go)
                        .onSubmit(use)
                        .accessibilityLabel(Text("Clave de la página"))
                }
                if let problem { Text(problem).cenitFont(.meta).foregroundStyle(CenitColor.destructive).fixedSize(horizontal: false, vertical: true) }
            }
        } footer: {
            CapsuleButton(.primary, fullWidth: true, wraps: true) { use() } label: { Text("Usar esta clave") }
                .disabled(key.trimmingCharacters(in: .whitespaces).isEmpty)
        }
    }

    private func use() {
        guard let clean = AssistantLink.key(from: key) else {
            problem = String(localized: "Son 8 letras y números, como los ves en la página.")
            return
        }
        problem = nil
        typed = clean
    }

    private func field(@ViewBuilder _ content: () -> some View) -> some View {
        CenitAdaptiveRow(spacing: CenitSpacing.item) { content() }
            .padding(.leading, CenitSpacing.screenMargin)
            .padding(.trailing, CenitSpacing.item)
            .frame(minHeight: CenitButtonHeight.primary)
            .background(CenitColor.fill, in: RoundedRectangle(cornerRadius: CenitRadius.row, style: .continuous))
    }
}

// MARK: - Siempre presente

/// Lo que Claude y ChatGPT necesitan de la app abierta: la hoja de conectar y la copia al día al abrir Curlift y al
/// terminar de entrenar. Lo que quedó a medias no espera a esto (`AssistantServices.keepTrying`). Sin nadie conectado no se habla con ningún servicio.
struct AssistantPresence: ViewModifier {
    /// El recorrido inicial sigue encima: quien quiera conectarse espera a que entres.
    var isWaiting = false
    @Environment(AppModel.self) private var app
    @Environment(\.scenePhase) private var phase

    private var link: AssistantLink { AssistantServices.link }

    func body(content: Content) -> some View {
        content
            .sheet(item: Binding { isWaiting ? nil : app.assistantRequest ?? link.unannounced.map { AssistantRequestID(id: $0.id) } } set: { value in
                if app.assistantRequest == nil, value == nil { link.acknowledge() }
                app.assistantRequest = value
            }) { asked in
                ConnectAssistantSheet(source: link.unannounced.flatMap { $0.id == asked.id ? .arrived($0) : nil } ?? .link(asked.id))
            }
            .task(id: phase) {
                // Unos segundos después de abrir, para no estorbarle al Inicio. A media sesión, al terminar.
                guard phase == .active else { return }
                try? await Task.sleep(for: .seconds(4))
                guard !Task.isCancelled, app.session == nil else { return }
                await AssistantServices.link.sync()
            }
            .onChange(of: app.session == nil) { _, closed in
                if closed { Task { await AssistantServices.link.sync() } }
            }
    }
}

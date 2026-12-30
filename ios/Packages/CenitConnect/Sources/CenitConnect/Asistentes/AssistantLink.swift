import CenitCore
import Foundation
import Observation

/// Lo que la app le presta al enlace: de dónde sale la copia y qué hacer con lo que proponen.
@MainActor
public protocol AssistantLinkHost: AnyObject {
    /// Lo guardado, sin nada de Salud. Nil si ahora no se puede leer.
    func copySource(historyInPlan: Bool) async -> CopySource?
    /// Cambia cuando algo guardado cambió. Si sigue igual desde la última copia, no se vuelve a armar.
    var copyStamp: String { get }
    /// Las propuestas que esperan, ya abiertas. Devuelve las que ya tienen respuesta (o no encajan) para avisarle al
    /// servicio. **Nunca aplica nada**: eso solo lo hace la persona en «Por revisar».
    func review(_ proposals: [AssistantProposal]) -> [String: AssistantProposal.Outcome]
}

/// Lo que se recuerda del enlace. Aquí no hay llaves (van en el Llavero) ni datos de entrenamiento.
struct AssistantLinkState: Codable, Hashable {
    var connections: [AssistantConnection] = []
    var copiedAt: Date?
    /// La última firma: el servicio solo acepta momentos que avanzan.
    var lastMoment: Int64 = 0
    /// Falta decirle al servicio que borre todo (se pidió sin internet).
    var erasing = false
    /// Se dijo que sí y todavía no se sabe si quedó conectado. Mientras exista, no sube nada.
    var attempt: Attempt?
    /// Las que se quitaron sin internet: allá siguen vivas hasta que se pueda avisar.
    var leaving: Set<String> = []
    /// Había algo conectado y la llave ya no está (un iPhone nuevo restaurado): desde aquí ya no se puede cortar.
    var orphaned = false
    /// Lo que la persona permitió aquí, por conexión. Manda sobre lo que diga el servicio. Los dos son opcionales para poder
    /// leer lo guardado antes de que existieran.
    var granted: [String: [AssistantPermission]]?

    struct Attempt: Codable, Hashable {
        /// La solicitud de la página.
        var request: String
        var client: AssistantClient
        var permissions: [AssistantPermission]
        /// Las conexiones que ya había: cualquier otra de este asistente salió de este intento.
        var known: Set<String>
        /// La persona dijo que no: tiene que terminar sin conexión. Cerrar la app a la mitad no es decir que no.
        var cancelled = false
    }

    /// La última que quedó y de qué solicitud salió.
    var landed: Landed?

    struct Landed: Codable, Hashable {
        var request: String
        var client: AssistantClient
        var connection: String
        /// Se supo al abrir la app otra vez: falta decírselo a la persona.
        var untold: Bool
    }
}

/// Claude y ChatGPT conectados a Cénit: conectar, tener la copia al día, recibir lo que proponen y desconectar. Todo falla
/// en silencio menos lo que la persona pidió: sin internet, Cénit sigue igual.
@MainActor
@Observable
public final class AssistantLink {
    public static let secretsService = "com.cenit.app.asistentes"
    static let account = "llaves"
    static let storageKey = "cenitAsistentes.enlace"

    @ObservationIgnored private let client: AssistantServiceClient?
    @ObservationIgnored private let secrets: any SecretStore
    @ObservationIgnored private let defaults: UserDefaults
    @ObservationIgnored private let clock: @Sendable () -> Date
    @ObservationIgnored public weak var host: (any AssistantLinkHost)?
    @ObservationIgnored private var running: Task<Void, Never>?
    @ObservationIgnored private var again = false
    /// La última petición firmada: van de una en una, porque el servicio solo acepta momentos que avanzan.
    @ObservationIgnored private var tail: Task<Void, Never>?
    /// Sube al desconectar todo y al decir que sí: lo que venía a medias ya no se guarda.
    @ObservationIgnored private var epoch = 0
    /// Con qué se hizo la última copia (lo guardado, los permisos y cuántos trozos quedaron allá).
    @ObservationIgnored private var lastCopy: String?
    @ObservationIgnored private var isDemo = false
    @ObservationIgnored private var shown: AssistantRequest?
    /// El sí que va en camino, para poder soltarlo al cancelar.
    @ObservationIgnored private var approving: Task<String, any Error>?
    /// Cuántas veces se dijo que no a cada solicitud: un sí que todavía esperaba su turno ya no sale.
    @ObservationIgnored private var declines: [String: Int] = [:]
    /// La solicitud que tiene su hoja abierta en este momento: mientras, decide ella.
    @ObservationIgnored private var live: String?
    @ObservationIgnored private var lookedForStray = false

    private(set) var state: AssistantLinkState {
        didSet { if state != oldValue { save() } }
    }

    public var connections: [AssistantConnection] { state.connections }
    public var copiedAt: Date? { state.copiedAt }
    /// Se pidió borrar todo y falta internet para que el servicio se entere.
    public var isErasing: Bool { state.erasing }
    /// Falta avisarle al servicio que corte algo. **Mientras tanto el asistente todavía puede leer la copia.**
    public var isWaitingToCut: Bool { state.erasing || !state.leaving.isEmpty || state.attempt?.cancelled == true }
    /// Se dejó a medias y falta que el servicio confirme que no quedó conectado.
    public func isWithdrawing(_ client: AssistantClient) -> Bool { state.attempt?.cancelled == true && state.attempt?.client == client }
    /// Se dijo que sí y todavía no se sabe si quedó conectado: ni «conectado» ni «sin conectar».
    public var isChecking: Bool { state.attempt?.cancelled == false }
    public func isChecking(_ client: AssistantClient) -> Bool { isChecking && state.attempt?.client == client }
    /// Algo de la persona puede estar en el servicio, aunque aquí no se vea conectado.
    public var mayHaveCopy: Bool { canStillRead || isChecking || !state.connections.isEmpty }
    /// Quedó conectado y se supo hasta abrir la app otra vez: hay que decirlo.
    public var unannounced: AssistantRequest? {
        guard let landed = state.landed, landed.untold, state.erasing || state.connections.contains(where: { $0.id == landed.connection }) else { return nil }
        return AssistantRequest(id: landed.request, client: landed.client, publicKey: "", expires: .distantPast)
    }
    /// La persona ya lo vio.
    public func acknowledge() { state.landed?.untold = false }
    /// Ya se mandó el sí de esta solicitud y no se sabe si llegó.
    public func isInDoubt(_ request: AssistantRequest) -> Bool { state.attempt?.request == request.id }
    /// Se pidió desconectarlo y falta internet.
    public func isLeaving(_ connection: AssistantConnection) -> Bool { state.leaving.contains(connection.id) }
    /// Quedó una conexión de otro iPhone (o se dañó la llave) que Cénit ya no puede cortar.
    public var hasOrphan: Bool { state.orphaned }
    /// Hay algo afuera que la persona ya no quiere y que todavía puede leer: Ajustes lo pone hasta arriba.
    public var canStillRead: Bool { isWaitingToCut || hasOrphan }
    /// Hay servicio al cual conectarse (sin dirección, la función no se ve).
    public var isAvailable: Bool { client != nil }
    /// La dirección que se pega en Claude o en ChatGPT.
    public var address: String? { client.map { $0.base.appending(path: "mcp").absoluteString } }

    public init(base: URL?, secrets: any SecretStore, defaults: UserDefaults, session: URLSession? = nil,
                clock: @escaping @Sendable () -> Date = { Date() }) {
        client = base.flatMap { AssistantServiceClient(base: $0, session: session ?? AssistantServiceClient.makeSession()) }
        self.secrets = secrets
        self.defaults = defaults
        self.clock = clock
        var saved = defaults.data(forKey: Self.storageKey).flatMap { try? JSONDecoder().decode(AssistantLinkState.self, from: $0) } ?? .init()
        if saved.granted == nil {
            saved.granted = Dictionary(saved.connections.map { ($0.id, $0.permissions) }, uniquingKeysWith: { first, _ in first })
        }
        // De una vez: cambiar `state` después lo guardaría, y `sync` ya no notaría que la app se borró y se volvió a instalar.
        state = saved
    }

    /// Lo que de verdad puede: lo que dice el servicio y además permitió la persona en este iPhone. Si el servicio dijera de
    /// más, el historial no sale.
    private func allowed(_ connection: AssistantConnection) -> [AssistantPermission] {
        let granted = state.granted?[connection.id] ?? []
        return connection.permissions.filter(granted.contains)
    }

    public func connection(_ client: AssistantClient) -> AssistantConnection? {
        connections.last { $0.client == client && !$0.isPending } ?? connections.last { $0.client == client }
    }

    // MARK: Conectar

    /// «cenit://conectar?s=<id>»: el id de la solicitud, si el enlace es de los nuestros. El enlace nunca trae a dónde
    /// conectarse: la dirección del servicio es la de la app.
    nonisolated public static func requestID(in url: URL) -> String? {
        guard url.scheme == "cenit", url.host() == "conectar",
              let id = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems?.first(where: { $0.name == "s" })?.value,
              Data(base64URL: id)?.count == 16, id.count == 22 else { return nil }
        return id
    }

    /// Las 8 letras de la página, como la persona las escriba («abcd efgh», «ABCD-EFGH»). Nil si falta o sobra algo.
    nonisolated public static func key(from text: String) -> String? {
        let alphabet = "23456789ABCDEFGHJKMNPQRSTUVWXYZ"
        let key = text.uppercased().filter { !$0.isWhitespace && $0 != "-" }
        return key.count == 8 && key.allSatisfy { alphabet.contains($0) } ? key : nil
    }

    public func request(id: String) async throws -> AssistantRequest {
        if let shown { return shown }
        return try await reachable().request(id: id)
    }

    public func request(key: String) async throws -> AssistantRequest { try await reachable().request(key: key) }

    /// La persona dijo que no. Queda guardado en este instante, sin esperar a nadie: manda sobre cualquier respuesta que
    /// llegue después, y si Cénit se cierra ya, se corta al abrir. Después, `reject` lo termina allá.
    public func decline(_ request: AssistantRequest) {
        declines[request.id, default: 0] += 1
        if state.attempt?.request == request.id {
            cancelAttempt()
        } else if let landed = state.landed, landed.request == request.id, let connection = state.connections.first(where: { $0.id == landed.connection }) {
            markLeaving(connection)
        }
    }

    /// «Ahora no», bajar la hoja o cancelar a la mitad: termina sin conexión y sin copia. Si ya se había mandado el sí, se
    /// corta allá; lanza si no se pudo confirmar, y queda pendiente (`isWaitingToCut`) hasta que se pueda.
    public func reject(_ request: AssistantRequest) async throws {
        decline(request)
        if state.attempt?.request == request.id { return try await finishWithdrawing() }
        guard let landed = state.landed, landed.request == request.id else {
            try? await client?.reject(request.id)
            return
        }
        if state.erasing { return try await finishErasing() }
        if let connection = state.connections.first(where: { $0.id == landed.connection }) { try await disconnect(connection) }
    }

    /// Dejar sin conexión lo que todavía se está comprobando.
    public func withdraw() async throws {
        cancelAttempt()
        try await finishWithdrawing()
    }

    private func cancelAttempt() {
        guard state.attempt?.cancelled == false else { return }
        epoch += 1
        state.attempt?.cancelled = true
        approving?.cancel()
    }

    /// Insiste en dejar sin conexión el intento que se canceló.
    public func finishWithdrawing() async throws {
        if state.erasing { return try await finishErasing() }
        guard let attempt = state.attempt, attempt.cancelled else { return }
        try await withdraw(attempt)
        // Con otro asistente conectado, lo demás se pone al día; sin ninguno, aquí ya no queda nada.
        if state.connections.isEmpty, state.attempt == nil { forget() } else { Task { await sync() } }
    }

    /// Primero se cierra la solicitud, para que un sí que venga tarde ya no entre; luego se corta lo que alcanzó a quedar.
    private func withdraw(_ attempt: AssistantLinkState.Attempt) async throws {
        try await reachable().reject(attempt.request)
        guard state.attempt == attempt else { return }
        guard let keys = try storedKeys() else { return loseKeys() }
        for id in try await born(from: attempt, keys: keys) {
            guard state.attempt == attempt else { return }
            do { _ = try await signed(keys) { try await $0.disconnect(id, as: $1) } } catch AssistantServiceError.gone {}
        }
        if state.attempt == attempt { state.attempt = nil }
    }

    /// Las conexiones que salieron de ese intento, según el servicio.
    private func born(from attempt: AssistantLinkState.Attempt, keys: CopyKeys) async throws -> [String] {
        do {
            return try await signed(keys) { try await $0.state(as: $1) }.conexiones
                .filter { $0.cliente == attempt.client.rawValue && !attempt.known.contains($0.id) }.map(\.id)
        } catch AssistantServiceError.gone {
            return []
        }
    }

    /// La persona dijo que sí (con Face ID, que pide la pantalla). Las llaves nacen aquí si es el primer asistente. Si la
    /// respuesta se pierde, se pregunta allá; solo termina bien cuando se sabe que quedó conectado. Devuelve si hubo que
    /// revisarlo. Si lanza y `isInDoubt`, se puede volver a llamar (primero revisa) o `reject`.
    @discardableResult
    public func approve(_ request: AssistantRequest, permissions: Set<AssistantPermission>, english: Bool) async throws -> Bool {
        let before = declines[request.id]
        // Un borrado pendiente se llevaría también la conexión nueva: primero se termina. Igual lo que se dejó a medias.
        if state.erasing { try await finishErasing() }
        if let old = state.attempt {
            if old.request == request.id, !old.cancelled {
                if try await review(old) { return true }
            } else {
                // Uno de antes: si Cénit se cerró a la mitad y sí quedó, se queda; lo demás se corta.
                let stays = old.cancelled ? false : try await review(old, untold: true)
                if !stays { try await withdraw() }
            }
        }
        guard before == declines[request.id] else { throw CancellationError() }
        var permissions = permissions
        if !permissions.contains(.routines) { permissions.remove(.propose) }
        // Se apunta antes de crear la llave y de mandar el sí: si Cénit se cierra a medias, al abrir se corta lo que haya quedado.
        // Al insistir vale lo que ya se mandó la primera vez.
        let again = state.attempt != nil
        let attempt = state.attempt ?? .init(request: request.id, client: request.client,
                                             permissions: AssistantPermission.allCases.filter(permissions.contains), known: Set(state.connections.map(\.id)))
        let allowed = Set(attempt.permissions)
        epoch += 1
        live = request.id
        state.attempt = attempt
        func settle() { if !again, state.attempt == attempt { state.attempt = nil } }
        let keys: CopyKeys
        do {
            if let stored = try storedKeys() {
                keys = stored
            } else {
                keys = CopyKeys()
                try secrets.save(keys.secret, for: Self.account)
            }
        } catch {
            settle()
            throw AssistantServiceError.keychain
        }
        let sending = Task { try await signed(keys) { try await $0.approve(request, permissions: allowed, english: english, as: $1) } }
        approving = sending
        defer { if approving == sending { approving = nil } }
        do {
            let id = try await sending.value
            guard state.attempt == attempt else { throw CancellationError() }
            adopt(id, attempt)
            return false
        } catch let error as AssistantServiceError where [.offline, .busy, .unreadable, .expired].contains(error) {
            // Quizá sí llegó y solo se perdió la respuesta (o la red lo mandó dos veces y el segundo dice «caducada»): se pregunta. Si tampoco se puede, sigue en duda.
            guard state.attempt == attempt else { throw CancellationError() }
            let landed = try? await review(attempt)
            if landed == true { return true }
            guard state.attempt == attempt else { throw CancellationError() }
            // La solicitud venció y allá no hay nada: ya no puede quedar.
            if error == .expired, landed == false { state.attempt = nil }
            throw error
        } catch {
            settle()
            throw error
        }
    }

    /// ¿Quedó conectado ese intento? Si sí, desde aquí cuenta como conectado.
    private func review(_ attempt: AssistantLinkState.Attempt, untold: Bool = false) async throws -> Bool {
        guard let keys = try storedKeys() else { return false }
        let found = try await born(from: attempt, keys: keys)
        guard state.attempt == attempt else { throw CancellationError() }
        guard let id = found.last else { return false }
        adopt(id, attempt, untold: untold)
        return true
    }

    private func adopt(_ id: String, _ attempt: AssistantLinkState.Attempt, untold: Bool = false) {
        state.attempt = nil
        state.landed = .init(request: attempt.request, client: attempt.client, connection: id, untold: untold)
        state.granted = (state.granted ?? [:]).merging([id: attempt.permissions]) { _, new in new }
        if !state.connections.contains(where: { $0.id == id }) {
            state.connections.append(AssistantConnection(id: id, client: attempt.client, permissions: attempt.permissions, isPending: true, created: clock()))
        }
        Task { await sync() }
    }

    // MARK: Estar al día

    /// Lo que no puede esperar a que alguien entre a la app: cortar, borrar o comprobar algo que quedó a medias. Sin nada
    /// pendiente no habla con nadie. Quien lo llama no depende de qué pantalla se ve (`AssistantServices`).
    public func retryPending() async {
        guard !isDemo, client != nil else { return }
        if !lookedForStray {
            lookedForStray = true
            eraseStray()
        }
        guard isWaitingToCut || isChecking else { return }
        await sync()
    }

    /// El Llavero sobrevive a borrar la app: si quedó una llave sin su enlace, allá quedó una copia que nadie cuida.
    private func eraseStray() {
        if defaults.object(forKey: Self.storageKey) == nil, (try? storedKeys()) != nil { startErasing() }
    }

    /// Al abrir la app y al terminar de entrenar. Si ya va una, al acabar se hace otra más con lo nuevo.
    public func sync() async {
        guard !isDemo else { return }
        if let running {
            again = true
            return await running.value
        }
        eraseStray()
        guard client != nil, state.erasing || state.attempt != nil || !state.connections.isEmpty else { return }
        let task = Task {
            repeat {
                again = false
                try? await syncOnce()
            } while again
            running = nil
        }
        running = task
        await task.value
    }

    private func syncOnce() async throws {
        if state.erasing { return try await finishErasing() }
        guard let keys = try storedKeys() else { return loseKeys() }
        let started = epoch
        for id in state.leaving { try await cut(id, keys: keys) }
        if let attempt = state.attempt {
            // Nada sube hasta saber en qué quedó. Con la hoja abierta decide ella; si Cénit se cerró a la mitad, se revisa aquí:
            // si quedó, se dice al momento; si no, la solicitud se cierra para que no entre tarde.
            if !attempt.cancelled {
                guard live != attempt.request else { return }
                if try await review(attempt, untold: true) { return }
            }
            try await withdraw(attempt)
        }
        guard started == epoch, state.attempt == nil else { return }
        let found: AssistantServiceClient.State
        do {
            found = try await signed(keys) { try await $0.state(as: $1) }
        } catch AssistantServiceError.gone {
            // Se quitó todo desde allá (90 días sin abrir Cénit, por ejemplo): aquí tampoco queda nada.
            return forget(since: started)
        }
        guard started == epoch else { return }
        state.connections = found.conexiones.compactMap { row in
            AssistantClient(rawValue: row.cliente).map {
                AssistantConnection(id: row.id, client: $0, permissions: row.permisos.compactMap(AssistantPermission.init(rawValue:)),
                                    isPending: row.estado != "activa", created: AssistantServiceClient.date(row.creada),
                                    lastUsed: row.usada.map(AssistantServiceClient.date))
            }
        }
        // Una que este iPhone no recuerda haber permitido se ve (para poder quitarla), pero por ella no sale nada.
        let known = state.granted ?? [:]
        state.granted = Dictionary(state.connections.map { ($0.id, known[$0.id] ?? []) }, uniquingKeysWith: { first, _ in first })
        guard !state.connections.isEmpty else {
            startErasing()
            return try await finishErasing()
        }
        await review(found.propuestas, keys: keys)
        guard started == epoch else { return }
        try await copy(over: found.trozos, keys: keys)
    }

    /// Abre lo que proponen, se lo pasa a la app y le cuenta al servicio lo que ya se decidió. Si no hay internet para
    /// contarlo, la próxima vez vuelve a salir aquí y se cuenta entonces.
    private func review(_ rows: [AssistantServiceClient.State.Proposal], keys: CopyKeys) async {
        var outcomes: [String: AssistantProposal.Outcome] = [:]
        var proposals: [AssistantProposal] = []
        let now = clock()
        for row in rows {
            guard let connection = state.connections.first(where: { $0.id == row.conexion }),
                  AssistantServiceClient.date(row.caduca) > now else { continue }
            guard allowed(connection).contains(.propose), AssistantProposal.changeID(row.id) != nil,
                  let data = try? keys.open(row.datos, at: "propuesta|\(row.id)"), let change = AssistantProposal.change(from: data) else {
                outcomes[row.id] = .doesNotFit
                continue
            }
            proposals.append(.init(id: row.id, connection: row.conexion, client: connection.client, created: AssistantServiceClient.date(row.creada),
                                   expires: AssistantServiceClient.date(row.caduca), change: change))
        }
        outcomes.merge(host?.review(proposals) ?? [:]) { _, new in new }
        for (id, outcome) in outcomes { try? await signed(keys) { try await $0.resolve(id, outcome, as: $1) } }
    }

    /// Lo más que se manda en una vez (el servicio acepta 250 KB; menos cómputo por petición).
    private static let batch = 180_000

    private func copy(over versions: [String: String], keys: CopyKeys) async throws {
        let started = epoch
        let permissions = Set(state.connections.flatMap { allowed($0) })
        // Una sola copia para todos. Basta un lector sin historial para usar el plan guardado.
        let historyInPlan = state.connections.allSatisfy {
            let grants = allowed($0)
            return !grants.contains(.routines) || grants.contains(.history)
        }
        let stamp = ([host?.copyStamp ?? "", String(historyInPlan)] + permissions.map(\.rawValue).sorted()).joined(separator: "|")
        if lastCopy == "\(stamp)|\(versions.count)" { return }
        guard let source = await host?.copySource(historyInPlan: historyInPlan) else { return }
        // Armar y cerrar años de historial tarda: fuera del hilo de la pantalla.
        let (changed, gone, count) = try await Task.detached(priority: .utility) { () throws -> ([AssistantServiceClient.Piece], [String], Int) in
            var left = Set(versions.keys)
            var changed: [AssistantServiceClient.Piece] = []
            // El índice al final: no nombra un mes que todavía no sube.
            let pieces = CopyBuilder.pieces(source, permissions: permissions).sorted { ($0.key == "indice" ? 1 : 0, $0.key) < ($1.key == "indice" ? 1 : 0, $1.key) }
            for (name, content) in pieces {
                let id = keys.name(name), version = keys.version(of: content)
                left.remove(id)
                if versions[id] != version { changed.append(.init(id: id, version: version, datos: try keys.seal(content, at: "trozo|\(id)"))) }
            }
            return (changed, left.sorted(), pieces.count)
        }.value
        var removing = gone[...]
        while !removing.isEmpty {
            guard started == epoch else { return }
            let some = Array(removing.prefix(200))
            try await signed(keys) { try await $0.copy([], removing: some, upTo: nil, as: $1) }
            removing = removing.dropFirst(200)
        }
        var pending: [AssistantServiceClient.Piece] = []
        var size = 0
        for piece in changed {
            if size + piece.datos.utf8.count > Self.batch || pending.count == 150 {
                guard started == epoch else { return }
                let some = pending
                try await signed(keys) { try await $0.copy(some, removing: [], upTo: nil, as: $1) }
                pending = []
                size = 0
            }
            pending.append(piece)
            size += piece.datos.utf8.count
        }
        guard started == epoch else { return }
        let rest = pending, now = source.now
        try await signed(keys) { try await $0.copy(rest, removing: [], upTo: now, as: $1) }
        guard started == epoch else { return }
        state.copiedAt = now
        lastCopy = "\(stamp)|\(count)"
    }

    /// La persona contestó en «Por revisar».
    public func resolved(_ change: UUID, _ outcome: AssistantProposal.Outcome) {
        guard client != nil, let keys = try? storedKeys() else { return }
        let id = AssistantProposal.id(of: change)
        Task { try? await signed(keys) { try await $0.resolve(id, outcome, as: $1) } }
    }

    // MARK: Desconectar

    /// Quita un asistente. Si era el último, el servicio borra la copia y aquí se tiran las llaves. Lanza si no se pudo:
    /// no se dice «desconectado» sin que lo esté.
    public func disconnect(_ connection: AssistantConnection) async throws {
        guard state.connections.contains(where: { $0.id != connection.id }) else {
            startErasing()
            return try await finishErasing()
        }
        guard let keys = try storedKeys() else { return loseKeys() }
        markLeaving(connection)
        if state.erasing { return try await finishErasing() }
        try await cut(connection.id, keys: keys)
        // Quizá ya nadie puede leer el historial: que deje de estar allá.
        Task { await sync() }
    }

    /// Se apunta antes de avisar: si falla, se vuelve a pedir solo. Quitar el último, o los dos de uno en uno, es quitar todo.
    private func markLeaving(_ connection: AssistantConnection) {
        state.leaving.insert(connection.id)
        if !state.connections.contains(where: { !state.leaving.contains($0.id) }) { startErasing() }
    }

    private func cut(_ id: String, keys: CopyKeys) async throws {
        let started = epoch
        do {
            _ = try await signed(keys) { try await $0.disconnect(id, as: $1) }
        } catch AssistantServiceError.gone {
            return forget(since: started)
        }
        state.leaving.remove(id)
        state.connections.removeAll { $0.id == id }
    }

    /// Quita permisos sin desconectar. Nunca agrega: dar uno más pide la página, el código y Face ID otra vez.
    public func remove(_ permission: AssistantPermission, from connection: AssistantConnection) async throws {
        var left = connection.permissions.filter { $0 != permission }
        if permission == .routines { left.removeAll { $0 == .propose } }
        guard !left.isEmpty else { return try await disconnect(connection) }
        guard let keys = try storedKeys() else { return loseKeys() }
        let allowed = left
        try await signed(keys) { try await $0.allow(allowed, to: connection.id, as: $1) }
        if let index = state.connections.firstIndex(where: { $0.id == connection.id }) { state.connections[index].permissions = left }
        let still = (state.granted?[connection.id] ?? []).filter(left.contains)
        state.granted?[connection.id] = still
        // Lo que ya nadie puede leer deja de estar allá.
        Task { await sync() }
    }

    /// «Desconectar todo y borrar la copia» y «Borrar todos mis datos». La llave de este iPhone se tira ya. Sin internet, el
    /// aviso queda pendiente y se reintenta con Cénit abierto; **hasta que llega, el asistente todavía puede leer la copia**,
    /// porque él tiene su propia llave en su permiso. La pantalla lo dice.
    public func disconnectAll() async throws {
        guard state.erasing || state.attempt != nil || !state.connections.isEmpty else { return forget() }
        startErasing()
        try await finishErasing()
    }

    /// Lo mismo, solo apuntado: queda pendiente aunque Cénit se cierre en este instante.
    public func declineAll() {
        guard !isDemo, state.attempt != nil || !state.connections.isEmpty else { return }
        startErasing()
    }

    private func startErasing() {
        guard !state.erasing else { return }
        // Solo se queda la llave que firma: hace falta para pedir el borrado.
        if let keys = try? storedKeys() {
            try? secrets.save(CopyKeys(signing: keys.signing, material: CopyKeys().material).secret, for: Self.account)
        }
        epoch += 1
        state.erasing = true
        state.attempt?.cancelled = true
        approving?.cancel()
        state.connections = []
        state.leaving = []
        state.copiedAt = nil
        // Lo que proponía ya no espera respuesta.
        _ = host?.review([])
    }

    private func finishErasing() async throws {
        // Un sí a medias no puede entrar después del borrado.
        if let attempt = state.attempt { try await reachable().reject(attempt.request) }
        guard state.erasing else { return }
        guard let keys = try storedKeys() else { return loseKeys() }
        let started = epoch
        do {
            let left = try await signed(keys) { try await $0.disconnect(nil, as: $1) }
            guard left.copia_borrada else { throw AssistantServiceError.busy }
        } catch AssistantServiceError.gone {}
        forget(since: started)
    }

    /// Las llaves no pasan a otro iPhone. Si aquí decía que había algo conectado, sigue vivo allá y hay que decirlo.
    private func loseKeys() {
        let hadSomething = state.erasing || state.attempt != nil || !state.connections.isEmpty
        forget()
        if hadSomething { state.orphaned = true }
    }

    /// La persona ya quitó en Claude o ChatGPT la conexión que quedó de antes. Cénit no puede saberlo: solo ella quita el aviso.
    public func forgetOrphan() { state.orphaned = false }

    /// Lo que contestó el servicio a una petición de antes no puede tirar las llaves de una conexión que nació después.
    private func forget(since started: Int) {
        if started == epoch { forget() }
    }

    private func forget() {
        epoch += 1
        lastCopy = nil
        try? secrets.delete(Self.account)
        var clean = AssistantLinkState()
        clean.orphaned = state.orphaned
        state = clean
        _ = host?.review([])
    }

    // MARK: Lo guardado

    private func reachable() throws -> AssistantServiceClient {
        guard let client else { throw AssistantServiceError.busy }
        return client
    }

    private func storedKeys() throws -> CopyKeys? {
        do { return try secrets.read(Self.account).flatMap(CopyKeys.init(secret:)) } catch { throw AssistantServiceError.keychain }
    }

    private func signed<Answer: Sendable>(_ keys: CopyKeys,
                                          _ call: @escaping @Sendable (AssistantServiceClient, AssistantServiceClient.Signer) async throws -> Answer) async throws -> Answer {
        let client = try reachable()
        let before = tail
        let task = Task {
            await before?.value
            return try await call(client, signer(keys))
        }
        tail = Task { _ = await task.result }
        do {
            return try await withTaskCancellationHandler { try await task.value } onCancel: { task.cancel() }
        } catch AssistantServiceError.clock {
            // Un reloj adelantado que ya se corrigió dejaría la cuenta en el futuro.
            state.lastMoment = 0
            throw AssistantServiceError.clock
        }
    }

    private func signer(_ keys: CopyKeys) -> AssistantServiceClient.Signer {
        let moment = max(AssistantServiceClient.moment(clock()), state.lastMoment + 1)
        state.lastMoment = moment
        return .init(keys: keys, moment: moment)
    }

    private func save() {
        defaults.set(try? JSONEncoder().encode(state), forKey: Self.storageKey)
    }

    /// Para las demos: así se ve conectado (o con una solicitud esperando), sin servicio ni llaves.
    public func show(_ connections: [AssistantConnection], copiedAt: Date?, asking request: AssistantRequest? = nil,
                     erasing: Bool = false, leaving: Set<String> = [], orphaned: Bool = false,
                     checking: AssistantClient? = nil) {
        isDemo = true
        shown = request
        state.connections = connections
        state.copiedAt = copiedAt
        state.erasing = erasing
        state.leaving = leaving
        state.orphaned = orphaned
        state.attempt = checking.map { .init(request: "demo", client: $0, permissions: [], known: []) }
    }
}

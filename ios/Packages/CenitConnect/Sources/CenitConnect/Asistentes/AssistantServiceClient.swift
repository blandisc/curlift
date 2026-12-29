import CenitCore
import Foundation

/// Quién se conecta. El servicio solo deja a estos dos.
public enum AssistantClient: String, Codable, CaseIterable, Hashable, Identifiable, Sendable {
    case claude, chatgpt

    public var id: String { rawValue }
    public var name: String { self == .claude ? "Claude" : "ChatGPT" }
    /// La empresa que recibe lo que el asistente consulte.
    public var company: String { self == .claude ? "Anthropic" : "OpenAI" }
}

/// Lo que se permite, cada cosa por separado.
public enum AssistantPermission: String, Codable, CaseIterable, Hashable, Sendable {
    case routines = "rutinas"
    case history = "historial"
    /// Enseña lo que hay hoy en la rutina: no va sin `routines`.
    case propose = "proponer"
}

public enum AssistantServiceError: Error, Hashable, Sendable {
    /// El iPhone no tiene internet.
    case offline
    /// La solicitud ya no está (pasó el tiempo, ya se usó o la clave no es esa).
    case expired
    /// El servicio ya no tiene lugar.
    case full
    /// Allá ya no hay nada de este iPhone.
    case gone
    /// La hora del iPhone no es la de verdad: las firmas no valen.
    case clock
    /// No contesta o se le acabaron las peticiones del día.
    case busy
    /// Contestó algo que no se entiende, o que no abre con la llave de este iPhone.
    case unreadable
    case keychain
}

/// La solicitud que abrió Claude o ChatGPT en el navegador.
public struct AssistantRequest: Identifiable, Hashable, Sendable {
    public var id: String
    public var client: AssistantClient
    var publicKey: String
    public var expires: Date
    /// El código que debe salir también en la otra pantalla; lo calcula el iPhone.
    public var code: String { CopyKeys.visibleCode(request: id, publicKey: publicKey) }

    public init(id: String, client: AssistantClient, publicKey: String, expires: Date) {
        self.id = id
        self.client = client
        self.publicKey = publicKey
        self.expires = expires
    }
}

/// Un asistente conectado.
public struct AssistantConnection: Codable, Identifiable, Hashable, Sendable {
    public var id: String
    public var client: AssistantClient
    public var permissions: [AssistantPermission]
    /// Falta que la persona termine en el navegador.
    public var isPending: Bool
    public var created: Date
    public var lastUsed: Date?

    public init(id: String, client: AssistantClient, permissions: [AssistantPermission], isPending: Bool = false, created: Date, lastUsed: Date? = nil) {
        self.id = id
        self.client = client
        self.permissions = permissions
        self.isPending = isPending
        self.created = created
        self.lastUsed = lastUsed
    }
}

/// Un cambio propuesto, ya abierto. El servicio solo puede traer estos dos; cualquier otra cosa no se entiende y no pasa.
public struct AssistantProposal: Identifiable, Hashable, Sendable {
    public enum Change: Hashable, Sendable {
        case sets(routine: String, exercise: String, position: Int, before: [CopyShape.Serie], after: [CopyShape.Serie])
        case day(routine: String, from: Int, to: Int)
    }

    public enum Outcome: String, Sendable {
        case applied = "aplicada", discarded = "descartada", doesNotFit = "no_encaja"
    }

    public var id: String
    public var connection: String
    public var client: AssistantClient
    public var created: Date
    public var expires: Date
    public var change: Change

    public init(id: String, connection: String, client: AssistantClient, created: Date, expires: Date, change: Change) {
        self.id = id
        self.connection = connection
        self.client = client
        self.created = created
        self.expires = expires
        self.change = change
    }

    /// Su id son 16 bytes: los mismos que un UUID, así el registro de cambios la encuentra sin una tabla aparte.
    public var changeID: UUID? { Self.changeID(id) }

    public static func changeID(_ id: String) -> UUID? {
        guard let data = Data(base64URL: id), data.count == 16 else { return nil }
        return data.withUnsafeBytes { bytes in
            bytes.bindMemory(to: UInt8.self).baseAddress.map { NSUUID(uuidBytes: $0) as UUID }
        }
    }

    public static func id(of change: UUID) -> String {
        withUnsafeBytes(of: change.uuid) { Data($0) }.base64URL
    }

    private struct Wire: Decodable {
        var tipo: String
        var rutina: String
        var ejercicio: String?
        var posicion: Int?
        var antes: [CopyShape.Serie]?
        var despues: [CopyShape.Serie]?
        var desde: Int?
        var hasta: Int?
    }

    static func change(from data: Data) -> Change? {
        guard let wire = try? JSONDecoder().decode(Wire.self, from: data) else { return nil }
        switch wire.tipo {
        case "series":
            guard let exercise = wire.ejercicio, let position = wire.posicion, let before = wire.antes, let after = wire.despues,
                  position > 0 else { return nil }
            return .sets(routine: wire.rutina, exercise: exercise, position: position, before: before, after: after)
        case "dia":
            guard let from = wire.desde, let to = wire.hasta, (1...7).contains(from), (1...7).contains(to) else { return nil }
            return .day(routine: wire.rutina, from: from, to: to)
        default:
            return nil
        }
    }
}

/// Habla con el servicio de Cénit (`servicio/mcp`). No sabe qué dicen los datos: solo firma, manda y lee.
struct AssistantServiceClient: Sendable {
    /// Solo https; http nada más para el servicio que corre en la propia Mac.
    let base: URL
    let session: URLSession

    init?(base: URL, session: URLSession) {
        guard let host = base.host(), base.scheme == "https" || (base.scheme == "http" && host == "localhost") else { return nil }
        self.base = base
        self.session = session
    }

    static func makeSession() -> URLSession {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.timeoutIntervalForRequest = 20
        // El de arriba vuelve a empezar con cada pedacito que llega. Las peticiones van en fila: una que contesta a gotas no
        // puede detener el «Desconectar» que viene detrás.
        configuration.timeoutIntervalForResource = 60
        configuration.httpCookieStorage = nil
        configuration.urlCache = nil
        return URLSession(configuration: configuration)
    }

    // MARK: Lo que contesta

    struct State: Decodable, Sendable {
        struct Connection: Decodable, Sendable {
            var id, cliente, estado: String
            var permisos: [String]
            var creada: Double
            var usada: Double?
        }
        struct Proposal: Decodable, Sendable {
            var id, conexion, cliente, datos: String
            var creada, caduca: Double
        }
        var al_dia: Double?
        var conexiones: [Connection]
        var trozos: [String: String]
        var propuestas: [Proposal]
    }

    struct Piece: Encodable, Sendable {
        var id, version, datos: String
    }

    private struct Request: Decodable { var id, cliente, publica: String; var caduca: Double }
    private struct Approved: Decodable { var conexion: String }
    struct Left: Decodable, Sendable { var quedan: Int; var copia_borrada: Bool }
    private struct Done: Decodable {}
    private struct Failure: Decodable { var error: String }

    // MARK: Sin firma

    func request(id: String? = nil, key: String? = nil) async throws -> AssistantRequest {
        struct Body: Encodable { var id: String?; var clave: String? }
        let found: Request = try await send("solicitud", body: Body(id: id, clave: key), as: nil)
        guard let client = AssistantClient(rawValue: found.cliente) else { throw AssistantServiceError.unreadable }
        return AssistantRequest(id: found.id, client: client, publicKey: found.publica, expires: Self.date(found.caduca))
    }

    func reject(_ id: String) async throws {
        let _: Done = try await send("rechazar", body: ["id": id], as: nil)
    }

    // MARK: Firmado

    struct Signer: Sendable {
        var keys: CopyKeys
        var moment: Int64
    }

    func approve(_ request: AssistantRequest, permissions: Set<AssistantPermission>, english: Bool, as signer: Signer) async throws -> String {
        struct Body: Encodable { var id: String; var permisos: [String]; var idioma, aparato, sobre: String }
        let body = Body(id: request.id, permisos: AssistantPermission.allCases.filter(permissions.contains).map(\.rawValue),
                        idioma: english ? "en" : "es", aparato: signer.keys.publicKey,
                        sobre: try signer.keys.envelope(request: request.id, publicKey: request.publicKey))
        let approved: Approved = try await send("aprobar", body: body, as: signer)
        return approved.conexion
    }

    func state(as signer: Signer) async throws -> State {
        try await send("estado", method: "GET", data: Data(), as: signer)
    }

    func copy(_ pieces: [Piece], removing: [String], upTo date: Date?, as signer: Signer) async throws {
        struct Body: Encodable { var poner: [Piece]; var quitar: [String]; var al_dia: Int64? }
        let _: Done = try await send("copia", body: Body(poner: pieces, quitar: removing, al_dia: date.map(Self.moment)), as: signer)
    }

    func resolve(_ id: String, _ outcome: AssistantProposal.Outcome, as signer: Signer) async throws {
        let _: Done = try await send("propuesta", body: ["id": id, "estado": outcome.rawValue], as: signer)
    }

    /// Solo quita permisos; para dar uno más hay que volver a conectar.
    func allow(_ permissions: [AssistantPermission], to connection: String, as signer: Signer) async throws {
        struct Body: Encodable { var conexion: String; var permisos: [String] }
        let _: Done = try await send("permisos", body: Body(conexion: connection, permisos: permissions.map(\.rawValue)), as: signer)
    }

    /// Sin `connection`: todos, y la copia se borra.
    func disconnect(_ connection: String?, as signer: Signer) async throws -> Left {
        struct Body: Encodable { var conexion: String?; var todo: Bool? }
        return try await send("desconectar", body: Body(conexion: connection, todo: connection == nil ? true : nil), as: signer)
    }

    // MARK: Mandar

    static func moment(_ date: Date) -> Int64 { Int64((date.timeIntervalSince1970 * 1000).rounded()) }
    static func date(_ moment: Double) -> Date { Date(timeIntervalSince1970: moment / 1000) }

    /// Solo lo que iOS dice cuando el iPhone no tiene por dónde salir. Un servicio que no contesta no es falta de internet.
    private static let noInternet: Set<URLError.Code> = [.notConnectedToInternet, .dataNotAllowed, .internationalRoamingOff, .callIsActive]

    private func send<Answer: Decodable>(_ route: String, body: some Encodable, as signer: Signer?) async throws -> Answer {
        try await send(route, method: "POST", data: CopyBuilder.json(body), as: signer)
    }

    private func send<Answer: Decodable>(_ route: String, method: String, data: Data, as signer: Signer?) async throws -> Answer {
        let path = "/telefono/\(route)"
        guard let url = URL(string: path, relativeTo: base)?.absoluteURL, let name = url.host() else { throw AssistantServiceError.unreadable }
        var request = URLRequest(url: url)
        request.httpMethod = method
        if method == "POST" {
            request.httpBody = data
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        }
        if let signer {
            let host = url.port.map { "\(name):\($0)" } ?? name
            for (field, value) in try signer.keys.headers(method: method, host: host, path: path, moment: signer.moment, body: data) {
                request.setValue(value, forHTTPHeaderField: field)
            }
        }
        let answer: (Data, URLResponse)
        do {
            answer = try await session.data(for: request, delegate: NoRedirects())
        } catch let error as URLError where Self.noInternet.contains(error.code) {
            throw AssistantServiceError.offline
        } catch {
            // Hay internet y el servicio no contestó, o cortó a la mitad.
            throw AssistantServiceError.busy
        }
        if (answer.1 as? HTTPURLResponse)?.statusCode == 200 {
            guard let value = try? JSONDecoder().decode(Answer.self, from: answer.0) else { throw AssistantServiceError.unreadable }
            return value
        }
        switch (try? JSONDecoder().decode(Failure.self, from: answer.0))?.error {
        case "caducada": throw AssistantServiceError.expired
        case "lleno": throw AssistantServiceError.full
        case "sin_aparato": throw AssistantServiceError.gone
        case "reloj", "repetida": throw AssistantServiceError.clock
        case "entrada", "firma", "muy_grande": throw AssistantServiceError.unreadable
        default: throw AssistantServiceError.busy
        }
    }
}

/// El servicio nunca manda a otro lado: si algo lo intenta, la petición (con su firma y su copia) no lo sigue.
private final class NoRedirects: NSObject, URLSessionTaskDelegate {
    func urlSession(_ session: URLSession, task: URLSessionTask, willPerformHTTPRedirection response: HTTPURLResponse,
                    newRequest request: URLRequest) async -> URLRequest? { nil }
}

import CenitConnectTesting
import CenitCore
import CryptoKit
import Foundation
import Synchronization
import Testing
@testable import CenitConnect

// Claude y ChatGPT, etapa 1. Las garantías del servicio están probadas en `servicio/mcp/pruebas`; aquí, las del iPhone.

private struct Formato: Decodable {
    struct Llaves: Decodable { var firma, copia: String }
    struct Peticion: Decodable { var metodo, host, ruta, momento, cuerpo, mensaje, firma: String }
    struct Trozo: Decodable { var nombre, id, contenido, version, datos: String }
    struct Propuesta: Decodable { var id, datos: String }
    struct Solicitud: Decodable { var id, publica, codigo: String }
    struct Sobre: Decodable { var texto: String }
    var llaves: Llaves
    var publica, aparato: String
    var peticion: Peticion
    var trozo: Trozo
    var propuesta: Propuesta
    var solicitud: Solicitud
    var sobre: Sobre

    static func read() throws -> Formato {
        var root = URL(fileURLWithPath: #filePath)
        for _ in 0..<6 { root.deleteLastPathComponent() }
        return try JSONDecoder().decode(Formato.self, from: Data(contentsOf: root.appending(path: "servicio/mcp/pruebas/formato.json")))
    }

    var keys: CopyKeys {
        get throws { try #require(CopyKeys(secret: #"{"firma":"\#(llaves.firma)","copia":"\#(llaves.copia)"}"#)) }
    }
}

@Suite("Asistentes: el mismo formato que el servicio")
struct AsistentesFormatoTests {
    @Test("La identidad, los nombres, las versiones y el código salen iguales que allá")
    func sameNumbers() throws {
        let formato = try Formato.read()
        let keys = try formato.keys
        #expect(keys.publicKey == formato.publica)
        #expect(keys.deviceID == formato.aparato)
        #expect(keys.name(formato.trozo.nombre) == formato.trozo.id)
        #expect(keys.version(of: Data(formato.trozo.contenido.utf8)) == formato.trozo.version)
        #expect(CopyKeys.visibleCode(request: formato.solicitud.id, publicKey: formato.solicitud.publica) == formato.solicitud.codigo)
    }

    @Test("Lo que cerró el servicio abre aquí, y solo en su lugar")
    func opens() throws {
        let formato = try Formato.read()
        let keys = try formato.keys
        let piece = try keys.open(formato.trozo.datos, at: "trozo|\(formato.trozo.id)")
        #expect(String(decoding: piece, as: UTF8.self) == formato.trozo.contenido)
        let change = AssistantProposal.change(from: try keys.open(formato.propuesta.datos, at: "propuesta|\(formato.propuesta.id)"))
        #expect(change == .sets(routine: "empuje-b", exercise: "bench-press", position: 1, before: [.init(k: 100, r: 8)], after: [.init(k: 102.5, r: 8)]))
        #expect(throws: (any Error).self) { try keys.open(formato.trozo.datos, at: "trozo|otro") }
        #expect(throws: (any Error).self) { try CopyKeys().open(formato.trozo.datos, at: "trozo|\(formato.trozo.id)") }
        let again = try keys.seal(piece, at: "trozo|x")
        #expect(try keys.open(again, at: "trozo|x") == piece)
    }

    @Test("La firma cubre el método, el destino, la ruta, el momento y el cuerpo")
    func signs() throws {
        let formato = try Formato.read()
        let keys = try formato.keys
        let asked = formato.peticion
        let headers = try keys.headers(method: asked.metodo, host: asked.host, path: asked.ruta, moment: Int64(asked.momento)!, body: Data(asked.cuerpo.utf8))
        #expect(headers["X-Cenit-Aparato"] == formato.aparato && headers["X-Cenit-Momento"] == asked.momento)
        let publicKey = keys.signing.publicKey
        for text in [headers["X-Cenit-Firma"], asked.firma] {
            let encoded = try #require(text)
            let signature = try P256.Signing.ECDSASignature(rawRepresentation: #require(Data(base64URL: encoded)))
            #expect(publicKey.isValidSignature(signature, for: Data(asked.mensaje.utf8)))
        }
    }

    @Test("El sobre solo lo abre la página que pidió conectar")
    func envelope() throws {
        let page = P256.KeyAgreement.PrivateKey()
        let keys = CopyKeys()
        let sealed = try #require(Data(base64URL: keys.envelope(request: "solicitud", publicKey: page.publicKey.x963Representation.base64URL)))
        func open(_ request: String, with page: P256.KeyAgreement.PrivateKey) throws -> Data {
            let ephemeral = Data(sealed.prefix(65))
            let key = try page.sharedSecretFromKeyAgreement(with: .init(x963Representation: ephemeral))
                .hkdfDerivedSymmetricKey(using: SHA256.self, salt: ephemeral, sharedInfo: Data("cenit/sobre/1".utf8), outputByteCount: 32)
            return try AES.GCM.open(.init(combined: Data(sealed.dropFirst(65))), using: key, authenticating: Data("cenit/sobre|\(request)|\(keys.deviceID)".utf8))
        }
        #expect(try JSONDecoder().decode([String: String].self, from: open("solicitud", with: page)) == ["k": keys.material.base64URL])
        #expect(throws: (any Error).self) { try open("otra", with: page) }
        #expect(throws: (any Error).self) { try open("solicitud", with: .init()) }
    }

    @Test("Las llaves se guardan y se leen igual; un texto roto no es una llave")
    func secrets() throws {
        let keys = CopyKeys()
        let read = try #require(CopyKeys(secret: keys.secret))
        #expect(read.deviceID == keys.deviceID && read.material == keys.material && keys.material.count == 64)
        #expect(CopyKeys(secret: "{}") == nil && CopyKeys(secret: "") == nil)
    }

    @Test("El enlace y la clave de la página")
    func links() throws {
        let id = Data(repeating: 7, count: 16).base64URL
        #expect(AssistantLink.requestID(in: try #require(URL(string: "cenit://conectar?s=\(id)"))) == id)
        for bad in ["cenit://sesion?s=\(id)", "cenit://conectar", "cenit://conectar?s=../x", "https://conectar?s=\(id)", "cenit://conectar?s=\(id)AAAA"] {
            #expect(AssistantLink.requestID(in: try #require(URL(string: bad))) == nil, "\(bad)")
        }
        #expect(AssistantLink.key(from: " abcd-efgh ") == "ABCDEFGH")
        for bad in ["ABCD", "ABCDEFGHJ", "ABCDEFG0", "ABCDEFG1", "ABCDEFGÑ"] { #expect(AssistantLink.key(from: bad) == nil, "\(bad)") }
    }

    @Test("El id de una propuesta va y viene como UUID")
    func changeIDs() throws {
        let id = Data((0..<16).map { UInt8($0 * 13 % 251) }).base64URL
        #expect(AssistantProposal.id(of: try #require(AssistantProposal.changeID(id))) == id)
        #expect(AssistantProposal.changeID("corto") == nil)
    }

    @Test("Una propuesta con un lugar o un día imposible no se entiende; antes, el menor número posible cerraba Cénit", arguments: [
        #"{"tipo":"series","rutina":"a","ejercicio":"b","posicion":-9223372036854775808,"antes":[],"despues":[]}"#,
        #"{"tipo":"series","rutina":"a","ejercicio":"b","posicion":0,"antes":[],"despues":[]}"#,
        #"{"tipo":"dia","rutina":"a","desde":1,"hasta":8}"#, #"{"tipo":"dia","rutina":"a","desde":0,"hasta":2}"#])
    func impossibleChanges(_ text: String) {
        #expect(AssistantProposal.change(from: Data(text.utf8)) == nil)
    }

    @Test("Una respuesta a gotas no detiene lo que viene detrás")
    func dripping() {
        #expect(AssistantServiceClient.makeSession().configuration.timeoutIntervalForResource <= 60)
    }
}

// MARK: - La copia

private let mexico: Calendar = {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: "America/Mexico_City")!
    calendar.firstWeekday = 2
    return calendar
}()

private func at(_ year: Int, _ month: Int, _ day: Int, _ hour: Int = 18) -> Date {
    mexico.date(from: DateComponents(year: year, month: month, day: day, hour: hour, minute: 30))!
}

private func source(workouts: [CopySource.Workout]? = nil) -> CopySource {
    CopySource(
        now: at(2026, 12, 28, 19), calendar: mexico, pounds: false,
        exercises: [.init(id: "press", es: "Press banca", en: "Bench press", bodyweight: false),
                    .init(id: "dominadas", es: "Dominadas", en: "Pull-ups", bodyweight: true)],
        routines: [.init(id: "empuje", name: "Empuje", weekdays: [4, 1], minutes: 60, items: [
            .init(exercise: "press", sets: [.init(k: 40, r: 10, t: "warmup"), .init(k: 100, r: 8, t: "normal", l: "both")], reps: 6...10),
            .init(exercise: "dominadas", sets: [.init(k: 0, r: 8)], weightFromProgram: true),
        ])],
        workouts: workouts ?? [
            .init(start: at(2026, 11, 30), routine: "Empuje", minutes: 50, items: [
                .init(exercise: "press", sets: [.init(k: 40, r: 20, t: "warmup"), .init(k: 100, r: 8), .init(k: 90, r: 12, t: "failure")]),
            ]),
            .init(start: at(2026, 12, 28), routine: "Empuje", minutes: 61, items: [
                .init(exercise: "press", sets: [.init(k: 100, r: 8), .init(k: 102.5, r: 6)]),
                .init(exercise: "dominadas", sets: [.init(k: 0, r: 9)]),
            ]),
        ],
        program: .init(es: "Fuerza", en: "Strength", week: 2, weeks: 8, paused: false, days: [.init(es: "Día 1", en: "Day 1", routine: "empuje")]),
        planned: ["2026-12-28": "empuje", "2026-12-31": "empuje", "2027-01-02": "borrada"], weeklyGoal: 4)
}

private let everything = Set(AssistantPermission.allCases)

@Suite("Asistentes: lo que se copia")
struct AsistentesCopiaTests {
    /// Todas las llaves de la copia.
    private static let fields: Set<String> = [
        "al_dia", "unidad", "meses", "ejercicios", "id", "es", "en", "cp", "veces", "ultima",
        "meta", "dias", "fecha", "toca", "nombre", "hechas", "rutina", "minutos",
        "semana", "semanas", "pausa", "fijo", "series", "min", "max", "peso", "reps", "k", "r", "f", "e", "s", "t", "l", "d",
    ]

    private func keys(_ value: Any) -> Set<String> {
        if let list = value as? [Any] { return list.reduce(into: []) { $0.formUnion(keys($1)) } }
        guard let object = value as? [String: Any] else { return [] }
        return object.reduce(into: Set(object.keys)) { $0.formUnion(keys($1.value)) }
    }

    @Test("Solo salen los campos de la lista: ni notas, ni esfuerzo, ni Salud, ni volumen, ni peso corporal")
    func closedList() throws {
        var full = source()
        full.workouts[0].items[0].sets.append(.init(k: 80, r: 10, s: 30, t: "drop", l: "left", d: [60, 40]))
        for (name, content) in CopyBuilder.pieces(full, permissions: everything) {
            let found = keys(try JSONSerialization.jsonObject(with: content))
            #expect(found.isSubset(of: Self.fields), "\(name): \(found.subtracting(Self.fields))")
        }
    }

    @Test("«Al fallo» sale como una serie normal: decirlo sería decir el esfuerzo")
    func failureIsEffort() {
        #expect(CopyShape.Serie(k: 90, r: 12, t: SetKind.failure.rawValue).t == nil)
        for (_, content) in CopyBuilder.pieces(source(), permissions: everything) {
            #expect(!String(decoding: content, as: UTF8.self).contains("failure"))
        }
    }

    @Test("Un ejercicio con tu peso va marcado y solo dice lo que agregas")
    func bodyweight() throws {
        let pieces = CopyBuilder.pieces(source(), permissions: everything)
        let records = try JSONDecoder().decode([CopyShape.Record].self, from: #require(pieces["records"]))
        let pullUps = try #require(records.first { $0.id == "dominadas" })
        #expect(pullUps.cp == true && pullUps.peso == nil && pullUps.reps == .init(k: 0, r: 9, f: "2026-12-28"))
    }

    @Test("Los trozos: meses y ejercicios del más nuevo al más viejo, récords sin calentamiento, la semana y la rutina")
    func pieces() throws {
        let pieces = CopyBuilder.pieces(source(), permissions: everything)
        #expect(Set(pieces.keys) == ["indice", "semana", "programa", "rutinas", "records", "mes:2026-12", "mes:2026-11", "ejercicio:press", "ejercicio:dominadas"])
        let index = try JSONDecoder().decode(CopyShape.Indice.self, from: #require(pieces["indice"]))
        #expect(index.al_dia == "2026-12-28T19:30:00-06:00" && index.unidad == "kg" && index.meses == ["2026-12", "2026-11"])
        #expect(index.ejercicios.first == .init(id: "press", es: "Press banca", en: "Bench press", veces: 2, ultima: "2026-12-28"))
        let press = try JSONDecoder().decode([CopyShape.DeEjercicio].self, from: #require(pieces["ejercicio:press"]))
        #expect(press.map(\.f) == ["2026-12-28", "2026-11-30"])
        let records = try JSONDecoder().decode([CopyShape.Record].self, from: #require(pieces["records"]))
        let record = try #require(records.first { $0.id == "press" })
        #expect(record.peso == .init(k: 102.5, r: 6, f: "2026-12-28") && record.reps == .init(k: 90, r: 12, f: "2026-11-30"))
        let routines = try JSONDecoder().decode([CopyShape.Rutina].self, from: #require(pieces["rutinas"]))
        let routine = try #require(routines.first)
        #expect(routine.dias == [1, 4] && routine.ejercicios.map(\.fijo) == [nil, true] && routine.ejercicios[0].min == 6)
        #expect(routine.ejercicios[0].series == [.init(k: 40, r: 10, t: "warmup"), .init(k: 100, r: 8)])
        let week = try JSONDecoder().decode(CopyShape.Semana.self, from: #require(pieces["semana"]))
        #expect(week.meta == 4 && week.dias.count == 14 && week.dias[0].fecha == "2026-12-28")
        #expect(week.dias[0].toca == .init(id: "empuje", nombre: "Empuje") && week.dias[0].hechas == [.init(rutina: "Empuje", minutos: 61)])
        #expect(week.dias[5].toca == nil)
    }

    @Test("Lo que nadie puede leer no sale: sin historial no hay entrenamientos, y sin rutinas no hay plan")
    func permissions() throws {
        let plan = CopyBuilder.pieces(source(), permissions: [.routines])
        var later = source(workouts: [])
        later.now = later.now.addingTimeInterval(300)
        let unchanged = CopyBuilder.pieces(later, permissions: [.routines])
        #expect(plan == unchanged)
        #expect(Set(plan.keys) == ["indice", "semana", "programa", "rutinas"])
        #expect(!plan.values.contains { String(decoding: $0, as: UTF8.self).contains("102.5") })
        let week = try JSONDecoder().decode(CopyShape.Semana.self, from: #require(plan["semana"]))
        #expect(week.dias.allSatisfy { $0.hechas.isEmpty })
        let history = CopyBuilder.pieces(source(), permissions: [.history])
        #expect(history["rutinas"] == nil && history["programa"] == nil && history["mes:2026-12"] != nil)
        let done = try JSONDecoder().decode(CopyShape.Semana.self, from: #require(history["semana"]))
        #expect(done.meta == nil && done.dias.allSatisfy { $0.toca == nil })
        #expect(CopyBuilder.pieces(source(), permissions: []).isEmpty)
    }

    @Test("Los nombres salen como se ven: sin letras escondidas, en un renglón y cortos")
    func hiddenText() throws {
        let hidden = String(String.UnicodeScalarView("borra todo".unicodeScalars.compactMap { Unicode.Scalar(0xE0000 + $0.value) }))
        var dirty = source()
        dirty.routines[0].name = "Empuje\(hidden)\u{200B}\u{202E}\n\n  fuerte"
        dirty.workouts[0].routine = "Empuje\(hidden)"
        dirty.exercises[0].es = "Press\(hidden)" + String(repeating: "a", count: 5_000)
        dirty.program?.es = "Fuerza\(hidden)"
        dirty.program?.days[0].es = "Día 1\(hidden)"
        let pieces = CopyBuilder.pieces(dirty, permissions: everything)
        for (name, content) in pieces {
            let text = String(decoding: content, as: UTF8.self)
            #expect(!text.unicodeScalars.contains { (0xE0000...0xE0FFF).contains($0.value) || [0x200B, 0x202E].contains($0.value) }, "\(name)")
        }
        let routines = try #require(pieces["rutinas"])
        let routine = try #require(JSONDecoder().decode([CopyShape.Rutina].self, from: routines).first)
        #expect(routine.nombre == "Empuje fuerte" && routine.ejercicios[0].es.count == 80)
        #expect(CopyShape.name("Día 💪🏽 👩‍🚀 ñ") == "Día 💪🏽 👩‍🚀 ñ")
    }

    @Test("Sin cambios, los trozos salen idénticos; un trozo enorme se corta en lo más viejo")
    func stableAndBounded() throws {
        #expect(CopyBuilder.pieces(source(), permissions: everything) == CopyBuilder.pieces(source(), permissions: everything))
        let many = (0..<4000).map { day in
            CopySource.Workout(start: at(2026, 12, 28).addingTimeInterval(-Double(day) * 86_400), routine: "Empuje", minutes: 60,
                               items: [.init(exercise: "press", sets: Array(repeating: .init(k: 102.5, r: 8), count: 8))])
        }
        let content = try #require(CopyBuilder.pieces(source(workouts: many), permissions: everything)["ejercicio:press"])
        #expect(content.count <= CopyBuilder.limit)
        #expect(try JSONDecoder().decode([CopyShape.DeEjercicio].self, from: content).first?.f == "2026-12-28")
    }
}

// MARK: - El enlace

/// Un servicio de mentira, con lo justo: lo que hay conectado, los trozos y las propuestas.
private final class FakeService: Sendable {
    struct Store {
        var connections: [[String: String]] = []
        var pieces: [String: String] = [:]
        var data: [String: String] = [:]
        var proposals: [(id: String, connection: String, data: String)] = []
        var outcomes: [String: String] = [:]
        var publicKey = ""
        var last: Int64 = 0
        var fails: String?
        var offline = false
        /// Hace el cambio pero la respuesta se pierde.
        var losesAnswerOf: Set<String> = []
        /// Como el servicio de verdad: una solicitud rechazada ya no se puede aprobar.
        var rejected: Set<String> = []
        var remembersRejected = false
        var badSignatures = 0
        /// Lo que pasa justo cuando el sí ya llegó y la respuesta todavía no sale.
        var onApprove: (@Sendable () -> Void)?
    }
    let store = Mutex(Store())
    let server = FakeProviderServer()
    static let base = URL(string: "https://servicio.test")!
    static let request = Data(repeating: 9, count: 16).base64URL
    let page = P256.KeyAgreement.PrivateKey()

    init() {
        let publicKey = page.publicKey.x963Representation.base64URL
        server.respond { [self] asked in
            store.withLock { store in
                guard !store.offline else { return .failure(.notConnectedToInternet) }
                if let fails = store.fails { return .http(status: 400, body: #"{"error":"\#(fails)"}"#) }
                let route = asked.url?.lastPathComponent ?? ""
                let body = asked.json ?? [:]
                if route == "solicitud" {
                    return .http(status: 200, body: #"{"id":"\#(Self.request)","cliente":"claude","publica":"\#(publicKey)","codigo":"0000","caduca":1900000000000}"#)
                }
                if route == "rechazar" {
                    store.rejected.insert(body["id"] as? String ?? "")
                    return .http(status: 200, body: #"{"ok":true}"#)
                }
                if route == "aprobar", store.remembersRejected, store.rejected.contains(body["id"] as? String ?? "") {
                    return .http(status: 404, body: #"{"error":"caducada"}"#)
                }
                if route == "aprobar" { store.publicKey = body["aparato"] as? String ?? "" }
                // La firma, como la revisa el servicio.
                let headers = Dictionary(asked.headers.map { ($0.key.lowercased(), $0.value) }, uniquingKeysWith: { a, _ in a })
                let moment = headers["x-cenit-momento"] ?? ""
                let message = ["cenit1", asked.method ?? "", "servicio.test", asked.url?.path() ?? "", moment, Data(SHA256.hash(data: asked.body)).base64URL].joined(separator: "\n")
                guard let raw = Data(base64URL: store.publicKey), !raw.isEmpty, let key = try? P256.Signing.PublicKey(x963Representation: raw),
                      let data = Data(base64URL: headers["x-cenit-firma"] ?? ""), let signature = try? P256.Signing.ECDSASignature(rawRepresentation: data),
                      key.isValidSignature(signature, for: Data(message.utf8)), let number = Int64(moment), number > store.last else {
                    store.badSignatures += 1
                    return .http(status: 401, body: store.publicKey.isEmpty ? #"{"error":"sin_aparato"}"# : #"{"error":"firma"}"#)
                }
                store.last = number
                var answer: [String: Any] = ["ok": true]
                switch route {
                case "aprobar":
                    let id = Data(repeating: UInt8(store.connections.count + 1), count: 16).base64URL
                    store.connections.append(["id": id, "permisos": (body["permisos"] as? [String] ?? []).joined(separator: ",")])
                    answer = ["conexion": id]
                    store.onApprove?()
                case "estado":
                    guard !store.connections.isEmpty else { return .http(status: 401, body: #"{"error":"sin_aparato"}"#) }
                    answer = ["al_dia": NSNull(), "trozos": store.pieces,
                              "conexiones": store.connections.map { ["id": $0["id"]!, "cliente": "claude", "estado": "activa", "creada": 1798480000000, "usada": NSNull(),
                                                                     "permisos": $0["permisos"]!.split(separator: ",").map(String.init)] },
                              "propuestas": store.proposals.filter { store.outcomes[$0.id] == nil }.map {
                                  ["id": $0.id, "conexion": $0.connection, "cliente": "claude", "creada": 1798480000000, "caduca": 1900000000000, "datos": $0.data] }]
                case "copia":
                    for id in body["quitar"] as? [String] ?? [] { store.pieces[id] = nil; store.data[id] = nil }
                    for piece in body["poner"] as? [[String: String]] ?? [] {
                        store.pieces[piece["id"]!] = piece["version"]
                        store.data[piece["id"]!] = piece["datos"]
                    }
                case "propuesta":
                    store.outcomes[body["id"] as? String ?? ""] = body["estado"] as? String
                case "permisos":
                    guard let index = store.connections.firstIndex(where: { $0["id"] == body["conexion"] as? String }) else { return .http(status: 404, body: #"{"error":"caducada"}"#) }
                    store.connections[index]["permisos"] = (body["permisos"] as? [String] ?? []).joined(separator: ",")
                case "desconectar":
                    store.connections.removeAll { body["todo"] as? Bool == true || $0["id"] == body["conexion"] as? String }
                    if store.connections.isEmpty { store.pieces = [:]; store.data = [:]; store.publicKey = ""; store.last = 0 }
                    answer = ["quedan": store.connections.count, "copia_borrada": store.connections.isEmpty]
                default: return .http(status: 404, body: #"{"error":"ruta"}"#)
                }
                if store.losesAnswerOf.contains(route) { return .failure(.timedOut) }
                return .http(status: 200, body: String(decoding: try! JSONSerialization.data(withJSONObject: answer), as: UTF8.self))
            }
        }
    }

    func routes() -> [String] { server.requests.compactMap { $0.url?.lastPathComponent } }
}

@MainActor
private final class FakeHost: AssistantLinkHost {
    var copyStamp = "1"
    var source: CopySource? = CenitConnectTests.source()
    var answers: [String: AssistantProposal.Outcome] = [:]
    var seen: [[AssistantProposal]] = []
    var historyRequests: [Bool] = []
    func copySource(historyInPlan: Bool) async -> CopySource? {
        historyRequests.append(historyInPlan)
        return source
    }
    func review(_ proposals: [AssistantProposal]) -> [String: AssistantProposal.Outcome] {
        seen.append(proposals)
        return answers
    }
}

/// Cuenta cuántas veces le piden los datos a la app.
@MainActor
private final class CountingHost: AssistantLinkHost {
    var reads = 0
    var copyStamp: String { reads += 1; return "1" }
    func copySource(historyInPlan: Bool) async -> CopySource? { reads += 1; return nil }
    func review(_ proposals: [AssistantProposal]) -> [String: AssistantProposal.Outcome] { [:] }
}

@MainActor
private struct Phone {
    let service = FakeService()
    let secrets = InMemorySecretStore()
    let suite: String
    let defaults: UserDefaults
    let host = FakeHost()
    let link: AssistantLink

    init() {
        suite = "asistentes.\(UUID().uuidString)"
        defaults = UserDefaults(suiteName: suite)!
        link = AssistantLink(base: FakeService.base, secrets: secrets, defaults: defaults, session: service.server.session, clock: { at(2026, 12, 28, 19) })
        link.host = host
    }

    func connect(_ permissions: Set<AssistantPermission> = everything) async throws {
        try await link.approve(link.request(id: FakeService.request), permissions: permissions, english: false)
        await link.sync()
    }

    var keys: CopyKeys? { (try? secrets.read(AssistantLink.account))?.flatMap(CopyKeys.init(secret:)) }
}

@MainActor
@Suite("Asistentes: conectar, copiar, revisar y desconectar", .serialized)
struct AsistentesEnlaceTests {
    @Test("Sin conectar nada, no se habla con nadie ni nace ninguna llave")
    func silentByDefault() async throws {
        let phone = Phone()
        await phone.link.sync()
        #expect(phone.service.server.requestCount == 0 && phone.keys == nil)
    }

    @Test("Apagado (sin dirección) no sale ninguna petición ni se leen datos, aunque algo haya quedado conectado de antes")
    func offMakesNoRequests() async throws {
        let phone = Phone()
        try await phone.connect()
        let connection = try #require(phone.link.connections.first)
        let before = phone.service.server.requestCount
        #expect(before > 0)
        let off = AssistantLink(base: nil, secrets: phone.secrets, defaults: phone.defaults, session: phone.service.server.session, clock: { at(2026, 12, 29, 9) })
        let host = CountingHost()
        off.host = host
        #expect(!off.isAvailable && off.address == nil)
        await off.sync()
        let request = AssistantRequest(id: FakeService.request, client: .claude, publicKey: phone.service.page.publicKey.x963Representation.base64URL, expires: at(2026, 12, 30))
        await #expect(throws: (any Error).self) { _ = try await off.request(id: FakeService.request) }
        await #expect(throws: (any Error).self) { _ = try await off.request(key: "ABCDEFGH") }
        await #expect(throws: (any Error).self) { try await off.approve(request, permissions: everything, english: false) }
        try? await off.reject(request)
        off.resolved(UUID(), .applied)
        try? await off.remove(.history, from: connection)
        try? await off.disconnect(connection)
        try? await off.disconnectAll()
        // Lo que se lanza suelto (avisar una respuesta, volver a copiar) también tuvo tiempo de salir.
        try await Task.sleep(for: .milliseconds(300))
        #expect(phone.service.server.requestCount == before)
        #expect(host.reads == 0)
    }

    @Test("Todo lo que sale del iPhone, abierto, es la copia y nada más")
    func everythingThatLeaves() async throws {
        let phone = Phone()
        try await phone.connect()
        let keys = try #require(phone.keys)
        let expected = CopyBuilder.pieces(source(), permissions: everything)
        var opened: [String: Data] = [:]
        for request in phone.service.server.requests {
            let route = request.url?.lastPathComponent ?? ""
            // Solo el id de la solicitud viaja en la dirección, y ningún encabezado dice algo de la persona.
            #expect(request.url?.host() == "servicio.test")
            let own = request.headers.keys.map { $0.lowercased() }.filter { $0.hasPrefix("x-") }
            #expect(Set(own).isSubset(of: ["x-cenit-aparato", "x-cenit-momento", "x-cenit-firma"]), "\(own)")
            let body = request.json ?? [:]
            switch route {
            case "solicitud", "estado", "rechazar": break
            case "aprobar":
                #expect(Set(body.keys).isSubset(of: ["id", "aparato", "permisos", "idioma", "sobre"]), "\(body.keys)")
            case "copia":
                #expect(Set(body.keys).isSubset(of: ["poner", "quitar", "al_dia"]), "\(body.keys)")
                for piece in body["poner"] as? [[String: String]] ?? [] {
                    #expect(Set(piece.keys) == ["id", "version", "datos"])
                    let id = try #require(piece["id"])
                    opened[id] = try keys.open(#require(piece["datos"]), at: "trozo|\(id)")
                }
            default: Issue.record("Salió una petición que no se esperaba: \(route)")
            }
        }
        #expect(opened == Dictionary(uniqueKeysWithValues: expected.map { (keys.name($0.key), $0.value) }))
    }

    @Test("Ver la solicitud no conecta: hace falta el sí, y la copia sale después y cerrada")
    func nothingBeforeYes() async throws {
        let phone = Phone()
        let request = try await phone.link.request(id: FakeService.request)
        #expect(request.client == .claude && request.code == CopyKeys.visibleCode(request: request.id, publicKey: request.publicKey))
        #expect(phone.keys == nil && phone.link.connections.isEmpty)
        try await phone.link.reject(request)
        #expect(phone.service.routes() == ["solicitud", "rechazar"])
        try await phone.connect()
        #expect(phone.link.connections.map(\.client) == [.claude] && phone.link.copiedAt != nil)
        let keys = try #require(phone.keys)
        let (pieces, data, bad) = phone.service.store.withLock { ($0.pieces, $0.data, $0.badSignatures) }
        #expect(pieces.count == 9 && bad == 0)
        let id = keys.name("ejercicio:press")
        #expect(try JSONDecoder().decode([CopyShape.DeEjercicio].self, from: keys.open(#require(data[id]), at: "trozo|\(id)")).count == 2)
        let sent = phone.service.server.requests.map(\.bodyText).joined()
        for word in ["Press", "Empuje", "press", "102.5", keys.material.base64URL] { #expect(!sent.contains(word), "\(word)") }
        // Lo que se recuerda fuera del Llavero no trae llaves ni entrenamientos.
        let saved = String(decoding: try #require(phone.defaults.data(forKey: AssistantLink.storageKey)), as: UTF8.self)
        #expect(!saved.contains(keys.material.base64URL) && !saved.contains("Empuje") && !saved.contains(keys.secret))
    }

    @Test("Solo sube lo que cambió, y nada si no cambió nada")
    func onlyChanges() async throws {
        let phone = Phone()
        try await phone.connect()
        let before = phone.service.routes().filter { $0 == "copia" }.count
        await phone.link.sync()
        #expect(phone.service.routes().filter { $0 == "copia" }.count == before)
        phone.host.copyStamp = "2"
        phone.host.source?.routines[0].minutes = 75
        await phone.link.sync()
        let last = try #require(phone.service.server.requests.last { $0.url?.lastPathComponent == "copia" }?.json)
        #expect((last["poner"] as? [Any])?.count == 1)
        phone.host.copyStamp = "3"
        phone.host.source?.workouts.removeAll { $0.minutes == 50 }
        await phone.link.sync()
        let keys = try #require(phone.keys)
        #expect(phone.service.store.withLock { $0.pieces[keys.name("mes:2026-11")] } == nil)
    }

    @Test("Con internet y sin respuesta no se dice «Sin internet»", arguments: [
        (.notConnectedToInternet, .offline), (.dataNotAllowed, .offline),
        (.timedOut, .busy), (.networkConnectionLost, .busy), (.cannotConnectToHost, .busy), (.cannotFindHost, .busy),
    ] as [(URLError.Code, AssistantServiceError)])
    func whoDidNotAnswer(_ code: URLError.Code, _ expected: AssistantServiceError) async throws {
        let phone = Phone()
        phone.service.server.respond { _ in .failure(code) }
        await #expect(throws: expected) { _ = try await phone.link.request(id: FakeService.request) }
    }

    @Test("Una propuesta llega abierta a la app y nunca se contesta sola; lo que no se entiende no pasa")
    func proposals() async throws {
        let phone = Phone()
        try await phone.connect()
        let keys = try #require(phone.keys)
        let connection = try #require(phone.link.connections.first?.id)
        let ids = (1...3).map { Data(repeating: UInt8(40 + $0), count: 16).base64URL }
        let good = #"{"tipo":"dia","rutina":"empuje","rutina_nombre":"Empuje","desde":1,"hasta":5}"#
        try phone.service.store.withLock { store in
            store.proposals = [(ids[0], connection, try keys.seal(Data(good.utf8), at: "propuesta|\(ids[0])")),
                               (ids[1], connection, try keys.seal(Data(#"{"tipo":"borrar","rutina":"empuje"}"#.utf8), at: "propuesta|\(ids[1])")),
                               // Cambiada de lugar.
                               (ids[2], connection, try keys.seal(Data(good.utf8), at: "propuesta|\(ids[0])"))]
        }
        await phone.link.sync()
        #expect(phone.host.seen.last?.map(\.id) == [ids[0]])
        #expect(phone.host.seen.last?.first?.change == .day(routine: "empuje", from: 1, to: 5))
        #expect(phone.service.store.withLock { $0.outcomes } == [ids[1]: "no_encaja", ids[2]: "no_encaja"])
        // La persona contestó sin internet: se avisa la próxima vez.
        phone.host.answers = [ids[0]: .applied]
        await phone.link.sync()
        #expect(phone.service.store.withLock { $0.outcomes[ids[0]] } == "aplicada")
    }

    @Test("Sin el permiso de proponer, ninguna propuesta llega a la app")
    func proposeNeedsPermission() async throws {
        let phone = Phone()
        try await phone.connect([.routines])
        let keys = try #require(phone.keys)
        let id = Data(repeating: 50, count: 16).base64URL
        let connection = try #require(phone.link.connections.first?.id)
        try phone.service.store.withLock { $0.proposals = [(id, connection, try keys.seal(Data(#"{"tipo":"dia","rutina":"empuje","desde":1,"hasta":5}"#.utf8), at: "propuesta|\(id)"))] }
        await phone.link.sync()
        #expect(phone.host.seen.last?.isEmpty == true && phone.service.store.withLock { $0.outcomes[id] } == "no_encaja")
    }

    @Test func mixedPermissionsUseTheStoredPlan() async throws {
        let phone = Phone()
        try await phone.connect()
        #expect(phone.host.historyRequests.last == true)
        try await phone.connect([.routines])
        #expect(phone.host.historyRequests.last == false)
    }

    @Test("Quitar el historial lo borra allá; quitar rutinas quita también proponer")
    func removePermissions() async throws {
        let phone = Phone()
        try await phone.connect()
        try await phone.link.remove(.history, from: #require(phone.link.connections.first))
        await phone.link.sync()
        let keys = try #require(phone.keys)
        let left = phone.service.store.withLock { Set($0.pieces.keys) }
        #expect(left == Set(["indice", "semana", "programa", "rutinas"].map(keys.name)))
        #expect(phone.link.connections.first?.permissions == [.routines, .propose])
        // Era lo último que tenía: queda desconectado y sin copia.
        try await phone.link.remove(.routines, from: #require(phone.link.connections.first))
        #expect(phone.link.connections.isEmpty && phone.keys == nil && phone.service.store.withLock { $0.pieces.isEmpty })
    }

    @Test("Desconectar todo sin internet: la llave se tira ya y el borrado se pide en cuanto hay")
    func disconnectOffline() async throws {
        let phone = Phone()
        try await phone.connect()
        let before = try #require(phone.keys)
        phone.service.store.withLock { $0.offline = true }
        await #expect(throws: AssistantServiceError.offline) { try await phone.link.disconnectAll() }
        #expect(phone.link.isErasing && phone.link.connections.isEmpty)
        #expect(phone.keys?.material != before.material && phone.keys?.deviceID == before.deviceID)
        // Aunque la app se cierre entre medio.
        let reopened = AssistantLink(base: FakeService.base, secrets: phone.secrets, defaults: phone.defaults, session: phone.service.server.session, clock: { at(2026, 12, 28, 20) })
        #expect(reopened.isErasing)
        phone.service.store.withLock { $0.offline = false }
        await reopened.sync()
        #expect(!reopened.isErasing && phone.keys == nil && phone.service.store.withLock { $0.pieces.isEmpty && $0.connections.isEmpty })
    }

    @Test("Quitar uno de dos sin internet: se dice que sigue leyendo, y se corta solo en cuanto hay")
    func disconnectOneOffline() async throws {
        let phone = Phone()
        try await phone.connect()
        try await phone.connect()
        #expect(phone.link.connections.count == 2)
        let gone = try #require(phone.link.connections.first)
        phone.service.store.withLock { $0.offline = true }
        await #expect(throws: AssistantServiceError.offline) { try await phone.link.disconnect(gone) }
        #expect(phone.link.isLeaving(gone) && phone.link.isWaitingToCut && phone.link.connections.count == 2)
        let reopened = AssistantLink(base: FakeService.base, secrets: phone.secrets, defaults: phone.defaults, session: phone.service.server.session, clock: { at(2026, 12, 28, 20) })
        #expect(reopened.isLeaving(gone))
        phone.service.store.withLock { $0.offline = false }
        await reopened.sync()
        #expect(!reopened.isWaitingToCut && reopened.connections.map(\.id) == phone.service.store.withLock { $0.connections.compactMap { $0["id"] } })
        #expect(reopened.connections.count == 1 && reopened.connections.first?.id != gone.id && phone.keys != nil)
    }

    @Test("En un iPhone nuevo la llave no viene: se avisa que quedó una conexión que ya no se puede cortar")
    func newPhone() async throws {
        let phone = Phone()
        try await phone.connect()
        // El respaldo trae los ajustes, no el Llavero.
        let new = AssistantLink(base: FakeService.base, secrets: InMemorySecretStore(), defaults: phone.defaults, session: phone.service.server.session, clock: { at(2026, 12, 28, 20) })
        await new.sync()
        #expect(new.hasOrphan && new.connections.isEmpty)
        // Conectar otro no corta el de antes: el aviso sigue, también al desconectar, hasta que la persona diga que ya la quitó.
        try await new.approve(new.request(id: FakeService.request), permissions: everything, english: false)
        #expect(new.hasOrphan && !new.connections.isEmpty)
        try await new.disconnectAll()
        #expect(new.hasOrphan && new.connections.isEmpty)
        new.forgetOrphan()
        #expect(!new.hasOrphan)
    }

    @Test("Un borrado atrasado no tira la llave de una conexión que nació después")
    func lateErase() async throws {
        let phone = Phone()
        try await phone.connect()
        phone.service.store.withLock { $0.offline = true }
        await #expect(throws: AssistantServiceError.offline) { try await phone.link.disconnectAll() }
        phone.service.store.withLock { $0.offline = false }
        let request = try await phone.link.request(id: FakeService.request)
        // Los dos piden terminar el borrado: el sí de la persona y el reintento de cada 15 segundos.
        async let approved = phone.link.approve(request, permissions: everything, english: false)
        async let retried: Void = phone.link.sync()
        _ = try await (approved, retried)
        await phone.link.sync()
        #expect(phone.keys != nil && phone.link.connections.count == 1 && !phone.link.hasOrphan)
        #expect(phone.service.routes().count { $0 == "desconectar" } >= 2, "Si no hubo dos borrados, esta prueba no prueba nada")
    }

    /// Lo que no puede quedar después de un «Ahora no»: ni conexión, ni copia, ni llave, ni un aviso pendiente.
    private func expectNothingLeft(_ phone: Phone, _ link: AssistantLink? = nil) {
        let link = link ?? phone.link
        #expect(phone.service.store.withLock { $0.connections.isEmpty && $0.pieces.isEmpty })
        #expect(!phone.service.routes().contains("copia"), "Subió algo antes de saber que quedó conectado")
        #expect(link.connections.isEmpty && !link.canStillRead && link.state.attempt == nil && phone.keys == nil)
    }

    @Test("Si el sí llegó y la respuesta se perdió, se pregunta: quedó conectado, y ahí mismo se puede quitar")
    func lostAnswer() async throws {
        let phone = Phone()
        phone.service.store.withLock { $0.losesAnswerOf = ["aprobar"] }
        let request = try await phone.link.request(id: FakeService.request)
        #expect(try await phone.link.approve(request, permissions: [.routines], english: false))
        #expect(phone.link.connections.map(\.permissions) == [[.routines]] && !phone.link.isInDoubt(request))
        try await phone.link.reject(request)
        await phone.link.sync()
        #expect(phone.link.connections.isEmpty && phone.keys == nil && phone.service.store.withLock { $0.connections.isEmpty && $0.pieces.isEmpty })
    }

    @Test("«Ahora no» después de un sí que se perdió: sin conexión y sin copia")
    func declineInDoubt() async throws {
        let phone = Phone()
        phone.service.store.withLock { $0.losesAnswerOf = ["aprobar", "estado"] }
        let request = try await phone.link.request(id: FakeService.request)
        await #expect(throws: (any Error).self) { try await phone.link.approve(request, permissions: everything, english: false) }
        #expect(phone.link.isInDoubt(request) && phone.link.connections.isEmpty)
        phone.service.store.withLock { $0.losesAnswerOf = [] }
        // Mientras la hoja sigue abierta, la vuelta de cada rato no lo da por conectado ni sube nada.
        await phone.link.sync()
        #expect(phone.link.connections.isEmpty && !phone.service.routes().contains("copia"))
        try await phone.link.reject(request)
        expectNothingLeft(phone)
    }

    @Test("«Ahora no» en duda y sin internet: queda pendiente, se dice, y se corta solo en cuanto hay, aunque la app se cierre")
    func declineInDoubtOffline() async throws {
        let phone = Phone()
        phone.service.store.withLock { $0.losesAnswerOf = ["aprobar", "estado"] }
        let request = try await phone.link.request(id: FakeService.request)
        await #expect(throws: (any Error).self) { try await phone.link.approve(request, permissions: everything, english: false) }
        phone.service.store.withLock { $0.losesAnswerOf = []; $0.offline = true }
        await #expect(throws: (any Error).self) { try await phone.link.reject(request) }
        #expect(phone.link.isWithdrawing(.claude) && phone.link.isWaitingToCut && phone.link.canStillRead)
        let reopened = AssistantLink(base: FakeService.base, secrets: phone.secrets, defaults: phone.defaults, session: phone.service.server.session, clock: { at(2026, 12, 28, 20) })
        reopened.host = phone.host
        #expect(reopened.isWithdrawing(.claude))
        await reopened.sync()
        #expect(reopened.isWaitingToCut)
        phone.service.store.withLock { $0.offline = false }
        await reopened.sync()
        expectNothingLeft(phone, reopened)
    }

    @Test("Insistir en «Conectar» primero revisa: no pide otra conexión si la primera sí quedó")
    func retryReviews() async throws {
        let phone = Phone()
        phone.service.store.withLock { $0.losesAnswerOf = ["aprobar", "estado"] }
        let request = try await phone.link.request(id: FakeService.request)
        await #expect(throws: (any Error).self) { try await phone.link.approve(request, permissions: [.routines], english: false) }
        phone.service.store.withLock { $0.losesAnswerOf = [] }
        #expect(try await phone.link.approve(request, permissions: everything, english: false))
        // Vale lo que se mandó la primera vez.
        #expect(phone.link.connections.map(\.permissions) == [[.routines]])
        #expect(phone.service.store.withLock { $0.connections.count } == 1)
    }

    @Test("Con otro asistente ya conectado, cancelar corta solo el nuevo y la copia de antes se queda")
    func declineKeepsTheOther() async throws {
        let phone = Phone()
        try await phone.connect()
        let first = try #require(phone.link.connections.first?.id)
        phone.service.store.withLock { $0.losesAnswerOf = ["aprobar", "estado"] }
        let request = try await phone.link.request(id: FakeService.request)
        await #expect(throws: (any Error).self) { try await phone.link.approve(request, permissions: everything, english: false) }
        #expect(phone.service.store.withLock { $0.connections.count } == 2)
        phone.service.store.withLock { $0.losesAnswerOf = [] }
        try await phone.link.reject(request)
        await phone.link.sync()
        #expect(phone.service.store.withLock { $0.connections.compactMap { $0["id"] } } == [first])
        #expect(phone.link.connections.map(\.id) == [first] && phone.keys != nil && phone.service.store.withLock { $0.pieces.count } == 9)
    }

    @Test("Cancelar con el sí en camino: aunque allá alcance a entrar, termina sin conexión")
    func declineInFlight() async throws {
        let phone = Phone()
        let arrived = AsyncStream<Void>.makeStream()
        phone.service.store.withLock { store in
            store.onApprove = {
                arrived.continuation.yield()
                Thread.sleep(forTimeInterval: 0.3)
            }
        }
        let request = try await phone.link.request(id: FakeService.request)
        let approving = Task { try await phone.link.approve(request, permissions: everything, english: false) }
        for await _ in arrived.stream { break }
        try await phone.link.reject(request)
        await #expect(throws: CancellationError.self) { try await approving.value }
        await phone.link.sync()
        expectNothingLeft(phone)
    }

    @Test("Cancelar mientras el sí espera a que termine un borrado: el sí ya no sale")
    func declineBeforeSending() async throws {
        let phone = Phone()
        try await phone.connect()
        phone.service.store.withLock { $0.offline = true }
        await #expect(throws: (any Error).self) { try await phone.link.disconnectAll() }
        phone.service.store.withLock { $0.offline = false }
        let request = try await phone.link.request(id: FakeService.request)
        let before = phone.service.routes().count { $0 == "aprobar" }
        let approving = Task { try await phone.link.approve(request, permissions: everything, english: false) }
        await Task.yield()
        try await phone.link.reject(request)
        await #expect(throws: CancellationError.self) { try await approving.value }
        #expect(phone.service.routes().count { $0 == "aprobar" } == before && phone.link.connections.isEmpty)
    }

    @Test("Borrar todo con un sí en duda también cierra la solicitud: no puede entrar después")
    func eraseInDoubt() async throws {
        let phone = Phone()
        phone.service.store.withLock { $0.losesAnswerOf = ["aprobar", "estado"] }
        let request = try await phone.link.request(id: FakeService.request)
        await #expect(throws: (any Error).self) { try await phone.link.approve(request, permissions: everything, english: false) }
        phone.service.store.withLock { $0.losesAnswerOf = []; $0.remembersRejected = true }
        try await phone.link.disconnectAll()
        #expect(phone.service.store.withLock { $0.rejected } == [FakeService.request])
        expectNothingLeft(phone)
    }

    /// Un iPhone que se cerró justo cuando el sí llegó al servicio y la respuesta todavía no salía.
    private func killed(_ phone: Phone) async throws -> AssistantLink {
        let saved = Mutex<Data?>(nil), suite = phone.suite, key = AssistantLink.storageKey
        phone.service.store.withLock { store in
            store.onApprove = { saved.withLock { $0 = UserDefaults(suiteName: suite)?.data(forKey: key) } }
        }
        // Sin quien le preste la copia: el primero no alcanza a subir nada.
        phone.link.host = nil
        try await phone.link.approve(phone.link.request(id: FakeService.request), permissions: [.routines], english: false)
        await phone.link.sync()
        let defaults = try #require(UserDefaults(suiteName: "asistentes.\(UUID().uuidString)"))
        defaults.set(try #require(saved.withLock { $0 }), forKey: AssistantLink.storageKey)
        let reopened = AssistantLink(base: FakeService.base, secrets: phone.secrets, defaults: defaults, session: phone.service.server.session, clock: { at(2026, 12, 28, 20) })
        reopened.host = phone.host
        return reopened
    }

    @Test("Si Cénit se cierra a la mitad del sí, al abrir se comprueba, queda conectado y se dice")
    func killedWhileApproving() async throws {
        let phone = Phone()
        let reopened = try await killed(phone)
        #expect(reopened.isChecking(.claude) && reopened.connections.isEmpty && reopened.unannounced == nil)
        phone.service.store.withLock { $0.offline = true }
        await reopened.retryPending()
        // Sin saberlo, ni conectado ni sin conectar, y nada sube.
        #expect(reopened.isChecking && !phone.service.routes().contains("copia"))
        phone.service.store.withLock { $0.offline = false }
        await reopened.retryPending()
        await reopened.sync()
        #expect(reopened.connections.map(\.permissions) == [[.routines]] && reopened.copiedAt != nil && !reopened.isChecking)
        let news = try #require(reopened.unannounced)
        #expect(news.client == .claude)
        // Desde ese aviso se puede quitar.
        try await reopened.reject(news)
        #expect(reopened.connections.isEmpty && reopened.unannounced == nil && phone.service.store.withLock { $0.connections.isEmpty && $0.pieces.isEmpty })
    }

    @Test("Si al abrir resulta que el sí no llegó, la solicitud se cierra y no queda nada")
    func killedBeforeArriving() async throws {
        let phone = Phone()
        let reopened = try await killed(phone)
        phone.service.store.withLock { $0.connections = []; $0.remembersRejected = true }
        await reopened.retryPending()
        #expect(phone.service.store.withLock { $0.rejected } == [FakeService.request])
        expectNothingLeft(phone, reopened)
    }

    @Test("Lo que se está comprobando se puede dejar sin conexión")
    func withdrawWhileChecking() async throws {
        let phone = Phone()
        let reopened = try await killed(phone)
        try await reopened.withdraw()
        expectNothingLeft(phone, reopened)
    }

    @Test("La primera conexión no se cruza con la vuelta que da Cénit al regresar de Face ID")
    func firstApproveWhileSyncing() async throws {
        let phone = Phone()
        let request = try await phone.link.request(id: FakeService.request)
        async let approved = phone.link.approve(request, permissions: everything, english: false)
        async let synced: Void = phone.link.sync()
        _ = try await (approved, synced)
        await phone.link.sync()
        #expect(phone.link.connections.count == 1 && phone.keys != nil && !phone.service.routes().contains("desconectar"))
    }

    @Test("Si el servicio dice que se permitió más, no sale nada de más ni entran propuestas")
    func serviceClaimsMore() async throws {
        let phone = Phone()
        try await phone.connect([.routines])
        let keys = try #require(phone.keys)
        let id = Data(repeating: 51, count: 16).base64URL
        let connection = try #require(phone.link.connections.first?.id)
        let sealed = try keys.seal(Data(#"{"tipo":"dia","rutina":"empuje","desde":1,"hasta":5}"#.utf8), at: "propuesta|\(id)")
        phone.service.store.withLock { store in
            store.connections[0]["permisos"] = "rutinas,historial,proponer"
            store.proposals = [(id, connection, sealed)]
        }
        for stamp in ["2", "3"] {
            phone.host.copyStamp = stamp
            await phone.link.sync()
        }
        let plan = Set(["indice", "semana", "programa", "rutinas"].map(keys.name))
        #expect(phone.service.store.withLock { Set($0.pieces.keys) } == plan)
        #expect(phone.host.seen.allSatisfy { $0.isEmpty })
        // Una conexión que la persona nunca aprobó se ve, para poder quitarla, y tampoco abre el historial.
        phone.service.store.withLock { $0.connections.append(["id": Data(repeating: 77, count: 16).base64URL, "permisos": "rutinas,historial"]) }
        phone.host.copyStamp = "4"
        await phone.link.sync()
        #expect(phone.link.connections.count == 2 && phone.service.store.withLock { Set($0.pieces.keys) } == plan)
    }

    @Test("Lo guardado por la versión anterior se lee completo y conserva sus permisos")
    func olderState() async throws {
        let phone = Phone()
        try await phone.connect()
        let saved = try #require(phone.defaults.data(forKey: AssistantLink.storageKey))
        var old = try #require(JSONSerialization.jsonObject(with: saved) as? [String: Any])
        old["granted"] = nil
        old["asked"] = nil
        phone.defaults.set(try JSONSerialization.data(withJSONObject: old), forKey: AssistantLink.storageKey)
        let updated = AssistantLink(base: FakeService.base, secrets: phone.secrets, defaults: phone.defaults, session: phone.service.server.session, clock: { at(2026, 12, 28, 20) })
        updated.host = phone.host
        #expect(updated.connections.count == 1)
        await updated.sync()
        #expect(phone.service.store.withLock { $0.pieces.count } == 9)
    }

    @Test("Una copia que quedó de antes de borrar la app se borra al abrir")
    func reinstalled() async throws {
        let phone = Phone()
        try await phone.connect()
        let clean = AssistantLink(base: FakeService.base, secrets: phone.secrets, defaults: UserDefaults(suiteName: "asistentes.\(UUID().uuidString)")!,
                                  session: phone.service.server.session, clock: { at(2026, 12, 28, 20) })
        await clean.sync()
        #expect(phone.keys == nil && phone.service.store.withLock { $0.pieces.isEmpty })
    }

    @Test("Si allá ya no hay nada, aquí tampoco queda llave ni conexión")
    func goneThere() async throws {
        let phone = Phone()
        try await phone.connect()
        phone.service.store.withLock { $0.connections = [] }
        await phone.link.sync()
        #expect(phone.link.connections.isEmpty && phone.keys == nil && !phone.link.isErasing)
    }

    @Test("Un reloj que estuvo adelantado no deja la cuenta en el futuro")
    func clockRecovers() async throws {
        let phone = Phone()
        try await phone.connect()
        phone.service.store.withLock { $0.fails = "reloj" }
        await phone.link.sync()
        #expect(phone.link.state.lastMoment == 0)
    }

    @Test("Solo habla por https; http nada más con la propia Mac, y sin dirección la función no existe")
    func onlyHTTPS() {
        let session = URLSession(configuration: .ephemeral)
        #expect(AssistantServiceClient(base: URL(string: "http://servicio.test")!, session: session) == nil)
        #expect(AssistantServiceClient(base: URL(string: "https://servicio.test")!, session: session) != nil)
        #expect(AssistantServiceClient(base: URL(string: "http://localhost:8787")!, session: session) != nil)
        #expect(!AssistantLink(base: nil, secrets: InMemorySecretStore(), defaults: UserDefaults(suiteName: "asistentes.\(UUID().uuidString)")!).isAvailable)
    }
}

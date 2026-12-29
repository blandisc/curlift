import Foundation
import Synchronization
import SwiftData
import CenitCore
import CenitTools
import CenitConnect

// Solo en compilaciones de demostración (Debug, o "Cénit muestra" con MUESTRA/VACIA); fuera de la app real.
#if DEBUG || MUESTRA || VACIA
/// `-cenitScreen tu-dias | asistente | asistente-conectar` con los datos del diseño: 3 días por semana (L, X y V), un cambio
/// propuesto (DeepSeek crea "Brazos" hace 5 min) y tres recientes (Siri movió Pierna al viernes ayer, Siri registró Rápido
/// el lunes y DeepSeek cambió press banca a 4 × 5, ya deshecho). Los cambios se hacen de verdad con la capa de herramientas,
/// así Aplicar, Descartar, Deshacer y Rehacer funcionan en la demo. DeepSeek conectado con su clave.
@MainActor
enum AssistantDemo {
    static let deepSeek = AgentActor.externalModel(provider: "DeepSeek", model: "deepseek-chat")

    static func prepare(context: ModelContext, today: Date) {
        let state = OnboardingState.current(in: context)
        state.daysPerWeek = 3
        state.plannedWeekdays = [1, 3, 5]
        try? context.save()
        seedChanges(context: context, today: today)
        ConnectorServices.use(connector())
    }

    private static func toolbox(_ context: ModelContext, actor: AgentActor, at date: Date) -> CenitToolbox {
        CenitToolbox(backend: SwiftDataToolBackend(context: context, app: nil, clock: FixedClock(now: date)), actor: actor)
    }

    static func seedChanges(context: ModelContext, today: Date) {
        let calendar = WeekPlan.calendar
        let at = { (days: Int, hour: Int) -> Date in
            let day = calendar.date(byAdding: .day, value: -days, to: calendar.startOfDay(for: today)) ?? today
            return calendar.date(bySettingHour: hour, minute: 10, second: 0, of: day) ?? day
        }
        // DeepSeek cambió press banca a 4 × 5 (el 15) y la persona lo deshizo.
        let bench = toolbox(context, actor: deepSeek, at: at(7, 19)).call("modificar_rutina", arguments: """
        {"rutina": "Empuje B", "cambios": [{"accion": "series", "ejercicio": "press banca", "series": [{"peso_kg": 102.5, "reps": 5, "veces": 4}]}]}
        """)
        if let id = changeID(bench) { try? PersistentAgentChangeLog(context: context).undo(id, now: at(7, 20)) }
        // Siri registró Rápido · 25 min el lunes.
        _ = toolbox(context, actor: CenitAgents.siri, at: at(3, 19)).call("registrar_sesion", arguments: """
        {"rutina": "Rápido", "inicio": "\(ToolCodec.day(at(3, 0), calendar: calendar))T07:30:00", "minutos": 25}
        """)
        // Siri movió Pierna al viernes, ayer.
        _ = toolbox(context, actor: CenitAgents.siri, at: at(1, 8)).call("mover_plan", arguments: #"{"rutina": "Pierna", "hasta": 5, "si_ocupado": "quitar"}"#)
        // DeepSeek propone Brazos hace 5 minutos.
        _ = toolbox(context, actor: deepSeek, at: today.addingTimeInterval(-5 * 60)).call("crear_rutina", arguments: """
        {"nombre": "Brazos", "tipo": "full", "dias": [5], "ejercicios": [
          {"ejercicio": "Curl con barra", "series": [{"peso_kg": 30, "reps": 10, "veces": 3}]},
          {"ejercicio": "Curl martillo", "series": [{"peso_kg": 14, "reps": 12, "veces": 3}]},
          {"ejercicio": "Tríceps en polea", "series": [{"peso_kg": 25, "reps": 12, "veces": 3}]},
          {"ejercicio": "Extensión de tríceps sobre la cabeza", "series": [{"peso_kg": 20, "reps": 12, "veces": 3}]}]}
        """)
    }

    /// Claude conectado y dos cambios que esperan: el peso de un ejercicio y el día de Pierna. Los guarda el mismo código
    /// que la app, así Aplicar y Descartar funcionan.
    static func prepareConnected(context: ModelContext, today: Date) {
        let config = URLSessionConfiguration.ephemeral
        config.protocolClasses = [OfflineDemoProtocol.self]
        let link = AssistantLink(base: URL(string: "https://cenit.example"), secrets: InMemorySecretStore(),
                                 defaults: UserDefaults(suiteName: "cenit.demo.asistentes.\(UUID().uuidString)") ?? .standard,
                                 session: URLSession(configuration: config))
        AssistantServices.use(link, clock: FixedClock(now: today))
        AssistantServices.confirmsOwner = { _ in .yes }
        let claude = AssistantConnection(id: "demo", client: .claude, permissions: AssistantPermission.allCases, created: today.addingTimeInterval(-3 * 86_400),
                                         lastUsed: today.addingTimeInterval(-5 * 60))
        // `-cenitClaude borrando | de-antes | quitando` (capturas): lo que se ve cuando falta cortar algo; `chatgpt`, quién pide conectarse.
        let state = LaunchFlags.string("cenitClaude")
        let none = state == "borrando" || state == "de-antes"
        link.show(none ? [] : [claude], copiedAt: none ? nil : today.addingTimeInterval(-20 * 60),
                  asking: AssistantRequest(id: "demo", client: state == "chatgpt" ? .chatgpt : .claude, publicKey: "demo", expires: today.addingTimeInterval(300)),
                  erasing: state == "borrando", leaving: state == "quitando" ? [claude.id] : [], orphaned: state == "de-antes")
        _ = AssistantProposals(context: context, now: today).review(proposals(context: context, today: today))
    }

    static func proposals(context: ModelContext, today: Date) -> [AssistantProposal] {
        var found: [AssistantProposal] = []
        let id = { (n: UInt8) in AssistantProposal.id(of: UUID(uuid: (n, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16))) }
        let add = { (n: UInt8, minutes: Double, change: AssistantProposal.Change) in
            found.append(.init(id: id(n), connection: "demo", client: .claude, created: today.addingTimeInterval(-minutes * 60),
                               expires: today.addingTimeInterval(6 * 86_400), change: change))
        }
        let routines = (try? context.fetch(FetchDescriptor<Routine>())) ?? []
        // El primero que no decida el programa (el de la demo trae press banca).
        let plan = AssistantPlan(context: context, now: today, leavesPhone: true)
        for push in routines.sorted(by: { ($0.key == Seed.pushKey ? 0 : 1, $0.key) < ($1.key == Seed.pushKey ? 0 : 1, $1.key) }) where found.isEmpty {
            let rows = plan.rows(of: push)
            if let position = rows.firstIndex(where: { row in !row.isFixed && row.sets.contains { $0.kind.isWorking && !$0.kind.isTimed && $0.weight > 0 } }) {
                let before = rows[position].sets.map(CopyShape.Serie.init)
                let after = before.map { serie in
                    var serie = serie
                    if serie.t != SetKind.warmup.rawValue { serie.k = rows[position].exercise.loadKind.equipment.next(above: serie.k) ?? serie.k }
                    return serie
                }
                add(1, 5, .sets(routine: push.key, exercise: rows[position].exercise.key, position: position + 1, before: before, after: after))
            }
        }
        if let legs = routines.first(where: { $0.name == "Pierna" }), let from = legs.weekdays.min(),
           let to = (1...7).first(where: { day in !routines.contains { $0.weekdays.contains(day) } }) {
            add(2, 4, .day(routine: legs.key, from: from, to: to))
        }
        return found
    }

    private static func changeID(_ result: String) -> UUID? {
        guard let object = try? JSONSerialization.jsonObject(with: Data(result.utf8)) as? [String: Any],
              let change = (object["resultado"] as? [String: Any])?["cambio"] as? [String: Any] else { return nil }
        return (change["id"] as? String).flatMap(UUID.init(uuidString:))
    }

    /// DeepSeek con su clave (en memoria), rutinas e historial permitidos y la prueba que funcionó en 0.8 s.
    static func isOffline(_ settings: ConnectorSettings) -> Bool {
        settings.session.configuration.protocolClasses?.first == OfflineDemoProtocol.self
    }

    static var interceptedRequests: Int { OfflineDemoProtocol.count.withLock { $0 } }

    static func connector() -> ConnectorSettings {
        let config = URLSessionConfiguration.ephemeral
        config.protocolClasses = [OfflineDemoProtocol.self]
        let settings = ConnectorSettings(secrets: InMemorySecretStore(), ledger: ConsentLedger(),
                                         storage: InMemoryConnectorConfigStorage(), session: URLSession(configuration: config))
        settings.select(.deepseek)
        try? settings.saveKey("sk-demo00000000004f2a")
        try? settings.setAllowed(.routines, true)
        try? settings.setAllowed(.history, true)
        settings.showTestResult(.succeeded(model: "deepseek-chat", seconds: 0.8))
        return settings
    }
}

/// El botón Probar de la demostración ejercita la ruta de error sin salir a la red.
private final class OfflineDemoProtocol: URLProtocol, @unchecked Sendable {
    static let count = Mutex(0)
    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
    override func startLoading() {
        Self.count.withLock { $0 += 1 }
        client?.urlProtocol(self, didFailWithError: URLError(.notConnectedToInternet))
    }
    override func stopLoading() {}
}
#endif

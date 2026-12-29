import Foundation
import LocalAuthentication
import CenitConnect

/// La única fábrica del enlace con Claude y ChatGPT.
///
/// - La app real: las llaves en el Llavero de este iPhone; lo demás (quién está conectado, cuándo fue la última copia) en
///   UserDefaults, sin llaves ni datos.
/// - Las demos y las pruebas: todo en memoria; nada sale a la red.
@MainActor
enum AssistantServices {
    /// Dónde vive el servicio. **Nil: la función no existe para nadie** (ni la fila de Ajustes, ni el enlace, ni la copia).
    /// Nunca se escribe en el código ni en git: al compilar se copia de un archivo local (`CURLIFT_DIRECCION`
    /// en `project.yml`). Sin ese archivo, nil.
    nonisolated static let address = address(from: Bundle.main.url(forResource: "asistentes", withExtension: "txt")
        .flatMap { try? String(contentsOf: $0, encoding: .utf8) })

    /// Solo «https://un.nombre»: con cualquier otra cosa, la función no se enseña.
    nonisolated static func address(from text: String?) -> URL? {
        guard let text = text?.trimmingCharacters(in: .whitespacesAndNewlines), let url = URL(string: text),
              url.scheme == "https", let host = url.host(), text == "https://\(host)" else { return nil }
        return url
    }

    private(set) static var link = memoryLink(base: nil)
    /// Quién le presta los datos al enlace (el enlace no lo retiene).
    private static var host: AssistantBridge?
    private static var retrying: Task<Void, Never>?

    static func configure(demo: Bool, testing: Bool, clock: any SessionClock) {
        guard !demo, !testing else { return use(memoryLink(base: nil), clock: clock) }
        use(AssistantLink(base: address, secrets: KeychainStore(service: AssistantLink.secretsService), defaults: .standard), clock: clock)
    }

    /// Para las pruebas y las demos: otro enlace.
    static func use(_ link: AssistantLink, clock: any SessionClock = SystemClock()) {
        let bridge = AssistantBridge(clock: clock)
        link.host = bridge
        host = bridge
        self.link = link
        keepTrying(link)
    }

    /// Los datos de este iPhone se borraron o se apartaron: nadie sigue leyendo la copia de afuera. Sin internet queda
    /// pendiente y se pide sola en cuanto haya.
    static func disconnectEverything() {
        let link = link
        link.declineAll()
        Task { try? await link.disconnectAll() }
    }

    /// Cortar, borrar o comprobar algo que quedó a medias, desde que Curlift abre y sin importar qué pantalla se ve: en la
    /// bienvenida (después de «Borrar todos mis datos») nadie más lo haría. Corre aparte: no frena la apertura.
    private static func keepTrying(_ link: AssistantLink) {
        retrying?.cancel()
        guard link.isAvailable else { return }
        retrying = Task(priority: .utility) { [weak link] in
            while !Task.isCancelled {
                await link?.retryPending()
                try? await Task.sleep(for: .seconds(15))
            }
        }
    }

    static func memoryLink(base: URL?) -> AssistantLink {
        AssistantLink(base: base, secrets: InMemorySecretStore(), defaults: UserDefaults(suiteName: "cenit.memoria.asistentes") ?? .standard)
    }

    /// Face ID, o el código del iPhone si no hay. Las pruebas ponen otro.
    static var confirmsOwner: @MainActor (_ reason: String) async -> OwnerCheck = OwnerCheck.system
}

/// Si quien tiene el iPhone es su dueño.
enum OwnerCheck: Hashable {
    case yes, no
    /// El iPhone no tiene código: cualquiera que lo agarre podría conectar un asistente. No se conecta.
    case noPasscode

    @MainActor
    static func system(_ reason: String) async -> OwnerCheck {
        let context = LAContext()
        var problem: NSError?
        guard context.canEvaluatePolicy(.deviceOwnerAuthentication, error: &problem) else {
            return problem?.code == LAError.passcodeNotSet.rawValue ? .noPasscode : .no
        }
        return (try? await context.evaluatePolicy(.deviceOwnerAuthentication, localizedReason: reason)) == true ? .yes : .no
    }
}

import Foundation
import CenitImport

/// Lo que puede salir mal al hablar con un proveedor, dicho de forma que la pantalla lo pueda explicar.
public enum ConnectError: Error, Hashable, Sendable {
    /// No hay proveedor elegido o no tiene clave.
    case notConfigured
    /// La URL del proveedor no es HTTPS (la clave viajaría sin cifrar).
    case insecureURL
    /// Falta el permiso de la persona para estos datos. No se mandó nada.
    case consentRequired(Set<DataCategory>)
    /// La clave no es válida, se revocó o no tiene acceso (401, 403).
    case invalidKey
    /// La cuenta no tiene saldo (402 de DeepSeek, `insufficient_quota` de OpenAI).
    case noCredit
    /// Se pasó el límite de uso (429). `retryAfter`: lo que pidió esperar el proveedor, si lo dijo.
    case rateLimited(retryAfter: TimeInterval?)
    /// Sin internet o no se llega al proveedor.
    case offline
    /// El proveedor tardó más que el tiempo límite.
    case timeout
    /// El proveedor falló o está saturado (5xx).
    case server(status: Int)
    /// El proveedor rechazó la petición (400, 404, 422: por ejemplo, el modelo no existe). Con su mensaje.
    case rejected(status: Int, message: String?)
    /// La respuesta no se pudo leer.
    case invalidResponse
    case cancelled

    /// Vale la pena intentar otra vez sola (con espera).
    public var isRetryable: Bool {
        switch self {
        case .rateLimited, .timeout, .server: true
        default: false
        }
    }

    /// Para Importar (`PlanReadError`).
    public var planReadError: PlanReadError {
        switch self {
        case .notConfigured, .insecureURL: .notConfigured
        case .consentRequired: .consentRequired
        case .invalidKey: .provider(.invalidKey)
        case .noCredit: .provider(.noCredit)
        case .rateLimited: .provider(.rateLimited)
        case .offline: .provider(.offline)
        case .timeout: .provider(.timeout)
        case .server: .provider(.unavailable)
        case .rejected: .provider(.rejected)
        case .invalidResponse, .cancelled: .modelFailed
        }
    }

    /// Una frase corta para la pantalla, en español o inglés.
    public func message(english: Bool = false) -> String {
        switch self {
        case .notConfigured: english ? "Choose a provider and save your key." : "Elige un proveedor y guarda tu clave."
        case .insecureURL: english ? "The address must start with https://." : "La dirección tiene que empezar con https://."
        case .consentRequired: english ? "Curlift needs your permission to send that data." : "Curlift necesita tu permiso para mandar esos datos."
        case .invalidKey: english ? "The key isn't valid. Check it or create a new one." : "La clave no es válida. Revísala o crea otra."
        case .noCredit: english ? "Your provider account has no credit left." : "Tu cuenta del proveedor no tiene saldo."
        case .rateLimited: english ? "Too many requests. Try again in a minute." : "Demasiadas peticiones. Intenta otra vez en un minuto."
        case .offline: english ? "No connection to the provider." : "No hay conexión con el proveedor."
        case .timeout: english ? "The provider took too long to answer." : "El proveedor tardó demasiado en contestar."
        case .server: english ? "The provider is having problems. Try again later." : "El proveedor tiene problemas. Intenta más tarde."
        case .rejected(_, let message):
            (english ? "The provider rejected the request" : "El proveedor rechazó la petición") + (message.map { ": \($0)" } ?? ".")
        case .invalidResponse: english ? "The provider's answer couldn't be read." : "No se pudo leer la respuesta del proveedor."
        case .cancelled: english ? "Cancelled." : "Cancelado."
        }
    }

    /// Lee el error de una respuesta HTTP que no fue 2xx.
    static func from(status: Int, body: Data, retryAfter: String?) -> ConnectError {
        let detail = ProviderErrorBody.read(body)
        switch status {
        case 401, 403: return .invalidKey
        case 402: return .noCredit
        case 429:
            if detail.code == "insufficient_quota" || detail.type == "insufficient_quota" { return .noCredit }
            return .rateLimited(retryAfter: retryAfter.flatMap(TimeInterval.init))
        case 408: return .timeout
        case 500...599: return .server(status: status)
        default: return .rejected(status: status, message: detail.message)
        }
    }

    /// Un error del sistema de red.
    static func from(_ error: any Error) -> ConnectError {
        if error is CancellationError { return .cancelled }
        guard let url = error as? URLError else { return .offline }
        switch url.code {
        case .timedOut: return .timeout
        case .cancelled: return .cancelled
        case .notConnectedToInternet, .networkConnectionLost, .cannotFindHost, .cannotConnectToHost, .dnsLookupFailed, .dataNotAllowed,
             .internationalRoamingOff, .callIsActive:
            return .offline
        case .secureConnectionFailed, .serverCertificateUntrusted, .serverCertificateHasBadDate, .serverCertificateNotYetValid,
             .serverCertificateHasUnknownRoot, .appTransportSecurityRequiresSecureConnection:
            return .insecureURL
        case .userAuthenticationRequired: return .invalidKey
        default: return .offline
        }
    }
}

/// `{"error": {"message": "...", "type": "...", "code": "..."}}` (OpenAI y DeepSeek).
struct ProviderErrorBody {
    var message: String?
    var type: String?
    var code: String?

    static func read(_ data: Data) -> ProviderErrorBody {
        guard let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return ProviderErrorBody() }
        let error = object["error"] as? [String: Any] ?? object
        var message = error["message"] as? String
        // El mensaje del proveedor puede traer pedazos de la clave ("Incorrect API key provided: sk-ab***"): se quita.
        if let text = message, let range = text.range(of: #"sk-[A-Za-z0-9_\-\*\.]+"#, options: .regularExpression) {
            message = text.replacingCharacters(in: range, with: "sk-…")
        }
        if let text = message, text.count > 160 { message = String(text.prefix(160)) + "…" }
        return ProviderErrorBody(message: message, type: error["type"] as? String, code: error["code"] as? String)
    }
}

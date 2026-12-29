import Foundation

/// Un proveedor con API tipo OpenAI (`POST <base>/chat/completions`). La llamada va del teléfono al proveedor con la clave
/// de la persona: Cénit no tiene servidor en medio.
public struct ConnectorProvider: Codable, Hashable, Sendable, Identifiable {
    public enum Kind: String, Codable, CaseIterable, Hashable, Sendable {
        case deepseek, openai, custom
    }

    public var kind: Kind
    /// El nombre que ve la persona ("DeepSeek").
    public var name: String
    /// La URL base, con la versión: `https://api.deepseek.com/v1`. A ella se le suma `chat/completions`.
    public var baseURL: URL
    /// El modelo que se usa.
    public var model: String
    /// Modelos sugeridos para elegir (el personalizado no trae).
    public var suggestedModels: [String]
    /// Dónde se saca la clave (para el texto de la pantalla).
    public var keysURL: URL?

    public init(kind: Kind, name: String, baseURL: URL, model: String, suggestedModels: [String] = [], keysURL: URL? = nil) {
        self.kind = kind
        self.name = name
        self.baseURL = baseURL
        self.model = model
        self.suggestedModels = suggestedModels
        self.keysURL = keysURL
    }

    public var id: String { consentKey }

    /// DeepSeek (`deepseek-chat` con herramientas; `deepseek-reasoner` piensa más y tarda más).
    public static let deepSeek = ConnectorProvider(
        kind: .deepseek, name: "DeepSeek", baseURL: URL(string: "https://api.deepseek.com/v1")!, model: "deepseek-chat",
        suggestedModels: ["deepseek-chat", "deepseek-reasoner"], keysURL: URL(string: "https://platform.deepseek.com/api_keys"))

    /// OpenAI. El modelo se puede cambiar en la pantalla.
    public static let openAI = ConnectorProvider(
        kind: .openai, name: "OpenAI", baseURL: URL(string: "https://api.openai.com/v1")!, model: "gpt-5-mini",
        suggestedModels: ["gpt-5-mini", "gpt-5", "gpt-4.1-mini"], keysURL: URL(string: "https://platform.openai.com/api-keys"))

    /// Uno propio (OpenRouter, Groq, un servidor en casa…): URL base y modelo.
    public static func custom(baseURL: URL, model: String, name: String? = nil) -> ConnectorProvider {
        ConnectorProvider(kind: .custom, name: name ?? baseURL.host() ?? "Personalizado", baseURL: baseURL, model: model)
    }

    /// Los preconfigurados, en el orden de la pantalla.
    public static let presets: [ConnectorProvider] = [.deepSeek, .openAI]

    /// `<base>/chat/completions`.
    public var chatURL: URL { baseURL.appending(path: "chat/completions") }

    /// La llave del permiso y de la clave: el preconfigurado por su tipo; el personalizado por su servidor (otro servidor
    /// es otro proveedor: no hereda permisos ni clave).
    public var consentKey: String {
        switch kind {
        case .deepseek, .openai: kind.rawValue
        case .custom: "custom:" + (baseURL.host()?.lowercased() ?? baseURL.absoluteString)
        }
    }

    /// La cuenta del Llavero donde vive su clave.
    public var keychainAccount: String { consentKey }

    /// El nombre que queda en el registro de agentes: "DeepSeek" y el modelo aparte.
    public var actorProvider: String { name }

    /// Solo HTTPS (la clave viaja en la cabecera). Se permite HTTP solo para un servidor en este mismo equipo.
    public var isSecure: Bool {
        if baseURL.scheme?.lowercased() == "https" { return true }
        guard baseURL.scheme?.lowercased() == "http", let host = baseURL.host()?.lowercased() else { return false }
        return host == "localhost" || host == "127.0.0.1" || host == "::1"
    }

    /// Admite `response_format: {"type": "json_object"}` (para pedir el bloque cenit-1 sin charla).
    public var supportsJSONMode: Bool { kind != .custom }
}

/// Lee una URL base escrita por la persona ("api.groq.com/openai/v1" → "https://api.groq.com/openai/v1").
public enum ProviderURL {
    public static func parse(_ text: String) -> URL? {
        var trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, !trimmed.contains(" ") else { return nil }
        if !trimmed.lowercased().hasPrefix("http://"), !trimmed.lowercased().hasPrefix("https://") { trimmed = "https://" + trimmed }
        while trimmed.hasSuffix("/") { trimmed.removeLast() }
        if trimmed.lowercased().hasSuffix("/chat/completions") { trimmed.removeLast("/chat/completions".count) }
        guard let url = URL(string: trimmed), url.host() != nil else { return nil }
        return url
    }
}

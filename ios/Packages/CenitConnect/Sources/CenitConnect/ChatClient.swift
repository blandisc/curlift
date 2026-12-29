import Foundation
import CenitTools

/// Quien manda una petición de Chat Completions. En la app, `OpenAICompatibleClient`; en las pruebas, el mismo cliente
/// sobre el servidor falso (`CenitConnectTesting`).
public protocol ChatCompleting: Sendable {
    func complete(_ request: ChatRequest) async throws(ConnectError) -> ChatResponse
    /// Lo mismo, mientras el modelo escribe: pedazos de texto y al final la respuesta completa.
    func stream(_ request: ChatRequest) -> AsyncThrowingStream<ChatStreamEvent, any Error>
}

/// Cuántas veces y con cuánta espera se reintenta lo que vale la pena reintentar (límite de uso, tiempo, 5xx, conexión
/// perdida). La espera crece al doble: 1 s, 2 s, 4 s… hasta `maxDelay`; si el proveedor dice cuánto esperar
/// (`Retry-After`), se respeta sin pasar de `maxDelay`.
public struct RetryPolicy: Hashable, Sendable {
    public var maxAttempts: Int
    public var baseDelay: TimeInterval
    public var maxDelay: TimeInterval

    public init(maxAttempts: Int = 3, baseDelay: TimeInterval = 1, maxDelay: TimeInterval = 8) {
        self.maxAttempts = max(1, maxAttempts)
        self.baseDelay = baseDelay
        self.maxDelay = maxDelay
    }

    public static let standard = RetryPolicy()
    public static let never = RetryPolicy(maxAttempts: 1)

    /// La espera antes del intento `attempt + 1` (el primero es 0).
    public func delay(after attempt: Int, error: ConnectError) -> TimeInterval {
        if case .rateLimited(let retryAfter?) = error { return min(maxDelay, max(0, retryAfter)) }
        return min(maxDelay, baseDelay * pow(2, Double(attempt)))
    }
}

/// El cliente de `/chat/completions` (OpenAI, DeepSeek y compatibles), con `URLSession`, del teléfono al proveedor.
///
/// - La clave va en `Authorization: Bearer …` y nunca se escribe en una bitácora ni en un error.
/// - Tiempo límite por intento (`timeout`) y reintento con espera (`retry`).
/// - `stream` lee los eventos `data:` (SSE) y arma la respuesta completa, también las llamadas a herramientas.
public struct OpenAICompatibleClient: ChatCompleting {
    public var provider: ConnectorProvider
    private let apiKey: String
    public var session: URLSession
    public var timeout: TimeInterval
    public var retry: RetryPolicy
    /// Cómo se espera entre intentos (las pruebas no esperan de verdad).
    public var sleep: @Sendable (TimeInterval) async throws -> Void

    public init(provider: ConnectorProvider, apiKey: String, session: URLSession = OpenAICompatibleClient.makeSession(),
                timeout: TimeInterval = 60, retry: RetryPolicy = .standard,
                sleep: @escaping @Sendable (TimeInterval) async throws -> Void = { try await Task.sleep(for: .seconds($0)) }) {
        self.provider = provider
        self.apiKey = apiKey
        self.session = session
        self.timeout = timeout
        self.retry = retry
        self.sleep = sleep
    }

    /// Una sesión efímera: sin caché en disco, sin cookies, sin credenciales guardadas.
    public static func makeSession() -> URLSession {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.waitsForConnectivity = false
        configuration.requestCachePolicy = .reloadIgnoringLocalCacheData
        return URLSession(configuration: configuration)
    }

    func urlRequest(_ request: ChatRequest) throws(ConnectError) -> URLRequest {
        guard provider.isSecure else { throw .insecureURL }
        guard !apiKey.isEmpty else { throw .notConfigured }
        var urlRequest = URLRequest(url: provider.chatURL, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: timeout)
        urlRequest.httpMethod = "POST"
        urlRequest.setValue("application/json", forHTTPHeaderField: "Content-Type")
        urlRequest.setValue(request.stream ? "text/event-stream" : "application/json", forHTTPHeaderField: "Accept")
        urlRequest.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
        do {
            urlRequest.httpBody = try request.body(defaultModel: provider.model)
        } catch {
            throw .invalidResponse
        }
        return urlRequest
    }

    public func complete(_ request: ChatRequest) async throws(ConnectError) -> ChatResponse {
        var request = request
        request.stream = false
        let urlRequest = try urlRequest(request)
        return try await withRetry { () throws(ConnectError) -> ChatResponse in
            let data: Data, response: URLResponse
            do {
                (data, response) = try await session.data(for: urlRequest)
            } catch {
                throw Self.networkError(error)
            }
            try Self.check(response, body: data)
            do {
                return try ChatResponse.decode(data)
            } catch {
                throw .invalidResponse
            }
        }
    }

    public func stream(_ request: ChatRequest) -> AsyncThrowingStream<ChatStreamEvent, any Error> {
        var streaming = request
        streaming.stream = true
        let request = streaming
        let client = self
        return AsyncThrowingStream { continuation in
            let task = Task {
                do throws(ConnectError) {
                    let urlRequest = try client.urlRequest(request)
                    // Se reintenta solo hasta que el proveedor acepta la petición (antes del primer pedazo).
                    let bytes = try await client.withRetry { () throws(ConnectError) -> URLSession.AsyncBytes in
                        let bytes: URLSession.AsyncBytes, response: URLResponse
                        do {
                            (bytes, response) = try await client.session.bytes(for: urlRequest)
                        } catch {
                            throw Self.networkError(error)
                        }
                        if let http = response as? HTTPURLResponse, !(200..<300).contains(http.statusCode) {
                            var body = Data()
                            do { for try await byte in bytes { body.append(byte) } } catch {}
                            throw ConnectError.from(status: http.statusCode, body: body,
                                                    retryAfter: http.value(forHTTPHeaderField: "Retry-After"))
                        }
                        return bytes
                    }
                    var accumulator = ChatStreamAccumulator()
                    do {
                        for try await line in bytes.lines {
                            guard let event = try accumulator.consume(line: line) else { continue }
                            continuation.yield(event)
                        }
                    } catch let error as ConnectError {
                        throw error
                    } catch {
                        throw Self.networkError(error)
                    }
                    continuation.yield(.finished(accumulator.response))
                    continuation.finish()
                } catch {
                    continuation.finish(throwing: error)
                }
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }

    // MARK: Reintentos

    func withRetry<T>(_ operation: () async throws(ConnectError) -> T) async throws(ConnectError) -> T {
        var attempt = 0
        while true {
            do throws(ConnectError) {
                if Task.isCancelled { throw ConnectError.cancelled }
                return try await operation()
            } catch {
                attempt += 1
                guard error.isRetryable, attempt < retry.maxAttempts else { throw error }
                do { try await sleep(retry.delay(after: attempt - 1, error: error)) } catch { throw .cancelled }
            }
        }
    }

    /// Un error de red; la conexión perdida a media petición se reintenta como un 5xx.
    static func networkError(_ error: any Error) -> ConnectError {
        if let url = error as? URLError, url.code == .networkConnectionLost { return .server(status: 0) }
        return ConnectError.from(error)
    }

    static func check(_ response: URLResponse, body: Data) throws(ConnectError) {
        guard let http = response as? HTTPURLResponse else { throw .invalidResponse }
        guard (200..<300).contains(http.statusCode) else {
            throw ConnectError.from(status: http.statusCode, body: body, retryAfter: http.value(forHTTPHeaderField: "Retry-After"))
        }
    }
}

/// Arma la respuesta completa con los pedazos del streaming (`data: {"choices": [{"delta": …}]}`), también las llamadas a
/// herramientas, que llegan en pedazos por `index`.
public struct ChatStreamAccumulator: Sendable {
    private var text = ""
    private var calls: [Int: (id: String, name: String, arguments: String)] = [:]
    private var finishReason: String?
    private var id: String?
    private var model: String?
    public private(set) var isDone = false

    public init() {}

    /// Lee una línea del flujo. Devuelve el pedazo de texto nuevo, si lo hay.
    public mutating func consume(line: String) throws(ConnectError) -> ChatStreamEvent? {
        let trimmed = line.trimmingCharacters(in: .whitespaces)
        guard trimmed.hasPrefix("data:") else { return nil }
        let payload = trimmed.dropFirst(5).trimmingCharacters(in: .whitespaces)
        if payload == "[DONE]" {
            isDone = true
            return nil
        }
        guard let data = payload.data(using: .utf8),
              let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { throw .invalidResponse }
        if let error = object["error"] as? [String: Any] {
            throw .rejected(status: 200, message: error["message"] as? String)
        }
        id = id ?? object["id"] as? String
        model = model ?? object["model"] as? String
        guard let choice = (object["choices"] as? [[String: Any]])?.first else { return nil }
        if let reason = choice["finish_reason"] as? String { finishReason = reason }
        guard let delta = choice["delta"] as? [String: Any] else { return nil }
        for call in delta["tool_calls"] as? [[String: Any]] ?? [] {
            let index = call["index"] as? Int ?? 0
            var current = calls[index] ?? (id: "", name: "", arguments: "")
            if let id = call["id"] as? String { current.id = id }
            if let function = call["function"] as? [String: Any] {
                if let name = function["name"] as? String { current.name += name }
                if let arguments = function["arguments"] as? String { current.arguments += arguments }
            }
            calls[index] = current
        }
        guard let piece = delta["content"] as? String, !piece.isEmpty else { return nil }
        text += piece
        return .text(piece)
    }

    public var response: ChatResponse {
        let toolCalls = calls.keys.sorted().compactMap { index -> OpenAITools.ToolCall? in
            guard let call = calls[index], !call.name.isEmpty else { return nil }
            return OpenAITools.ToolCall(id: call.id.isEmpty ? "call_\(index)" : call.id, name: call.name, arguments: call.arguments)
        }
        return ChatResponse(id: id, model: model,
                            message: ChatMessage(role: .assistant, content: text.isEmpty ? nil : text,
                                                 toolCalls: toolCalls.isEmpty ? nil : toolCalls),
                            finishReason: finishReason)
    }
}


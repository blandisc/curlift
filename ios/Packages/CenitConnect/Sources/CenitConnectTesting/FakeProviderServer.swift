import Foundation
import Synchronization

/// Un proveedor falso que contesta como OpenAI y DeepSeek, detrás de `URLProtocol`: **ninguna prueba sale a la red**.
///
/// Cada servidor tiene su propia `URLSession` (`session`), así las pruebas corren en paralelo sin mezclarse. Lo que no se
/// le pidió contestar falla como "sin internet". Guarda cada petición (cabeceras y cuerpo) para revisar qué salió.
///
/// ```swift
/// let server = FakeProviderServer()
/// server.enqueue(.text("Hola"), .toolCalls([("c1", "leer_rutinas", "{}")]))
/// let client = OpenAICompatibleClient(provider: .deepSeek, apiKey: "sk-prueba", session: server.session)
/// ```
public final class FakeProviderServer: Sendable {
    /// Una petición que llegó.
    public struct Recorded: Sendable {
        public var url: URL?
        public var method: String?
        public var headers: [String: String]
        public var body: Data

        /// El cuerpo como texto.
        public var bodyText: String { String(data: body, encoding: .utf8) ?? "" }
        /// El cuerpo como JSON.
        public var json: [String: Any]? {
            try? JSONSerialization.jsonObject(with: body) as? [String: Any]
        }
        /// Los mensajes del cuerpo (`role` y `content`).
        public var messages: [[String: String]] {
            guard let object = try? JSONSerialization.jsonObject(with: body) as? [String: Any],
                  let messages = object["messages"] as? [[String: Any]] else { return [] }
            return messages.map { message in
                var out: [String: String] = [:]
                for (key, value) in message { out[key] = (value as? String) ?? (value is NSNull ? "" : "\(value)") }
                return out
            }
        }
        /// Los nombres de las herramientas ofrecidas.
        public var toolNames: [String] {
            guard let object = try? JSONSerialization.jsonObject(with: body) as? [String: Any],
                  let tools = object["tools"] as? [[String: Any]] else { return [] }
            return tools.compactMap { ($0["function"] as? [String: Any])?["name"] as? String }
        }
    }

    /// Lo que contesta.
    public enum Reply: Sendable {
        /// Una respuesta HTTP con su cuerpo.
        case http(status: Int, body: String, headers: [String: String] = [:])
        /// Un flujo SSE: cada pedazo es una línea `data:` ya armada (ver `streamText`).
        case stream([String])
        /// Un error de red.
        case failure(URLError.Code)
    }

    public let id = UUID().uuidString
    private let replies = Mutex<[Reply]>([])
    private let handler = Mutex<(@Sendable (Recorded) -> Reply)?>(nil)
    private let recorded = Mutex<[Recorded]>([])

    public init() {
        FakeURLProtocol.register(self)
    }

    deinit { FakeURLProtocol.unregister(id) }

    /// Una sesión que solo habla con este servidor.
    public var session: URLSession {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [FakeURLProtocol.self]
        configuration.httpAdditionalHeaders = [FakeURLProtocol.header: id]
        return URLSession(configuration: configuration)
    }

    /// Las respuestas, en orden (una por petición).
    public func enqueue(_ replies: Reply...) { self.replies.withLock { $0.append(contentsOf: replies) } }

    /// Contesta con una función (después de la cola).
    public func respond(_ handler: @escaping @Sendable (Recorded) -> Reply) { self.handler.withLock { $0 = handler } }

    public var requests: [Recorded] { recorded.withLock { $0 } }
    public var requestCount: Int { recorded.withLock { $0.count } }

    func reply(to request: Recorded) -> Reply {
        recorded.withLock { $0.append(request) }
        if let next = replies.withLock({ $0.isEmpty ? nil : $0.removeFirst() }) { return next }
        if let handler = handler.withLock({ $0 }) { return handler(request) }
        return .failure(.notConnectedToInternet)
    }

    // MARK: Respuestas como las de OpenAI y DeepSeek

    static func json(_ object: Any) -> String {
        let data = (try? JSONSerialization.data(withJSONObject: object, options: [.sortedKeys, .withoutEscapingSlashes])) ?? Data()
        return String(data: data, encoding: .utf8) ?? "{}"
    }

    /// Una respuesta de texto.
    public static func text(_ text: String, model: String = "deepseek-chat") -> Reply {
        .http(status: 200, body: json([
            "id": "chatcmpl-1", "object": "chat.completion", "model": model,
            "choices": [["index": 0, "finish_reason": "stop", "message": ["role": "assistant", "content": text]]],
            "usage": ["prompt_tokens": 10, "completion_tokens": 5, "total_tokens": 15],
        ]))
    }

    /// Una respuesta que llama herramientas: `(id, nombre, argumentos JSON)`.
    public static func toolCalls(_ calls: [(String, String, String)], model: String = "deepseek-chat") -> Reply {
        .http(status: 200, body: json([
            "id": "chatcmpl-2", "object": "chat.completion", "model": model,
            "choices": [["index": 0, "finish_reason": "tool_calls", "message": [
                "role": "assistant", "content": NSNull(),
                "tool_calls": calls.map { ["id": $0.0, "type": "function", "function": ["name": $0.1, "arguments": $0.2]] },
            ] as [String: Any]]],
        ]))
    }

    /// Un error como lo manda el proveedor: `{"error": {"message", "type", "code"}}`.
    public static func error(_ status: Int, message: String, type: String? = nil, code: String? = nil,
                             headers: [String: String] = [:]) -> Reply {
        var error: [String: Any] = ["message": message]
        if let type { error["type"] = type }
        if let code { error["code"] = code }
        return .http(status: status, body: json(["error": error]), headers: headers)
    }

    /// DeepSeek: 401 "Authentication Fails".
    public static let invalidKey = error(401, message: "Authentication Fails (no such user)", type: "authentication_error",
                                         code: "invalid_request_error")
    /// DeepSeek: 402 "Insufficient Balance".
    public static let insufficientBalance = error(402, message: "Insufficient Balance", type: "unknown_error")
    /// OpenAI: 429 con `insufficient_quota`.
    public static let insufficientQuota = error(429, message: "You exceeded your current quota.", type: "insufficient_quota",
                                                code: "insufficient_quota")
    /// 429 de límite por minuto, con `Retry-After`.
    public static func rateLimited(retryAfter: Int = 2) -> Reply {
        error(429, message: "Rate limit reached", type: "requests", code: "rate_limit_exceeded", headers: ["Retry-After": "\(retryAfter)"])
    }
    /// DeepSeek: 503 "Server Overloaded".
    public static let overloaded = error(503, message: "Server Overloaded", type: "server_error")

    /// Un flujo SSE de texto en pedazos.
    public static func streamText(_ pieces: [String], model: String = "deepseek-chat") -> Reply {
        var lines = [chunk(["role": "assistant", "content": ""], model: model)]
        lines += pieces.map { chunk(["content": $0], model: model) }
        lines.append(chunk([:], finish: "stop", model: model))
        lines.append("data: [DONE]\n\n")
        return .stream(lines)
    }

    /// Un flujo SSE que llama una herramienta con los argumentos en pedazos.
    public static func streamToolCall(id: String, name: String, argumentPieces: [String], model: String = "deepseek-chat") -> Reply {
        var lines = [chunk(["role": "assistant", "content": NSNull(),
                            "tool_calls": [["index": 0, "id": id, "type": "function", "function": ["name": name, "arguments": ""]]]],
                           model: model)]
        lines += argumentPieces.map { chunk(["tool_calls": [["index": 0, "function": ["arguments": $0]]]], model: model) }
        lines.append(chunk([:], finish: "tool_calls", model: model))
        lines.append("data: [DONE]\n\n")
        return .stream(lines)
    }

    static func chunk(_ delta: [String: Any], finish: String? = nil, model: String) -> String {
        var choice: [String: Any] = ["index": 0, "delta": delta]
        choice["finish_reason"] = finish ?? NSNull()
        return "data: " + json(["id": "chatcmpl-s", "object": "chat.completion.chunk", "model": model, "choices": [choice]]) + "\n\n"
    }
}

/// El `URLProtocol` del servidor falso. Contesta todo lo de las sesiones de `FakeProviderServer`; lo que no reconoce falla
/// sin salir a la red.
final class FakeURLProtocol: URLProtocol, @unchecked Sendable {
    static let header = "X-Cenit-Servidor-Falso"

    private final class WeakServer: @unchecked Sendable {
        weak var server: FakeProviderServer?
        init(_ server: FakeProviderServer) { self.server = server }
    }

    private static let servers = Mutex<[String: WeakServer]>([:])

    static func register(_ server: FakeProviderServer) { servers.withLock { $0[server.id] = WeakServer(server) } }
    static func unregister(_ id: String) { _ = servers.withLock { $0.removeValue(forKey: id) } }

    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    private let stopped = Mutex(false)

    override func startLoading() {
        let id = request.value(forHTTPHeaderField: Self.header)
        guard let id, let server = Self.servers.withLock({ $0[id]?.server }) else {
            client?.urlProtocol(self, didFailWithError: URLError(.notConnectedToInternet))
            return
        }
        var headers = request.allHTTPHeaderFields ?? [:]
        headers.removeValue(forKey: Self.header)
        let recorded = FakeProviderServer.Recorded(url: request.url, method: request.httpMethod, headers: headers, body: Self.body(of: request))
        let reply = server.reply(to: recorded)
        let url = request.url ?? URL(string: "https://fake.invalid")!
        switch reply {
        case .failure(let code):
            client?.urlProtocol(self, didFailWithError: URLError(code))
        case .http(let status, let body, let extra):
            var fields = ["Content-Type": "application/json"]
            fields.merge(extra) { _, new in new }
            let response = HTTPURLResponse(url: url, statusCode: status, httpVersion: "HTTP/1.1", headerFields: fields)!
            client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
            client?.urlProtocol(self, didLoad: Data(body.utf8))
            client?.urlProtocolDidFinishLoading(self)
        case .stream(let lines):
            let response = HTTPURLResponse(url: url, statusCode: 200, httpVersion: "HTTP/1.1",
                                           headerFields: ["Content-Type": "text/event-stream"])!
            client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
            for line in lines where !stopped.withLock({ $0 }) { client?.urlProtocol(self, didLoad: Data(line.utf8)) }
            client?.urlProtocolDidFinishLoading(self)
        }
    }

    override func stopLoading() { stopped.withLock { $0 = true } }

    /// `URLSession` pasa el cuerpo como flujo: se lee entero.
    static func body(of request: URLRequest) -> Data {
        if let body = request.httpBody { return body }
        guard let stream = request.httpBodyStream else { return Data() }
        stream.open()
        defer { stream.close() }
        var data = Data()
        var buffer = [UInt8](repeating: 0, count: 4096)
        while stream.hasBytesAvailable {
            let count = stream.read(&buffer, maxLength: buffer.count)
            guard count > 0 else { break }
            data.append(buffer, count: count)
        }
        return data
    }
}

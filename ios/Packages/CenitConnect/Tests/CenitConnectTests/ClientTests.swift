import Testing
import Foundation
import CenitTools
@testable import CenitConnect
import CenitConnectTesting

/// Un cliente sobre el servidor falso que no espera de verdad entre intentos (anota cuánto habría esperado).
func makeClient(_ server: FakeProviderServer, provider: ConnectorProvider = .deepSeek, key: String = "sk-prueba-1234abcd",
                retry: RetryPolicy = .standard, waits: WaitLog = WaitLog()) -> OpenAICompatibleClient {
    OpenAICompatibleClient(provider: provider, apiKey: key, session: server.session, timeout: 5, retry: retry) { seconds in
        waits.add(seconds)
    }
}

final class WaitLog: @unchecked Sendable {
    private let lock = NSLock()
    private var values: [TimeInterval] = []
    func add(_ value: TimeInterval) { lock.withLock { values.append(value) } }
    var all: [TimeInterval] { lock.withLock { values } }
}

@Suite("Cliente tipo OpenAI (servidor falso)")
struct ClientTests {
    @Test("Texto: la petición va a <base>/chat/completions con la clave en la cabecera y el modelo del proveedor")
    func text() async throws {
        let server = FakeProviderServer()
        server.enqueue(FakeProviderServer.text("Hola"))
        let response = try await makeClient(server).complete(ChatRequest(messages: [.system("Eres útil"), .user("Hola")]))
        #expect(response.text == "Hola")
        #expect(response.finishReason == "stop")
        let request = try #require(server.requests.first)
        #expect(request.url?.absoluteString == "https://api.deepseek.com/v1/chat/completions")
        #expect(request.method == "POST")
        #expect(request.headers["Authorization"] == "Bearer sk-prueba-1234abcd")
        #expect(request.json?["model"] as? String == "deepseek-chat")
        #expect(request.json?["tools"] == nil)
        #expect(request.messages.map { $0["role"] } == ["system", "user"])
    }

    @Test("OpenAI: su URL, su modelo y el formato JSON cuando se pide")
    func openAI() async throws {
        let server = FakeProviderServer()
        server.enqueue(FakeProviderServer.text("{}", model: "gpt-5-mini"))
        _ = try await makeClient(server, provider: .openAI).complete(ChatRequest(messages: [.user("x")], jsonObject: true))
        let request = try #require(server.requests.first)
        #expect(request.url?.absoluteString == "https://api.openai.com/v1/chat/completions")
        #expect(request.json?["model"] as? String == "gpt-5-mini")
        #expect((request.json?["response_format"] as? [String: Any])?["type"] as? String == "json_object")
    }

    @Test("Herramientas: manda tools y tool_choice, y lee las llamadas")
    func toolCalls() async throws {
        let server = FakeProviderServer()
        server.enqueue(FakeProviderServer.toolCalls([("call_1", "leer_rutinas", #"{"tipo": "empuje"}"#)]))
        let request = ChatRequest(messages: [.user("¿Qué rutinas tengo?")], tools: OpenAITools.tools(only: [.leerRutinas]),
                                  toolChoice: .auto)
        let response = try await makeClient(server).complete(request)
        #expect(response.finishReason == "tool_calls")
        #expect(response.toolCalls.first?.function.name == "leer_rutinas")
        #expect(response.toolCalls.first?.function.arguments == #"{"tipo": "empuje"}"#)
        let sent = try #require(server.requests.first)
        #expect(sent.toolNames == ["leer_rutinas"])
        #expect(sent.json?["tool_choice"] as? String == "auto")
    }

    @Test("Una función forzada va como objeto en tool_choice")
    func forcedFunction() throws {
        let body = try ChatRequest(messages: [.user("x")], tools: OpenAITools.tools(only: [.leerSemana]),
                                   toolChoice: .function("leer_semana")).body(defaultModel: "m")
        let object = try #require(try JSONSerialization.jsonObject(with: body) as? [String: Any])
        let choice = try #require(object["tool_choice"] as? [String: Any])
        #expect((choice["function"] as? [String: Any])?["name"] as? String == "leer_semana")
    }

    @Test("Errores claros: clave inválida, sin saldo (DeepSeek y OpenAI), rechazo con su mensaje, sin red")
    func errors() async {
        let cases: [(FakeProviderServer.Reply, ConnectError)] = [
            (FakeProviderServer.invalidKey, .invalidKey),
            (FakeProviderServer.insufficientBalance, .noCredit),
            (FakeProviderServer.insufficientQuota, .noCredit),
            (FakeProviderServer.error(400, message: "Model Not Exist"), .rejected(status: 400, message: "Model Not Exist")),
            (.failure(.notConnectedToInternet), .offline),
        ]
        for (reply, expected) in cases {
            let server = FakeProviderServer()
            server.enqueue(reply)
            await #expect(throws: expected) { try await makeClient(server).complete(ChatRequest(messages: [.user("x")])) }
            // Lo que no se reintenta se pide una sola vez.
            #expect(server.requestCount == 1)
        }
    }

    @Test("El mensaje de error del proveedor no repite la clave")
    func errorMessageHidesKey() {
        let detail = ProviderErrorBody.read(Data(#"{"error": {"message": "Incorrect API key provided: sk-abc123***xyz. Check it."}}"#.utf8))
        #expect(detail.message?.contains("abc123") == false)
    }

    @Test("Límite de uso: espera lo que pide Retry-After y reintenta; al final dice rateLimited")
    func rateLimitRetries() async {
        let server = FakeProviderServer()
        server.enqueue(FakeProviderServer.rateLimited(retryAfter: 2), FakeProviderServer.rateLimited(retryAfter: 30),
                       FakeProviderServer.rateLimited(retryAfter: 2))
        let waits = WaitLog()
        await #expect(throws: ConnectError.rateLimited(retryAfter: 2)) {
            try await makeClient(server, waits: waits).complete(ChatRequest(messages: [.user("x")]))
        }
        #expect(server.requestCount == 3)
        // Retry-After se respeta sin pasar del máximo (8 s).
        #expect(waits.all == [2, 8])
    }

    @Test("Saturado (503) y tiempo agotado se reintentan con espera al doble y luego funcionan")
    func retryThenSucceed() async throws {
        let server = FakeProviderServer()
        server.enqueue(FakeProviderServer.overloaded, .failure(.timedOut), FakeProviderServer.text("listo"))
        let waits = WaitLog()
        let response = try await makeClient(server, waits: waits).complete(ChatRequest(messages: [.user("x")]))
        #expect(response.text == "listo")
        #expect(waits.all == [1, 2])
    }

    @Test("Sin clave o con HTTP no sale nada")
    func refusesBeforeSending() async {
        let server = FakeProviderServer()
        await #expect(throws: ConnectError.notConfigured) {
            try await makeClient(server, key: "").complete(ChatRequest(messages: [.user("x")]))
        }
        let insecure = ConnectorProvider.custom(baseURL: URL(string: "http://ejemplo.com/v1")!, model: "m")
        await #expect(throws: ConnectError.insecureURL) {
            try await makeClient(server, provider: insecure).complete(ChatRequest(messages: [.user("x")]))
        }
        #expect(server.requestCount == 0)
        #expect(ConnectorProvider.custom(baseURL: URL(string: "http://localhost:11434/v1")!, model: "m").isSecure)
    }

    @Test("Streaming: los pedazos de texto llegan en orden y al final la respuesta completa")
    func streamingText() async throws {
        let server = FakeProviderServer()
        server.enqueue(FakeProviderServer.streamText(["Sube ", "2.5 kg ", "hoy."]))
        var pieces: [String] = []
        var final: ChatResponse?
        for try await event in makeClient(server).stream(ChatRequest(messages: [.user("x")])) {
            switch event {
            case .text(let piece): pieces.append(piece)
            case .finished(let response): final = response
            }
        }
        #expect(pieces == ["Sube ", "2.5 kg ", "hoy."])
        #expect(final?.text == "Sube 2.5 kg hoy.")
        #expect(final?.finishReason == "stop")
        #expect(server.requests.first?.json?["stream"] as? Bool == true)
    }

    @Test("Streaming: una llamada a herramienta en pedazos se arma completa")
    func streamingToolCall() async throws {
        let server = FakeProviderServer()
        server.enqueue(FakeProviderServer.streamToolCall(id: "call_9", name: "leer_semana", argumentPieces: [#"{"fe"#, #"cha": "2026-10-22"}"#]))
        var final: ChatResponse?
        for try await event in makeClient(server).stream(ChatRequest(messages: [.user("x")])) {
            if case .finished(let response) = event { final = response }
        }
        let call = try #require(final?.toolCalls.first)
        #expect(call.id == "call_9")
        #expect(call.function.name == "leer_semana")
        #expect(call.function.arguments == #"{"fecha": "2026-10-22"}"#)
    }

    @Test("Streaming: un error antes del primer pedazo es claro")
    func streamingError() async {
        let server = FakeProviderServer()
        server.enqueue(FakeProviderServer.invalidKey)
        await #expect(throws: ConnectError.invalidKey) {
            for try await _ in makeClient(server).stream(ChatRequest(messages: [.user("x")])) {}
        }
    }

    @Test("Una URL escrita a mano se entiende")
    func providerURL() {
        #expect(ProviderURL.parse("api.groq.com/openai/v1/")?.absoluteString == "https://api.groq.com/openai/v1")
        #expect(ProviderURL.parse("https://openrouter.ai/api/v1/chat/completions")?.absoluteString == "https://openrouter.ai/api/v1")
        #expect(ProviderURL.parse("no es url") == nil)
        let custom = ConnectorProvider.custom(baseURL: URL(string: "https://openrouter.ai/api/v1")!, model: "x")
        #expect(custom.consentKey == "custom:openrouter.ai")
        #expect(custom.chatURL.absoluteString == "https://openrouter.ai/api/v1/chat/completions")
    }
}

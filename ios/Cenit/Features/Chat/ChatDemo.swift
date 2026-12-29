import Foundation
import SwiftData
import CenitCore
import CenitTools

// Solo en compilaciones de demostración (Debug, o "Cénit muestra" con MUESTRA/VACIA); fuera de la app real.
#if DEBUG || MUESTRA || VACIA
/// `-cenitScreen chat-vacio | chat-conversacion` con el diseño, sobre los datos de Tu asistente (`TuDemo`).
///
/// - `chat-vacio`: contesta "el modelo del iPhone" (con guion: el simulador no tiene el modelo funcional).
/// - `chat-conversacion`: contesta "DeepSeek" (rutinas e historial) con el guion del diseño, ya mandado: la pregunta, lo que
/// leyó (tu historial de press banca y tus récords), la respuesta y el cambio propuesto en Empuje B.
///
/// El guion llama las herramientas de verdad: la tarjeta queda en el registro y Aplicar o Descartar funcionan.
@MainActor
enum ChatDemo {
    static var question: String {
        AppLanguage.isEnglish ? "I'm stuck at 100 on bench. What do I do?" : "No paso de 100 en banca. ¿Qué hago?"
    }

    static var answer: String {
        AppLanguage.isEnglish
            ? "You've been at 100 × 6 for 3 sessions: the engine doesn't raise it because you don't reach 8 reps. I suggest a week of 4 × 5 with 102.5, then back to the 6 to 8 range."
            : "Llevas 3 sesiones en 100 × 6: el motor no te sube porque no llegas a 8 reps. Te propongo una semana de 4 × 5 con 102.5 y volver al rango de 6 a 8 después."
    }

    static var note: String {
        AppLanguage.isEnglish ? "Just this Thursday; then you go back to 6 to 8 reps" : "Solo este jueves; luego vuelves a 6 a 8 reps"
    }

    /// El turno del diseño: lee el historial y los récords de press banca, contesta y propone 4 × 5 con 102.5 kg.
    static var turn: ScriptedChatEngine.Turn {
        let change = """
        {"rutina": "Empuje B", "cambios": [{"accion": "series", "ejercicio": "press banca", \
        "series": [{"peso_kg": 102.5, "reps": 5, "veces": 4}]}], "nota": "\(note)"}
        """
        return ScriptedChatEngine.Turn(steps: [
            .call(.leerHistorial, arguments: #"{"ejercicio": "press banca", "limite": 6}"#),
            .call(.leerRecords, arguments: #"{"ejercicio": "press banca"}"#),
            .propose(.modificarRutina, arguments: change),
        ], reply: answer)
    }

    static let deepSeek = ChatSource.external(name: "DeepSeek", allowed: [.routines, .history])

    static func model(_ screen: DemoScreen, context: ModelContext, app: AppModel?) -> ChatModel {
        let backend = SwiftDataToolBackend(context: context, app: app)
        let conversation = screen == .chatConversacion
        let engine = ScriptedChatEngine(source: conversation ? deepSeek : .onDevice, backend: backend,
                                        actor: conversation ? AssistantDemo.deepSeek : CenitAgents.onDevice, turns: [turn])
        let model = ChatModel(engine: engine, context: context, now: { [weak app] in app?.now ?? .now })
        if conversation { Task { await model.send(question) } }
        return model
    }
}
#endif

extension DemoScreen {
    var isChat: Bool { self == .chatVacio || self == .chatConversacion }
}

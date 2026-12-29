import Foundation
import CenitCore

/// Quién redactó el texto.
public enum InsightSource: String, Hashable, Sendable {
    /// Plantilla determinista: siempre está y ya dice algo útil.
    case template
    /// Foundation Models en el teléfono.
    case localModel
    /// Un proveedor externo con la clave de la persona, solo con su permiso.
    case externalModel
    /// La implementación de prueba.
    case scripted
}

/// Un texto listo para mostrar y quién lo redactó.
public struct InsightText: Hashable, Sendable {
    public var text: String
    public var source: InsightSource

    public init(_ text: String, source: InsightSource) {
        self.text = text
        self.source = source
    }
}

/// Quien redacta. Devuelve nil cuando no puede (modelo no disponible, error, idioma no soportado): entonces manda la
/// plantilla. Nunca decide pesos: recibe lo que CenitCore ya decidió y lo dice con palabras.
public protocol InsightsProvider: Sendable {
    var source: InsightSource { get }

    /// Por qué sube, se mantiene o baja (de `ProgressionProposal.reason`). Una o dos frases.
    func progression(_ input: ProgressionInsightInput, context: InsightContext) async -> String?
    /// El resumen del Fin. Una o dos frases.
    func workoutSummary(_ input: WorkoutInsightInput, context: InsightContext) async -> String?
    /// La sugerencia de un estancamiento ya detectado (`StagnationRule`). Una frase.
    func stagnation(_ input: StagnationInsightInput, context: InsightContext) async -> String?
    /// Las claves elegidas de `input.candidates`, en orden. Lo que no esté en la biblioteca se descarta después.
    func alternatives(_ input: AlternativesInsightInput, context: InsightContext) async -> [String]?
    /// Notas rápidas cortas para hoy.
    func quickNotes(_ input: NotesInsightInput, context: InsightContext) async -> [String]?

    /// Prepara el modelo para lo que viene (carga y prefijo de instrucciones). No bloquea.
    func prewarm(_ kind: InsightKind, context: InsightContext) async
}

extension InsightsProvider {
    public func prewarm(_ kind: InsightKind, context: InsightContext) async {}
}

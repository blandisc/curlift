import Foundation
import CenitCore

/// Un error que entiende un agente: un código estable, el porqué en español y en inglés, el campo de la entrada y,
/// si sirve, opciones para corregir (por ejemplo, los ejercicios parecidos).
public struct ToolError: Error, Codable, Hashable, Sendable {
    /// entrada_invalida, no_encontrado, ejercicio_desconocido, ejercicio_ambiguo, rutina_desconocida, dia_ocupado,
    /// sesion_abierta, sin_sesion, sin_rutina_hoy, conflicto, no_se_puede_deshacer, herramienta_desconocida, json_invalido.
    public var codigo: String
    public var mensaje: String
    public var message: String
    public var campo: String?
    public var opciones: [String]?

    public init(_ codigo: String, mensaje: String, message: String, campo: String? = nil, opciones: [String]? = nil) {
        self.codigo = codigo
        self.mensaje = mensaje
        self.message = message
        self.campo = campo
        self.opciones = opciones
    }

    public static func invalid(_ campo: String, _ mensaje: String, _ message: String) -> ToolError {
        ToolError("entrada_invalida", mensaje: mensaje, message: message, campo: campo)
    }
}

/// Lo que la capa de herramientas necesita de la app: leer y guardar. La app lo implementa sobre SwiftData
/// (`SwiftDataToolBackend`); las pruebas del paquete, con uno en memoria.
///
/// La capa calcula los cambios (`AgentChange` con sus ediciones y su inverso); el backend solo los guarda en el registro y,
/// si quedan aplicados, los aplica. Así lo que se confirma, se aplica y se deshace es lo mismo.
@MainActor
public protocol CenitToolBackend: AnyObject {
    var now: Date { get }
    /// Con la semana desde el lunes.
    var calendar: Calendar { get }
    var unit: ToolUnit { get }

    /// La biblioteca (también lo oculto: el historial lo usa).
    func exercises() -> [ToolExercise]
    /// Sinónimos para empatar nombres (`LibraryCatalog.allAliases`).
    func exerciseAliases() -> [String: [String]]
    /// Las rutinas, en el orden en que se crearon.
    func routines() -> [ToolRoutine]
    /// Las sesiones terminadas, de la más vieja a la más nueva.
    func sessions() -> [SesionOut]
    func openSession() -> SesionAbiertaOut?
    func program() -> ProgramaOut?
    /// La semana que contiene `date`: lo que toca (con programa, lo que dice el programa) y lo hecho.
    func week(containing date: Date) -> LeerSemanaOutput

    /// Guarda el cambio en el registro (`PersistentAgentChangeLog`). Si quedó `applied`, primero lo aplica (todo o nada).
    func commit(_ change: AgentChange) throws(ToolError)
    /// Guarda en el registro un cambio que ya se aplicó por otro camino (empezar una sesión).
    func recordApplied(_ change: AgentChange)
    func changes() -> [AgentChange]
    func undo(_ id: UUID) throws(ToolError)
    /// La persona confirma un cambio propuesto: se aplica (todo o nada). Nunca lo llama un agente.
    func confirm(_ id: UUID) throws(ToolError)
    /// La persona lo rechaza: queda en el registro y no se toca nada.
    func reject(_ id: UUID)

    /// Abre la sesión de una rutina (como "Empezar" en Hoy). Falla con `sesion_abierta` si ya hay una.
    func startSession(routineID: String) throws(ToolError) -> SesionAbiertaOut
}

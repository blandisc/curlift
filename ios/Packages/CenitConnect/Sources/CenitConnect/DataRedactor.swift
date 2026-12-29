import Foundation
import CenitCore
import CenitTools
import CenitInsights

/// El filtro de lo que sale: con los permisos de un proveedor, decide qué herramientas se le ofrecen al modelo,
/// quita de cada respuesta lo que no tiene permiso y limpia las entradas de los textos de ayuda.
///
/// - **Rutinas y planes** (`routines`): `leer_rutinas`, `leer_programa`, `leer_cambios` y las que escriben rutinas o el plan.
/// - **Historial** (`history`): `leer_historial`, `leer_records`, `registrar_sesion`; `leer_semana` pide historial y rutinas.
/// - **Salud** (`health`): nunca tiene herramienta propia; va dentro del historial (`esfuerzo`, `kcal`, `pulso_medio`, el
///   `rpe` de las series hechas, `meta_kcal`). Sin ese permiso se quitan esas llaves de todo lo que sale.
/// - **Notas** (`nota`, `nota_en`): nunca salen, con ningún permiso. Son texto libre y ahí cabe cualquier cosa.
///
/// Una herramienta sin permiso **no se ofrece y no se ejecuta**: si el modelo la llama igual, recibe `sin_permiso` y no
/// se toca nada.
public struct DataRedactor: Hashable, Sendable {
    public var allowed: Set<DataCategory>

    public init(allowed: Set<DataCategory>) {
        self.allowed = allowed
    }

    /// Lo que pide cada herramienta para salir.
    public static func categories(for tool: CenitToolName) -> Set<DataCategory> {
        switch tool {
        case .leerRutinas, .leerPrograma, .leerCambios, .crearRutina, .modificarRutina, .moverPlan, .empezarSesion, .deshacerCambio:
            [.routines]
        case .leerHistorial, .leerRecords, .registrarSesion:
            [.history]
        case .leerSemana:
            [.routines, .history]
        }
    }

    public func permits(_ tool: CenitToolName) -> Bool { Self.categories(for: tool).isSubset(of: allowed) }

    /// Las herramientas que se le ofrecen al modelo, en el orden del catálogo.
    public var offeredTools: [CenitToolName] { CenitToolName.allCases.filter(permits) }

    /// Las llaves de salud que se quitan sin ese permiso. `rpe` solo en lo hecho (el RPE meta de una rutina es parte del plan).
    static let healthKeys: Set<String> = ["esfuerzo", "kcal", "meta_kcal", "pulso_medio", "pulso_maximo", "peso_corporal_kg"]
    static let noteKeys: Set<String> = ["nota", "nota_en"]
    static let historyTools: Set<CenitToolName> = [.leerHistorial, .leerRecords, .leerSemana, .registrarSesion]

    /// Lo que sale con la respuesta de una herramienta permitida.
    public func categoriesOfResult(_ tool: CenitToolName) -> Set<DataCategory> {
        var categories = Self.categories(for: tool)
        if allowed.contains(.health), Self.historyTools.contains(tool) { categories.insert(.health) }
        return categories
    }

    /// La respuesta de una herramienta, sin las notas ni lo que no tiene permiso. Nil si la herramienta no tiene permiso o si
    /// la respuesta no se entiende: lo que no se puede revisar no sale.
    public func redact(_ tool: CenitToolName, result: String) -> String? {
        guard permits(tool) else { return nil }
        guard let data = result.data(using: .utf8), let object = try? JSONSerialization.jsonObject(with: data) else { return nil }
        var keys = Self.noteKeys
        if !allowed.contains(.health) {
            keys.formUnion(Self.healthKeys)
            if Self.historyTools.contains(tool) { keys.insert("rpe") }
        }
        let cleaned = Self.strip(object, keys: keys)
        guard let out = try? JSONSerialization.data(withJSONObject: cleaned, options: [.sortedKeys, .withoutEscapingSlashes]) else {
            return nil
        }
        return String(data: out, encoding: .utf8)
    }

    static func strip(_ value: Any, keys: Set<String>) -> Any {
        if let object = value as? [String: Any] {
            var out: [String: Any] = [:]
            for (key, inner) in object where !keys.contains(key) { out[key] = strip(inner, keys: keys) }
            return out
        }
        if let array = value as? [Any] { return array.map { strip($0, keys: keys) } }
        return value
    }

    /// La respuesta para una herramienta sin permiso (el modelo la lee; no se tocó nada).
    public static func deniedResult(_ tool: CenitToolName) -> String {
        let missing = categories(for: tool).sorted().map(\.rawValue).joined(separator: ", ")
        let error: [String: Any] = [
            "ok": false,
            "error": [
                "codigo": "sin_permiso",
                "mensaje": "La persona no dio permiso para mandar estos datos (\(missing)). Pídele que lo active en Ajustes → Modelos y conectores.",
                "message": "The person hasn't allowed sending this data (\(missing)). Ask them to turn it on in Settings → Models and connectors.",
            ] as [String: Any],
        ]
        let data = (try? JSONSerialization.data(withJSONObject: error, options: [.sortedKeys])) ?? Data()
        return String(data: data, encoding: .utf8) ?? "{}"
    }

    // MARK: Textos de ayuda

    /// "Por qué sube": la vez pasada es historial.
    public func progression(_ input: ProgressionInsightInput) -> ProgressionInsightInput? {
        allowed.contains(.history) ? input : nil
    }

    /// El resumen del Fin: historial; sin salud, sin pulso, calorías ni esfuerzo.
    public func workoutSummary(_ input: WorkoutInsightInput) -> WorkoutInsightInput? {
        guard allowed.contains(.history) else { return nil }
        guard !allowed.contains(.health) else { return input }
        var input = input
        input.summary.health = nil
        input.summary.effort = nil
        return input
    }

    public func stagnation(_ input: StagnationInsightInput) -> StagnationInsightInput? {
        allowed.contains(.history) ? input : nil
    }

    /// Los sustitutos: la biblioteca es del plan y cuántas veces se hizo cada uno es historial.
    public func alternatives(_ input: AlternativesInsightInput) -> AlternativesInsightInput? {
        allowed.isSuperset(of: [.routines, .history]) ? input : nil
    }

    /// Las notas rápidas: la última serie es historial; sin salud, sin su RPE.
    public func quickNotes(_ input: NotesInsightInput) -> NotesInsightInput? {
        guard allowed.contains(.history) else { return nil }
        guard !allowed.contains(.health) else { return input }
        var input = input
        input.lastSet?.rpe = nil
        return input
    }
}

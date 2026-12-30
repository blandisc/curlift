import Foundation
import CenitCore

/// Un sustituto propuesto para un ejercicio: el ejercicio y el peso que toca (de `Substitute.suggest`).
struct Alternative: Identifiable, Hashable, Sendable {
    var key: String
    var name: String
    /// "Hammer · asiento 4".
    var equipment: String
    var loadKind: LoadKind
    var isBodyweight: Bool
    var suggestion: SubstituteSuggestion
    var timedSeconds: Int?

    var id: String { key }
}

/// Lo que se sabe del ejercicio que se quiere cambiar y del historial, para proponer sustitutos.
struct AlternativesRequest: Sendable {
    /// El ejercicio de la sesión.
    var original: CatalogEntry
    /// Lo que tocaba hoy en lo que falta (peso y reps de la primera serie pendiente de trabajo).
    var originalWeight: Double
    var targetReps: Int
    var reason: ReplaceReason
    /// Ejercicios que ya están hoy: no se proponen.
    var excluded: Set<String>
    /// Lo que hay en el gimnasio activo (`GymSetup.availableLoads`): lo que se puede hacer ahí va primero.
    var available: Set<LoadKind> = Set(LoadKind.allCases)
}

/// Un ejercicio de la biblioteca, como datos (sin SwiftData), con lo que dice el historial.
struct CatalogEntry: Hashable, Sendable {
    var key: String
    var name: String
    var equipment: String
    var muscle: MuscleGroup
    var loadKind: LoadKind
    var isBodyweight: Bool
    /// Series de trabajo de la última vez. Vacío: nunca.
    var lastSets: [SetPerformance]
    /// Veces que se ha hecho (sesiones).
    var sessions: Int
    /// Sus nombres en los dos idiomas, para buscarlo en cualquiera (`AddExerciseSheet.matcher`). Vacío: `name`.
    var nameES: String = ""
    var nameEN: String = ""
    var timedSeconds: Int?

    var lastTop: SetPerformance? { lastSets.max { ($0.weight, $0.reps) < ($1.weight, $1.reps) } }
}

/// Quien propone sustitutos al instante: la lista determinista desde la biblioteca (`CatalogAlternatives`). Después,
/// en la hoja Reemplazar, Foundation Models elige entre esos mismos candidatos según el motivo
/// (`SessionModel.refinedAlternatives`); nunca inventa un ejercicio. El peso siempre sale de `Substitute.suggest`
/// (reglas deterministas), nunca del modelo.
protocol AlternativesProvider: Sendable {
    func alternatives(for request: AlternativesRequest, catalog: [CatalogEntry]) -> [Alternative]
}

/// Lista determinista: mismo grupo muscular; primero lo que se puede hacer con el equipo del gimnasio activo (el catálogo no
/// trae patrón de movimiento, así que el orden es músculo principal + equipo que hay, y después el resto del mismo músculo)
/// y, dentro de eso, según el motivo: otra estación, una variante, algo guiado o lo que no necesita equipo.
struct CatalogAlternatives: AlternativesProvider {
    /// Hasta 8; la hoja enseña los primeros `ReplaceSheet.shown` y el resto con «Ver más».
    var limit = 8

    func alternatives(for request: AlternativesRequest, catalog: [CatalogEntry]) -> [Alternative] {
        ranked(for: request, catalog: catalog).prefix(limit).map { Self.alternative($0, request: request) }
    }

    /// Todos los candidatos de la biblioteca (mismo músculo, ni el original ni lo que ya está hoy), en el orden del motivo.
    /// De aquí elige el modelo.
    func ranked(for request: AlternativesRequest, catalog: [CatalogEntry]) -> [CatalogEntry] {
        let original = request.original
        let candidates = catalog.filter {
            $0.muscle == original.muscle && $0.key != original.key && !request.excluded.contains($0.key)
        }
        return candidates.sorted { a, b in
            let ra = [request.available.contains(a.loadKind) ? 0 : 1] + rank(a, request)
            let rb = [request.available.contains(b.loadKind) ? 0 : 1] + rank(b, request)
            return ra != rb ? ra.lexicographicallyPrecedes(rb) : a.name < b.name
        }
    }

    /// El sustituto con su peso (`Substitute.suggest`).
    static func alternative(_ entry: CatalogEntry, request: AlternativesRequest) -> Alternative {
        Alternative(key: entry.key, name: entry.name, equipment: entry.equipment, loadKind: entry.loadKind,
                    isBodyweight: entry.isBodyweight, suggestion: suggestion(for: entry, request: request),
                    timedSeconds: entry.timedSeconds)
    }

    /// Menor es mejor. Cada motivo pone primero lo suyo; luego lo que ya has hecho y las variantes del mismo movimiento.
    private func rank(_ entry: CatalogEntry, _ request: AlternativesRequest) -> [Int] {
        let original = request.original
        let sameLoad = entry.loadKind == original.loadKind ? 1 : 0
        let variant = Self.isVariant(entry.name, of: original.name) ? 0 : 1
        let done = entry.sessions > 0 ? 0 : 1
        switch request.reason {
        case .busy:
            // Otra estación del gimnasio: distinto equipo.
            return [sameLoad, done, variant]
        case .bored:
            // Algo de la misma familia que no se ha hecho últimamente.
            return [variant, entry.sessions, sameLoad]
        case .discomfort:
            // Recorrido guiado: máquina o polea.
            let guided = entry.loadKind == .machine || entry.loadKind == .cable ? 0 : 1
            return [guided, variant, done]
        case .noEquipment:
            // Lo que no necesita la estación: peso corporal, luego mancuernas.
            let free = entry.loadKind == .bodyweight ? 0 : entry.loadKind == .dumbbells ? 1 : 2
            return [free, variant, done]
        }
    }

    /// "Press inclinado en máquina" es variante de "Press inclinado": comparten las dos primeras palabras.
    static func isVariant(_ name: String, of original: String) -> Bool {
        let a = name.lowercased().split(separator: " ").prefix(2) // diseño: libre — se compara, no se muestra
        let b = original.lowercased().split(separator: " ").prefix(2)
        return !a.isEmpty && a == b
    }

    /// Proporción curada sustituto ÷ original por tipo de carga (mancuernas de 34 → barra de 62.5).
    static func curatedRatio(from: LoadKind, to: LoadKind) -> Double? {
        switch (from, to) {
        case (_, .bodyweight), (.bodyweight, _): nil
        case let (a, b) where a == b: 1
        case (.dumbbells, .barbell): 1.85
        case (.dumbbells, .machine): 1.75
        case (.dumbbells, .cable): 0.45
        case (.barbell, .dumbbells): 0.54
        case (.barbell, .machine): 0.95
        case (.barbell, .cable): 0.25
        case (.machine, .barbell): 1.05
        case (.machine, .dumbbells): 0.57
        case (.machine, .cable): 0.26
        case (.cable, .barbell): 4
        case (.cable, .dumbbells): 2.2
        case (.cable, .machine): 3.8
        default: nil
        }
    }

    static func suggestion(for entry: CatalogEntry, request: AlternativesRequest) -> SubstituteSuggestion {
        let original = request.original
        // Con barra, el peso anotado son los discos: las proporciones se sacan entre cargas totales, con la barra, y al
        // sustituto con barra se le quita al final (de mancuernas de 34, la barra lleva 42.5 en discos).
        let originalBar = original.loadKind.equipment.barWeight ?? 0
        let entryBar = entry.loadKind.equipment.barWeight ?? 0
        let input = SubstituteInput(
            targetReps: request.targetReps, originalWeight: request.originalWeight + originalBar, substituteHistory: entry.lastSets,
            originalOneRepMax: original.lastTop.map { estimatedOneRepMax(weight: $0.weight + originalBar, reps: $0.reps) },
            substituteOneRepMax: entry.lastTop.map { estimatedOneRepMax(weight: $0.weight + entryBar, reps: $0.reps) },
            curatedRatio: curatedRatio(from: original.loadKind, to: entry.loadKind))
        return Substitute.suggest(input, equipment: entry.loadKind.equipment, targetBar: entryBar)
    }
}

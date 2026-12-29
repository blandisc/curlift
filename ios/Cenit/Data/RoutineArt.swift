import Foundation
import CenitDesign

/// Las imágenes de las rutinas: Tensión: tejido en relieve, cada tema en el color de su tipo. Doce temas: los cinco tipos y
/// siete grupos musculares que se reconocen en el nombre de la rutina ("Pecho y tríceps" → pecho). Cada tema tiene dos
/// variantes, para que dos rutinas del mismo tipo no se vean iguales; la variante sale de la clave de la rutina, así no
/// cambia entre aperturas.
enum RoutineArt {
    /// Los grupos que se buscan en el nombre, en este orden (el primero que aparece gana).
    static let muscleThemes: [(theme: String, words: [String])] = [
        ("pecho", ["pecho", "chest", "pectoral"]),
        ("espalda", ["espalda", "back", "dorsal"]),
        ("hombros", ["hombro", "shoulder", "deltoid"]),
        ("brazos", ["brazo", "arm", "bícep", "bicep", "trícep", "tricep"]),
        ("gluteo", ["glúteo", "gluteo", "glute", "cadera"]),
        ("core", ["core", "abdomen", "abdominal", "abs"]),
        ("cardio", ["cardio", "hiit", "correr", "run", "condición", "conditioning"]),
    ]

    static let variants = 2

    /// El tema de una rutina: el grupo muscular de su nombre o, si no dice ninguno, su tipo.
    static func theme(name: String, type: TrainingType) -> String {
        let lowered = name.lowercased() // diseño: libre — se compara, no se muestra
        let words = lowered.split(whereSeparator: { !$0.isLetter }).map(String.init)
        for entry in muscleThemes where entry.words.contains(where: { word in words.contains { $0.hasPrefix(word) } }) {
            return entry.theme
        }
        return type.rawValue
    }

    /// 1 o 2, estable para la misma clave.
    static func variant(key: String) -> Int {
        key.unicodeScalars.reduce(0) { ($0 + Int($1.value)) % 1_000_003 } % variants + 1
    }

    static func hero(theme: String, key: String) -> String { "hero-\(theme)-\(variant(key: key))" }
    static func card(theme: String, key: String) -> String { "tarjeta-\(theme)-\(variant(key: key))" }
    /// La de un tipo sin rutina (inicio rápido, Fin).
    static func hero(_ type: TrainingType) -> String { "hero-\(type.rawValue)-1" }
}

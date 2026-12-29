import Foundation
import SwiftData
import CenitCore

/// Qué ejercicios van con dos mancuernas. Se anota lo que pesa una, se ve «2 × 20» y el volumen cuenta las dos
/// (`PairedLoad`). No son par: los de un brazo, las pesas rusas, balones y discos, y los que se hacen con una sola mancuerna
/// a dos manos (copa, pullover, hip thrust, sumo).
enum PairedDumbbells {
    static let single: Set<String> = [
        "db-pullover", "sumo-squat", "db-hip-thrust", "heel-elevated-goblet-squat", "deficit-sumo-squat",
        "single-db-front-raise", "db-overhead-extension", "goblet-squat", "db-goblet-squat", "side-bend",
    ]

    /// Por pierna, pero con una mancuerna en cada mano. Las reps van por lado y el peso es de dos.
    static let bothHandsPerLeg: Set<String> = [
        "lunge", "split-squat", "walking-lunge", "reverse-lunge", "curtsy-lunge", "step-up", "front-foot-elevated-split-squat",
        "deficit-reverse-lunge", "lateral-step-up", "b-stance-rdl",
    ]

    /// En qué series de un ejercicio de par se escribe «2×»: no en un drop, y por lado solo si van las dos manos cargadas.
    static func shows(in kind: SetKind, key: String) -> Bool {
        kind != .drop && (kind != .unilateral || bothHandsPerLeg.contains(key))
    }

    static func isPair(key: String, loadKind: LoadKind, isUnilateral: Bool, equipment: String) -> Bool {
        guard loadKind == .dumbbells, !isUnilateral || bothHandsPerLeg.contains(key), !single.contains(key) else { return false }
        let gear = equipment.lowercased()
        return !(gear.contains("rusa") || gear.contains("balón") || gear.contains("kettlebell") || gear.contains("ball")
            || gear.contains("disco") || gear.contains("plate"))
    }

    static func isPair(_ exercise: Exercise) -> Bool {
        isPair(key: exercise.key, loadKind: exercise.loadKind, isUnilateral: exercise.isUnilateral,
               equipment: exercise.equipment)
    }

    /// Al arrancar: le dice al dominio qué ejercicios suman doble.
    @MainActor static func register(context: ModelContext) {
        let all = (try? context.fetch(FetchDescriptor<Exercise>())) ?? []
        PairedLoad.register(Set(all.filter(isPair).map(\.key)))
    }
}

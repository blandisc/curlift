import Testing
import Foundation
import SwiftData
import CenitCore
import CenitDesign
import CenitFigures
@testable import Cenit

/// Las figuras del maniquí contra el catálogo: cada ejercicio sembrado (`Seed` y los del diseño en `LibraryCatalog`) tiene
/// su figura o está, a propósito, en la lista de excepciones con su motivo (y entonces muestra el pictograma de respaldo).
/// La biblioteca ampliada (`LibraryCatalog.more`) ganó su figura por tandas (`withFigure`) y desde el 22 nov 2026 la tiene
/// completa: el pictograma queda para los ejercicios propios y las excepciones.
@MainActor
@Suite("Figuras de ejercicio")
struct FigureCatalogTests {
    /// Los de la biblioteca ampliada que ya tienen figura. Tanda 1: los 35 más comunes en un gimnasio. Tanda 2: 33 que
    /// reutilizan una postura ya hecha. Tanda 3: 29 de core y cardio. Tanda 4: 39 de brazos, hombro, pecho y espalda. Tanda
    /// 5: 26 de pierna y glúteo, con lo que no queda ninguno pendiente. Tandas 6–9: Free Exercise DB. Un ejercicio nuevo de
    /// la biblioteca ampliada suma aquí su clave con su figura.
    static let withFigure: Set<String> = [
        // Pecho
        "smith-bench-press", "pec-deck", "incline-push-up", "knee-push-up",
        // Hombro
        "standing-db-shoulder-press", "seated-overhead-press", "arnold-press", "front-raise", "upright-row",
        // Brazos
        "db-curl", "alternating-db-curl", "ez-bar-curl", "preacher-curl", "cable-curl", "rope-pushdown", "db-skull-crusher",
        "close-grip-bench-press",
        // Espalda
        "chin-up", "wide-grip-pull-up", "close-grip-lat-pulldown", "seated-cable-row", "bent-over-db-row", "pendlay-row",
        "t-bar-row",
        // Pierna y glúteo
        "front-squat", "smith-squat", "db-squat", "sumo-deadlift", "db-romanian-deadlift", "good-morning", "walking-lunge",
        "leg-extension", "glute-bridge", "kettlebell-swing",
        // Core
        "hanging-knee-raise",
        // Tanda 2: pecho y hombro
        "wide-push-up", "diamond-push-up", "incline-cable-fly", "smith-shoulder-press", "barbell-front-raise",
        "cable-front-raise", "db-upright-row",
        // Tanda 2: brazos
        "single-arm-pushdown", "cable-hammer-curl", "incline-db-curl", "triceps-kickback",
        // Tanda 2: espalda
        "neutral-grip-pull-up", "neutral-grip-lat-pulldown", "reverse-grip-lat-pulldown", "single-arm-lat-pulldown",
        "machine-lat-pulldown", "straight-arm-pulldown", "reverse-grip-barbell-row", "chest-supported-row", "barbell-shrug",
        "db-shrug", "rack-pull", "db-deadlift",
        // Tanda 2: pierna, glúteo y core
        "bodyweight-squat", "sumo-squat", "barbell-lunge", "stiff-leg-deadlift", "single-leg-press", "leg-press-calf-raise",
        "single-leg-hip-thrust", "machine-hip-thrust", "lying-leg-raise", "sit-up",
        // Tanda 3: core
        "side-plank", "hollow-hold", "cable-crunch", "machine-crunch", "decline-crunch", "bicycle-crunch", "reverse-crunch",
        "v-up", "toes-to-bar", "ab-wheel", "russian-twist", "cable-woodchop", "pallof-press", "dead-bug", "bird-dog",
        "stomach-vacuum", "side-bend", "farmer-walk", "captains-chair-knee-raise",
        // Tanda 3: cardio
        "elliptical", "stair-climber", "battle-ropes", "mountain-climber", "jumping-jacks", "air-bike", "running", "walking",
        "cycling", "swimming",
        // Tanda 4: brazos
        "db-preacher-curl", "machine-curl", "bayesian-curl", "concentration-curl", "spider-curl", "zottman-curl",
        "reverse-curl", "wrist-curl", "reverse-wrist-curl", "dead-hang", "reverse-grip-pushdown", "db-overhead-extension",
        "cable-kickback-triceps", "bench-dip", "machine-triceps-extension", "machine-dip",
        // Tanda 4: hombro
        "machine-shoulder-press", "cable-lateral-raise", "machine-lateral-raise", "reverse-pec-deck", "cable-rear-delt-fly",
        "landmine-press", "push-press", "y-raise", "pike-push-up", "band-pull-apart", "cable-external-rotation",
        // Tanda 4: pecho
        "decline-db-press", "floor-press", "cable-chest-press", "high-cable-crossover", "db-pullover", "chest-dip",
        // Tanda 4: espalda
        "single-arm-cable-row", "meadows-row", "machine-high-row", "inverted-row", "back-extension", "superman",
        // Tanda 5: pierna y glúteo
        "box-squat", "pendulum-squat", "sissy-squat", "split-squat", "jump-squat", "wall-sit", "standing-leg-curl",
        "nordic-curl", "single-leg-rdl", "trap-bar-deadlift", "reverse-lunge", "lateral-lunge", "curtsy-lunge", "step-up",
        "hip-adduction", "hip-abduction", "seated-calf-raise", "single-leg-calf-raise", "box-jump", "sled-push",
        "power-clean", "db-thruster", "cable-hip-abduction", "cable-kickback", "machine-glute-kickback",
        "cable-pull-through",
        // Tanda 6 (Free Exercise DB): pecho
        "wide-grip-bench-press", "smith-decline-press", "decline-machine-press", "incline-cable-press",
        "decline-db-fly", "single-arm-cable-fly", "flat-cable-fly", "neutral-grip-db-press",
        "incline-neutral-db-press", "single-arm-db-press", "db-floor-press", "plate-press", "squeeze-press",
        "archer-push-up", "reverse-grip-bench-press", "trx-push-up",
        // Tanda 6: hombro
        "single-arm-db-shoulder-press", "behind-neck-press", "kettlebell-press", "seated-lateral-raise",
        "leaning-lateral-raise", "band-lateral-raise", "plate-front-raise", "incline-rear-delt-fly",
        "band-external-rotation", "cable-internal-rotation", "handstand-push-up", "cable-upright-row",
        "neutral-grip-shoulder-press", "band-face-pull", "band-shoulder-press", "z-press", "cuban-press",
        "turkish-get-up",
        // Tanda 7 (Free Exercise DB): espalda
        "assisted-pull-up", "band-assisted-pull-up", "scapular-pull-up", "behind-neck-pulldown", "barbell-pullover",
        "smith-row", "chest-supported-t-bar-row", "kettlebell-row", "renegade-row", "trx-row", "smith-shrug",
        "cable-shrug", "machine-shrug", "trap-bar-shrug",
        // Tanda 7: brazos
        "cross-body-hammer-curl", "incline-hammer-curl", "cable-preacher-curl", "high-cable-curl",
        "single-arm-cable-curl", "drag-curl", "wrist-roller", "plate-pinch", "behind-back-wrist-curl",
        "one-arm-db-overhead-extension", "barbell-overhead-extension", "cable-skull-crusher", "jm-press",
        "smith-close-grip-press",
        // Tanda 8 (Free Exercise DB): pierna y glúteo
        "smith-rdl", "smith-bulgarian-split-squat", "smith-hip-thrust", "smith-calf-raise", "donkey-calf-raise",
        "belt-squat", "pistol-squat", "glute-ham-raise", "reverse-hyperextension", "cable-hip-adduction",
        "quadruped-glute-kickback", "band-lateral-walk",
        // Tanda 9 (Free Exercise DB): abdomen, cuerpo completo y cardio
        "oblique-crunch", "heel-touch", "flutter-kicks", "bench-knee-tuck", "ball-crunch", "ball-knee-tuck",
        "landmine-rotation", "med-ball-slam", "wall-ball", "recumbent-bike",
        // Tanda 10: pecho y tríceps en cada equipo
        "iso-lateral-chest-press", "weighted-push-up", "clap-push-up", "band-chest-press", "band-chest-fly",
        "kb-floor-press", "v-bar-pushdown", "single-arm-cable-overhead-extension", "band-pushdown",
        "band-overhead-extension",
        // Tanda 12: hombro y trapecio alto
        "seated-front-raise", "alternating-front-raise", "single-db-front-raise", "ez-bar-front-raise",
        "band-front-raise", "single-arm-cable-front-raise", "cable-y-raise", "trx-y-raise", "seated-rear-delt-fly",
        "single-arm-cable-rear-delt-fly", "db-rear-delt-row", "ez-bar-upright-row", "smith-upright-row",
        "band-upright-row", "plate-loaded-shoulder-press", "cable-shoulder-press", "smith-behind-neck-press",
        "alternating-db-shoulder-press", "db-push-press", "elevated-pike-push-up", "behind-back-shrug",
        "incline-db-shrug",
        // Tanda 11: espalda, bíceps y antebrazo
        "negative-pull-up", "band-lat-pulldown", "single-arm-machine-row", "machine-low-row", "wide-grip-cable-row",
        "seal-row", "band-row", "machine-pullover", "machine-back-extension", "single-arm-machine-pulldown",
        "smith-deadlift", "kettlebell-deadlift", "gorilla-row", "band-curl", "seated-db-curl", "db-reverse-curl",
        "cable-reverse-curl", "ez-reverse-curl", "curl-21s", "trx-curl", "plate-curl", "alternating-hammer-curl",
        "db-wrist-curl", "db-reverse-wrist-curl",
        // Tanda 13: pierna y glúteo en cada equipo
        "pause-squat", "smith-front-squat", "landmine-squat", "kb-goblet-squat", "kb-sumo-squat", "cossack-squat",
        "reverse-hack-squat", "horizontal-leg-press", "single-leg-extension", "smith-lunge", "jumping-lunge",
        "broad-jump", "ball-leg-curl", "kb-rdl", "db-hip-thrust", "band-glute-kickback", "fire-hydrant",
        "band-hip-abduction", "clamshell", "side-lying-leg-raise", "copenhagen-plank", "db-calf-raise",
        "barbell-calf-raise", "bodyweight-calf-raise", "tibialis-raise",
        // Tanda 14: abdomen, cuerpo completo y cardio
        "plank-shoulder-tap", "plank-up-down", "weighted-plank", "weighted-crunch", "windshield-wipers", "toe-touch",
        "torso-rotation-machine", "hanging-oblique-knee-raise", "suitcase-carry", "kb-windmill", "barbell-thruster",
        "sled-pull", "bear-crawl", "ski-erg", "high-knees", "butt-kicks", "skater-jump", "boxing-bag", "hiking",
        // Tanda 15: variantes de agarre y postura de pecho, espalda, hombro y brazos
        "pause-bench-press", "feet-up-bench-press", "low-incline-db-press", "single-arm-incline-db-press",
        "alternating-db-bench-press", "single-arm-machine-chest-press", "single-arm-cable-chest-press",
        "close-grip-incline-press", "kneeling-single-arm-pulldown",
        "rope-straight-arm-pulldown", "reverse-grip-cable-row", "wide-grip-barbell-row", "reverse-grip-db-row",
        "feet-elevated-inverted-row", "snatch-grip-deadlift",
        "side-lying-lateral-raise", "side-lying-rear-delt-fly", "behind-back-cable-lateral-raise", "hammer-front-raise",
        "rope-front-raise", "wide-grip-upright-row", "rope-upright-row", "half-kneeling-landmine-press",
        "wide-grip-barbell-curl", "close-grip-barbell-curl", "ez-bar-cable-curl", "hammer-preacher-curl",
        "single-arm-high-cable-curl", "ez-bar-spider-curl", "ez-bar-skull-crusher", "incline-skull-crusher",
        "decline-skull-crusher", "ez-bar-overhead-extension", "tate-press", "cross-body-cable-extension",
        "feet-elevated-bench-dip", "assisted-dip",
        // Tanda 16: variantes de agarre y postura de pierna, glúteo y abdomen
        "low-bar-squat", "heel-elevated-goblet-squat", "leg-press-high-feet", "leg-press-low-feet",
        "leg-press-wide-stance", "wide-stance-squat", "smith-squat-feet-forward", "deficit-deadlift",
        "pause-deadlift", "deficit-sumo-squat", "front-foot-elevated-split-squat", "deficit-reverse-lunge",
        "lateral-step-up", "single-leg-lying-leg-curl", "single-leg-seated-leg-curl", "pause-hip-thrust", "frog-pump",
        "b-stance-hip-thrust", "b-stance-rdl", "lean-forward-hip-abduction", "glute-back-extension",
        "single-leg-box-squat", "feet-elevated-glute-bridge", "high-plank", "side-plank-hip-dip", "legs-up-crunch",
        "standing-cable-crunch", "plank-leg-raise", "low-to-high-woodchop", "half-kneeling-pallof-press",
        // Tanda 17: calentar y estirar
        "neck-side-stretch", "neck-flexion-stretch", "neck-rolls", "shoulder-rolls", "arm-circles", "arm-swings",
        "cross-body-shoulder-stretch", "band-dislocates", "wall-slide", "sleeper-stretch", "doorway-chest-stretch",
        "behind-back-chest-stretch", "overhead-triceps-stretch", "biceps-wall-stretch", "wrist-flexor-stretch",
        "wrist-extensor-stretch", "quadruped-wrist-rocks", "rack-lat-stretch", "standing-side-stretch",
        "upper-back-stretch", "child-pose", "cat-cow", "thread-the-needle", "open-book", "seated-spinal-twist",
        "lying-spinal-twist", "knee-to-chest-stretch", "cobra-stretch", "bench-thoracic-stretch",
        "foam-roller-thoracic-extension", "standing-torso-rotation", "standing-windmill", "scorpion-stretch",
        "kneeling-hip-flexor-stretch", "pigeon-stretch", "figure-four-stretch", "seated-glute-stretch",
        "standing-figure-four-stretch", "hip-90-90", "standing-hip-opener", "standing-knee-hug", "it-band-stretch",
        "standing-quad-stretch", "kneeling-quad-stretch", "side-lying-quad-stretch", "couch-stretch",
        "standing-hamstring-stretch", "seated-hamstring-stretch", "band-hamstring-stretch",
        "half-kneeling-hamstring-stretch", "butterfly-stretch", "frog-stretch", "standing-adductor-stretch",
        "straddle-stretch", "adductor-rock-back", "wall-calf-stretch", "wall-soleus-stretch", "step-calf-stretch",
        "band-calf-stretch", "ankle-mobility", "kneeling-shin-stretch", "worlds-greatest-stretch", "spiderman-lunge",
        "lunge-with-twist", "inchworm", "downward-dog", "leg-swing-front", "leg-swing-side", "frankenstein-walk",
        "deep-squat-hold", "carioca",
    ]

    private func catalog() throws -> [Exercise] {
        let context = try makeContext()
        LibraryCatalog.ensure(in: context)
        return try context.fetch(FetchDescriptor<Exercise>()).filter { !$0.isCustom }
    }

    /// Los de la biblioteca ampliada que todavía van con el pictograma.
    private var pending: Set<String> { Set(LibraryCatalog.more.map(\.key)).subtracting(Self.withFigure) }

    @Test func everySeededExerciseHasAFigureOrIsAnException() throws {
        let pending = pending
        let exercises = try catalog().filter { !pending.contains($0.key) }
        #expect(exercises.count == 50 + Self.withFigure.count)
        for exercise in exercises {
            let hasFigure = ExerciseArtwork.keysWithFigure.contains(exercise.key)
            let isException = ExerciseArtwork.keysWithoutFigure[exercise.key] != nil
            #expect(hasFigure != isException, "\(exercise.key): figura \(hasFigure), excepción \(isException)")
            #expect((exercise.artwork != nil) == hasFigure)
        }
    }

    /// Cada tanda es de la biblioteca ampliada y trae su figura.
    @Test func expandedLibraryBatchHasItsFigures() {
        let more = Set(LibraryCatalog.more.map(\.key))
        #expect(Self.withFigure.count == 35 + 33 + 29 + 39 + 26 + 35 + 29 + 12 + 10 + 10 + 22 + 24 + 25 + 19 + 30 + 38 + 71 - 3)   // 3 repetidos fuera
        #expect(Self.withFigure.isSubset(of: more), "\(Self.withFigure.subtracting(more)) no es de la biblioteca ampliada")
        #expect(Self.withFigure.isSubset(of: ExerciseArtwork.keysWithFigure),
                "\(Self.withFigure.subtracting(ExerciseArtwork.keysWithFigure)) no tiene figura")
    }

    /// Toda la biblioteca ampliada tiene figura (ninguno pendiente ni de excepción). El pictograma de respaldo sigue
    /// eligiendo su movimiento para los ejercicios propios y las excepciones.
    @Test func expandedLibraryHasNoPendingFigures() throws {
        #expect(pending.isEmpty, "\(pending) siguen con el pictograma: dibújalos y súmalos a `withFigure`")
        let more = Set(LibraryCatalog.more.map(\.key))
        let exercises = try catalog().filter { more.contains($0.key) }
        #expect(exercises.count == LibraryCatalog.more.count)
        for exercise in exercises {
            #expect(exercise.artwork != nil, "\(exercise.key) no tiene figura")
            #expect(ExerciseArtwork.keysWithoutFigure[exercise.key] == nil)
        }
        #expect(LibraryCatalog.pose(key: "chin-up", name: "Dominadas supinas", muscle: .back) == .pullUp)
        #expect(LibraryCatalog.pose(key: "close-grip-lat-pulldown", name: "Jalón con agarre cerrado", muscle: .back) == .pullUp)
        #expect(LibraryCatalog.pose(key: "preacher-curl", name: "Curl predicador", muscle: .biceps) == .row)
        #expect(LibraryCatalog.pose(key: "pec-deck", name: "Pec deck", muscle: .chest) == .press)
        #expect(LibraryCatalog.pose(key: "leg-extension", name: "Extensión de pierna", muscle: .legs) == .squat)
    }

    /// Lo que se queda con el pictograma, a propósito. Si cambia, cambia aquí y en `Ejercicios.sinFigura` de la herramienta.
    @Test func exceptionsAreTheKnownOnes() {
        #expect(Set(ExerciseArtwork.keysWithoutFigure.keys) == ["decline-press"])
        #expect(ExerciseArtwork.keysWithoutFigure.values.allSatisfy { !$0.isEmpty })
    }

    /// No hay figuras de más: toda clave con figura es de un ejercicio del catálogo, y son las 49 de la siembra más las
    /// 197 de la biblioteca ampliada.
    @Test func noOrphanFigures() throws {
        let keys = Set(try catalog().map(\.key))
        #expect(ExerciseArtwork.keysWithFigure.isSubset(of: keys))
        #expect(ExerciseArtwork.keysWithFigure.count == 49 + Self.withFigure.count)
    }

    @Test func customExercisesUseTheFallback() throws {
        let custom = Exercise(key: "bench-press-copy", name: "Mío", nameEN: "Mine", equipment: "", equipmentEN: "",
                              muscle: .chest, load: .barbell)
        custom.isCustom = true
        #expect(custom.artwork == nil)
    }

    /// Un ejercicio propio se ve igual en toda la app: ninguna pantalla pinta la figura sin el dibujo de respaldo.
    /// `ExerciseImage` directo solo donde ya se sabe el movimiento (`pose:`).
    @Test func everyScreenHasTheSameFallback() throws {
        let root = URL(filePath: #filePath).deletingLastPathComponent().deletingLastPathComponent().appending(path: "Cenit/Features")
        let files = try #require(FileManager.default.enumerator(at: root, includingPropertiesForKeys: nil))
        for case let file as URL in files where file.pathExtension == "swift" && file.lastPathComponent != "ExerciseFigures.swift" {
            let name = file.lastPathComponent
            for line in try String(contentsOf: file, encoding: .utf8).split(separator: "\n") where line.contains("ExerciseImage(size:") {
                #expect(line.contains("pose:") || line.contains("artwork: Figures.of(item.suggestedKey)"), "\(name): usa ExerciseThumb: \(line)")
            }
        }
    }
}

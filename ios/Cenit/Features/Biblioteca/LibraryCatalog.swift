import Foundation
import SwiftData
import CenitCore
import CenitDesign
import CenitImport

/// Lo que la Biblioteca suma al catálogo sembrado (`Seed.Catalog`): los ejercicios que dibuja el diseño (press declinado, en
/// máquina, en Smith, aperturas, lagartijas…), el grupo Cardio, los músculos secundarios, los sinónimos para buscar y las
/// indicaciones de la ficha ("Cómo se hace" y "Errores comunes").
///
/// Desde noviembre de 2026 suma también la biblioteca ampliada (`more`, en `Catalogo/`): ~200 ejercicios en total.
///
/// Se corre en cada arranque, después de `Seed.catalog` o `Seed.run`, y agrega una sola vez cada ejercicio (por clave): a
/// una instalación con datos le llegan los nuevos sin duplicar ni tocar los que ya tiene.
@MainActor
enum LibraryCatalog {
    /// Un ejercicio extra de la biblioteca.
    struct Extra: Sendable {
        var key: String
        var name: String
        var nameEN: String
        var muscle: MuscleGroup
        var load: LoadKind
        var secondary: [MuscleGroup] = []
        var measure: ExerciseMeasure = .weightAndReps
        /// Cada serie se hace con un lado y luego con el otro (`Exercise.isUnilateral`).
        var unilateral = false
        /// El equipo cuando la carga no lo dice ("Smith", "Barra Z", "Pesa rusa"). Nil: el de la carga.
        var equipment: String? = nil
        var equipmentEN: String? = nil
    }

    /// Los del diseño y la biblioteca ampliada.
    static let extras: [Extra] = canvas + more

    /// Con banda: la tensión no son kilos ni tu peso; se miden solo en reps, sin «Ayuda · Tu peso · Lastre». Incluye las
    /// dominadas asistidas con banda.
    static let bandKeys: Set<String> = Set(extras.filter {
        $0.key.hasPrefix("band-") || $0.key.contains("-band") || ($0.equipmentEN ?? "").localizedCaseInsensitiveContains("band")
    }.map(\.key))

    /// Los que dibuja el diseño.
    static let canvas: [Extra] = [
        Extra(key: "decline-press", name: "Press declinado", nameEN: "Decline bench press", muscle: .chest, load: .barbell,
              secondary: [.triceps, .shoulders]),
        Extra(key: "machine-chest-press", name: "Press en máquina", nameEN: "Machine chest press", muscle: .chest, load: .machine,
              secondary: [.triceps, .shoulders]),
        Extra(key: "smith-incline-press", name: "Press inclinado en Smith", nameEN: "Smith machine incline press", muscle: .chest,
              load: .machine, secondary: [.shoulders, .triceps], equipment: "Smith", equipmentEN: "Smith machine"),
        Extra(key: "db-fly", name: "Aperturas con mancuernas", nameEN: "Dumbbell fly", muscle: .chest, load: .dumbbells,
              secondary: [.shoulders]),
        Extra(key: "incline-db-fly", name: "Aperturas inclinadas", nameEN: "Incline dumbbell fly", muscle: .chest, load: .dumbbells,
              secondary: [.shoulders]),
        Extra(key: "push-up", name: "Lagartijas", nameEN: "Push-ups", muscle: .chest, load: .bodyweight,
              secondary: [.triceps, .shoulders], measure: .reps),
        Extra(key: "romanian-deadlift", name: "Peso muerto rumano", nameEN: "Romanian deadlift", muscle: .legs, load: .barbell,
              secondary: [.glutes, .back]),
        Extra(key: "hip-thrust", name: "Hip thrust", nameEN: "Hip thrust", muscle: .glutes, load: .barbell, secondary: [.legs]),
        Extra(key: "rear-delt-fly", name: "Pájaros", nameEN: "Rear delt fly", muscle: .shoulders, load: .dumbbells, secondary: [.back]),
        Extra(key: "skull-crusher", name: "Press francés", nameEN: "Skull crusher", muscle: .triceps, load: .barbell),
        Extra(key: "crunch", name: "Abdominales", nameEN: "Crunches", muscle: .core, load: .bodyweight, measure: .reps),
        Extra(key: "hanging-leg-raise", name: "Elevación de piernas colgado", nameEN: "Hanging leg raise", muscle: .core,
              load: .bodyweight, measure: .reps),
        Extra(key: "bike", name: "Bicicleta", nameEN: "Stationary bike", muscle: .cardio, load: .machine, measure: .time),
        Extra(key: "rowing-machine", name: "Remo ergómetro", nameEN: "Rowing machine", muscle: .cardio, load: .machine,
              secondary: [.back], measure: .time),
        Extra(key: "treadmill", name: "Caminadora", nameEN: "Treadmill", muscle: .cardio, load: .machine, measure: .time),
        Extra(key: "jump-rope", name: "Saltar la cuerda", nameEN: "Jump rope", muscle: .cardio, load: .bodyweight, measure: .time),
        Extra(key: "burpee", name: "Burpees", nameEN: "Burpees", muscle: .cardio, load: .bodyweight, secondary: [.legs, .chest],
              measure: .reps),
    ]

    /// Músculos secundarios de los ejercicios sembrados (cuentan como media serie).
    static let secondaries: [String: [MuscleGroup]] = [
        "bench-press": [.shoulders, .triceps], "incline-db-press": [.shoulders, .triceps], "dips": [.chest, .shoulders],
        "overhead-press": [.triceps], "db-shoulder-press": [.triceps], "lateral-raise": [], "face-pull": [.back],
        "pull-up": [.biceps], "barbell-row": [.biceps], "lat-pulldown": [.biceps], "db-row": [.biceps], "machine-row": [.biceps],
        "deadlift": [.legs, .glutes], "squat": [.glutes], "bulgarian-split-squat": [.glutes], "lunge": [.glutes],
        "leg-press": [.glutes], "hack-squat": [.glutes], "incline-machine-press": [.shoulders, .triceps],
        "incline-barbell-press": [.shoulders, .triceps], "feet-elevated-push-up": [.triceps, .shoulders],
        "db-bench-press": [.shoulders, .triceps], "goblet-squat": [.glutes], "cable-fly": [.shoulders], "low-cable-fly": [.shoulders],
        "leg-press-low-feet": [.glutes],
    ]

    /// Los que ayudaban mal en el catálogo, con lo que decían antes. En una biblioteca ya instalada se corrigen solo si
    /// siguen así: lo que cambió la persona se respeta. Todo press o lagartija suma a hombro y tríceps, todo peso muerto
    /// rumano a la espalda; los encogimientos no trabajan el hombro, ni el curl nórdico el glúteo.
    static let formerSecondaries: [String: [MuscleGroup]] = [
        "squeeze-press": [.triceps], "single-arm-db-press": [.triceps, .core], "trx-push-up": [.triceps, .core],
        "diamond-push-up": [.chest], "nordic-curl": [.glutes], "single-leg-rdl": [.glutes], "b-stance-rdl": [.glutes],
        "rope-straight-arm-pulldown": [.triceps, .core], "barbell-shrug": [.shoulders], "db-shrug": [.shoulders],
        "smith-shrug": [.shoulders], "cable-shrug": [.shoulders], "machine-shrug": [.shoulders], "trap-bar-shrug": [.shoulders],
        "behind-back-shrug": [.shoulders], "incline-db-shrug": [.shoulders],
    ]

    /// Calentar y estirar: se registran, pero no son series de fuerza y no cuentan por músculo.
    nonisolated static let mobilityKeys = Set(mobility.map(\.key))

    /// Qué catálogo quedó sembrado: la versión de la app que lo sembró y la del catálogo.
    static let seededKey = "catalogo.sembrado"
    /// Súbela si el catálogo cambia sin cambiar la versión de la app (las pruebas, una compilación local).
    static let catalogVersion = 12

    /// La marca de este catálogo: cambia con cada compilación de la app, así toda actualización vuelve a sembrar.
    static var seedStamp: String {
        let build = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "0"
        let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "0"
        return "\(version)-\(build)-\(catalogVersion)-\(extras.count)"
    }

    /// Una lectura fallida no equivale a una relación vacía. Primero se leen todas las relaciones
    /// que se van a modificar y solo al confirmar el guardado se avanza la versión.
    struct Storage {
        var routines: (ModelContext) throws -> [RoutineExercise] = { try $0.fetch(FetchDescriptor<RoutineExercise>()) }
        var history: (ModelContext) throws -> [WorkoutSet] = { try $0.fetch(FetchDescriptor<WorkoutSet>()) }
        var planned: (ModelContext) throws -> [RoutineSet] = { try $0.fetch(FetchDescriptor<RoutineSet>()) }
        var save: (ModelContext) throws -> Void = { try $0.save() }
    }

    @discardableResult
    static func seedAtLaunch(in context: ModelContext, defaults: UserDefaults = .standard) -> Bool {
        do {
            return try seedAtLaunch(in: context, defaults: defaults, storage: Storage())
        } catch {
            SaveProblems.current.report(error, target: nil, origin: #function)
            return false
        }
    }

    static func seedAtLaunch(in context: ModelContext, defaults: UserDefaults, storage: Storage) throws -> Bool {
        let stamp = seedStamp
        if defaults.string(forKey: seededKey) == stamp {
            let count = try context.fetchCount(FetchDescriptor<Exercise>())
            if count >= Set(extras.map(\.key)).count { return false }
            defaults.removeObject(forKey: seededKey)
        }
        try update(in: context, defaults: defaults, storage: storage, includeBase: true)
        defaults.set(stamp, forKey: seededKey)
        return true
    }

    static func ensure(in context: ModelContext) {
        do {
            try update(in: context, defaults: .standard, storage: Storage(), includeBase: false)
        } catch {
            SaveProblems.current.report(error, target: nil, origin: #function)
        }
    }

    static func reset(in context: ModelContext, defaults: UserDefaults, save: @escaping (ModelContext) throws -> Void) throws {
        try update(in: context, defaults: defaults, storage: Storage(save: save), includeBase: true)
    }

    private static func update(in context: ModelContext, defaults: UserDefaults, storage: Storage, includeBase: Bool) throws {
        var existing = try context.fetch(FetchDescriptor<Exercise>())
        let merge = existing.contains { !$0.isCustom && mergedInto[$0.key] != nil }
        let assisted = !defaults.bool(forKey: assistedKey)
        let items = merge ? try storage.routines(context) : []
        let sets = merge || assisted ? try storage.history(context) : []
        let planned = assisted ? try storage.planned(context) : []
        if includeBase {
            let base = Seed.Catalog(context: context, exercises: existing)
            let present = Set(existing.map(\.key))
            existing += base.all.values.filter { !present.contains($0.key) }
        }
        var all = existing
        var keys = Set(existing.map(\.key))
        // Lo de la persona gana: si ya tiene un ejercicio (propio o importado) con el mismo nombre, el del catálogo no se
        // agrega, ni en español ni en inglés.
        var names = Set(existing.flatMap { [nameKey($0.name), nameKey($0.nameEN)] }.filter { !$0.isEmpty })
        for extra in extras where !keys.contains(extra.key) {
            let own = [nameKey(extra.name), nameKey(extra.nameEN)].filter { !$0.isEmpty }
            if own.contains(where: names.contains) { continue }
            names.formUnion(own)
            let exercise = Exercise(key: extra.key, name: extra.name, nameEN: extra.nameEN,
                                    equipment: extra.equipment ?? LibraryText.equipment(extra.load, language: "es"),
                                    equipmentEN: extra.equipmentEN ?? LibraryText.equipment(extra.load, language: "en"),
                                    muscle: extra.muscle, load: extra.load,
                                    isBodyweight: extra.load == .bodyweight && extra.measure != .time)
            exercise.secondaryMuscles = extra.secondary
            exercise.measure = extra.measure
            exercise.isUnilateral = extra.unilateral
            context.insert(exercise)
            all.append(exercise)
            keys.insert(extra.key)
        }
        for exercise in existing where !exercise.isCustom && exercise.secondaryMusclesRaw.isEmpty {
            if let secondary = secondaries[exercise.key] { exercise.secondaryMuscles = secondary }
            if exercise.key == "plank" { exercise.measure = .time }
        }
        for exercise in existing where !exercise.isCustom && formerSecondaries[exercise.key] == exercise.secondaryMuscles {
            if let extra = extras.first(where: { $0.key == exercise.key }) { exercise.secondaryMuscles = extra.secondary }
        }
        if !defaults.bool(forKey: fixupsKey) { fixMeasures(in: existing) }
        applyRenames(to: existing)
        if merge { applyMerges(in: context, all: all, routineItems: items, sets: sets) }
        if assisted { applyAssisted(to: all, sets: sets, planned: planned) }
        if !defaults.bool(forKey: plateLoadsKey) { applyPlateLoads(to: existing) }
        try storage.save(context)
        for key in [fixupsKey, assistedKey, plateLoadsKey] where !defaults.bool(forKey: key) {
            defaults.set(true, forKey: key)
        }
    }

    /// Ejercicios del catálogo que se quitaron por repetidos, con el que se queda. Si un iPhone ya tenía el de antes, sus
    /// series y rutinas pasan al que se queda y el de antes se borra; si el que se queda no estaba, el de antes toma su
    /// clave y su nombre. Lo que la persona creó no se toca.
    nonisolated static let mergedInto: [String: String] = [
        "wide-grip-lat-pulldown": "lat-pulldown",
        "rear-delt-row": "wide-grip-barbell-row",
        "close-grip-db-press": "squeeze-press",
    ]

    private static func applyMerges(in context: ModelContext, all: [Exercise], routineItems: [RoutineExercise], sets: [WorkoutSet]) {
        let old = all.filter { !$0.isCustom && mergedInto[$0.key] != nil }
        for exercise in old {
            guard let newKey = mergedInto[exercise.key] else { continue }
            if let kept = all.first(where: { $0.key == newKey && !$0.isCustom }) {
                for item in routineItems where item.exercise === exercise { item.exercise = kept }
                for set in sets where set.exercise === exercise { set.exercise = kept }
                context.delete(exercise)
            } else {
                exercise.key = newKey
                if let extra = extras.first(where: { $0.key == newKey }) {
                    exercise.name = extra.name
                    exercise.nameEN = extra.nameEN
                }
            }
        }
    }

    /// Nombres en español que cambiaron en la revisión uno por uno de los 212 ejercicios, con el de antes. Si el ejercicio
    /// aún lleva el de antes, toma el nuevo; si la persona ya le puso otro, se respeta. El de antes sigue encontrándose en
    /// el buscador como sinónimo (`ExerciseAliases`).
    nonisolated static let renamedFrom: [String: String] = [
        "pec-deck": "Peck deck",
        "cable-hammer-curl": "Curl martillo en polea",
        "straight-arm-pulldown": "Pullover en polea",
        // Revisión de la biblioteca ampliada.
        "single-db-front-raise": "Elevación frontal con una mancuerna",
        "kneeling-single-arm-pulldown": "Jalón a un brazo de rodillas",
        "half-kneeling-pallof-press": "Press Pallof de rodillas",
        "band-assisted-pull-up": "Dominadas asistidas con liga",
        "standing-windmill": "Toques de pie cruzados",
        "plate-front-raise": "Elevación frontal con disco",
        "rope-front-raise": "Elevación frontal con cuerda en polea",
        "single-arm-cable-front-raise": "Elevación frontal a un brazo en polea",
        "leaning-lateral-raise": "Elevación lateral inclinado",
        "side-lying-lateral-raise": "Elevación lateral acostado de lado",
        "behind-back-cable-lateral-raise": "Elevación lateral en polea por detrás",
        "smith-bulgarian-split-squat": "Zancada búlgara en Smith",
        "deficit-reverse-lunge": "Zancada hacia atrás con déficit",
        "lunge-with-twist": "Zancada con giro",
        "spiderman-lunge": "Zancada Spiderman",
        "smith-lunge": "Zancadas en Smith",
        "glute-ham-raise": "Curl femoral en GHD",
        "worlds-greatest-stretch": "Zancada con rotación torácica",
    ]

    static func applyRenames(to existing: [Exercise]) {
        for exercise in existing where !exercise.isCustom && renamedFrom[exercise.key] == exercise.name {
            if let name = extras.first(where: { $0.key == exercise.key })?.name { exercise.name = name }
        }
    }

    // MARK: Ajustes del catálogo

    /// Los que se miden con peso y tiempo.
    nonisolated static let weightAndTimeKeys: Set<String> = ["farmer-walk", "sled-push"]
    /// Los de la siembra que se hacen de un lado a la vez y no venían marcados.
    nonisolated static let unilateralKeys: Set<String> = ["bulgarian-split-squat", "lunge", "db-row"]
    static let fixupsKey = "catalogo.ajustes.g4-g7"

    /// Las máquinas asistidas: el peso es la ayuda, con signo. −25 es la máquina que te ayuda, 0 es tu peso y +10 es lastre;
    /// menos ayuda es más mérito (y récord).
    nonisolated static let assistedKeys: Set<String> = ["assisted-dip", "assisted-pull-up"]
    static let assistedKey = "catalogo.asistidos-con-signo"

    /// Una sola vez, los dos asistidos pasan a «con tu peso» y lo que ya tenían guardado como ayuda positiva (25 = la
    /// máquina te quitaba 25) queda como −25, en las series hechas y en las rutinas. Así el historial dice lo mismo que
    /// antes y nada se lee como lastre.
    private static func applyAssisted(to all: [Exercise], sets: [WorkoutSet], planned: [RoutineSet]) {
        let exercises = all.filter { !$0.isCustom && assistedKeys.contains($0.key) }
        guard !exercises.isEmpty else { return }
        for exercise in exercises {
            exercise.loadKindRaw = LoadKind.bodyweight.rawValue
            exercise.isBodyweight = true
        }
        let isAssisted: (Exercise?) -> Bool = { ex in ex.map { e in exercises.contains { $0 === e } } ?? false }
        for set in sets where isAssisted(set.exercise) {
            if set.weight > 0 { set.weight = -set.weight }
            if set.targetWeight > 0 { set.targetWeight = -set.targetWeight }
        }
        for set in planned where isAssisted(set.item?.exercise) {
            if set.weight > 0 { set.weight = -set.weight }
        }
    }

    /// Con un disco en las manos (curl, elevaciones, press Svend, giros rusos): el peso es el disco, no lastre sobre tu
    /// peso. Venían como «con tu peso» y salían con «+».
    nonisolated static let plateKeys: Set<String> = ["plate-curl", "plate-front-raise", "plate-press", "russian-twist"]
    static let plateLoadsKey = "catalogo.discos-no-son-tu-peso"

    /// Una sola vez, los de disco que ya estaban pasan a carga de mancuerna. Lo guardado (el disco) se queda.
    private static func applyPlateLoads(to existing: [Exercise]) {
        for exercise in existing where !exercise.isCustom && plateKeys.contains(exercise.key)
            && exercise.loadKind == .bodyweight {
            exercise.loadKindRaw = LoadKind.dumbbells.rawValue
            exercise.isBodyweight = false
            exercise.equipment = "Disco"
            exercise.equipmentEN = "Plate"
        }
    }

    /// Una sola vez por instalación: marca lo que ya estaba en la biblioteca. Si después la persona lo cambia desde la
    /// ficha, se respeta. Lo nuevo llega marcado desde la siembra y el catálogo.
    static func applyFixups(to existing: [Exercise], defaults: UserDefaults = .standard) {
        guard !defaults.bool(forKey: fixupsKey) else { return }
        fixMeasures(in: existing)
        defaults.set(true, forKey: fixupsKey)
    }

    private static func fixMeasures(in existing: [Exercise]) {
        for exercise in existing where !exercise.isCustom {
            if weightAndTimeKeys.contains(exercise.key), exercise.measure == .time { exercise.measure = .weightAndTime }
            if unilateralKeys.contains(exercise.key) { exercise.isUnilateral = true }
        }
    }

    /// Los mismos ajustes de una sola vez, para un respaldo hecho antes de ellos. En este iPhone ya corrieron (al instalar),
    /// así que `ensure` no los repite: sin esto, 25 kg de ayuda en la máquina volvían como 25 kg de lastre y un récord falso.
    static func upgrade(_ backup: CenitBackup) -> CenitBackup {
        guard backup.formatVersion < 3 else { return backup }
        var result = backup
        let signed = Set(backup.workouts.flatMap(\.sets).filter { $0.weight < 0 }.compactMap(\.exerciseKey))
        var assisted: Set<String> = []
        for i in result.exercises.indices where !result.exercises[i].isCustom {
            let key = result.exercises[i].key
            if backup.formatVersion < 2 {
                if weightAndTimeKeys.contains(key), result.exercises[i].measureRaw == ExerciseMeasure.time.rawValue {
                    result.exercises[i].measureRaw = ExerciseMeasure.weightAndTime.rawValue
                }
                if unilateralKeys.contains(key) { result.exercises[i].isUnilateral = true }
            }
            let isBodyweight = result.exercises[i].loadKindRaw == LoadKind.bodyweight.rawValue
            // Con alguna ayuda ya en negativo, el respaldo es de después del ajuste.
            if assistedKeys.contains(key), !isBodyweight, !signed.contains(key) {
                result.exercises[i].loadKindRaw = LoadKind.bodyweight.rawValue
                result.exercises[i].isBodyweight = true
                assisted.insert(key)
            }
            if plateKeys.contains(key), isBodyweight {
                result.exercises[i].loadKindRaw = LoadKind.dumbbells.rawValue
                result.exercises[i].isBodyweight = false
                result.exercises[i].equipment = "Disco"
                result.exercises[i].equipmentEN = "Plate"
            }
        }
        guard !assisted.isEmpty else { return result }
        func isAssisted(_ key: String?) -> Bool { key.map { assisted.contains($0) } ?? false }
        func help(_ weight: Double) -> Double { weight > 0 ? -weight : weight }
        for w in result.workouts.indices {
            for s in result.workouts[w].sets.indices where isAssisted(result.workouts[w].sets[s].exerciseKey) {
                result.workouts[w].sets[s].weight = help(result.workouts[w].sets[s].weight)
                result.workouts[w].sets[s].targetWeight = help(result.workouts[w].sets[s].targetWeight)
            }
        }
        for r in result.routines.indices {
            for i in result.routines[r].items.indices where isAssisted(result.routines[r].items[i].exerciseKey) {
                for s in result.routines[r].items[i].sets.indices {
                    result.routines[r].items[i].sets[s].weight = help(result.routines[r].items[i].sets[s].weight)
                }
            }
        }
        return result
    }

    private static func nameKey(_ name: String) -> String {
        name.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: nil)
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }

    // MARK: Pictograma

    /// El movimiento del pictograma provisional.
    nonisolated static func pose(key: String, name: String, muscle: MuscleGroup) -> ExercisePose {
        if ["pull-up", "lat-pulldown", "hanging-leg-raise"].contains(key) || pullUpKeys.contains(key) { return .pullUp }
        let folded = name.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: nil)
        if folded.contains("apertura") || folded.contains("curl") || folded.contains("pajaro") { return .row }
        switch muscle {
        case .chest, .shoulders, .triceps: return .press
        case .back, .biceps, .core: return .row
        case .legs, .glutes, .cardio: return .squat
        }
    }

    // MARK: Sinónimos

    /// Los sinónimos para buscar: todos viven en CenitImport (`ExerciseAliases`), así Importar y la Biblioteca empatan
    /// igual los nombres de Strong y Hevy.
    nonisolated static var allAliases: [String: [String]] { ExerciseAliases.all }

    // MARK: Indicaciones

    /// "Cómo se hace" de la ficha: el detalle, el músculo, de 3 a 4 pasos cortos y de 2 a 3 errores comunes, en español (las
    /// claves) y en inglés (`Localizable.xcstrings`). Press inclinado y press banca son los del diseño (`FichaV6`); los
    /// demás siguen su formato. Todo ejercicio del catálogo (`Seed.Catalog` y `extras`) tiene la suya (`LibraryGuideTests`);
    /// las de la biblioteca ampliada viven junto a sus ejercicios (`moreGuide`).
    struct Guide {
        /// "Mancuernas · banco a 30° · empuje inclinado".
        var detail: LocalizedStringResource
        /// "Pecho, parte alta": el músculo principal con su detalle.
        var focus: LocalizedStringResource?
        var steps: [LocalizedStringResource]
        var mistakes: LocalizedStringResource?
    }

    static func guide(_ key: String) -> Guide? {
        switch key {
        case "incline-db-press":
            Guide(detail: "Mancuernas · banco a 30° · empuje inclinado", focus: "Pecho, parte alta",
                  steps: ["Banco a 30°. Pies firmes y escápulas juntas, hacia abajo.",
                          "Baja las mancuernas a los lados del pecho con los codos a 45°.",
                          "Empuja arriba y un poco hacia adentro, sin chocarlas."],
                  mistakes: "Bajar los codos por debajo del banco. Despegar los hombros arriba. Inclinar el banco más de 45°: deja de ser pecho y pasa a hombro.")
        case "bench-press":
            Guide(detail: "Barra · banco plano · empuje horizontal", focus: "Pecho",
                  steps: ["Acuéstate con los ojos bajo la barra. Escápulas juntas y pies firmes.",
                          "Baja la barra a la parte baja del pecho con los codos a 45°.",
                          "Empuja hacia arriba y un poco hacia atrás hasta extender los brazos."],
                  mistakes: "Rebotar la barra en el pecho. Despegar la cadera del banco. Abrir los codos a 90°.")
        case "lateral-raise":
            Guide(detail: "Mancuernas · de pie · elevación lateral", focus: "Hombros, parte lateral",
                  steps: ["De pie, una mancuerna en cada mano a los lados, codos un poco doblados.",
                          "Sube los brazos hacia los lados hasta la altura de los hombros.",
                          "Baja despacio, sin dejar caer el peso."],
                  mistakes: "Balancear el cuerpo para subir el peso. Subir los hombros hacia las orejas. Pasar mucho de la altura de los hombros.")
        case "face-pull":
            Guide(detail: "Polea alta · cuerda · jalón a la cara", focus: "Hombros, parte posterior",
                  steps: ["Polea a la altura de la cara. Toma la cuerda con las palmas viéndose y los pulgares hacia ti, y da un paso atrás.",
                          "Jala la cuerda hacia la cara separando las manos.",
                          "Termina con los codos altos y las manos junto a las orejas; regresa despacio."],
                  mistakes: "Usar tanto peso que el cuerpo se va hacia atrás. Jalar hacia el pecho en vez de la cara. Dejar caer los codos.")
        case "dips":
            Guide(detail: "Paralelas · peso corporal o lastre · empuje vertical", focus: "Tríceps y pecho",
                  steps: ["Sube a las paralelas con los brazos extendidos y los hombros abajo.",
                          "Baja doblando los codos, con el torso un poco inclinado al frente.",
                          "Baja hasta que los hombros queden a la altura de los codos.",
                          "Empuja hasta extender los brazos otra vez."],
                  mistakes: "Bajar más de lo que tus hombros aguantan cómodos. Subir los hombros hacia las orejas. Balancear las piernas para impulsarte.")
        case "triceps-pushdown":
            Guide(detail: "Polea alta · barra o cuerda · extensión de codo", focus: "Tríceps",
                  steps: ["De frente a la polea, toma la barra con los codos pegados al cuerpo.",
                          "Empuja hacia abajo hasta extender los brazos por completo.",
                          "Sube despacio hasta que los antebrazos queden paralelos al piso, sin mover los codos."],
                  mistakes: "Separar los codos del cuerpo. Echar el torso encima para empujar con el peso del cuerpo. Subir tanto que los codos se mueven.")
        case "pull-up":
            Guide(detail: "Barra fija · peso corporal o lastre · jalón vertical", focus: "Espalda, dorsales",
                  steps: ["Cuélgate de la barra con las manos un poco más abiertas que los hombros.",
                          "Baja los hombros y jala llevando los codos hacia las costillas.",
                          "Sube hasta que la barbilla pase la barra.",
                          "Baja despacio hasta extender los brazos."],
                  mistakes: "Patear o balancearte para subir. Quedarte a medio camino abajo. Estirar el cuello para que la barbilla pase.")
        case "barbell-row":
            Guide(detail: "Barra · inclinado al frente · jalón horizontal", focus: "Espalda, parte media",
                  steps: ["Pies al ancho de la cadera. Dobla la cadera hasta que el torso quede inclinado, espalda recta.",
                          "Toma la barra un poco más abierta que los hombros, brazos extendidos.",
                          "Jala la barra hacia la parte baja del pecho, juntando las escápulas.",
                          "Baja con control sin perder la postura."],
                  mistakes: "Redondear la espalda. Levantar el torso para ayudarte con el impulso. Jalar solo con los brazos.")
        case "lat-pulldown":
            Guide(detail: "Polea · barra ancha · jalón vertical", focus: "Espalda, dorsales",
                  steps: ["Siéntate con los muslos bajo los soportes y toma la barra más abierta que los hombros.",
                          "Inclínate un poco hacia atrás con el pecho arriba.",
                          "Jala la barra a la parte alta del pecho llevando los codos hacia abajo.",
                          "Sube despacio hasta extender los brazos."],
                  mistakes: "Jalar la barra detrás de la nuca. Echarte muy atrás y usar el impulso. Soltar el peso de golpe al subir.")
        case "hammer-curl":
            Guide(detail: "Mancuernas · agarre neutro · flexión de codo", focus: "Bíceps y antebrazo",
                  steps: ["De pie, mancuernas a los lados con las palmas viendo hacia el cuerpo.",
                          "Sube las mancuernas doblando los codos, sin girar las muñecas.",
                          "Baja despacio hasta extender los brazos."],
                  mistakes: "Balancear el cuerpo para subir el peso. Mover los codos hacia adelante. Bajar a medias.")
        case "squat":
            Guide(detail: "Barra · en rack · sentadilla", focus: "Piernas, cuádriceps y glúteos",
                  steps: ["Barra sobre la parte alta de la espalda, pies al ancho de los hombros.",
                          "Toma aire, aprieta el abdomen y baja doblando cadera y rodillas a la vez.",
                          "Baja hasta que la cadera llegue al menos a la altura de las rodillas.",
                          "Empuja el piso con todo el pie para subir."],
                  mistakes: "Dejar que las rodillas se vayan hacia adentro. Levantar los talones. Redondear la espalda al bajar.")
        case "bulgarian-split-squat":
            Guide(detail: "Mancuernas · pie de atrás en un banco · por lado", focus: "Piernas, cuádriceps y glúteos",
                  steps: ["De espaldas a un banco, apoya el empeine de atrás en él; el pie de adelante, a un paso largo.",
                          "Baja recto doblando la rodilla de adelante hasta que el muslo quede casi paralelo al piso.",
                          "Empuja con el pie de adelante para subir. Termina las reps y cambia de lado."],
                  mistakes: "Poner el pie de adelante muy cerca del banco. Dejar que la rodilla se vaya hacia adentro. Empujar con la pierna de atrás.")
        case "leg-press":
            Guide(detail: "Máquina · prensa inclinada · empuje de piernas", focus: "Piernas, cuádriceps y glúteos",
                  steps: ["Siéntate con la espalda pegada al respaldo y los pies al ancho de la cadera en la plataforma.",
                          "Quita los seguros y baja la plataforma doblando las rodillas hacia el pecho.",
                          "Empuja con todo el pie hasta casi extender las piernas, sin trabar las rodillas."],
                  mistakes: "Bajar tanto que la cadera se despega del asiento. Trabar las rodillas arriba. Empujar con las puntas de los pies.")
        case "hack-squat":
            Guide(detail: "Máquina · hack · sentadilla guiada", focus: "Piernas, cuádriceps",
                  steps: ["Espalda contra el respaldo, hombros bajo las almohadillas y pies al ancho de los hombros.",
                          "Quita los seguros y baja doblando las rodillas hasta que los muslos queden paralelos a la plataforma.",
                          "Empuja con todo el pie para subir, sin trabar las rodillas."],
                  mistakes: "Despegar la espalda del respaldo. Levantar los talones. Bajar solo un cuarto del recorrido.")
        case "leg-curl":
            Guide(detail: "Máquina · acostado · flexión de rodilla", focus: "Piernas, femorales",
                  steps: ["Acuéstate boca abajo con el rodillo justo arriba de los talones y las rodillas al borde del banco.",
                          "Dobla las rodillas y lleva los talones hacia los glúteos.",
                          "Baja despacio hasta casi extender las piernas."],
                  mistakes: "Levantar la cadera del banco. Soltar el peso de golpe al bajar. Hacer medio recorrido.")
        case "seated-leg-curl":
            Guide(detail: "Máquina · sentado · flexión de rodilla", focus: "Piernas, femorales",
                  steps: ["Siéntate con las rodillas alineadas con el eje de la máquina y el rodillo arriba de los talones.",
                          "Baja el soporte de los muslos para que no se muevan.",
                          "Lleva los talones hacia abajo y atrás lo más que puedas.",
                          "Regresa despacio hasta casi extender las piernas."],
                  mistakes: "No ajustar la máquina a tu tamaño. Despegar la cadera del asiento. Regresar el peso de golpe.")
        case "calf-raise":
            Guide(detail: "Máquina · de pie · elevación de talones", focus: "Pantorrillas",
                  steps: ["Pon la punta de los pies en el borde de la plataforma, con los talones en el aire.",
                          "Baja los talones lo más que puedas, sintiendo el estiramiento.",
                          "Sube a la punta de los pies lo más alto posible y aguanta un segundo arriba."],
                  mistakes: "Rebotar abajo. Hacer recorridos cortos. Doblar las rodillas para ayudarte.")
        case "deadlift":
            Guide(detail: "Barra · desde el piso · bisagra de cadera", focus: "Espalda, glúteos y femorales",
                  steps: ["Pies al ancho de la cadera, la barra sobre la mitad del pie.",
                          "Dobla la cadera y las rodillas para tomar la barra; espalda recta y pecho arriba.",
                          "Aprieta el abdomen y empuja el piso, con la barra pegada a las piernas, hasta quedar de pie.",
                          "Baja la barra por el mismo camino, cadera primero."],
                  mistakes: "Redondear la espalda. Alejar la barra del cuerpo. Echarte hacia atrás al terminar arriba.")
        case "overhead-press":
            Guide(detail: "Barra · de pie · empuje vertical", focus: "Hombros",
                  steps: ["De pie, la barra sobre la parte alta del pecho con las manos un poco más abiertas que los hombros.",
                          "Aprieta glúteos y abdomen.",
                          "Empuja la barra recto hacia arriba, moviendo la cabeza un poco atrás para dejarla pasar.",
                          "Termina con la barra sobre la cabeza y los brazos extendidos; baja con control."],
                  mistakes: "Arquear mucho la espalda baja. Empujar la barra hacia adelante en vez de arriba. Doblar las rodillas para impulsarte.")
        case "lunge":
            Guide(detail: "Mancuernas · zancada al frente · por lado", focus: "Piernas, cuádriceps y glúteos",
                  steps: ["De pie con una mancuerna en cada mano.",
                          "Da un paso largo al frente y baja hasta que la rodilla de atrás casi toque el piso.",
                          "Empuja con el pie de adelante para regresar. Alterna las piernas."],
                  mistakes: "Dar pasos muy cortos. Dejar que la rodilla de adelante se vaya hacia adentro. Inclinar mucho el torso al frente.")
        case "db-row":
            Guide(detail: "Mancuerna · apoyado en un banco · jalón horizontal", focus: "Espalda, dorsales",
                  steps: ["Apoya una mano y una rodilla en el banco, espalda recta y paralela al piso.",
                          "Toma la mancuerna con la otra mano, brazo extendido.",
                          "Jala la mancuerna hacia la cadera llevando el codo hacia atrás.",
                          "Baja despacio. Termina las reps y cambia de lado."],
                  mistakes: "Girar el torso para subir el peso. Jalar hacia el hombro en vez de la cadera. Redondear la espalda.")
        case "plank":
            Guide(detail: "Peso corporal · en el piso · por tiempo", focus: "Core",
                  steps: ["Apoya los antebrazos en el piso con los codos bajo los hombros.",
                          "Estira las piernas y apóyate en las puntas de los pies.",
                          "Aprieta abdomen y glúteos para que el cuerpo quede en línea recta, y aguanta."],
                  mistakes: "Dejar caer la cadera. Subir mucho la cadera. Aguantar la respiración.")
        case "goblet-squat":
            Guide(detail: "Mancuerna · frente al pecho · sentadilla", focus: "Piernas, cuádriceps y glúteos",
                  steps: ["Sostén una mancuerna vertical frente al pecho, pies un poco más abiertos que la cadera.",
                          "Baja entre las piernas con el pecho arriba, rodillas en la línea de los pies.",
                          "Baja hasta que la cadera quede a la altura de las rodillas o más abajo.",
                          "Empuja con todo el pie para subir."],
                  mistakes: "Separar la mancuerna del pecho. Levantar los talones. Dejar que las rodillas se vayan hacia adentro.")
        case "db-bench-press":
            Guide(detail: "Mancuernas · banco plano · empuje horizontal", focus: "Pecho",
                  steps: ["Acuéstate en el banco con una mancuerna en cada mano, escápulas juntas y pies firmes.",
                          "Baja las mancuernas a los lados del pecho con los codos a 45°.",
                          "Empuja hacia arriba hasta extender los brazos."],
                  mistakes: "Abrir los codos a 90°. Despegar la cadera del banco. Bajar a medias.")
        case "incline-machine-press":
            Guide(detail: "Máquina · inclinado · empuje", focus: "Pecho, parte alta",
                  steps: ["Ajusta el asiento para que las manijas queden a la altura de la parte alta del pecho.",
                          "Espalda pegada al respaldo y escápulas juntas.",
                          "Empuja las manijas hasta casi extender los brazos y regresa despacio."],
                  mistakes: "Despegar la espalda del respaldo. Subir los hombros al empujar. Dejar que el peso regrese de golpe.")
        case "incline-barbell-press":
            Guide(detail: "Barra · banco inclinado · empuje", focus: "Pecho, parte alta",
                  steps: ["Banco a 30°. Escápulas juntas y pies firmes.",
                          "Baja la barra a la parte alta del pecho con los codos a 45°.",
                          "Empuja recto hacia arriba hasta extender los brazos."],
                  mistakes: "Rebotar la barra en el pecho. Despegar la cadera del banco. Inclinar el banco más de 45°: deja de ser pecho y pasa a hombro.")
        case "low-cable-fly":
            Guide(detail: "Polea doble · desde abajo · apertura", focus: "Pecho, parte alta",
                  steps: ["Poleas abajo. Toma una manija en cada mano y da un paso al frente.",
                          "Con los codos un poco doblados, sube las manos hacia el frente hasta juntarlas a la altura del pecho.",
                          "Regresa despacio hasta sentir el estiramiento en el pecho."],
                  mistakes: "Doblar mucho los codos y convertirlo en un press. Usar tanto peso que el cuerpo se mueve. Subir las manos arriba de los hombros.")
        case "cable-fly":
            Guide(detail: "Polea doble · a la altura de los hombros · apertura", focus: "Pecho",
                  steps: ["Poleas a la altura de los hombros. Toma una manija en cada mano y da un paso al frente.",
                          "Con los codos un poco doblados, junta las manos frente al pecho en un arco.",
                          "Abre despacio hasta sentir el estiramiento, sin pasar mucho de la línea de los hombros."],
                  mistakes: "Doblar mucho los codos y convertirlo en un press. Abrir de más y forzar los hombros. Balancear el cuerpo.")
        case "feet-elevated-push-up":
            Guide(detail: "Peso corporal · pies en un banco · empuje", focus: "Pecho, parte alta",
                  steps: ["Pon los pies en un banco y las manos en el piso, un poco más abiertas que los hombros.",
                          "Con el cuerpo en línea recta, baja el pecho hacia el piso con los codos a 45°.",
                          "Empuja hasta extender los brazos."],
                  mistakes: "Dejar caer la cadera. Abrir los codos a 90°. Bajar a medias.")
        case "db-shoulder-press":
            Guide(detail: "Mancuernas · sentado · empuje vertical", focus: "Hombros",
                  steps: ["Siéntate con la espalda apoyada y las mancuernas a la altura de los hombros.",
                          "Empuja las mancuernas hacia arriba hasta casi juntarlas sobre la cabeza.",
                          "Baja despacio hasta la altura de las orejas."],
                  mistakes: "Arquear mucho la espalda baja. Chocar las mancuernas arriba. Bajar a medias.")
        case "overhead-triceps-extension":
            Guide(detail: "Polea · sobre la cabeza · extensión de codo", focus: "Tríceps",
                  steps: ["De espaldas a la polea, toma la cuerda con las manos detrás de la cabeza.",
                          "Codos apuntando al frente y cerca de la cabeza.",
                          "Extiende los brazos hacia arriba y al frente; regresa despacio."],
                  mistakes: "Abrir los codos. Arquear la espalda para empujar. Mover los codos en vez de solo los antebrazos.")
        case "machine-row":
            Guide(detail: "Máquina · sentado · jalón horizontal", focus: "Espalda, parte media",
                  steps: ["Ajusta el asiento para que las manijas queden a la altura del pecho; pecho contra el apoyo.",
                          "Jala las manijas llevando los codos hacia atrás y juntando las escápulas.",
                          "Regresa despacio hasta extender los brazos."],
                  mistakes: "Despegar el pecho del apoyo para impulsarte. Subir los hombros. Soltar el peso de golpe.")
        case "barbell-curl":
            Guide(detail: "Barra · de pie · flexión de codo", focus: "Bíceps",
                  steps: ["De pie, toma la barra con las palmas hacia el frente, al ancho de los hombros.",
                          "Sube la barra doblando los codos, pegados al cuerpo.",
                          "Baja despacio hasta extender los brazos."],
                  mistakes: "Balancear el cuerpo para subir la barra. Mover los codos hacia adelante. Bajar a medias.")
        case "decline-press":
            Guide(detail: "Barra · banco declinado · empuje", focus: "Pecho, parte baja",
                  steps: ["Acuéstate en el banco declinado con las piernas bien sujetas.",
                          "Toma la barra un poco más abierta que los hombros y bájala a la parte baja del pecho.",
                          "Empuja hacia arriba hasta extender los brazos."],
                  mistakes: "Rebotar la barra en el pecho. Abrir los codos a 90°. Hacerlo sin alguien que te asista con peso alto.")
        case "machine-chest-press":
            Guide(detail: "Máquina · sentado · empuje horizontal", focus: "Pecho",
                  steps: ["Ajusta el asiento para que las manijas queden a la altura del pecho.",
                          "Espalda pegada al respaldo y escápulas juntas.",
                          "Empuja hasta casi extender los brazos y regresa despacio."],
                  mistakes: "Asiento muy alto o muy bajo. Despegar la espalda del respaldo. Dejar que el peso regrese de golpe.")
        case "smith-incline-press":
            Guide(detail: "Máquina Smith · banco inclinado · empuje", focus: "Pecho, parte alta",
                  steps: ["Banco a 30° bajo la barra, de modo que baje a la parte alta del pecho.",
                          "Escápulas juntas y pies firmes; gira la barra para soltarla.",
                          "Baja la barra al pecho con los codos a 45° y empuja hasta extender los brazos."],
                  mistakes: "Poner el banco donde la barra cae en el cuello o en el abdomen. Rebotar la barra en el pecho. Inclinar el banco más de 45°.")
        case "db-fly":
            Guide(detail: "Mancuernas · banco plano · apertura", focus: "Pecho",
                  steps: ["Acuéstate con las mancuernas arriba del pecho, palmas viéndose y codos un poco doblados.",
                          "Abre los brazos en un arco hasta sentir el estiramiento en el pecho.",
                          "Junta las mancuernas por el mismo arco."],
                  mistakes: "Bajar de más y forzar los hombros. Doblar mucho los codos y convertirlo en un press. Usar demasiado peso.")
        case "incline-db-fly":
            Guide(detail: "Mancuernas · banco inclinado · apertura", focus: "Pecho, parte alta",
                  steps: ["Banco a 30°. Mancuernas arriba del pecho, palmas viéndose y codos un poco doblados.",
                          "Abre los brazos en un arco hasta sentir el estiramiento.",
                          "Junta las mancuernas por el mismo arco."],
                  mistakes: "Bajar de más y forzar los hombros. Doblar mucho los codos. Inclinar el banco más de 45°.")
        case "push-up":
            Guide(detail: "Peso corporal · en el piso · empuje", focus: "Pecho y tríceps",
                  steps: ["Manos en el piso un poco más abiertas que los hombros, cuerpo en línea recta.",
                          "Baja el pecho hacia el piso con los codos a 45°.",
                          "Empuja hasta extender los brazos sin perder la línea."],
                  mistakes: "Dejar caer la cadera. Abrir los codos a 90°. Bajar a medias.")
        case "romanian-deadlift":
            Guide(detail: "Barra · de pie · bisagra de cadera", focus: "Femorales y glúteos",
                  steps: ["De pie con la barra frente a los muslos y las rodillas un poco dobladas.",
                          "Lleva la cadera hacia atrás y baja la barra pegada a las piernas, espalda recta.",
                          "Baja hasta sentir el estiramiento en los femorales, más o menos a media espinilla.",
                          "Sube empujando la cadera al frente."],
                  mistakes: "Redondear la espalda. Doblar mucho las rodillas y volverlo sentadilla. Alejar la barra de las piernas.")
        case "hip-thrust":
            Guide(detail: "Barra · espalda en un banco · extensión de cadera", focus: "Glúteos",
                  steps: ["Apoya la parte alta de la espalda en un banco, con la barra sobre la cadera (con una almohadilla).",
                          "Pies firmes al ancho de la cadera, rodillas dobladas.",
                          "Sube la cadera hasta que el torso quede en línea con los muslos y aprieta los glúteos.",
                          "Baja con control."],
                  mistakes: "Arquear la espalda baja arriba en vez de extender la cadera. Pies muy lejos o muy cerca. Empujar con las puntas de los pies.")
        case "rear-delt-fly":
            Guide(detail: "Mancuernas · inclinado al frente · apertura", focus: "Hombros, parte posterior",
                  steps: ["Inclínate al frente desde la cadera con la espalda recta y las mancuernas colgando.",
                          "Con los codos un poco doblados, abre los brazos hacia los lados.",
                          "Sube hasta la altura de los hombros y baja despacio."],
                  mistakes: "Usar tanto peso que el torso sube. Juntar las escápulas y volverlo un remo. Subir los hombros hacia las orejas.")
        case "skull-crusher":
            Guide(detail: "Barra · acostado · extensión de codo", focus: "Tríceps",
                  steps: ["Acuéstate en el banco con la barra arriba del pecho, brazos extendidos.",
                          "Dobla los codos y baja la barra hacia la frente, con los codos apuntando al techo.",
                          "Extiende los brazos para regresar."],
                  mistakes: "Abrir los codos. Mover los hombros y volverlo un press. Bajar rápido y sin control.")
        case "crunch":
            Guide(detail: "Peso corporal · en el piso · flexión de tronco", focus: "Abdomen",
                  steps: ["Acuéstate boca arriba con las rodillas dobladas y los pies en el piso.",
                          "Con las manos en el pecho o junto a las sienes, despega los hombros del piso apretando el abdomen.",
                          "Baja despacio sin soltar la tensión."],
                  mistakes: "Jalar la cabeza con las manos. Subir con impulso. Despegar toda la espalda del piso.")
        case "hanging-leg-raise":
            Guide(detail: "Barra fija · colgado · elevación de piernas", focus: "Abdomen",
                  steps: ["Cuélgate de la barra con los brazos extendidos y el cuerpo quieto.",
                          "Sube las piernas (o las rodillas) al frente, enrollando un poco la cadera.",
                          "Baja despacio sin balancearte."],
                  mistakes: "Balancearte para subir las piernas. Bajar de golpe. Subir solo las piernas sin mover la cadera.")
        case "bike":
            Guide(detail: "Máquina · bicicleta fija · por tiempo", focus: "Cardio",
                  steps: ["Ajusta el asiento: con el pedal abajo, la rodilla queda un poco doblada.",
                          "Empieza suave unos minutos para calentar.",
                          "Sube la resistencia o el ritmo según lo que pida tu sesión."],
                  mistakes: "Asiento muy bajo o muy alto. Pedalear sin resistencia y rebotar en el asiento. Encorvar mucho la espalda.")
        case "rowing-machine":
            Guide(detail: "Máquina · remo · por tiempo", focus: "Cardio, espalda y piernas",
                  steps: ["Sujeta los pies en las correas y toma la manija con los brazos extendidos.",
                          "Empuja primero con las piernas, luego inclínate un poco atrás y al final jala la manija al abdomen.",
                          "Regresa en orden inverso: brazos, torso y al final piernas."],
                  mistakes: "Jalar con los brazos antes de empujar con las piernas. Redondear la espalda. Doblar las rodillas antes de que pase la manija.")
        case "treadmill":
            Guide(detail: "Máquina · caminadora · por tiempo", focus: "Cardio",
                  steps: ["Súbete con la banda parada y empieza a una velocidad baja.",
                          "Sube la velocidad o la inclinación poco a poco.",
                          "Camina o corre erguido, con la vista al frente."],
                  mistakes: "Agarrarte de los barandales todo el tiempo. Ir pegado al frente de la banda. Bajarte con la banda en movimiento.")
        case "jump-rope":
            Guide(detail: "Peso corporal · cuerda · por tiempo", focus: "Cardio y pantorrillas",
                  steps: ["Ajusta la cuerda: pisándola, las manijas llegan a las axilas.",
                          "Gira la cuerda con las muñecas, codos cerca del cuerpo.",
                          "Salta bajito sobre las puntas de los pies."],
                  mistakes: "Saltar muy alto. Girar la cuerda con los brazos completos. Caer con los talones.")
        case "burpee":
            Guide(detail: "Peso corporal · cuerpo completo · por reps", focus: "Cardio, piernas y pecho",
                  steps: ["De pie, baja en cuclillas y apoya las manos en el piso.",
                          "Salta o da un paso atrás con los pies hasta quedar en plancha (con o sin lagartija).",
                          "Regresa los pies junto a las manos.",
                          "Sube y salta con los brazos arriba."],
                  mistakes: "Dejar caer la cadera en la plancha. Caer duro con las rodillas trabadas. Perder la forma por ir rápido.")
        default:
            moreGuide(key)
        }
    }
}

/// Los textos de la Biblioteca que dependen de datos: el mejor, cuándo y el equipo.
enum LibraryText {
    /// El equipo de un ejercicio, como dato en un idioma ("es" o "en"), igual que los sembrados (`equipment`/`equipmentEN`).
    static func equipment(_ load: LoadKind, language: String) -> String {
        let english = language == "en"
        return switch load {
        case .barbell: english ? "Barbell" : "Barra"
        case .dumbbells: english ? "Dumbbells" : "Mancuernas"
        case .cable: english ? "Cable" : "Polea"
        case .machine: english ? "Machine" : "Máquina"
        case .bodyweight: english ? "Bodyweight" : "Peso corporal"
        }
    }

    /// "100 × 6", "+10 × 8", "ayuda 25 kg × 8", "14 reps" o "45 s".
    static func best(_ entry: LibraryEntry) -> String? {
        if let heaviest = entry.marks.heaviest?.value {
            if heaviest.weight == 0 || (heaviest.weight < 0 && !entry.isBodyweight) { return String(localized: "\(heaviest.reps) reps", comment: "Mejor serie sin peso") }
            return performance(heaviest, bodyweight: entry.isBodyweight)
        }
        if let seconds = entry.bestSeconds { return SessionText.seconds(seconds) }
        return nil
    }

    /// "34 × 10", "+10 × 8" o, con ayuda de la máquina, "ayuda 25 kg × 8".
    static func performance(_ p: SetPerformance, bodyweight: Bool, showUnit: Bool = false) -> String {
        if showUnit {
            let load = SessionText.mass(p.weight, bodyweight: bodyweight)
            return String(localized: "\(load) × \(p.reps)", comment: "Peso por reps")
        }
        if p.weight < 0, let assist = MassText.load(p.weight, bodyweight: bodyweight) {
            return String(localized: "\(assist) × \(p.reps)", comment: "Serie con ayuda de la máquina por reps: ayuda 25 kg × 8")
        }
        return String(localized: "\(SessionText.weight(p.weight, bodyweight: bodyweight)) × \(p.reps)", comment: "Peso por reps")
    }

    /// "récord hoy", "hace 5 días" o "Nunca lo has hecho".
    static func when(_ entry: LibraryEntry, now: Date) -> String {
        guard let last = entry.marks.lastDate else {
            return entry.bestSeconds == nil ? String(localized: "Nunca lo has hecho") : String(localized: "Ya lo has hecho")
        }
        let calendar = WeekPlan.calendar
        if entry.isRecent, calendar.isDate(last, inSameDayAs: now) { return String(localized: "récord hoy") }
        return relative(last, now: now)
    }

    /// "hoy", "ayer", "hace 5 días", "hace 3 semanas".
    static func relative(_ date: Date, now: Date) -> String {
        let calendar = WeekPlan.calendar
        let days = calendar.dateComponents([.day], from: calendar.startOfDay(for: date), to: calendar.startOfDay(for: now)).day ?? 0
        let formatter = RelativeDateTimeFormatter()
        formatter.locale = .autoupdatingCurrent
        formatter.dateTimeStyle = .named
        formatter.unitsStyle = .full
        if days <= 0 { return formatter.localizedString(from: DateComponents(day: 0)) }
        if days < 7 { return formatter.localizedString(from: DateComponents(day: -days)) }
        if days < 60 { return formatter.localizedString(from: DateComponents(weekOfMonth: -(days / 7))) }
        return formatter.localizedString(from: DateComponents(month: -(days / 30)))
    }
}

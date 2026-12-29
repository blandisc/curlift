import Testing
@testable import CenitImport

/// Lo que encontraron 50 intentos de romper "Importar → Con tu IA": ninguna serie dicha se pierde y los nombres comunes del
/// gimnasio van al ejercicio correcto.
struct ImportBreakTests {
    private func plan(_ exercises: String) async throws -> ImportedPlan {
        let text = #"{"formato":"cenit-1","nombre":"P","dias":[{"nombre":"A","ejercicios":["# + exercises + "]}]}"
        guard case .plan(let plan) = await PlanImporter(freeText: nil).read(text) else { throw CancellationError() }
        return plan
    }

    @Test func shortDetailKeepsTheDeclaredSets() async throws {
        let p = try await plan(#"""
        {"nombre":"Encogimientos","series":3,"detalle":[{"reps":12}]},
        {"nombre":"Zancadas búlgaras","series":3,"detalle":[{"reps":10,"lado":"izquierda"},{"reps":10,"lado":"derecha"}]}
        """#)
        let ex = p.routines[0].exercises
        #expect(ex[0].sets.count == 3)
        #expect(ex[1].sets.count == 6)
    }

    @Test(arguments: [("Extensión de tríceps en polea", "triceps-pushdown"), ("Curl de pierna sentado", "seated-leg-curl"),
                      ("Máquina de remo", "rowing-machine"), ("Remo en máquina", "machine-row"),
                      ("  MAQUINA  de remo ", "rowing-machine"), ("Machine row", "machine-row"),
                      ("Lagartijas declinadas", "feet-elevated-push-up"), ("Sentadilla goblet", "goblet-squat"),
                      ("Abducción de cadera en máquina", "hip-abduction")])
    func commonNamesGoToTheRightExercise(_ name: String, _ key: String) {
        let library = [LibraryExercise(key: "triceps-pushdown", name: "Tríceps en polea", nameEN: "Triceps pushdown", load: "cable"),
                       LibraryExercise(key: "overhead-triceps-extension", name: "Extensión de tríceps sobre la cabeza", nameEN: "Overhead triceps extension", load: "cable"),
                       LibraryExercise(key: "seated-leg-curl", name: "Curl femoral sentado", nameEN: "Seated leg curl", load: "machine"),
                       LibraryExercise(key: "seated-db-curl", name: "Curl sentado con mancuernas", nameEN: "Seated dumbbell curl", load: "dumbbells"),
                       LibraryExercise(key: "rowing-machine", name: "Remo ergómetro", nameEN: "Rowing machine", load: "machine"),
                       LibraryExercise(key: "machine-row", name: "Remo en máquina", nameEN: "Machine row", load: "machine"),
                       LibraryExercise(key: "band-chest-fly", name: "Aperturas de pecho con banda", nameEN: "Band chest fly", load: "bodyweight"),
                       LibraryExercise(key: "band-pull-apart", name: "Apertura con banda", nameEN: "Band pull-apart", load: "bodyweight"),
                       LibraryExercise(key: "feet-elevated-push-up", name: "Lagartijas con pies elevados", nameEN: "Feet-elevated push-up", load: "bodyweight"),
                       LibraryExercise(key: "incline-push-up", name: "Lagartijas inclinadas", nameEN: "Incline push-up", load: "bodyweight"),
                       LibraryExercise(key: "goblet-squat", name: "Sentadilla con copa", nameEN: "Goblet squat", load: "dumbbells"),
                       LibraryExercise(key: "kb-goblet-squat", name: "Sentadilla con copa con pesa rusa", nameEN: "Kettlebell goblet squat", load: "dumbbells"),
                       LibraryExercise(key: "hip-abduction", name: "Abductor en máquina", nameEN: "Hip abduction", load: "machine"),
                       LibraryExercise(key: "cable-hip-adduction", name: "Aducción en polea", nameEN: "Cable hip adduction", load: "cable")]
        #expect(ExerciseMatcher(library: library).match(name) == .recognized(key: key))
        #expect(ExerciseMatcher(library: Array(library.reversed())).match(name) == .recognized(key: key))
    }

    @Test("Números absurdos no cierran la app y las libras escritas en el peso se convierten")
    func absurdNumbersAndPounds() async throws {
        let p = try await plan(#"""
        {"nombre":"Press banca","series":1e20,"reps":1e300,"peso_kg":-40},
        {"nombre":"Sentadilla","series":100000000,"detalle":[{"reps":5}]},
        {"nombre":"Peso muerto","series":3,"reps":5,"peso":"225 lb"}
        """#)
        let ex = p.routines[0].exercises
        #expect(ex[0].sets.allSatisfy { $0.weight == nil })
        #expect(ex[1].sets.count <= 20)
        #expect(ex[2].sets.allSatisfy { abs(($0.weight ?? 0) - 102.06) < 0.1 })
        let csv = "Date,Workout Name,Exercise Name,Set Order,Weight,Reps,Seconds\n2026-10-01 08:00:00,A,Squat,1,225,inf,nan"
        let kilos = try CSVImport.read(csv, unitIsPounds: true).history.flatMap(\.exercises).flatMap(\.sets).compactMap(\.weight)
        #expect(kilos.allSatisfy { abs($0 - 102.06) < 0.1 } && !kilos.isEmpty)
        for weight in ["inf", "1e300", "-5"] {
            let bad = "Date,Workout Name,Exercise Name,Set Order,Weight,Reps,RPE\n2026-10-01 08:00:00,A,Squat,1,\(weight),5,inf"
            let sets = try CSVImport.read(bad, unitIsPounds: false).history.flatMap(\.exercises).flatMap(\.sets)
            #expect(!sets.isEmpty && sets.allSatisfy { $0.weight == nil && $0.rpe == nil })
        }
    }
}

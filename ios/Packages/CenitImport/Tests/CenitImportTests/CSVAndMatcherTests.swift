import Testing
import Foundation
import CenitCore
@testable import CenitImport

/// La biblioteca sembrada de la app (las claves y nombres de `Seed.Catalog`).
enum Library {
    static let all: [LibraryExercise] = [
        .init(key: "bench-press", name: "Press banca", nameEN: "Bench press", load: "barbell"),
        .init(key: "incline-db-press", name: "Press inclinado", nameEN: "Incline press", load: "dumbbells"),
        .init(key: "lateral-raise", name: "Elevaciones laterales", nameEN: "Lateral raises", load: "dumbbells"),
        .init(key: "face-pull", name: "Face pull", nameEN: "Face pull", load: "cable"),
        .init(key: "dips", name: "Fondos", nameEN: "Dips", load: "bodyweight"),
        .init(key: "triceps-pushdown", name: "Tríceps en polea", nameEN: "Triceps pushdown", load: "cable"),
        .init(key: "pull-up", name: "Dominadas", nameEN: "Pull-ups", load: "bodyweight"),
        .init(key: "barbell-row", name: "Remo con barra", nameEN: "Barbell row", load: "barbell"),
        .init(key: "lat-pulldown", name: "Jalón al pecho", nameEN: "Lat pulldown", load: "cable"),
        .init(key: "hammer-curl", name: "Curl martillo", nameEN: "Hammer curl", load: "dumbbells"),
        .init(key: "squat", name: "Sentadilla", nameEN: "Squat", load: "barbell"),
        .init(key: "leg-curl", name: "Curl femoral", nameEN: "Leg curl", load: "machine"),
        .init(key: "seated-leg-curl", name: "Curl femoral sentado", nameEN: "Seated leg curl", load: "machine"),
        .init(key: "calf-raise", name: "Pantorrilla", nameEN: "Calf raise", load: "machine"),
        .init(key: "deadlift", name: "Peso muerto", nameEN: "Deadlift", load: "barbell"),
        .init(key: "overhead-press", name: "Press militar", nameEN: "Overhead press", load: "barbell"),
        .init(key: "db-row", name: "Remo con mancuerna", nameEN: "Dumbbell row", load: "dumbbells"),
        .init(key: "plank", name: "Plancha", nameEN: "Plank", load: "bodyweight"),
        .init(key: "incline-barbell-press", name: "Press inclinado con barra", nameEN: "Incline barbell press", load: "barbell"),
        .init(key: "db-shoulder-press", name: "Press militar con mancuernas", nameEN: "Dumbbell shoulder press", load: "dumbbells"),
    ]
}

@Suite("Mapeo de ejercicios")
struct MatcherTests {
    let matcher = ExerciseMatcher(library: Library.all)

    @Test(arguments: [
        ("Press banca", "bench-press"), ("press de banca", "bench-press"), ("PRESS BANCA", "bench-press"),
        ("Bench Press", "bench-press"), ("Bench Press (Barbell)", "bench-press"), ("Barbell bench press", "bench-press"),
        ("Press inclinado c/ mancuerna", "incline-db-press"), ("Press inclinado mancuerna", "incline-db-press"),
        ("Remo barra", "barbell-row"), ("Hammer curls con mancuernas", "hammer-curl"), ("Incline Press DB", "incline-db-press"),
        ("Press inclinado con mancuernas", "incline-db-press"), ("Incline Bench Press (Dumbbell)", "incline-db-press"),
        ("Sentadilla", "squat"), ("Squat (Barbell)", "squat"), ("Dominadas", "pull-up"), ("Pull Up", "pull-up"),
        ("pull-ups", "pull-up"), ("Elevación lateral", "lateral-raise"), ("Lateral Raise (Dumbbell)", "lateral-raise"),
        ("Pantorrillas", "calf-raise"), ("Standing Calf Raise (Machine)", "calf-raise"), ("Jalón al pecho", "lat-pulldown"),
        ("Lat Pulldown (Cable)", "lat-pulldown"), ("Seated Leg Curl (Machine)", "seated-leg-curl"),
        ("Lying Leg Curl (Machine)", "leg-curl"), ("Press militar", "overhead-press"), ("Overhead Press (Barbell)", "overhead-press"),
        ("Shoulder Press (Dumbbell)", "db-shoulder-press"), ("Peso muerto", "deadlift"), ("Deadlift (Barbell)", "deadlift"),
        ("Bent Over Row (Barbell)", "barbell-row"), ("Plank", "plank"), ("Fondos", "dips"),
    ])
    func recognizedInSpanishAndEnglish(_ written: String, _ key: String) {
        #expect(matcher.match(written) == .recognized(key: key), "\(written)")
    }

    @Test(arguments: [
        ("Press inclinado manc.", "incline-db-press"), ("Pres banca", "bench-press"), ("Sentadillas libres", "squat"),
        ("Jalon al pecho agarre cerrado", "lat-pulldown"), ("Elevaciones laterales en polea", "lateral-raise"),
        ("Bench Press (Dumbbell)", "bench-press"),
    ])
    func fuzzyAsksToConfirm(_ written: String, _ key: String) {
        guard case .confirm(let found, _) = matcher.match(written) else {
            Issue.record("\(written): \(matcher.match(written))")
            return
        }
        #expect(found == key, "\(written)")
    }

    @Test(arguments: ["Remo Kroc", "Hip thrust", "Peso muerto rumano con trampa hexagonal", "Turkish get-up", ""])
    func unknownIsNew(_ written: String) {
        if written == "Peso muerto rumano con trampa hexagonal" {
            // Se parece al peso muerto: se pregunta en vez de crearlo.
            #expect(matcher.match(written).key == "deadlift" || matcher.match(written) == .new)
        } else {
            #expect(matcher.match(written) == .new, "\(written)")
        }
    }
}

@Suite("CSV")
struct CSVTests {
    static let strong = #"""
    Date,Workout Name,Duration,Exercise Name,Set Order,Weight,Reps,Distance,Seconds,Notes,Workout Notes,RPE
    2024-03-05 18:03:22,"Push A",1h 5m,"Bench Press (Barbell)",W,60,10,0,0,"","",
    2024-03-05 18:03:22,"Push A",1h 5m,"Bench Press (Barbell)",1,100,6,0,0,"agarre medio","",8
    2024-03-05 18:03:22,"Push A",1h 5m,"Bench Press (Barbell)",2,100,6,0,0,"","",8.5
    2024-03-05 18:03:22,"Push A",1h 5m,"Bench Press (Barbell)",Rest Timer,0,0,0,90,"","",
    2024-03-05 18:03:22,"Push A",1h 5m,"Triceps Pushdown (Cable - Straight Bar)",1,25,12,0,0,"","",
    2024-03-05 18:03:22,"Push A",1h 5m,"Triceps Pushdown (Cable - Straight Bar)",D,15,8,0,0,"","",
    2024-03-05 18:03:22,"Push A",1h 5m,"Plank",1,0,0,0,60,"","",
    2024-03-07 19:10:00,"Legs",50m,"Squat (Barbell)",1,110,5,0,0,"","Buen día, ""fuerte""",
    2024-03-07 19:10:00,"Legs",50m,"Squat (Barbell)",2,110,5,0,0,"","",
    2024-03-12 18:00:00,"Push A",1h,"Bench Press (Barbell)",1,102.5,6,0,0,"","",
    2024-03-12 18:00:00,"Push A",1h,"Bench Press (Barbell)",2,102.5,5,0,0,"","",
    """#

    static let strongSemicolon = #"""
    Date;Workout Name;Exercise Name;Set Order;Weight;Weight Unit;Reps;RPE;Distance;Distance Unit;Seconds;Notes;Workout Notes;Workout Duration
    2023-01-02 10:00:00;Full;Deadlift (Barbell);1;225;lbs;5;;;;0;;;45m
    """#

    static let hevy = #"""
    "title","start_time","end_time","description","exercise_title","superset_id","exercise_notes","set_index","set_type","weight_kg","reps","distance_km","duration_seconds","rpe"
    "Pull Day","26 Oct 2024, 18:03","26 Oct 2024, 19:01","","Pull Up","","",0,"warmup",,5,,,
    "Pull Day","26 Oct 2024, 18:03","26 Oct 2024, 19:01","","Pull Up","","",1,"normal",5,6,,,8
    "Pull Day","26 Oct 2024, 18:03","26 Oct 2024, 19:01","","Pull Up","","",2,"failure",5,7,,,
    "Pull Day","26 Oct 2024, 18:03","26 Oct 2024, 19:01","","Lat Pulldown (Cable)","0","",0,"normal",55,10,,,
    "Pull Day","26 Oct 2024, 18:03","26 Oct 2024, 19:01","","Face Pull","0","cuerda",0,"normal",20,15,,,
    "Pull Day","26 Oct 2024, 18:03","26 Oct 2024, 19:01","","Hammer Curl (Dumbbell)","","",0,"dropset",14,12,,,
    "Core","27 Oct 2024, 08:00","27 Oct 2024, 08:20","","Plank","","",0,"normal",,,,"60",
    """#

    @Test func detectsApps() {
        #expect(CSVImport.detect(Self.strong) == .strong)
        #expect(CSVImport.detect(Self.strongSemicolon) == .strong)
        #expect(CSVImport.detect(Self.hevy) == .hevy)
        #expect(CSVImport.detect("a,b\n1,2") == nil)
        #expect(throws: PlanReadError.unknownCSV) { try CSVImport.read("a,b\n1,2") }
    }

    @Test func strongHistoryAndRoutines() throws {
        let plan = try CSVImport.read(Self.strong)
        #expect(plan.origin == .csv(.strong))
        #expect(plan.history.count == 3)
        let first = plan.history[0]
        #expect(first.name == "Push A")
        #expect(first.duration == 3900)
        #expect(first.exercises.map(\.name) == ["Bench Press (Barbell)", "Triceps Pushdown (Cable - Straight Bar)", "Plank"])
        #expect(first.exercises[0].sets.map(\.kind) == [.warmup, .normal, .normal], "Sin el temporizador de descanso")
        #expect(first.exercises[0].sets[1].rpe == 8)
        #expect(first.exercises[0].note == "agarre medio")
        #expect(first.exercises[1].sets.map(\.kind) == [.normal, .drop])
        #expect(first.exercises[2].sets.first?.kind == .timed)
        #expect(first.exercises[2].sets.first?.seconds == 60)
        #expect(plan.history[1].note == "Buen día, \"fuerte\"")
        #expect(plan.history.flatMap { $0.exercises.flatMap(\.sets) }.allSatisfy { $0.source == .imported })

        // Las rutinas: la última vez de cada una.
        #expect(plan.routines.map(\.name) == ["Push A", "Legs"])
        #expect(plan.routines[0].exercises.count == 1)
        #expect(plan.routines[0].exercises[0].sets.map(\.weight) == [102.5, 102.5])
        #expect(plan.routines[0].type == .empuje)
        #expect(plan.routines[1].type == .pierna)
        #expect(plan.routines.allSatisfy { $0.typeNeedsConfirmation })

        let summary = try #require(CSVImport.summary(of: plan))
        #expect(summary.workouts == 3)
        #expect(summary.exercises == 4)
    }

    @Test("La ayuda de la máquina va en negativo y se conserva; el 0 sigue sin ser un peso")
    func assistedWeight() throws {
        let plan = try CSVImport.read(#"""
        Date,Workout Name,Exercise Name,Set Order,Weight,Weight Unit,Reps
        2026-12-20 18:00:00,Fondos,Fondos asistidos en máquina,1,-25,kg,8
        2026-12-20 18:00:00,Fondos,Fondos asistidos en máquina,2,-55.12,lbs,8
        2026-12-20 18:00:00,Fondos,Fondos asistidos en máquina,3,0,kg,8
        2026-12-20 18:00:00,Fondos,Fondos asistidos en máquina,4,-5000,kg,8
        """#)
        let weights = try #require(plan.history.first?.exercises.first).sets.map(\.weight)
        #expect(weights[0] == -25)
        #expect(abs((weights[1] ?? 0) + 25) < 0.01)
        #expect(weights[2] == nil && weights[3] == nil)
    }

    @Test("Con la biblioteca, la ayuda solo vale en los ejercicios de peso corporal, se llamen como se llamen")
    func assistanceNeedsABodyweightExercise() throws {
        let library = [LibraryExercise(key: "dips", name: "Fondos", nameEN: "Dips", load: "bodyweight"),
                       LibraryExercise(key: "squat", name: "Sentadilla", nameEN: "Squat", load: "barbell")]
        let plan = try CSVImport.read(#"""
        Date,Workout Name,Exercise Name,Set Order,Weight,Weight Unit,Reps
        2026-12-20 18:00:00,A,Fondos,1,-25,kg,8
        2026-12-20 18:00:00,A,Sentadilla,1,-5,kg,8
        2026-12-20 18:00:00,A,Sentadilla,2,100,kg,8
        """#, library: library)
        #expect(try #require(plan.history.first).exercises.map { $0.sets.map(\.weight) } == [[-25], [nil, 100]])
    }

    @Test func strongPounds() throws {
        let plan = try CSVImport.read(Self.strongSemicolon)
        #expect(abs((plan.history.first?.exercises.first?.sets.first?.weight ?? 0) - 102.05828325) < 1e-6)
    }

    @Test func hevy() throws {
        let plan = try CSVImport.read(Self.hevy)
        #expect(plan.origin == .csv(.hevy))
        #expect(plan.history.count == 2)
        let pull = plan.history[0]
        #expect(pull.duration == TimeInterval(58 * 60))
        #expect(pull.exercises.map(\.name) == ["Pull Up", "Lat Pulldown (Cable)", "Face Pull", "Hammer Curl (Dumbbell)"])
        #expect(pull.exercises[0].sets.map(\.kind) == [.warmup, .normal, .failure])
        #expect(pull.exercises[0].sets[0].weight == nil)
        #expect(pull.exercises[1].supersetGroup == 0)
        #expect(pull.exercises[2].supersetGroup == 0)
        #expect(pull.exercises[2].note == "cuerda")
        #expect(pull.exercises[3].sets[0].kind == .drop)
        #expect(plan.history[1].exercises[0].sets[0].kind == .timed)
        #expect(plan.routines.map(\.name) == ["Pull Day", "Core"])
        #expect(plan.routines[0].type == .tiron)

        // Cada nombre de Hevy encuentra su ejercicio.
        let matcher = ExerciseMatcher(library: Library.all)
        #expect(matcher.match("Pull Up").key == "pull-up")
        #expect(matcher.match("Lat Pulldown (Cable)").key == "lat-pulldown")
        #expect(matcher.match("Face Pull").key == "face-pull")
        #expect(matcher.match("Hammer Curl (Dumbbell)").key == "hammer-curl")
    }

    @Test func quotedNewlinesInCSV() throws {
        let text = "Date,Workout Name,Exercise Name,Set Order,Weight,Reps,Notes\n2024-01-01 10:00:00,A,Squat (Barbell),1,100,5,\"línea uno\nlínea dos\"\n"
        let plan = try CSVImport.read(text)
        #expect(plan.history.first?.exercises.first?.note == "línea uno\nlínea dos")
    }
}

@Suite("Lectores")
struct ReaderTests {
    static let freeTextPlan = ImportedPlan(name: "Libre", origin: .freeText(reader: .localModel), routines: [
        ImportedRoutine(name: "Día 1", type: .full, exercises: [ImportedExercise(name: "Sentadilla", sets: [ImportedSet(reps: 5)])]),
    ])

    @Test func cenit1GoesFirstAndNeverReachesTheModel() async {
        let importer = PlanImporter(freeText: FixedPlanReader(.failure(.modelFailed)))
        guard case .plan(let plan) = await importer.read(Samples.chatty) else {
            Issue.record("Se esperaba el plan")
            return
        }
        #expect(plan.origin == .cenit1)
    }

    @Test func brokenBlockReportsLineInsteadOfModel() async {
        let importer = PlanImporter(freeText: FixedPlanReader(.success(Self.freeTextPlan)))
        guard case .failed(.syntax(let error)) = await importer.read("{\n\"formato\": \"cenit-1\"\n\"dias\": []}") else {
            Issue.record("Se esperaba el error de sintaxis")
            return
        }
        #expect(error.line == 3)
    }

    @Test func freeTextUsesTheModel() async {
        let importer = PlanImporter(freeText: FixedPlanReader(.success(Self.freeTextPlan), kind: .localModel))
        guard case .plan(let plan) = await importer.read("Lunes: sentadilla 5x5") else {
            Issue.record("Se esperaba el plan")
            return
        }
        #expect(plan.name == "Libre")
        #expect(plan.origin.isModelGenerated)
    }

    @Test func freeTextWithoutModelSaysWhy() async {
        let importer = PlanImporter(freeText: FixedPlanReader(.success(Self.freeTextPlan), availability: .unavailable(.notEnabled)))
        guard case .failed(.modelUnavailable(let reason)) = await importer.read("Lunes: sentadilla 5x5") else {
            Issue.record("Se esperaba el aviso")
            return
        }
        #expect(reason == .notEnabled)
    }

    @Test func externalNeedsConsent() async {
        let external = ExternalModelReader(provider: "DeepSeek", model: "deepseek-chat")
        #expect(external.sendsDataOffDevice)
        let importer = PlanImporter(freeText: FixedPlanReader(.success(Self.freeTextPlan)))
        _ = importer
        do {
            _ = try await external.read("plan")
            Issue.record("No debe leer sin permiso")
        } catch {
            #expect(error == .consentRequired)
        }
        do {
            _ = try await ExternalModelReader(provider: "DeepSeek", model: "deepseek-chat", hasConsent: true).read("plan")
        } catch {
            #expect(error == .notConfigured)
        }
    }

    @Test func externalReaderIsGatedByConsentInImporter() async {
        struct OffDevice: PlanReader {
            var kind: PlanReaderKind { .externalModel }
            var sendsDataOffDevice: Bool { true }
            func read(_ text: String) async throws(PlanReadError) -> ImportedPlan { ReaderTests.freeTextPlan }
        }
        let importer = PlanImporter(freeText: OffDevice())
        guard case .failed(.consentRequired) = await importer.read("Lunes: sentadilla") else {
            Issue.record("Se esperaba pedir permiso")
            return
        }
        guard case .plan = await importer.read("Lunes: sentadilla", consent: true) else {
            Issue.record("Con permiso, sí")
            return
        }
    }

    @Test func agentChangeOnlyForModels() throws {
        let change = try #require(Self.freeTextPlan.agentChange(routineKeys: ["r1"], programKey: nil, date: .now, modelName: "Apple"))
        #expect(change.actor == .localModel(name: "Apple"))
        #expect(change.tool == "plan.import")
        #expect(change.status == .applied)
        #expect(change.edits.count == 1)
        #expect(change.undo.count == 1)
        let cenit1 = try Cenit1.read(Samples.canvasBlock)
        #expect(cenit1.agentChange(routineKeys: ["a", "b", "c"], programKey: nil, date: .now, modelName: "x") == nil)
    }

    @Test func generatedPlanGoesThroughTheSameValidator() throws {
        // Lo que daría el modelo, como cenit-1 sin líneas.
        let generated = LineJSON.object([
            ("formato", .string("cenit-1")), ("nombre", .string("Libre")), ("semanas", .number(1)),
            ("dias", .array([.object([("nombre", .string("Pierna")), ("tipo", .string("pierna")),
                                      ("ejercicios", .array([.objectValues([("nombre", .string("Sentadilla")), ("series", .number(5)),
                                                                            ("reps", .string("5"))])]))])])),
        ])
        let plan = Cenit1.plan(from: generated, origin: .freeText(reader: .localModel))
        #expect(plan.routines.first?.exercises.first?.sets.count == 5)
        #expect(plan.origin.isModelGenerated)
    }
}

extension CSVTests {
    @Test func strongUsesFileUnitOnlyForAmbiguousRows() throws {
        let csv = """
        Date,Workout Name,Exercise Name,Set Order,Weight,Reps,Weight Unit
        2026-11-02 20:00:00,Push,Bench Press,1,100,6,kg
        2026-11-02 20:00:00,Push,Bench Press,2,100,6,LBS
        2026-11-02 20:00:00,Push,Bench Press,3,100,6,
        2026-11-02 20:00:00,Push,Bench Press,4,100,6,?
        """
        let plan = try CSVImport.read(csv, unitIsPounds: true)
        let weights = plan.history.flatMap(\.exercises).flatMap(\.sets).compactMap(\.weight)
        let pounds = 45.359237
        #expect(weights.map { ($0 * 1e6).rounded() } == [100, pounds, pounds, pounds].map { ($0 * 1e6).rounded() })
        #expect(plan.routines.first?.exercises.first?.sets.map(\.weight) == weights.map(Optional.some))
    }
}

extension CSVTests {
    @Test func askOnlyWhenStrongLoadsNeedAUnit() throws {
        let header = "Date,Workout Name,Exercise Name,Set Order,Weight,Reps"
        let row = "\n2026-11-02 20:00:00,Push,Bench Press,1,100,6"
        #expect(throws: PlanReadError.missingWeightUnit) { try CSVImport.read(header + row, unitIsPounds: nil) }
        #expect(throws: PlanReadError.missingWeightUnit) { try CSVImport.read(header + ",Weight Unit" + row + ",", unitIsPounds: nil) }
        #expect(try CSVImport.read(Self.strongSemicolon, unitIsPounds: nil).history.count == 1)
        #expect(try CSVImport.read(Self.hevy, unitIsPounds: nil).history.isEmpty == false)
        #expect(try CSVImport.read(header + "\n2026-11-02 20:00:00,Pull,Pull Up,1,0,6", unitIsPounds: nil).history.count == 1)
    }
}

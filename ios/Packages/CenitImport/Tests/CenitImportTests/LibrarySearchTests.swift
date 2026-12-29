import Testing
@testable import CenitImport

/// Buscar mientras se escribe en la Biblioteca.
@Suite("Buscar en la biblioteca")
struct LibrarySearchTests {
    let matcher = ExerciseMatcher(library: Library.all)

    @Test("Español a medias: \"press inc\" trae los press inclinados primero")
    func spanishPrefix() {
        let results = matcher.search("press inc")
        #expect(Array(results.prefix(2)) == ["incline-db-press", "incline-barbell-press"])
        #expect(!results.contains("squat"))
    }

    @Test("Inglés y sinónimos", arguments: [
        ("incline", "incline-db-press"), ("Bench", "bench-press"), ("pull up", "pull-up"), ("OHP", "overhead-press"),
        ("lat pull", "lat-pulldown"), ("dumbbell row", "db-row"), ("chamorros", "calf-raise"), ("Sentadila", "squat"),
        ("jalon", "lat-pulldown"), ("FONDOS", "dips"),
    ])
    func englishAndAliases(_ query: String, _ key: String) {
        #expect(matcher.search(query).first == key, "\(query) → \(matcher.search(query))")
    }

    @Test("Sin texto o sin parecido no trae nada")
    func empty() {
        #expect(matcher.search("").isEmpty)
        #expect(matcher.search("   ").isEmpty)
        #expect(matcher.search("zzqx").isEmpty)
    }

    @Test("Un ejercicio propio se encuentra por su nombre")
    func custom() {
        let library = Library.all + [LibraryExercise(key: "propio-1", name: "Remo Kroc", nameEN: "", load: "dumbbells")]
        let custom = ExerciseMatcher(library: library)
        #expect(custom.search("kroc").first == "propio-1")
        #expect(custom.search("remo").contains("propio-1"))
        #expect(custom.search("remo", limit: 2).count == 2)
    }

    @Test("El músculo cuenta: \"press de pecho\" trae los press de pecho, aunque no lo digan en el nombre")
    func muscleWords() {
        let library = [
            LibraryExercise(key: "bench", name: "Press de banca", nameEN: "Bench press", load: "barbell", tags: ["pecho", "chest"]),
            LibraryExercise(key: "ohp", name: "Press militar", nameEN: "Overhead press", load: "barbell", tags: ["hombro"]),
            LibraryExercise(key: "fly", name: "Aperturas", nameEN: "Fly", load: "cable", tags: ["pecho"]),
        ]
        let matcher = ExerciseMatcher(library: library, aliases: [:])
        #expect(matcher.search("press de pecho") == ["bench"])
        #expect(Set(matcher.search("pecho")) == ["bench", "fly"])
        #expect(matcher.search("press").count == 2, "Sin el músculo, los dos press")
        // Reconocer al importar no usa el músculo.
        #expect(matcher.match("press pecho") != .recognized(key: "bench"))
    }
}

import SwiftUI
import SwiftData
import CenitCore
import CenitDesign
import CenitImport

/// Los datos de ejemplo de Importar plan para `-cenitScreen importar-*`.
#if DEBUG || MUESTRA || VACIA
enum ImportDemo {
    /// El plan del diseño: "Empuje, tirón, pierna", 12 semanas, descarga en la 8, 3 días y 10 ejercicios. "Press inclinado
    /// manc." pide confirmar; "Remo Kroc" y "Peso muerto rumano" no están en la biblioteca sembrada.
    static let cenit1Answer = """
    ¡Listo! Aquí está tu plan:

    ```json
    {
      "formato": "cenit-1",
      "nombre": "Empuje, tirón, pierna",
      "semanas": 12,
      "descarga": [8],
      "dias": [
        { "nombre": "Empuje", "tipo": "empuje", "ejercicios": [
          { "nombre": "Press banca", "series": 4, "reps": "6", "peso_kg": 100, "descanso_s": 180, "progresion": "lineal", "incremento_kg": 2.5 },
          { "nombre": "Press inclinado manc.", "series": 3, "reps": "8-10", "progresion": "doble", "incremento_kg": 2.5 },
          { "nombre": "Elevaciones laterales", "series": 3, "reps": "15" },
          { "nombre": "Press militar", "series": 3, "reps": "8" }
        ] },
        { "nombre": "Tirón", "tipo": "tiron", "ejercicios": [
          { "nombre": "Dominadas", "series": 4, "reps": "6-8" },
          { "nombre": "Remo con barra", "series": 4, "reps": "8" },
          { "nombre": "Remo Kroc", "series": 2, "reps": "15" }
        ] },
        { "nombre": "Pierna", "tipo": "pierna", "ejercicios": [
          { "nombre": "Sentadilla", "series": 4, "reps": "5", "peso_kg": 120 },
          { "nombre": "Peso muerto rumano", "series": 3, "reps": "8" },
          { "nombre": "Pantorrilla", "series": 4, "reps": "12" }
        ] }
      ]
    }
    ```

    ¿Quieres que ajuste algo?
    """

    /// Un CSV de Strong como el del diseño: 214 sesiones de 38 ejercicios desde marzo de 2024, en cinco rutinas.
    static func strongCSV() -> String {
        let exercises = [
            "Bench Press (Barbell)", "Incline Bench Press (Dumbbell)", "Lateral Raise (Dumbbell)", "Triceps Pushdown (Cable - Straight Bar)",
            "Overhead Press (Barbell)", "Chest Dip", "Cable Crossover", "Skullcrusher (Barbell)",
            "Pull Up", "Bent Over Row (Barbell)", "Lat Pulldown (Cable)", "Face Pull (Cable)", "Hammer Curl (Dumbbell)",
            "Seated Row (Cable)", "Bicep Curl (Barbell)", "Shrug (Dumbbell)",
            "Squat (Barbell)", "Romanian Deadlift (Barbell)", "Leg Press", "Lying Leg Curl (Machine)", "Standing Calf Raise (Machine)",
            "Bulgarian Split Squat", "Leg Extension (Machine)", "Hip Thrust (Barbell)",
            "Deadlift (Barbell)", "Incline Bench Press (Barbell)", "Arnold Press (Dumbbell)", "Chin Up", "T Bar Row",
            "Preacher Curl (Machine)", "Cable Kickback", "Front Squat (Barbell)", "Hack Squat", "Seated Calf Raise",
            "Plank", "Hanging Leg Raise", "Ab Wheel", "Russian Twist",
        ]
        let routines: [(String, [Int])] = [
            ("Push A", [0, 1, 2, 3, 4, 34]), ("Pull A", [8, 9, 10, 11, 12, 35]), ("Legs", [16, 17, 18, 19, 20, 36]),
            ("Push B", [25, 26, 5, 6, 7, 30, 37]), ("Pull B", [24, 27, 28, 13, 14, 15, 29]),
        ]
        let legsExtra = [21, 22, 23, 31, 32, 33]
        var lines = ["Date,Workout Name,Duration,Exercise Name,Set Order,Weight,Reps,Distance,Seconds,Notes,Workout Notes,RPE"]
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .current
        let start = calendar.date(from: DateComponents(year: 2024, month: 3, day: 4, hour: 18))!
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd HH:mm:ss"
        for session in 0..<214 {
            let (name, base) = routines[session % routines.count]
            var list = base
            if name == "Legs" { list += [legsExtra[(session / 5) % legsExtra.count]] }
            let date = calendar.date(byAdding: .day, value: session * 9 / 2, to: start)!
            let stamp = formatter.string(from: date)
            for index in list {
                let exercise = exercises[index]
                if index == 34 || index == 35 {
                    for set in 1...3 { lines.append("\(stamp),\"\(name)\",1h 2m,\"\(exercise)\",\(set),0,0,0,60,\"\",\"\",") }
                    continue
                }
                let weight = 20 + Double((index * 7 + session / 10) % 80)
                lines.append("\(stamp),\"\(name)\",1h 2m,\"\(exercise)\",W,\(weight * 0.5),10,0,0,\"\",\"\",")
                for set in 1...3 { lines.append("\(stamp),\"\(name)\",1h 2m,\"\(exercise)\",\(set),\(weight),\(8 + set % 2),0,0,\"\",\"\",8") }
            }
        }
        return lines.joined(separator: "\n")
    }
}
#endif
extension DemoScreen {
    /// El paso de Importar plan de cada estado (`importar-*`).
    var importStep: ImportModel.Step? {
        switch self {
        case .importarOrigen: .origin
        case .importarIA: .ai
        case .importarArchivo, .importarArchivoElegido: .file
        case .importarRevision, .importarRepetidas: .review
        default: nil
        }
    }

#if DEBUG || MUESTRA || VACIA
    @MainActor
    func makeImportModel(context: ModelContext) -> ImportModel {
        let model = ImportModel(step: importStep ?? .origin, library: { LibraryExercise.all(in: context) })
        switch self {
        case .importarArchivoElegido:
            model.pick(fileNamed: "strong_workouts.csv", contents: ImportDemo.strongCSV(), unit: .kilograms)
        case .importarRevision:
            if let plan = try? Cenit1.read(ImportDemo.cenit1Answer) {
                model.review = ImportReview(plan: plan, library: LibraryExercise.all(in: context))
            }
        case .importarRepetidas:
            // Primero se guardan 150 de las 214 sesiones, como si ya se hubiera importado una exportación anterior.
            if var plan = try? CSVImport.read(ImportDemo.strongCSV()) {
                plan.routines = []
                plan.history = Array(plan.history.prefix(150))
                var earlier = ImportReview(plan: plan, library: LibraryExercise.all(in: context))
                for item in earlier.days.flatMap(\.items) where item.needsDecision { earlier.accept(item.id) }
                _ = try? ImportSaver(context: context).save(earlier, options: ImportSaveOptions(routines: false, history: true))
            }
            model.pick(fileNamed: "strong_workouts.csv", contents: ImportDemo.strongCSV(), unit: .kilograms)
            model.bringRoutines = false
            model.reviewFile()
        default: break
        }
        return model
    }
#endif
}

#if DEBUG || MUESTRA || VACIA
/// `-cenitScreen importar-*`: el flujo a pantalla completa, como se abre desde Hoy.
struct ImportDemoRoot: View {
    let screen: DemoScreen
    @Environment(\.modelContext) private var context
    @State private var model: ImportModel?

    var body: some View {
        Group {
            if let model { ImportFlowView(model: model) } else { Color.clear }
        }
        .cenitScreenBackground()
        .onAppear { if model == nil { model = screen.makeImportModel(context: context) } }
    }
}
#endif

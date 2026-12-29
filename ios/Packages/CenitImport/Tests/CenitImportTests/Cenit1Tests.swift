import Testing
import Foundation
import CenitCore
@testable import CenitImport

/// El plan del diseño en cenit-1: tres días, 12 semanas, descarga en la 8.
enum Samples {
    static let canvasBlock = """
    {
      "formato": "cenit-1",
      "nombre": "Empuje, tirón, pierna",
      "semanas": 12,
      "descarga": [8],
      "dias": [
        {
          "nombre": "Empuje",
          "tipo": "empuje",
          "ejercicios": [
            { "nombre": "Press banca", "series": 4, "reps": "6", "peso_kg": 100, "descanso_s": 180, "progresion": "lineal", "incremento_kg": 2.5 },
            { "nombre": "Press inclinado mancuerna", "series": 3, "reps": "8-10", "progresion": "doble", "incremento_kg": 2 },
            { "nombre": "Elevaciones laterales", "series": 3, "reps": "15", "superserie_con": "Press militar" },
            { "nombre": "Press militar", "series": 3, "reps": "8" }
          ]
        },
        {
          "nombre": "Tirón",
          "tipo": "tiron",
          "ejercicios": [
            { "nombre": "Dominadas", "series": 4, "reps": "6-8" },
            { "nombre": "Remo con barra", "series": 4, "reps": "8" },
            { "nombre": "Remo Kroc", "series": 2, "reps": "15" }
          ]
        },
        {
          "nombre": "Pierna",
          "tipo": "pierna",
          "ejercicios": [
            { "nombre": "Sentadilla", "series": 4, "reps": "5", "peso_kg": 120 },
            { "nombre": "Peso muerto rumano", "series": 3, "reps": "8" },
            { "nombre": "Pantorrilla", "series": 4, "reps": "12" }
          ]
        }
      ]
    }
    """

    static let chatty = """
    ¡Claro! Aquí tienes tu plan de tres días. Lo armé pensando en tu objetivo de fuerza.

    ```json
    \(canvasBlock)
    ```

    Si quieres, puedo ajustar el volumen o cambiar algún ejercicio. ¡Éxito!
    """
}

@Suite("cenit-1")
struct Cenit1Tests {
    @Test func validBlock() throws {
        let plan = try Cenit1.read(Samples.canvasBlock)
        #expect(plan.name == "Empuje, tirón, pierna")
        #expect(plan.origin == .cenit1)
        #expect(plan.routines.count == 3)
        #expect(plan.exerciseCount == 10)
        #expect(plan.program?.weeks == 12)
        #expect(plan.program?.deloadWeeks == [8])
        #expect(plan.program?.dayIDs == plan.routines.map(\.id))
        #expect(plan.routines.map(\.type) == [.empuje, .tiron, .pierna])
        #expect(!plan.hasBlockingIssues)

        let bench = plan.routines[0].exercises[0]
        #expect(bench.name == "Press banca")
        #expect(bench.sets.count == 4)
        #expect(bench.sets.allSatisfy { $0.reps == 6 && $0.weight == 100 && $0.kind == .normal && $0.source == .imported })
        #expect(bench.restSeconds == 180)
        #expect(bench.progressionRule(defaultIncrement: 2.5) == .linear(increment: 2.5))

        let incline = plan.routines[0].exercises[1]
        #expect(incline.repRange == RepRange(min: 8, max: 10))
        #expect(incline.sets.first?.reps == 8)
        #expect(incline.sets.first?.weight == nil, "No inventes pesos")
        #expect(incline.progressionRule(defaultIncrement: 2.5) == .doubleProgression(minReps: 8, maxReps: 10, increment: 2))
    }

    @Test func supersetsArePairedAndAdjacent() throws {
        let plan = try Cenit1.read(Samples.canvasBlock)
        let push = plan.routines[0].exercises
        #expect(push[2].name == "Elevaciones laterales")
        #expect(push[3].name == "Press militar")
        #expect(push[2].supersetGroup != nil)
        #expect(push[2].supersetGroup == push[3].supersetGroup)
    }

    @Test func blockInsideChatter() throws {
        let plan = try Cenit1.read(Samples.chatty)
        #expect(plan.routines.count == 3)
        #expect(plan.exerciseCount == 10)
    }

    @Test func noBlockMeansFreeText() {
        let text = "Lunes: press banca 4x6, remo 4x8. Miércoles: sentadilla 5x5."
        #expect(Cenit1.locate(in: text) == nil)
        #expect(throws: PlanReadError.noCenit1Block) { try Cenit1.read(text) }
    }

    @Test func syntaxErrorHasLine() {
        // Falta la coma al final de la línea 3 del bloque.
        let text = """
        Aquí va:
        {
          "formato": "cenit-1",
          "nombre": "Roto"
          "dias": []
        }
        """
        guard case .broken(let error) = Cenit1.locate(in: text) else {
            Issue.record("Se esperaba un bloque roto")
            return
        }
        #expect(error.problem == .missingComma)
        #expect(error.line == 4)
    }

    @Test func unclosedBlock() {
        let text = "```json\n{\n  \"formato\": \"cenit-1\",\n  \"dias\": [\n"
        guard case .broken(let error) = Cenit1.locate(in: text) else {
            Issue.record("Se esperaba un bloque roto")
            return
        }
        #expect(error.problem == .missingClosingBracket || error.problem == .unexpectedEnd)
    }

    @Test func lenientWithLLMQuirks() throws {
        let text = """
        {
          // comentario
          formato: “cenit-1”,
          "nombre": "Raro",
          "dias": [ { "nombre": "Pierna", "tipo": "piernas", "ejercicios": [ { "nombre": "Sentadilla", "series": "3", "reps": "5", }, ], }, ],
        }
        """
        let plan = try Cenit1.read(text)
        #expect(plan.routines.first?.type == .pierna)
        #expect(plan.routines.first?.exercises.first?.sets.count == 3)
    }

    @Test func missingFieldsAreMarkedWithLines() throws {
        let text = """
        {
          "formato": "cenit-1",
          "dias": [
            {
              "nombre": "Día 1",
              "tipo": "volumen",
              "ejercicios": [
                { "nombre": "Press banca", "reps": "6" },
                { "nombre": "Remo", "series": 3 },
                { "nombre": "Curl", "series": 3, "reps": "muchas" },
                { "series": 3, "reps": "10", "progresion": "magia" }
              ]
            }
          ]
        }
        """
        let plan = try Cenit1.read(text)
        let codes = plan.issues.map(\.code)
        #expect(codes.contains(.missingPlanName))
        #expect(codes.contains(.unknownType("volumen")))
        #expect(plan.routines[0].type == .full)
        #expect(plan.routines[0].typeNeedsConfirmation)
        #expect(plan.issues.contains { $0.code == .missingSets(exercise: "Press banca") && $0.line == 8 && $0.severity == .error })
        #expect(plan.issues.contains { $0.code == .missingReps(exercise: "Remo") && $0.line == 9 })
        #expect(plan.issues.contains { $0.code == .invalidReps(exercise: "Curl", value: "muchas") && $0.line == 10 })
        #expect(plan.issues.contains { $0.code == .missingExerciseName && $0.line == 11 })
        #expect(codes.contains(.unknownProgression(exercise: "", value: "magia")))
        #expect(plan.routines[0].exercises[3].progression?.kind == .unknown)
        #expect(plan.hasBlockingIssues)
        #expect(plan.program == nil)
    }

    @Test func allSetKinds() throws {
        let text = """
        {
          "formato": "cenit-1", "nombre": "Tipos", "semanas": 1, "descarga": [],
          "dias": [ { "nombre": "Pierna", "tipo": "pierna", "ejercicios": [
            { "nombre": "Sentadilla", "calentamiento": [ { "reps": 10, "peso_kg": 40 }, { "reps": 5, "peso_kg": 70 } ], "series": 3, "reps": "5", "peso_kg": 110, "rpe": 8 },
            { "nombre": "Zancadas búlgaras", "series": 3, "reps": "10 por lado", "peso_kg": 20 },
            { "nombre": "Dominadas", "detalle": [
              { "tipo": "normal", "reps": 6, "peso_kg": 5 },
              { "tipo": "fallo", "reps": 6, "peso_kg": 5 },
              { "tipo": "amrap", "reps": "8+" },
              { "tipo": "rest-pause", "reps": 6 },
              { "tipo": "myo-reps", "reps": 12 },
              { "tipo": "cluster", "reps": 3 },
              { "tipo": "emom", "reps": 5 }
            ] },
            { "nombre": "Tríceps en polea", "detalle": [ { "tipo": "drop", "reps": 12, "peso_kg": 25, "drops_kg": [15] } ] },
            { "nombre": "Remo con mancuerna", "detalle": [ { "reps": 10, "lado": "izquierda" }, { "reps": 10, "lado": "derecha" } ] },
            { "nombre": "Plancha", "series": 3, "segundos": 60 },
            { "nombre": "Curl femoral", "series": 2, "reps": "45 s" }
          ] } ]
        }
        """
        let plan = try Cenit1.read(text)
        #expect(plan.program == nil, "Una semana: solo rutinas")
        let ex = plan.routines[0].exercises
        #expect(ex[0].sets.map(\.kind) == [.warmup, .warmup, .normal, .normal, .normal])
        #expect(ex[0].sets[0].weight == 40)
        #expect(ex[0].sets[2].rpe == 8)
        #expect(ex[1].sets.allSatisfy { $0.kind == .unilateral && $0.reps == 10 && $0.side == .both })
        #expect(ex[2].sets.map(\.kind) == [.normal, .failure, .amrap, .restPause, .myoReps, .cluster, .emom])
        #expect(ex[2].sets[2].reps == 8)
        #expect(ex[3].sets[0].kind == .drop)
        #expect(ex[3].sets[0].dropWeights == [15])
        #expect(ex[4].sets.map(\.side) == [.left, .right])
        #expect(ex[4].sets.allSatisfy { $0.kind == .unilateral })
        #expect(ex[5].sets.allSatisfy { $0.kind == .timed && $0.seconds == 60 && $0.reps == nil })
        #expect(ex[6].sets.allSatisfy { $0.kind == .timed && $0.seconds == 45 })
        #expect(ex.flatMap(\.sets).allSatisfy { $0.source == .imported })
        // El spec para la rutina.
        #expect(ex[5].sets[0].spec == SetSpec.timed(seconds: 60))
        #expect(ex[3].sets[0].spec == SetSpec.drop(25, reps: 12, then: [15]))
    }

    @Test func englishKeysAndPounds() throws {
        let text = """
        {"format": "cenit-1", "name": "Upper", "weeks": 1,
         "days": [{"name": "Push day", "exercises": [{"name": "Bench press", "sets": 3, "reps": "5", "weight_lb": 225, "rest": "3 min"}]}]}
        """
        let plan = try Cenit1.read(text)
        let bench = try #require(plan.routines.first?.exercises.first)
        #expect(abs((bench.sets.first?.weight ?? 0) - 102.05828325) < 1e-6, "225 lb exactos, sin redondear a centésimas")
        #expect(bench.restSeconds == 180)
        #expect(plan.routines.first?.type == .empuje)
        #expect(plan.routines.first?.typeNeedsConfirmation == true, "Se adivinó por el nombre")
    }

    @Test("Un plan en libras se respeta: 135 lb vuelve a ser 135 lb, también el drop y el incremento")
    func poundsRoundTrip() throws {
        let text = """
        {"formato": "cenit-1", "nombre": "Fuerza", "semanas": 1,
         "dias": [{"nombre": "Pierna", "tipo": "pierna", "ejercicios": [
           {"nombre": "Sentadilla", "series": 3, "reps": "5", "peso_lb": 135, "progresion": "lineal", "incremento_lb": 5},
           {"nombre": "Prensa", "series": 1, "reps": "12", "peso_lb": 225, "drops_lb": [185, 135]}]}]}
        """
        let plan = try Cenit1.read(text)
        let exercises = try #require(plan.routines.first?.exercises)
        let lb = WeightUnit.pounds
        let squat = try #require(exercises.first?.sets.first?.weight)
        #expect(abs(lb.value(squat) - 135) < 1e-9)
        #expect(abs(lb.value(exercises.first?.progression?.incrementKg ?? 0) - 5) < 1e-9)
        #expect(exercises.last?.sets.first?.dropWeights.map { (lb.value($0) * 100).rounded() / 100 } == [185, 135])
    }

    @Test func unsupportedProgressionIsFlagged() throws {
        let text = """
        {"formato": "cenit-1", "nombre": "531", "semanas": 4, "descarga": [4, 9],
         "dias": [{"nombre": "Pierna", "tipo": "pierna", "ejercicios": [{"nombre": "Sentadilla", "series": 3, "reps": "5", "progresion": "porcentaje"}]}]}
        """
        let plan = try Cenit1.read(text)
        let squat = try #require(plan.routines.first?.exercises.first)
        #expect(squat.progression?.kind == .percentage)
        #expect(squat.progression?.needsConfirmation == true)
        #expect(plan.issues.contains { $0.code == .progressionNotSupported(exercise: "Sentadilla", kind: .percentage) })
        #expect(plan.issues.contains { $0.code == .deloadOutOfRange(week: 9) })
        #expect(plan.program?.deloadWeeks == [4])
    }

    @Test func repsText() {
        #expect(RepsText.parse("8-10")?.min == 8)
        #expect(RepsText.parse("8 a 10")?.max == 10)
        #expect(RepsText.parse("8–10")?.max == 10)
        #expect(RepsText.parse("AMRAP")?.amrap == true)
        #expect(RepsText.parse("5+")?.amrap == true)
        #expect(RepsText.parse("30 s")?.seconds == 30)
        #expect(RepsText.parse("1:00")?.seconds == 60)
        #expect(RepsText.parse("12 por lado")?.perSide == true)
        #expect(RepsText.parse("muchas") == nil)
        #expect(DurationText.seconds("1h 5m") == 3900)
        #expect(DurationText.seconds("2 min") == 120)
        #expect(DurationText.seconds("90") == 90)
    }

    @Test func promptHasTheFormat() {
        for english in [false, true] {
            let prompt = Cenit1Prompt.text(english: english)
            #expect(prompt.contains("\"formato\": \"cenit-1\""))
            #expect(prompt.contains("superserie_con"))
        }
        #expect(Cenit1Prompt.spanish.hasPrefix("Eres mi entrenador personal."))
    }
}

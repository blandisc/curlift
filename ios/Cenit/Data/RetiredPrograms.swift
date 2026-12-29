import Foundation
import CenitCore

// Solo en compilaciones de demostración y pruebas: la app que se entrega no los lleva.
#if DEBUG || MUESTRA || VACIA
/// Los seis programas que Cénit ofreció hasta el 28 dic 2026. Ya no están en Explorar ni se pueden empezar; se guardan
/// porque la muestra y las pruebas los usan para comprobar lo que vive quien ya seguía uno.
enum RetiredPrograms {
    static let pushPullLegsID = "empuje-tiron-pierna"
    static let wendlerID = "531"
    static let gzclpID = "gzclp"
    static let fiveByFiveID = "fuerza-5x5"
    static let upperLowerID = "torso-pierna"
    static let hypertrophyID = "hipertrofia-6"

    static let all: [Program] = [pushPullLegs, fiveByFive, upperLower, wendler, gzclp, hypertrophy]

    // MARK: Reglas

    private static func linear(_ increment: Double) -> ProgressionRule { .linear(increment: increment) }
    private static func double(_ min: Int, _ max: Int, _ increment: Double) -> ProgressionRule {
        .doubleProgression(minReps: min, maxReps: max, increment: increment)
    }
    private static func wendlerRule(_ increment: Double) -> ProgressionRule {
        .percentOfTrainingMax(weeks: PercentWeek.wendler, cycleIncrement: increment)
    }
    private static func ex(_ key: String, _ sets: Int, _ reps: Int, max: Int? = nil, amrap: Bool = false, rir: Double? = nil,
                           start: Double? = nil, _ rule: ProgressionRule) -> ProgramExercise {
        ProgramExercise(exerciseKey: key, sets: sets, reps: reps, maxReps: max, lastSetAMRAP: amrap, targetRIR: rir,
                        startWeight: start, rule: rule)
    }
    private static func day(_ id: String, _ es: String, _ en: String, _ type: String, _ weekday: Int, routine: String? = nil,
                            minutes: Int, _ exercises: [ProgramExercise]) -> ProgramDay {
        ProgramDay(id: id, name: ProgramText(es, en: en), trainingType: type, preferredWeekday: weekday, routineKey: routine,
                   estimatedMinutes: minutes, exercises: exercises)
    }

    // MARK: Programas

    /// Empuje, tirón, pierna: usa las rutinas Pierna, Tirón A y Empuje B (lunes, martes y jueves). Cada ejercicio clave sube
    /// con una regla distinta.
    static let pushPullLegs = Program(
        id: pushPullLegsID, name: ProgramText("Empuje, tirón, pierna", en: "Push, pull, legs"),
        summary: ProgramText("Sube en lineal y doble progresión. Descarga en la semana 8.",
                             en: "Goes up with linear and double progression. Deload in week 8."),
        level: .intermediate, goal: .strength, source: .catalog, weeksCount: 12,
        days: [
            day("pierna", "Pierna", "Legs", "pierna", 1, routine: Seed.legsKey, minutes: 60, [
                ex("squat", 3, 5, amrap: true, start: 100, wendlerRule(5)),
            ]),
            day("tiron", "Tirón A", "Pull A", "tiron", 2, routine: Seed.pullKey, minutes: 50, [
                ex("pull-up", 4, 6, rir: 2, .reserve(reps: 6, targetRIR: 2, increment: 2.5)),
                ex("barbell-row", 4, 8, linear(2.5)),
            ]),
            day("empuje", "Empuje B", "Push B", "empuje", 4, routine: Seed.pushKey, minutes: 55, [
                ex("bench-press", 4, 6, linear(2.5)),
                ex("incline-db-press", 3, 8, max: 10, double(8, 10, 2)),
            ]),
        ],
        deloadWeeks: [8], testWeeks: [12], keyLifts: ["bench-press", "squat", "incline-db-press", "pull-up"],
        projection: ProgramProjection(exerciseKey: "bench-press", referenceStart: 100, expectedGain: 0.15))

    static let fiveByFive = Program(
        id: fiveByFiveID, name: ProgramText("Fuerza 5 × 5", en: "Strength 5 × 5"),
        // Sin unidad: el incremento sale en kilos o libras en "Cómo sube" (`ProgramData.ruleText`).
        summary: ProgramText("Cinco series de cinco; sube el peso cada sesión que completas.",
                             en: "Five sets of five; more weight every session you complete."),
        level: .beginner, goal: .strength, source: .catalog, weeksCount: 12,
        days: [
            day("a", "5 × 5 · A", "5 × 5 · A", "full", 1, minutes: 50, [
                ex("squat", 5, 5, start: 60, linear(2.5)), ex("bench-press", 5, 5, start: 40, linear(2.5)),
                ex("barbell-row", 5, 5, start: 40, linear(2.5)),
            ]),
            day("b", "5 × 5 · B", "5 × 5 · B", "full", 3, minutes: 50, [
                ex("squat", 5, 5, start: 60, linear(2.5)), ex("overhead-press", 5, 5, start: 30, linear(2.5)),
                ex("deadlift", 1, 5, start: 70, linear(5)),
            ]),
            day("c", "5 × 5 · C", "5 × 5 · C", "full", 5, minutes: 50, [
                ex("squat", 5, 5, start: 60, linear(2.5)), ex("bench-press", 5, 5, start: 40, linear(2.5)),
                ex("db-row", 5, 5, start: 20, linear(2)),
            ]),
        ],
        keyLifts: ["squat", "bench-press", "overhead-press", "deadlift"],
        projection: ProgramProjection(exerciseKey: "squat", referenceStart: 80, expectedGain: 0.5))

    static let upperLower = Program(
        id: upperLowerID, name: ProgramText("Torso y pierna", en: "Upper and lower"),
        summary: ProgramText("Doble progresión, 8 a 12 reps. Dos descargas.", en: "Double progression, 8 to 12 reps. Two deloads."),
        level: .intermediate, goal: .hypertrophy, source: .catalog, weeksCount: 10,
        days: [
            day("torso-a", "Torso A", "Upper A", "empuje", 1, minutes: 55, [
                ex("bench-press", 4, 8, max: 12, start: 60, double(8, 12, 2.5)), ex("barbell-row", 4, 8, max: 12, start: 50, double(8, 12, 2.5)),
                ex("db-shoulder-press", 3, 8, max: 12, start: 16, double(8, 12, 2)),
            ]),
            day("pierna-a", "Pierna A", "Lower A", "pierna", 2, minutes: 55, [
                ex("squat", 4, 8, max: 12, start: 70, double(8, 12, 5)), ex("leg-curl", 3, 8, max: 12, start: 30, double(8, 12, 2.5)),
                ex("calf-raise", 3, 10, max: 15, start: 40, double(10, 15, 5)),
            ]),
            day("torso-b", "Torso B", "Upper B", "tiron", 4, minutes: 55, [
                ex("incline-db-press", 3, 8, max: 12, start: 20, double(8, 12, 2)), ex("lat-pulldown", 4, 8, max: 12, start: 45, double(8, 12, 2.5)),
                ex("hammer-curl", 3, 8, max: 12, start: 10, double(8, 12, 2)),
            ]),
            day("pierna-b", "Pierna B", "Lower B", "pierna", 5, minutes: 55, [
                ex("deadlift", 3, 8, max: 12, start: 80, double(8, 12, 5)), ex("leg-press", 3, 8, max: 12, start: 120, double(8, 12, 5)),
                ex("lunge", 3, 8, max: 12, start: 12, double(8, 12, 2)),
            ]),
        ],
        deloadWeeks: [5, 10], keyLifts: ["deadlift", "bench-press", "squat", "lat-pulldown"],
        projection: ProgramProjection(exerciseKey: "deadlift", referenceStart: 140, expectedGain: 15.0 / 140))

    /// 5/3/1: los porcentajes de la tabla de Wendler sobre el Training Max; el TM sube cada ciclo (+2.5 arriba, +5 abajo).
    static let wendler = Program(
        id: wendlerID, name: ProgramText("5/3/1 de Wendler", en: "Wendler's 5/3/1"),
        summary: ProgramText("Por porcentaje de tu máximo; sube cada ciclo.", en: "By percentage of your max; goes up every cycle."),
        level: .intermediate, goal: .strength, source: .catalog, weeksCount: 12,
        days: [
            day("press", "Press militar", "Overhead press", "empuje", 1, minutes: 50, [
                ex("overhead-press", 3, 5, amrap: true, start: 40, wendlerRule(2.5)), ex("db-row", 5, 10, start: 24, linear(2)),
            ]),
            day("muerto", "Peso muerto", "Deadlift", "pierna", 2, minutes: 50, [
                ex("deadlift", 3, 5, amrap: true, start: 110, wendlerRule(5)), ex("leg-curl", 5, 10, start: 30, linear(2.5)),
            ]),
            day("banca", "Press banca", "Bench press", "empuje", 4, minutes: 50, [
                ex("bench-press", 3, 5, amrap: true, start: 70, wendlerRule(2.5)), ex("lat-pulldown", 5, 10, start: 45, linear(2.5)),
            ]),
            day("sentadilla", "Sentadilla", "Squat", "pierna", 5, minutes: 50, [
                ex("squat", 3, 5, amrap: true, start: 90, wendlerRule(5)), ex("leg-press", 5, 10, start: 120, linear(5)),
            ]),
        ],
        deloadWeeks: [4, 8, 12], cycleLength: 4, keyLifts: ["squat", "bench-press", "deadlift", "overhead-press"],
        projection: ProgramProjection(exerciseKey: "squat", referenceStart: 140, expectedGain: 15.0 / 140))

    static let gzclp = Program(
        id: gzclpID, name: ProgramText("GZCLP"),
        summary: ProgramText("Tres niveles por día; sube en lineal cada sesión que completas.",
                             en: "Three tiers per day; goes up linearly every session you complete."),
        level: .beginner, goal: .strength, source: .catalog, weeksCount: 12,
        days: [
            day("d1", "GZCLP · 1", "GZCLP · 1", "full", 1, minutes: 55, [
                ex("squat", 5, 3, amrap: true, start: 70, linear(5)), ex("bench-press", 3, 10, start: 40, linear(2.5)),
                ex("lat-pulldown", 3, 15, amrap: true, start: 35, linear(2.5)),
            ]),
            day("d2", "GZCLP · 2", "GZCLP · 2", "full", 3, minutes: 55, [
                ex("overhead-press", 5, 3, amrap: true, start: 35, linear(2.5)), ex("deadlift", 3, 10, start: 70, linear(5)),
                ex("db-row", 3, 15, amrap: true, start: 18, linear(2)),
            ]),
            day("d3", "GZCLP · 3", "GZCLP · 3", "full", 5, minutes: 55, [
                ex("bench-press", 5, 3, amrap: true, start: 55, linear(2.5)), ex("squat", 3, 10, start: 50, linear(5)),
                ex("lat-pulldown", 3, 15, amrap: true, start: 35, linear(2.5)),
            ]),
        ],
        deloadWeeks: [9], keyLifts: ["squat", "bench-press", "deadlift", "overhead-press"],
        projection: ProgramProjection(exerciseKey: "squat", referenceStart: 80, expectedGain: 0.4))

    static let hypertrophy = Program(
        id: hypertrophyID, name: ProgramText("Hipertrofia 6 días", en: "Hypertrophy 6 days"),
        summary: ProgramText("Por reserva: deja 1 a 2 reps en cada serie.", en: "By reps in reserve: leave 1 to 2 reps in every set."),
        level: .advanced, goal: .hypertrophy, source: .catalog, weeksCount: 8,
        days: [
            day("empuje-1", "Empuje 1", "Push 1", "empuje", 1, minutes: 60, [
                ex("incline-db-press", 4, 10, rir: 2, start: 24, .reserve(reps: 10, targetRIR: 2, increment: 2)),
                ex("lateral-raise", 4, 15, rir: 2, start: 8, .reserve(reps: 15, targetRIR: 2, increment: 2)),
            ]),
            day("tiron-1", "Tirón 1", "Pull 1", "tiron", 2, minutes: 60, [
                ex("lat-pulldown", 4, 10, rir: 2, start: 45, .reserve(reps: 10, targetRIR: 2, increment: 2.5)),
                ex("hammer-curl", 4, 12, rir: 2, start: 10, .reserve(reps: 12, targetRIR: 2, increment: 2)),
            ]),
            day("pierna-1", "Pierna 1", "Legs 1", "pierna", 3, minutes: 60, [
                ex("hack-squat", 4, 10, rir: 2, start: 80, .reserve(reps: 10, targetRIR: 2, increment: 5)),
                ex("seated-leg-curl", 4, 12, rir: 2, start: 30, .reserve(reps: 12, targetRIR: 2, increment: 2.5)),
            ]),
            day("empuje-2", "Empuje 2", "Push 2", "empuje", 4, minutes: 60, [
                ex("bench-press", 4, 8, rir: 2, start: 60, .reserve(reps: 8, targetRIR: 2, increment: 2.5)),
                ex("cable-fly", 4, 12, rir: 2, start: 15, .reserve(reps: 12, targetRIR: 2, increment: 2.5)),
            ]),
            day("tiron-2", "Tirón 2", "Pull 2", "tiron", 5, minutes: 60, [
                ex("machine-row", 4, 10, rir: 2, start: 45, .reserve(reps: 10, targetRIR: 2, increment: 2.5)),
                ex("barbell-curl", 4, 10, rir: 2, start: 25, .reserve(reps: 10, targetRIR: 2, increment: 2.5)),
            ]),
            day("pierna-2", "Pierna 2", "Legs 2", "pierna", 6, minutes: 60, [
                ex("leg-press", 4, 12, rir: 2, start: 140, .reserve(reps: 12, targetRIR: 2, increment: 5)),
                ex("bulgarian-split-squat", 3, 10, rir: 2, start: 12, .reserve(reps: 10, targetRIR: 2, increment: 2)),
            ]),
        ],
        deloadWeeks: [8], keyLifts: ["incline-db-press", "bench-press", "lat-pulldown", "leg-press"],
        projection: ProgramProjection(exerciseKey: "incline-db-press", referenceStart: 32, expectedGain: 6.0 / 32))
}
#endif

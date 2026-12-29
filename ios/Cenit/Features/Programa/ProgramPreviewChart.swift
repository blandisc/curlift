import SwiftUI
import CenitCore
import CenitDesign

/// Lo que sube un programa: el peso semana a semana del ejercicio de la proyección, con tus números.
struct ProgramPreview: Hashable {
    var stairs: [Double]
    var liftName: String
    /// "100 → 115 kg" con tus números; sin historial de ese levantamiento, lo que sube ("+15 % en 12 semanas"), sin prometer de dónde
    /// empiezas.
    var range: String
    var type: TrainingType
    /// "Press banca: de 100 a 115 kg en 12 semanas, con descarga en la semana 8. Estimado con tus números."
    var accessibility: String
    /// Sale de lo que ya levantaste. Sin historial, la escalera es la forma del programa y se ajusta tras tu primera sesión.
    var isPersonal: Bool

    @MainActor
    static func make(_ program: Program, history: TrainingHistory, exercises: [String: Exercise]) -> ProgramPreview? {
        guard let projection = program.projection else { return nil }
        let exercise = exercises[projection.exerciseKey]
        let equipment = exercise?.loadKind.equipment ?? .standardBarbell
        // Con tus números: lo que te tocaría hoy (la última vez y una subida lineal si la completaste), si hay historial.
        let outcomes = history.outcomes(of: projection.exerciseKey)
        let step = exercise?.loadKind.step ?? 2.5
        let start = outcomes.isEmpty ? projection.referenceStart
            : Progression.next(rule: .linear(increment: step), history: outcomes, equipment: equipment).weight
        let stairs = ProgramProjector.stairs(program: program, start: start, equipment: equipment)
        let name = exercise?.localizedName ?? projection.exerciseKey
        let day = program.days.first { $0.exercises.contains { $0.exerciseKey == projection.exerciseKey } } ?? program.days.first
        let type = day.map(ProgramData.type(of:)) ?? .full
        let first = MassText.number(stairs.first ?? start), last = MassText.string(stairs.last ?? start)
        let isPersonal = !outcomes.isEmpty
        // Sin historial: lo que sube en porcentaje (es del programa, no de tus números).
        let base = max(1, stairs.first ?? start)
        let gain = "+" + CenitFormat.percent(max(0, (stairs.max() ?? start) / base - 1))
        let deloads = program.deloadWeeks
        let deloadText: String = switch deloads.count {
        case 0: String(localized: "sin descarga")
        case 1: String(localized: "con descarga en la semana \(deloads[0])")
        default: String(localized: "con descargas en las semanas \(ProgramData.list(deloads))")
        }
        guard isPersonal else {
            return ProgramPreview(
                stairs: stairs, liftName: name, range: String(localized: "\(gain) en \(program.weeksCount) semanas", comment: "Explorar sin historial: lo que sube, +15 % en 12 semanas"),
                type: type,
                accessibility: String(localized: "\(name): sube \(gain) en \(program.weeksCount) semanas, \(deloadText). Tus pesos se ajustan tras tu primera sesión."),
                isPersonal: false)
        }
        return ProgramPreview(
            stairs: stairs, liftName: name, range: String(localized: "\(first) → \(last)", comment: "De cuánto a cuánto, con la unidad al final: 100 → 115 kg"), type: type,
            accessibility: String(localized: "\(name): de \(first) a \(last) en \(program.weeksCount) semanas, \(deloadText). Estimado con tus números."),
            isPersonal: true)
    }
}

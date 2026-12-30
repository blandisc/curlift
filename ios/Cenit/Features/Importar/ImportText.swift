import Foundation
import CenitCore
import CenitDesign
import CenitImport

/// Todo el texto armado de Importar plan, en español e inglés (con plurales en el catálogo).
enum ImportText {
    // MARK: Revisión

    /// "Leímos 3 días y 10 ejercicios." (o las sesiones del archivo).
    static func readSummary(_ review: ImportReview) -> String {
        if review.plan.origin == .shared { return String(localized: "\(review.exerciseCount) ejercicios. Tú pones tus pesos.") }
        if case .csv = review.plan.origin {
            let sessions = review.plan.history.count, routines = review.days.count
            if routines == 0 { return String(localized: "Leímos \(sessions) sesiones.") }
            if sessions == 0 { return String(localized: "Leímos \(routines) rutinas y \(review.exerciseCount) ejercicios.") }
            return String(localized: "Leímos \(sessions) sesiones y \(routines) rutinas.")
        }
        return String(localized: "Leímos \(review.days.count) días y \(review.exerciseCount) ejercicios.")
    }

    /// Lo que ya estaba: "64 sesiones nuevas · 150 ya estaban en Cénit y no se repiten", o "Las 214 sesiones ya estaban en
    /// Cénit: no se repiten." Nil si todo es nuevo.
    static func duplicates(new: Int, existing: Int) -> String? {
        guard existing > 0 else { return nil }
        guard new > 0 else { return String(localized: "Las \(existing) sesiones ya estaban en Curlift: no se repiten.") }
        return String(localized: "\(new) sesiones nuevas") + " · " + String(localized: "\(existing) ya estaban en Curlift y no se repiten")
    }

    /// "Confirma 2." o "Todo listo para guardar."
    static func pendingSummary(_ review: ImportReview) -> String {
        let pending = review.pendingCount + review.problemCount
        if pending == 0, !review.canSave { return "" }
        return pending == 0 ? String(localized: "Todo listo para guardar.") : String(localized: "Confirma \(pending).")
    }

    /// Por qué «Guardar» está apagado: lo que falta contestar, o que ya no queda ningún ejercicio. Nil: se puede guardar.
    static func saveBlocker(_ review: ImportReview) -> String? {
        guard !review.canSave else { return nil }
        let pending = review.days.flatMap(\.items).filter { $0.needsDecision || $0.hasProblem }.count
        return pending == 0 ? String(localized: "No queda ningún ejercicio para guardar", comment: "Importar: se quitaron todos los ejercicios")
            : String(localized: "Te falta contestar \(pending) para guardar", comment: "Importar: cuántas preguntas faltan antes de guardar")
    }

    /// "Lo que te dio tu IA · formato de Curlift".
    static func originTitle(_ origin: ImportOrigin) -> String {
        switch origin {
        case .shared: String(localized: "La rutina que te pasaron")
        case .cenit1: String(localized: "Lo que te dio tu IA · formato de Curlift")
        case .freeText(.externalModel): String(localized: "Lo que te dio tu IA · leído con tu proveedor")
        case .freeText: String(localized: "Lo que te dio tu IA · leído con Apple Intelligence")
        case .csv(let app): String(localized: "Lo que trajiste de \(app.displayName) · archivo CSV")
        }
    }

    /// "“Empuje, tirón, pierna” · 12 semanas · 3 días · descarga en la 8 · 10 ejercicios".
    static func planLine(_ review: ImportReview) -> String {
        var parts: [String] = []
        let name = review.plan.name.trimmingCharacters(in: .whitespaces)
        if !name.isEmpty, review.plan.origin != .csv(.strong), review.plan.origin != .csv(.hevy) {
            parts.append(String(localized: "«\(name)»"))
        }
        if let program = review.plan.program {
            parts.append(String(localized: "\(program.weeks) semanas"))
        }
        if !review.days.isEmpty, review.plan.origin != .shared {
            if case .csv = review.plan.origin { parts.append(String(localized: "\(review.days.count) rutinas")) }
            else { parts.append(String(localized: "\(review.days.count) días")) }
        }
        if let deloads = review.plan.program?.deloadWeeks, !deloads.isEmpty {
            let list = deloads.map { $0.formatted() }.formatted(.list(type: .and))
            parts.append(deloads.count == 1 ? String(localized: "descarga en la \(list)") : String(localized: "descarga en las \(list)"))
        }
        if review.exerciseCount > 0 { parts.append(String(localized: "\(review.exerciseCount) ejercicios")) }
        if case .csv = review.plan.origin, !review.plan.history.isEmpty {
            parts.append(String(localized: "\(review.plan.history.count) sesiones"))
        }
        return parts.joined(separator: " · ")
    }

    /// «5 ejercicios · 16 series», bajo el nombre de un día plegado.
    static func dayLine(_ day: ImportReview.Day) -> String {
        let sets = day.items.reduce(0) { $0 + $1.exercise.workingSets.count }
        return String(localized: "Ejercicios: \(day.items.count) · series: \(sets)", comment: "Importar: lo que trae un día")
    }

    /// "4 × 6 · 100 kg", "3 × 8 a 10", "3 × 45 s".
    static func setsLine(_ exercise: ImportedExercise, bodyweight: Bool = false) -> String {
        let working = exercise.workingSets
        guard let first = working.first else { return String(localized: "Sin series") }
        let reps: String
        if first.kind.isTimed {
            reps = SessionText.seconds(first.seconds ?? 0)
        } else if let range = exercise.repRange {
            reps = String(localized: "\(range.min) a \(range.max)", comment: "Rango de reps")
        } else if first.kind == .amrap, first.reps == nil {
            reps = String(localized: "AMRAP")
        } else if let value = first.reps, value > 0 {
            reps = first.kind == .amrap ? String(localized: "\(value)+", comment: "AMRAP con mínimo") : value.formatted()
        } else {
            reps = String(localized: "¿reps?")
        }
        let base = String(localized: "\(working.count) × \(reps)", comment: "Series por reps")
        var line = base
        if let weight = first.weight, weight != 0 {
            line = String(localized: "\(base) · \(SessionText.mass(weight, bodyweight: bodyweight))")
        }
        // La intensidad que pidió la IA se ve antes de guardar (antes se guardaba sin mostrarse).
        if let rpe = first.rpe, rpe > 0 { line += " · " + String(localized: "RPE \(rpe.formatted(.number.precision(.fractionLength(0...1))))") }
        return line
    }

    /// Lo que pregunta la fila: "¿Es este? Tu IA escribió “…”." o "No está en la biblioteca.".
    static func question(_ item: ImportReview.Item, origin: ImportOrigin) -> String {
        if item.missingSets { return String(localized: "Faltan las series. Toca para agregarlas.") }
        if item.missingReps { return String(localized: "Faltan las reps. Toca para agregarlas.") }
        switch item.state {
        case .confirm:
            if case .csv = origin { return String(localized: "¿Es este? El archivo dice «\(item.exercise.name)».") }
            if origin == .shared { return String(localized: "¿Es este? En la rutina dice «\(item.exercise.name)».") }
            return String(localized: "¿Es este? Tu IA escribió «\(item.exercise.name)».")
        case .new:
            if case .create(let name) = item.resolution, name != item.exercise.name {
                return String(localized: "Se crea como ejercicio nuevo.")
            }
            return item.resolution == .pending ? String(localized: "No está en la biblioteca.") : String(localized: "Se crea como ejercicio nuevo.")
        case .ok: return ""
        }
    }

    // MARK: Cómo sube

    static func progressionName(_ exercise: ImportedExercise, loadStep: Double) -> String {
        let rule = exercise.progressionRule(defaultIncrement: loadStep)
        switch exercise.progression?.kind {
        case .percentage: return String(localized: "Porcentajes (por ahora, \(ruleName(rule)))")
        case .reserve: return String(localized: "Por reserva (por ahora, \(ruleName(rule)))")
        case .unknown: return String(localized: "\(ruleName(rule)), para confirmar")
        default: return ruleName(rule)
        }
    }

    static func ruleName(_ rule: ProgressionRule) -> String {
        switch rule {
        case .linear(let increment, _, _): String(localized: "Lineal · \(MassText.increment(increment))", comment: "Regla lineal con su incremento: Lineal · +2.5 kg")
        case .doubleProgression(let minReps, let maxReps, let increment):
            minReps == maxReps ? String(localized: "Doble progresión · \(MassText.increment(increment))", comment: "Con su incremento: +2.5 kg")
                : String(localized: "Doble progresión · \(minReps) a \(maxReps)")
        case .percentOfTrainingMax: String(localized: "% del Training Max")
        case .reserve(_, let targetRIR, _): String(localized: "Por reserva · RIR \(CenitFormat.number(targetRIR))")
        }
    }

    /// "Leímos “8-10”: doble progresión".
    static func progressionSummary(_ review: ImportReview) -> String {
        let all = review.days.flatMap(\.items).map(\.exercise)
        if let ranged = all.first(where: { $0.repRange != nil }), let range = ranged.repRange {
            return String(localized: "Leímos «\(range.min)-\(range.max)»: doble progresión")
        }
        return String(localized: "Lineal: sube el peso si completas todo")
    }

    /// El incremento más común ("+2.5 kg").
    static func increment(_ review: ImportReview) -> String? {
        let increments = review.days.flatMap(\.items).compactMap(\.exercise.progression?.incrementKg)
        guard let common = Dictionary(grouping: increments, by: { $0 }).max(by: { $0.value.count < $1.value.count })?.key else {
            return review.exerciseCount > 0 ? MassText.increment(LoadKind.barbell.step) : nil
        }
        return MassText.increment(common)
    }

    // MARK: Avisos

    /// "Línea 14: falta una coma entre campos."
    static func syntax(_ error: LineJSON.SyntaxError) -> String {
        String(localized: "Línea \(error.line) del bloque: \(problem(error.problem))")
    }

    static func problem(_ problem: LineJSON.SyntaxProblem) -> String {
        switch problem {
        case .unexpectedEnd: String(localized: "el bloque se corta antes de terminar.")
        case .unexpectedValue: String(localized: "hay algo que no es JSON.")
        case .missingClosingBrace: String(localized: "falta cerrar una llave «}».")
        case .missingClosingBracket: String(localized: "falta cerrar un corchete «]».")
        case .missingComma: String(localized: "falta una coma.")
        case .expectedKey: String(localized: "falta el nombre de un campo.")
        case .missingColon: String(localized: "faltan los dos puntos después de un campo.")
        case .unclosedQuote: String(localized: "faltan unas comillas de cierre.")
        case .invalidNumber: String(localized: "hay un número mal escrito.")
        case .trailingText: String(localized: "sobra texto después del final.")
        }
    }

    /// Por qué no se pudo leer lo pegado.
    static func readError(_ error: PlanReadError) -> String {
        switch error {
        case .syntax(let value): Self.syntax(value)
        case .noCenit1Block, .nothingFound: String(localized: "No encontramos un plan en lo que pegaste.")
        case .modelUnavailable(let reason): unavailable(reason)
        case .modelFailed: String(localized: "Apple Intelligence no pudo leer este texto como un plan.")
        case .consentRequired: String(localized: "Para leerlo con tu proveedor, primero da permiso de enviar el texto.")
        case .notConfigured: String(localized: "Tu proveedor de IA todavía no está conectado.")
        case .provider(let problem): provider(problem)
        case .missingWeightUnit: String(localized: "Algunos pesos no indican la unidad. ¿En cuál los exportaste?")
        case .emptyCSV: String(localized: "Este archivo no contiene sesiones ni rutinas que se puedan importar.")
        case .unknownCSV: String(localized: "Este archivo no parece un CSV de Strong o Hevy.")
        }
    }

    /// Lo que salió mal con el proveedor externo.
    static func provider(_ problem: ProviderProblem) -> String {
        switch problem {
        case .invalidKey: String(localized: "Tu proveedor no aceptó la clave. Revísala en Ajustes → Tu asistente.")
        case .noCredit: String(localized: "Tu cuenta del proveedor no tiene saldo.")
        case .offline: String(localized: "No hay conexión con tu proveedor. Revisa tu internet.")
        case .rateLimited: String(localized: "Tu proveedor pide esperar un poco. Intenta en un minuto.")
        case .timeout: String(localized: "Tu proveedor tardó demasiado en contestar.")
        case .unavailable: String(localized: "Tu proveedor tiene problemas. Intenta más tarde.")
        case .rejected: String(localized: "Tu proveedor rechazó la petición. Revisa el modelo en Ajustes → Tu asistente.")
        }
    }

    static func unavailable(_ reason: ModelUnavailableReason) -> String {
        switch reason {
        case .deviceNotEligible:
            String(localized: "Este texto no trae el plan en el formato de Curlift, y este iPhone no tiene Apple Intelligence para leerlo.")
        case .notEnabled:
            String(localized: "Este texto no trae el plan en el formato de Curlift, y Apple Intelligence está apagado en Ajustes.")
        case .notReady:
            String(localized: "Este texto no trae el plan en el formato de Curlift, y Apple Intelligence todavía se está descargando.")
        case .unsupportedLanguage, .unsupported:
            String(localized: "Este texto no trae el plan en el formato de Curlift, y Apple Intelligence no está disponible aquí.")
        }
    }

    /// Un aviso de la lectura, para "Para revisar".
    static func issue(_ issue: ImportIssue) -> String {
        let text: String = switch issue.code {
        case .syntax(let value): Self.problem(value)
        case .unsupportedFormat(let format): String(localized: "El bloque dice «\(format)»; lo leímos con el formato de Curlift.")
        case .missingPlanName: String(localized: "El plan no trae nombre.")
        case .noDays: String(localized: "El plan no trae días.")
        case .missingDayName(let day): String(localized: "El día \(day) no trae nombre.")
        case .unknownType(let raw): String(localized: "No conocemos el tipo «\(raw)»: quedó como full body.")
        case .noExercises(let day): String(localized: "«\(day)» no trae ejercicios.")
        case .missingExerciseName: String(localized: "Un ejercicio no trae nombre.")
        case .missingSets(let exercise): String(localized: "Faltan las series de «\(exercise)».")
        case .missingReps(let exercise): String(localized: "Faltan las reps de «\(exercise)».")
        case .invalidReps(let exercise, let value): String(localized: "No entendimos las reps «\(value)» de «\(exercise)».")
        case .unknownProgression(let exercise, let value):
            String(localized: "No conocemos la progresión «\(value)» de «\(exercise)»: quedó como doble.")
        case .progressionNotSupported(let exercise, _):
            String(localized: "«\(exercise)» sube por porcentaje o reserva; por ahora queda con doble progresión.")
        case .unknownSetKind(let exercise, let value): String(localized: "No conocemos el tipo de serie «\(value)» de «\(exercise)».")
        case .supersetPartnerNotFound(let exercise, let partner):
            String(localized: "«\(exercise)» va en superserie con «\(partner)», que no está en ese día.")
        case .invalidWeeks(let value): String(localized: "No entendimos las semanas «\(value)».")
        case .deloadOutOfRange(let week): String(localized: "La descarga en la semana \(week) queda fuera del programa.")
        case .unreadableRow: String(localized: "Una fila no se pudo leer.")
        case .unknownColumns: String(localized: "No reconocimos las columnas del archivo.")
        }
        guard let line = issue.line else { return text }
        return String(localized: "Línea \(line): \(text)")
    }

    /// "214 sesiones · 38 ejercicios · desde marzo de 2024".
    static func fileSummary(_ summary: CSVSummary) -> String {
        var parts = [String(localized: "\(summary.workouts) sesiones"), String(localized: "\(summary.exercises) ejercicios")]
        if let first = summary.firstDate {
            parts.append(String(localized: "desde \(first.formatted(.dateTime.month(.wide).year()))"))
        }
        return parts.joined(separator: " · ")
    }

    // MARK: Accesibilidad

    static func stepLabel(_ index: Int) -> String {
        String(localized: "Paso \(index + 1) de 3: traer, revisar, guardar")
    }
}

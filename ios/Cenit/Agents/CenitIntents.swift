import AppIntents
import Foundation
import CenitCore
import CenitActivity
import CenitTools

// Los App Intents de Cénit: Siri, Atajos, Spotlight, el botón de acción y Apple Intelligence. No tienen lógica
// propia: cada uno llama a la capa de herramientas (`CenitToolbox`) como el asistente "Siri" (`CenitAgents.siri`), así lo
// que escriben queda en el registro de agentes, se deshace igual y lo grande pide confirmación (`requestConfirmation`).
// Los que responden datos lo hacen con un diálogo; no hay pantallas ni snippets nuevos.
//
// Apple Intelligence: el SDK de iOS 26/27 no trae un *assistant schema* para entrenamientos (los dominios son libros,
// navegador, cámara, archivos, diario, correo, fotos, presentaciones, lector, hojas de cálculo, pizarrón y procesador de
// textos). Estos intents se exponen como App Intents normales; ver `docs/agentes-herramientas.md`.

/// Un error de herramienta como error de intent: Siri dice el mensaje en el idioma de la app.
struct CenitIntentError: Error, CustomLocalizedStringResourceConvertible {
    var tool: ToolError
    var localizedStringResource: LocalizedStringResource {
        LocalizedStringResource(stringLiteral: AppLanguage.isEnglish ? tool.message : tool.mensaje)
    }

    static let noStore = CenitIntentError(tool: ToolError("sin_almacen", mensaje: "Abre Curlift una vez y vuelve a intentarlo.",
                                                          message: "Open Curlift once and try again."))
    static let noSession = CenitIntentError(tool: ToolError("sin_sesion", mensaje: "No hay una sesión abierta.",
                                                            message: "There's no open session."))
}

@MainActor
enum IntentSupport {
    static func toolbox() throws -> CenitToolbox {
        guard let toolbox = CenitAgents.toolbox(actor: CenitAgents.siri) else { throw CenitIntentError.noStore }
        return toolbox
    }

    static func run<T>(_ body: () throws(ToolError) -> T) throws -> T {
        do { return try body() } catch { throw CenitIntentError(tool: error) }
    }

    /// Para las pruebas: responde la confirmación en lugar del sistema (true confirma, false cancela).
    static var confirmationOverride: ((CambioOut) async -> Bool)?

    /// Un cambio grande queda propuesto: se le pregunta a la persona (`requestConfirmation`). Si dice que sí, se confirma; si
    /// cancela, se rechaza y queda así en el registro.
    static func confirmIfNeeded(_ change: CambioOut, toolbox: CenitToolbox, dialog: IntentDialog,
                                ask: (IntentDialog) async throws -> Void) async throws -> CambioOut {
        guard change.estado == AgentChangeStatus.proposed.rawValue, let id = UUID(uuidString: change.id) else { return change }
        if let confirmationOverride {
            guard await confirmationOverride(change) else {
                _ = try run { () throws(ToolError) in try toolbox.rechazar(id) }
                throw CenitIntentError(tool: ToolError("cancelado", mensaje: "No se cambió nada.", message: "Nothing changed."))
            }
        } else {
            do {
                try await ask(dialog)
            } catch {
                _ = try? run { () throws(ToolError) in try toolbox.rechazar(id) }
                throw error
            }
        }
        return try run { () throws(ToolError) in try toolbox.confirmar(id) }
    }

    /// "lunes", "martes"… ("Monday", "Tuesday"…) en el idioma de la app.
    static func weekdayName(_ weekday: Int) -> String {
        var calendar = WeekPlan.calendar
        calendar.locale = Locale(identifier: AppLanguage.isEnglish ? "en_US" : "es_MX")
        return calendar.weekdaySymbols[weekday % 7].dateInSentence
    }
}

// MARK: - Empezar

/// Empezar una rutina.
struct StartRoutineIntent: AppIntent {
    static let title: LocalizedStringResource = "Empezar una rutina"
    static let description = IntentDescription("Abre la sesión de una de tus rutinas, como tocar Empezar.")
    static let supportedModes: IntentModes = .foreground(.immediate)

    @Parameter(title: "Rutina")
    var routine: RoutineEntity

    init() {}
    init(routine: RoutineEntity) { self.routine = routine }

    static var parameterSummary: some ParameterSummary { Summary("Empezar \(\.$routine)") }

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        let toolbox = try IntentSupport.toolbox()
        let out = try IntentSupport.run { () throws(ToolError) in try toolbox.empezarSesion(EmpezarSesionInput(rutina: routine.id)) }
        AgentSessionHost.app?.presentSession()
        return .result(dialog: "Empezaste \(out.sesion.rutina). \(out.sesion.seriesTotales) series.")
    }
}

/// Empezar la de hoy ("Empezar la sesión de hoy"). Abre la app en la sesión de lo que toca; si ya hay una abierta, la abre y
/// sigue con ella en lugar de decir que no se puede.
struct StartTodayIntent: AppIntent {
    static let title: LocalizedStringResource = "Empezar la sesión de hoy"
    static let description = IntentDescription("Abre la sesión de lo que toca hoy (con programa, lo que dice el programa). Si ya hay una abierta, sigues con ella.")
    static let supportedModes: IntentModes = .foreground(.immediate)

    init() {}

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        if let open = AgentSessionHost.app?.session, !open.isFinished {
            AgentSessionHost.app?.presentSession()
            return .result(dialog: "Sigues con \(open.session.routineName).")
        }
        let toolbox = try IntentSupport.toolbox()
        let out = try IntentSupport.run { () throws(ToolError) in try toolbox.empezarSesion(EmpezarSesionInput()) }
        AgentSessionHost.app?.presentSession()
        return .result(dialog: "Empezaste \(out.sesion.rutina). \(out.sesion.seriesTotales) series.")
    }
}

extension IntentSupport {
    /// "Empezar la de hoy" del Centro de control: lo mismo que el atajo; si no se puede (hoy no toca nada, sin almacén), la
    /// app solo se abre.
    static func startTodayFromControl() async {
        _ = try? await StartTodayIntent().perform()
    }
}

// MARK: - Durante la sesión (Live Activity)

/// Marcar la serie hecha con lo que toca. Es `LiveActivityIntent`: corre en el proceso de la app aunque se pida desde la
/// pantalla bloqueada, y se aplica a la sesión abierta igual que el botón "Hecha" de la Live Activity. Con peso y reps
/// opcionales (Atajos, o Siri con "con 100 kilos por 5"); sin ellos, lo de la placa.
struct CompleteSetIntent: LiveActivityIntent {
    static let title: LocalizedStringResource = "Marcar la serie hecha"
    static let description = IntentDescription("Marca la serie que toca y empieza el descanso. Si dices peso y reps, se anotan esos; si no, lo que toca.")

    @Parameter(title: "Peso")
    var weight: Measurement<UnitMass>?

    @Parameter(title: "Reps", inclusiveRange: (1, 100))
    var reps: Int?

    init() {}
    init(weight: Measurement<UnitMass>? = nil, reps: Int? = nil) {
        self.weight = weight
        self.reps = reps
    }

    static var parameterSummary: some ParameterSummary { Summary("Marcar la serie hecha con \(\.$weight) por \(\.$reps)") }

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        .result(dialog: IntentDialog(try IntentSupport.completeSet(weight: weight, reps: reps)))
    }
}

/// "Anotar la serie" por voz: como `CompleteSetIntent`, pero Siri pregunta el peso y las reps (una frase de Siri no puede
/// traer números; así queda "Anotar la serie en Cénit" → "¿Cuánto peso?" → "100 kilos" → "¿Cuántas reps?" → "5").
struct LogSetIntent: LiveActivityIntent {
    static let title: LocalizedStringResource = "Anotar la serie con peso y reps"
    static let description = IntentDescription("Marca la serie que toca con el peso y las reps que digas, y empieza el descanso.")

    @Parameter(title: "Peso", requestValueDialog: "¿Cuánto peso?")
    var weight: Measurement<UnitMass>

    @Parameter(title: "Reps", inclusiveRange: (1, 100), requestValueDialog: "¿Cuántas reps?")
    var reps: Int

    init() {}
    init(weight: Measurement<UnitMass>, reps: Int) {
        self.weight = weight
        self.reps = reps
    }

    static var parameterSummary: some ParameterSummary { Summary("Anotar la serie con \(\.$weight) por \(\.$reps)") }

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        .result(dialog: IntentDialog(try IntentSupport.completeSet(weight: weight, reps: reps)))
    }
}

extension IntentSupport {
    /// Marca la serie que toca en la sesión abierta, con peso y reps si se dijeron, y dice qué quedó.
    static func completeSet(weight: Measurement<UnitMass>?, reps: Int?) throws -> LocalizedStringResource {
        guard let model = AgentSessionHost.app?.session, !model.isFinished, let ref = model.current,
              let exercise = model.session.exercise(ref.slot) else { throw CenitIntentError.noSession }
        let kilograms = weight.map { $0.converted(to: .kilograms).value }
        // Sin peso elegido no se marca un 0 kg; hay que elegirlo en la app.
        if model.weightMissing, kilograms == nil { return "Abre Curlift para elegir el peso de \(exercise.name)." }
        let previousDrop = model.session.inProgress
        model.completeFromIntent(kilograms: kilograms, reps: reps)
        guard let done = model.session.logs.last(where: { $0.ref == ref }) else {
            // En una descendente, el primer tramo sí se registra aunque todavía no cierre la serie.
            if let open = model.session.inProgress, open.ref == ref, open != previousDrop {
                return "Tramo \(open.dropSegments.count + 1) hecho"
            }
            return "Abre Curlift para elegir el peso de \(exercise.name)."
        }
        if model.isFinished { return "Serie hecha. Terminaste la sesión." }
        // La última no cierra la sesión sola desde Siri: se termina en la app, donde se puede deshacer.
        if model.current == nil { return "Serie hecha. Era la última: termina la sesión en Curlift." }
        let number = model.setNumber(ref)
        if kilograms != nil || reps != nil, !done.kind.isTimed {
            return "Serie \(number) de \(exercise.name) hecha: \(MassText.string(done.performance.weight)) × \(done.performance.reps)."
        }
        return "Serie \(number) de \(exercise.name) hecha."
    }
}

/// Saltar el descanso.
struct SkipRestIntent: LiveActivityIntent {
    static let title: LocalizedStringResource = "Saltar el descanso"
    static let description = IntentDescription("Termina el descanso y pasa a la siguiente serie.")

    init() {}

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        guard let model = AgentSessionHost.app?.session, !model.isFinished else { throw CenitIntentError.noSession }
        guard model.isResting else { return .result(dialog: "No estás descansando.") }
        model.handle(.skipRest)
        return .result(dialog: "Listo, sigue tu siguiente serie.")
    }
}

// MARK: - Preguntas

/// "¿Qué me toca hoy?"
struct TodayPlanIntent: AppIntent {
    static let title: LocalizedStringResource = "Qué me toca hoy"
    static let description = IntentDescription("Dice qué rutina toca hoy, con sus ejercicios y minutos, o si ya entrenaste.")

    init() {}

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        .result(dialog: IntentDialog(try Self.answer(try IntentSupport.toolbox())))
    }

    /// La respuesta (también para las pruebas).
    @MainActor
    static func answer(_ toolbox: CenitToolbox) throws -> LocalizedStringResource {
        let week = try IntentSupport.run { () throws(ToolError) in try toolbox.leerSemana(LeerSemanaInput()) }
        guard let day = week.dias.first(where: { $0.fecha == week.hoy }) else { return "Hoy descansas." }
        if let done = day.hechas.last { return "Hoy ya entrenaste: \(done.rutina), \(done.minutos) min." }
        guard let toca = day.toca else { return "Hoy descansas." }
        let routine = try? toolbox.leerRutinas(LeerRutinasInput(rutina: toca.rutinaId)).rutinas.first
        let name = AppLanguage.pick(es: toca.rutina, en: routine?.nombreEn ?? toca.rutina)
        return "Hoy toca \(name): \(routine?.ejercicios.count ?? 0) ejercicios, \(toca.minutos) min."
    }
}

/// "¿Cuál es mi récord en press banca?"
struct ExerciseRecordIntent: AppIntent {
    static let title: LocalizedStringResource = "Mi récord en un ejercicio"
    static let description = IntentDescription("Dice tu serie más pesada de un ejercicio y tu 1RM estimado.")

    @Parameter(title: "Ejercicio")
    var exercise: ExerciseEntity

    init() {}
    init(exercise: ExerciseEntity) { self.exercise = exercise }

    static var parameterSummary: some ParameterSummary { Summary("Mi récord en \(\.$exercise)") }

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        .result(dialog: IntentDialog(try Self.answer(exercise, toolbox: try IntentSupport.toolbox())))
    }

    @MainActor
    static func answer(_ exercise: ExerciseEntity, toolbox: CenitToolbox) throws -> LocalizedStringResource {
        let out = try IntentSupport.run { () throws(ToolError) in try toolbox.leerRecords(LeerRecordsInput(ejercicio: exercise.id)) }
        guard let record = out.records.first, let top = record.pesoMaximo else {
            return "Todavía no tienes series de \(exercise.name)."
        }
        let date = top.fecha.formatted(.dateTime.day().month(.wide))
        // Con tu peso se dice el lastre y tu mejor serie, sin un máximo estimado del puro lastre.
        let bodyweight = CenitAgents.context.flatMap { LibraryActions.exercise(exercise.id, in: $0)?.isBodyweight } ?? false
        let weight = bodyweight ? MassText.loadLabel(top.pesoKg, bodyweight: true) : MassText.string(top.pesoKg)
        if !bodyweight, let estimate = record.unoRm {
            return "Tu mejor serie de \(exercise.name): \(weight) × \(top.reps), el \(date). 1RM estimado: \(MassText.whole(estimate.centralKg))."
        }
        return "Tu mejor serie de \(exercise.name): \(weight) × \(top.reps), el \(date)."
    }
}

/// "¿Cuánto entrené esta semana?"
struct WeekSummaryIntent: AppIntent {
    static let title: LocalizedStringResource = "Cuánto entrené esta semana"
    static let description = IntentDescription("Dice tus entrenamientos y minutos de esta semana contra tu meta.")

    init() {}

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        .result(dialog: IntentDialog(try Self.answer(try IntentSupport.toolbox())))
    }

    @MainActor
    static func answer(_ toolbox: CenitToolbox) throws -> LocalizedStringResource {
        let week = try IntentSupport.run { () throws(ToolError) in try toolbox.leerSemana(LeerSemanaInput()) }
        let summary = week.resumen
        return "Esta semana: \(summary.entrenamientos) de \(summary.metaEntrenamientos) entrenamientos y \(summary.minutos) de \(summary.metaMinutos) min."
    }
}

// MARK: - Escribir

/// Registrar una sesión ya hecha (como estaba planeada).
struct LogSessionIntent: AppIntent {
    static let title: LocalizedStringResource = "Registrar una sesión"
    static let description = IntentDescription("Guarda una rutina que ya hiciste, con sus series como estaban planeadas. Se puede deshacer.")

    @Parameter(title: "Rutina")
    var routine: RoutineEntity

    @Parameter(title: "Cuándo empezó")
    var date: Date

    @Parameter(title: "Minutos", inclusiveRange: (1, 600))
    var minutes: Int?

    init() {}
    init(routine: RoutineEntity, date: Date, minutes: Int? = nil) {
        self.routine = routine
        self.date = date
        self.minutes = minutes
    }

    static var parameterSummary: some ParameterSummary { Summary("Registrar \(\.$routine) el \(\.$date)") }

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        let toolbox = try IntentSupport.toolbox()
        let start = date.formatted(.iso8601)
        let out = try IntentSupport.run { () throws(ToolError) in
            try toolbox.registrarSesion(RegistrarSesionInput(rutina: routine.id, inicio: start, minutos: minutes))
        }
        let change = try await IntentSupport.confirmIfNeeded(out.cambio, toolbox: toolbox,
                                                             dialog: "¿Registro \(routine.name)?") { try await requestConfirmation(dialog: $0) }
        _ = change
        return .result(dialog: "Registré \(routine.name) del \(date.formatted(.dateTime.weekday(.wide).day().month(.wide))).")
    }
}

/// Mover la rutina de hoy a otro día.
struct MoveTodayIntent: AppIntent {
    static let title: LocalizedStringResource = "Mover la rutina de hoy"
    static let description = IntentDescription("Pasa lo que toca hoy a otro día de esta semana. Si ese día ya tiene rutina, se intercambian.")

    @Parameter(title: "Día")
    var day: WeekdayChoice

    init() {}
    init(day: WeekdayChoice) { self.day = day }

    static var parameterSummary: some ParameterSummary { Summary("Mover la rutina de hoy al \(\.$day)") }

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        let toolbox = try IntentSupport.toolbox()
        let week = try IntentSupport.run { () throws(ToolError) in try toolbox.leerSemana(LeerSemanaInput()) }
        guard let today = week.dias.first(where: { $0.fecha == week.hoy }), let toca = today.toca else {
            throw CenitIntentError(tool: ToolError("sin_rutina_hoy", mensaje: "Hoy no toca ninguna rutina.", message: "No routine is planned today."))
        }
        let out = try IntentSupport.run { () throws(ToolError) in
            try toolbox.moverPlan(MoverPlanInput(desde: today.diaSemana, hasta: day.rawValue, rutina: toca.rutinaId))
        }
        let dayName = IntentSupport.weekdayName(day.rawValue)
        _ = try await IntentSupport.confirmIfNeeded(out.cambio, toolbox: toolbox,
                                                    dialog: "Esto cambia varias rutinas de días. ¿Muevo \(toca.rutina) al \(dayName)?") {
            try await requestConfirmation(dialog: $0)
        }
        return .result(dialog: "Moví \(toca.rutina) al \(dayName).")
    }
}

import Foundation
import SwiftData
import CenitCore
import CenitDesign
import CenitTools

/// Las herramientas de agentes sobre lo guardado. Lee de SwiftData con las mismas piezas que las pantallas
/// (`HoyData` para lo que toca, `ProgramStore` para el programa) y escribe solo por `AgentEditApplier` y
/// `PersistentAgentChangeLog`, así todo cambio queda en el registro y se deshace igual.
@MainActor
final class SwiftDataToolBackend: CenitToolBackend {
    let context: ModelContext
    /// La app abierta: para empezar la sesión en pantalla. Nil en pruebas sin UI (la sesión se abre igual, sin pantalla).
    weak var app: AppModel?
    private let clock: SessionClock
    /// La sesión abierta sin app (pruebas).
    private var detachedSession: SessionModel?

    init(context: ModelContext, app: AppModel? = nil, clock: SessionClock? = nil) {
        self.context = context
        self.app = app
        self.clock = clock ?? app?.clock ?? SystemClock()
        // Deshacer "empezar_sesion" descarta la sesión de esta app (`AgentEditApplier` la busca ahí).
        if let app { AgentSessionHost.app = app }
    }

    var now: Date { clock.now }
    var calendar: Calendar { WeekPlan.calendar }
    var unit: ToolUnit { WeightDisplay.unit == .pounds ? .lb : .kg }

    private var log: PersistentAgentChangeLog { PersistentAgentChangeLog(context: context) }

    // MARK: Lectura

    func exercises() -> [ToolExercise] {
        ((try? context.fetch(FetchDescriptor<Exercise>(sortBy: [SortDescriptor(\.key)]))) ?? []).map {
            ToolExercise(id: $0.key, nombre: $0.name, nombreEn: $0.nameEN.isEmpty ? $0.name : $0.nameEN, carga: $0.loadKindRaw,
                         musculo: $0.muscleRaw, oculto: $0.isHidden)
        }
    }

    func exerciseAliases() -> [String: [String]] { LibraryCatalog.allAliases }

    private func allRoutines() -> [Routine] {
        (try? context.fetch(FetchDescriptor<Routine>(sortBy: [SortDescriptor(\.createdAt)]))) ?? []
    }

    private func allWorkouts() -> [Workout] {
        (try? context.fetch(FetchDescriptor<Workout>(sortBy: [SortDescriptor(\.startedAt)]))) ?? []
    }

    func routines() -> [ToolRoutine] { allRoutines().map(\.toolSnapshot) }

    func sessions() -> [SesionOut] {
        allWorkouts().filter { $0.endedAt != nil && $0.startedAt <= now }.map(Self.output)
    }

    static func output(_ workout: Workout) -> SesionOut {
        var order: [String] = []
        var byKey: [String: (exercise: Exercise?, sets: [SerieHechaOut])] = [:]
        for set in workout.sortedSets {
            let key = set.exercise?.key ?? set.slot.split(separator: "#").first.map(String.init) ?? set.slot
            if byKey[key] == nil { order.append(key); byKey[key] = (set.exercise, []) }
            byKey[key]?.sets.append(SerieHechaOut(tipo: set.kindRaw, lado: set.sideRaw, pesoKg: set.weight, reps: set.reps,
                                                  segundos: set.seconds, rpe: set.rpe,
                                                  dropsKg: set.dropSegments.isEmpty ? nil : set.dropSegments.map(\.weight),
                                                  volumenKg: SetLog.volume(SetPerformance(weight: set.weight, reps: set.reps), drops: set.dropSegments,
                                                                           kind: set.kind, side: set.side, exerciseID: key),
                                                  origen: set.repSourceRaw))
        }
        let sources = workout.sortedSets.map(\.repSource)
        let origin = sources.contains(.agent) ? "agente" : (!sources.isEmpty && sources.allSatisfy { $0 == .imported } ? "importado" : "app")
        let end = workout.endedAt ?? workout.startedAt
        let duration = workout.session?.activeDuration(at: end) ?? end.timeIntervalSince(workout.startedAt)
        return SesionOut(id: SesionOut.id(startedAt: workout.startedAt), rutinaId: workout.routineKey.isEmpty ? nil : workout.routineKey,
                         rutina: workout.routineName, tipo: workout.typeRaw, inicio: workout.startedAt, fin: workout.endedAt,
                         minutos: Int((duration / 60).rounded()), terminadaAntes: workout.endedEarly, esfuerzo: workout.effortRaw,
                         kcal: workout.activeKilocalories, pulsoMedio: workout.averageHeartRate, nota: workout.notes, origen: origin,
                         ejercicios: order.compactMap { key in
                             guard let entry = byKey[key] else { return nil }
                             return SesionOut.Ejercicio(ejercicioId: key, nombre: entry.exercise?.name ?? key,
                                                        nombreEn: entry.exercise.map { $0.nameEN.isEmpty ? $0.name : $0.nameEN } ?? key,
                                                        series: entry.sets)
                         })
    }

    /// La sesión abierta: la de la app (en pantalla o con la mini barra) o una sin app.
    private var liveSession: SessionModel? {
        let model = app?.session ?? detachedSession
        return model?.isFinished == false ? model : nil
    }

    func openSession() -> SesionAbiertaOut? {
        if let model = liveSession { return Self.output(model) }
        // Sin modelo en memoria: un entrenamiento sin terminar reciente, aunque sea de ayer (se retoma al abrir la app).
        guard let workout = OpenWorkouts.resumable(in: context, now: now), let session = workout.session else { return nil }
        return SesionAbiertaOut(id: SesionOut.id(startedAt: workout.startedAt), rutinaId: workout.routineKey, rutina: workout.routineName,
                                tipo: workout.typeRaw, inicio: workout.startedAt, enPausa: session.pausedAt != nil,
                                seriesHechas: session.progress.done, seriesTotales: session.progress.total)
    }

    static func output(_ model: SessionModel) -> SesionAbiertaOut {
        SesionAbiertaOut(id: SesionOut.id(startedAt: model.session.startedAt), rutinaId: model.routineKey, rutina: model.session.routineName,
                         tipo: model.type.rawValue, inicio: model.session.startedAt, enPausa: model.isPaused,
                         seriesHechas: model.progress.done, seriesTotales: model.progress.total,
                         ejercicioActual: model.currentExercise?.exerciseID, serieActual: model.current.map { $0.index + 1 },
                         descansando: model.isResting)
    }

    func program() -> ProgramaOut? {
        guard let enrolled = ProgramStore.active(in: context), let program = enrolled.program else { return nil }
        let status = ProgramStore.status(of: enrolled, program: program, workouts: allWorkouts(), now: now)
        return ProgramaOut(id: enrolled.runID, programaId: program.id, nombre: program.name.es, nombreEn: program.name.en,
                           inicio: enrolled.startedAt, enPausa: enrolled.pausedAt != nil, terminado: status.isFinished,
                           semanaActual: status.currentWeek, semanas: status.weeksCount, tipoSemana: status.currentWeekKind.rawValue,
                           siguienteDiaId: status.nextDayID, sesionesCompletadas: status.completedSessions,
                           sesionesATiempo: status.onTimeSessions, cumplimiento: status.compliance,
                           dias: program.inWeek(status.currentWeek).days.map {
                               ProgramaOut.Dia(id: $0.id, nombre: $0.name.es, nombreEn: $0.name.en, tipo: $0.trainingType,
                                               rutinaId: $0.routineKey, diaPreferido: $0.preferredWeekday)
                           })
    }

    func week(containing date: Date) -> LeerSemanaOutput {
        let routines = allRoutines()
        let workouts = allWorkouts()
        let today = calendar.startOfDay(for: now)
        let days = WeekPlan.week(containing: date)
        // La semana de hoy, con programa: lo que dice el programa desde hoy (lo mismo que Hoy).
        let hoy = calendar.isDate(days.first ?? date, equalTo: now, toGranularity: .weekOfYear)
            ? HoyData.load(in: context, now: now) : nil
        let byKey = Dictionary(routines.map { ($0.key, $0) }, uniquingKeysWith: { a, _ in a })
        var summary = (count: 0, minutes: 0, sets: 0, kcal: 0.0)
        let out = days.map { day -> DiaOut in
            let weekday = WeekPlan.mondayBasedWeekday(day)
            let planned: String? = if let hoy, day >= today {
                hoy.days.first { calendar.isDate($0.date, inSameDayAs: day) }?.routineKey
            } else {
                WeekPlan.plannedRoutineKey(on: day, routines: routines)
            }
            let done = workouts.filter { $0.endedAt != nil && calendar.isDate($0.startedAt, inSameDayAs: day) }.map(Self.output)
            for session in done {
                summary.count += 1
                summary.minutes += session.minutos
                summary.sets += session.ejercicios.flatMap(\.series).filter { (SetKind(rawValue: $0.tipo) ?? .normal).isWorking }.count
                summary.kcal += session.kcal ?? 0
            }
            let toca = planned.flatMap { byKey[$0] }.map {
                DiaOut.Toca(rutinaId: $0.key, rutina: $0.name, tipo: $0.toneRaw, minutos: $0.estimatedMinutes)
            }
            let estado = !done.isEmpty ? "hecho" : toca == nil ? "descanso" : calendar.isDate(day, inSameDayAs: today) ? "hoy" : "planeado"
            return DiaOut(fecha: ToolCodec.day(day, calendar: calendar), diaSemana: weekday, estado: estado, toca: toca,
                          hechas: done.map { .init(sesionId: $0.id, rutinaId: $0.rutinaId, rutina: $0.rutina, tipo: $0.tipo, minutos: $0.minutos) })
        }
        let goals = (try? context.fetch(FetchDescriptor<WeeklyGoals>()).first) ?? WeeklyGoals()
        return LeerSemanaOutput(unidad: unit.rawValue, inicio: days.first.map { ToolCodec.day($0, calendar: calendar) } ?? "",
                                hoy: ToolCodec.day(now, calendar: calendar), dias: out,
                                resumen: SemanaResumen(entrenamientos: summary.count, minutos: summary.minutes, seriesDeTrabajo: summary.sets,
                                                       kcal: summary.kcal, metaEntrenamientos: goals.workouts, metaMinutos: goals.minutes,
                                                       metaKcal: goals.kilocalories),
                                sesionAbierta: openSession())
    }

    // MARK: Escritura

    func commit(_ change: AgentChange) throws(ToolError) {
        if change.status == .applied {
            let applier = AgentEditApplier(context: context, now: now)
            do {
                for edit in change.edits { try applier.check(edit) }
                for edit in change.edits { try applier.apply(edit) }
            } catch {
                throw Self.toolError(error)
            }
        }
        log.record(change)
    }

    func recordApplied(_ change: AgentChange) { log.record(change) }

    func changes() -> [AgentChange] { log.all() }

    func undo(_ id: UUID) throws(ToolError) {
        do { try log.undo(id, now: now) } catch { throw Self.toolError(error) }
    }

    func confirm(_ id: UUID) throws(ToolError) {
        do { try log.confirm(id, now: now) } catch { throw Self.toolError(error) }
    }

    func reject(_ id: UUID) { log.reject(id, now: now) }

    func startSession(routineID: String) throws(ToolError) -> SesionAbiertaOut {
        if let open = openSession() {
            throw ToolError("sesion_abierta", mensaje: "Ya hay una sesión abierta: \(open.rutina).",
                            message: "A session is already open: \(open.rutina).", opciones: [open.id])
        }
        guard let routine = allRoutines().first(where: { $0.key == routineID }) else {
            throw ToolError("rutina_desconocida", mensaje: "No hay una rutina con ese id.", message: "No routine has that id.", campo: "rutina")
        }
        guard !routine.sortedItems.isEmpty else {
            throw ToolError("rutina_vacia", mensaje: "La rutina no tiene ejercicios.", message: "The routine has no exercises.", campo: "rutina")
        }
        if let app {
            app.start(routine, context: context)
        } else {
            detachedSession = SessionModel(routine: routine, context: context, clock: clock)
        }
        guard let model = liveSession else {
            throw ToolError("error", mensaje: "No se pudo empezar la sesión.", message: "The session couldn't start.")
        }
        return Self.output(model)
    }

    static func toolError(_ error: AgentUndoError) -> ToolError {
        switch error {
        case .notFound:
            ToolError("no_encontrado", mensaje: "No existe ese cambio.", message: "That change doesn't exist.", campo: "cambio_id")
        case .notApplied(let status):
            ToolError("no_se_puede_deshacer", mensaje: "Ese cambio está \(status.rawValue): solo se deshace lo aplicado y solo se confirma lo propuesto.",
                      message: "That change is \(status.rawValue): only applied changes can be undone and only proposed ones confirmed.",
                      campo: "cambio_id")
        case .unsupported:
            ToolError("no_se_puede_deshacer", mensaje: "Curlift no sabe aplicar ese cambio.", message: "Curlift can't apply that change.")
        case .conflict:
            ToolError("conflicto", mensaje: "Lo que hay ya no es lo que había: la persona lo cambió después. No se tocó nada.",
                      message: "The data changed since (the person edited it). Nothing was touched.")
        }
    }
}

// MARK: - El asistente de la app

/// Las herramientas de la app para un actor: la persona (App Intents con su confirmación), el modelo del teléfono o uno
/// externo. Un solo lugar arma el backend, para que Siri, Atajos y los modelos usen la misma capa.
@MainActor
enum CenitAgents {
    /// El almacén de la app. Lo registra `CenitApp` al arrancar; las pruebas ponen uno en memoria.
    static var container: ModelContainer?
    /// El contexto a usar: el principal del almacén registrado, o el que pongan las pruebas.
    static var contextOverride: ModelContext?

    static var context: ModelContext? { contextOverride ?? container?.mainContext }

    static func backend() -> SwiftDataToolBackend? {
        guard let context else { return nil }
        return SwiftDataToolBackend(context: context, app: AgentSessionHost.app)
    }

    static func toolbox(actor: AgentActor) -> CenitToolbox? {
        backend().map { CenitToolbox(backend: $0, actor: actor) }
    }

    /// Quien llama por Siri, Atajos, Spotlight o Apple Intelligence: cuenta como asistente, así lo que haga queda
    /// en "Esto cambió tu asistente".
    static let siri = AgentActor.localModel(name: "Siri")
    /// El modelo del teléfono (Foundation Models).
    static let onDevice = AgentActor.localModel(name: "Apple Foundation Models")
}

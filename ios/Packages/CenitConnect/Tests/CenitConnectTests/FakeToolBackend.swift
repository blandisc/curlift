import Foundation
import CenitCore
@testable import CenitTools

/// Copia del backend en memoria de las pruebas de CenitTools (las pruebas de otro paquete no se pueden importar). Un backend en memoria para probar la capa sin SwiftData: guarda los cambios y aplica lo básico (crear y cambiar rutinas,
/// registrar sesiones) para que lo que se lee después de escribir tenga sentido. El de verdad está en la app
/// (`SwiftDataToolBackend`) y tiene sus propias pruebas.
@MainActor
final class FakeBackend: CenitToolBackend {
    var now: Date
    var calendar: Calendar
    var unit: ToolUnit = .kg
    var library: [ToolExercise] = [
        ToolExercise(id: "bench-press", nombre: "Press banca", nombreEn: "Bench press", carga: "barbell", musculo: "chest"),
        ToolExercise(id: "incline-db-press", nombre: "Press inclinado", nombreEn: "Incline press", carga: "dumbbells", musculo: "chest"),
        ToolExercise(id: "squat", nombre: "Sentadilla", nombreEn: "Squat", carga: "barbell", musculo: "legs"),
        ToolExercise(id: "deadlift", nombre: "Peso muerto", nombreEn: "Deadlift", carga: "barbell", musculo: "back"),
        ToolExercise(id: "db-row", nombre: "Remo con mancuerna", nombreEn: "Dumbbell row", carga: "dumbbells", musculo: "back"),
        ToolExercise(id: "plank", nombre: "Plancha", nombreEn: "Plank", carga: "bodyweight", musculo: "core"),
    ]
    var storedRoutines: [ToolRoutine]
    var storedSessions: [SesionOut] = []
    var log: [AgentChange] = []
    var open: SesionAbiertaOut?
    var programOut: ProgramaOut?

    init(now: Date) {
        self.now = now
        var calendar = Calendar(identifier: .gregorian)
        calendar.firstWeekday = 2
        calendar.timeZone = TimeZone(identifier: "America/Mexico_City")!
        self.calendar = calendar
        storedRoutines = [
            ToolRoutine(id: "empuje-b", nombre: "Empuje B", nombreEn: "Push B", tipo: "empuje", minutos: 55, dias: [4], ejercicios: [
                ToolRoutineItem(ejercicioId: "bench-press", series: Array(repeating: ToolSet(spec: .work(100, reps: 6)), count: 4)),
                ToolRoutineItem(ejercicioId: "incline-db-press", series: Array(repeating: ToolSet(spec: .work(32, reps: 10)), count: 3)),
            ]),
            ToolRoutine(id: "pierna", nombre: "Pierna", nombreEn: "Legs", tipo: "pierna", minutos: 60, dias: [1], ejercicios: [
                ToolRoutineItem(ejercicioId: "squat", series: Array(repeating: ToolSet(spec: .work(110, reps: 5)), count: 3)),
            ]),
        ]
    }

    func exercises() -> [ToolExercise] { library }
    func exerciseAliases() -> [String: [String]] { [:] }
    func routines() -> [ToolRoutine] { storedRoutines }
    func sessions() -> [SesionOut] { storedSessions.sorted { $0.inicio < $1.inicio } }
    func openSession() -> SesionAbiertaOut? { open }
    func program() -> ProgramaOut? { programOut }

    func week(containing date: Date) -> LeerSemanaOutput {
        let start = calendar.dateInterval(of: .weekOfYear, for: date)!.start
        let days = (0..<7).map { offset -> DiaOut in
            let day = calendar.date(byAdding: .day, value: offset, to: start)!
            let weekday = offset + 1
            let toca = storedRoutines.first { $0.dias.contains(weekday) }.map {
                DiaOut.Toca(rutinaId: $0.id, rutina: $0.nombre, tipo: $0.tipo, minutos: $0.minutos)
            }
            let isToday = calendar.isDate(day, inSameDayAs: now)
            return DiaOut(fecha: ToolCodec.day(day, calendar: calendar), diaSemana: weekday,
                          estado: toca == nil ? "descanso" : (isToday ? "hoy" : "planeado"), toca: toca, hechas: [])
        }
        return LeerSemanaOutput(unidad: unit.rawValue, inicio: ToolCodec.day(start, calendar: calendar), hoy: ToolCodec.day(now, calendar: calendar),
                                dias: days, resumen: SemanaResumen(entrenamientos: 0, minutos: 0, seriesDeTrabajo: 0, kcal: 0,
                                                                  metaEntrenamientos: 5, metaMinutos: 250, metaKcal: 2000),
                                sesionAbierta: open)
    }

    func commit(_ change: AgentChange) throws(ToolError) {
        if change.status == .applied { try apply(change.edits) }
        log.insert(change, at: 0)
    }

    func recordApplied(_ change: AgentChange) { log.insert(change, at: 0) }
    func changes() -> [AgentChange] { log }

    func undo(_ id: UUID) throws(ToolError) {
        guard let index = log.firstIndex(where: { $0.id == id }), log[index].status == .applied else {
            throw ToolError("no_se_puede_deshacer", mensaje: "No.", message: "No.")
        }
        try apply(log[index].undo)
        log[index].status = .undone
    }

    func confirm(_ id: UUID) throws(ToolError) {
        guard let index = log.firstIndex(where: { $0.id == id }), log[index].status == .proposed else {
            throw ToolError("no_encontrado", mensaje: "No.", message: "No.")
        }
        try apply(log[index].edits)
        log[index].status = .applied
    }

    func reject(_ id: UUID) {
        guard let index = log.firstIndex(where: { $0.id == id }), log[index].status == .proposed else { return }
        log[index].status = .rejected
    }

    func startSession(routineID: String) throws(ToolError) -> SesionAbiertaOut {
        let routine = storedRoutines.first { $0.id == routineID }!
        let session = SesionAbiertaOut(id: SesionOut.id(startedAt: now), rutinaId: routine.id, rutina: routine.nombre, tipo: routine.tipo,
                                       inicio: now, enPausa: false, seriesHechas: 0, seriesTotales: routine.ejercicios.flatMap(\.series).count)
        open = session
        return session
    }

    private func apply(_ edits: [AgentEdit]) throws(ToolError) {
        for edit in edits {
            switch edit {
            case .create(let entity, let snapshot) where entity.kind == "routine":
                storedRoutines.append(ToolCodec.value(ToolRoutine.self, from: snapshot)!)
            case .delete(let entity, _) where entity.kind == "routine":
                storedRoutines.removeAll { $0.id == entity.id }
            case .update(let entity, let field, _, let to) where entity.kind == "routine":
                guard let index = storedRoutines.firstIndex(where: { $0.id == entity.id }) else { continue }
                switch (field, to) {
                case ("weekdays", .array(let days)):
                    storedRoutines[index].dias = days.compactMap { if case .number(let n) = $0 { Int(n) } else { nil } }.sorted()
                case ("name", .string(let name)): storedRoutines[index].nombre = name
                case ("nameEN", .string(let name)): storedRoutines[index].nombreEn = name
                case ("trainingType", .string(let type)): storedRoutines[index].tipo = type
                case ("estimatedMinutes", .number(let minutes)): storedRoutines[index].minutos = Int(minutes)
                case ("items", let items): storedRoutines[index].ejercicios = ToolCodec.value([ToolRoutineItem].self, from: items)!
                default: break
                }
            case .create(let entity, let snapshot) where entity.kind == "workout":
                let logged = ToolCodec.value(ToolLoggedSession.self, from: snapshot)!
                storedSessions.append(SesionOut(id: logged.id, rutinaId: logged.rutinaId, rutina: logged.rutina, tipo: logged.tipo,
                                                inicio: logged.inicio, fin: logged.fin, minutos: 60, terminadaAntes: false,
                                                esfuerzo: logged.esfuerzo, kcal: nil, pulsoMedio: nil, nota: logged.nota, origen: "agente",
                                                ejercicios: logged.ejercicios.map { exercise in
                                                    .init(ejercicioId: exercise.ejercicioId, nombre: exercise.ejercicioId, nombreEn: exercise.ejercicioId,
                                                          series: exercise.series.map {
                                                              SerieHechaOut(tipo: $0.tipo, lado: $0.lado, pesoKg: $0.pesoKg, reps: $0.reps ?? 0, origen: "agent")
                                                          })
                                                }))
            case .delete(let entity, _) where entity.kind == "workout":
                storedSessions.removeAll { $0.id == entity.id }
            default:
                continue
            }
        }
    }
}

extension FakeBackend {
    /// Una sesión pasada de press banca.
    func addBench(_ date: Date, _ sets: [(Double, Int)]) {
        storedSessions.append(SesionOut(id: SesionOut.id(startedAt: date), rutinaId: "empuje-b", rutina: "Empuje B", tipo: "empuje",
                                        inicio: date, fin: date.addingTimeInterval(3600), minutos: 60, terminadaAntes: false, esfuerzo: nil,
                                        kcal: nil, pulsoMedio: nil, nota: nil, origen: "app",
                                        ejercicios: [.init(ejercicioId: "bench-press", nombre: "Press banca", nombreEn: "Bench press",
                                                           series: sets.map { SerieHechaOut(tipo: "normal", lado: "both", pesoKg: $0.0, reps: $0.1, origen: "manual") })]))
    }
}

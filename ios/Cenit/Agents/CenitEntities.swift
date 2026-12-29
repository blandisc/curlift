import AppIntents
import Foundation
import SwiftData
import CenitCore
import CenitImport
import CenitTools

// Las entidades de App Intents (Siri, Atajos, Spotlight y Apple Intelligence): rutina, ejercicio y sesión. Se leen del
// almacén de la app (`CenitAgents.context`) con la misma capa de herramientas; buscar por nombre entiende español,
// inglés, sinónimos y erratas (`ExerciseMatcher`).

/// Una rutina.
struct RoutineEntity: AppEntity, Identifiable, Sendable {
    static let typeDisplayRepresentation = TypeDisplayRepresentation(name: "Rutina")
    static let defaultQuery = RoutineQuery()

    var id: String
    var name: String
    var exercises: Int
    var workingSets: Int
    var minutes: Int

    var displayRepresentation: DisplayRepresentation {
        DisplayRepresentation(title: "\(name)", subtitle: "\(exercises) ejercicios · \(workingSets) series · \(minutes) min")
    }

    init(_ routine: RutinaOut) {
        id = routine.id
        name = AppLanguage.pick(es: routine.nombre, en: routine.nombreEn)
        exercises = routine.ejercicios.count
        workingSets = routine.seriesDeTrabajo
        minutes = routine.minutos
    }
}

struct RoutineQuery: EntityStringQuery {
    @MainActor
    private func all() -> [RoutineEntity] {
        guard let toolbox = CenitAgents.toolbox(actor: .user), let out = try? toolbox.leerRutinas(LeerRutinasInput()) else { return [] }
        return out.rutinas.map(RoutineEntity.init)
    }

    @MainActor
    func entities(for identifiers: [RoutineEntity.ID]) async throws -> [RoutineEntity] {
        all().filter { identifiers.contains($0.id) }
    }

    @MainActor
    func entities(matching string: String) async throws -> [RoutineEntity] {
        guard let toolbox = CenitAgents.toolbox(actor: .user),
              let out = try? toolbox.leerRutinas(LeerRutinasInput(rutina: string)) else { return [] }
        return out.rutinas.map(RoutineEntity.init)
    }

    @MainActor
    func suggestedEntities() async throws -> [RoutineEntity] { all() }
}

/// Un ejercicio de la biblioteca.
struct ExerciseEntity: AppEntity, Identifiable, Sendable {
    static let typeDisplayRepresentation = TypeDisplayRepresentation(name: "Ejercicio")
    static let defaultQuery = ExerciseQuery()

    var id: String
    var name: String

    var displayRepresentation: DisplayRepresentation { DisplayRepresentation(title: "\(name)") }

    init(_ exercise: ToolExercise) {
        id = exercise.id
        name = AppLanguage.pick(es: exercise.nombre, en: exercise.nombreEn)
    }
}

struct ExerciseQuery: EntityStringQuery {
    @MainActor
    private func library() -> [ToolExercise] {
        (CenitAgents.backend()?.exercises() ?? []).filter { !$0.oculto }
    }

    @MainActor
    func entities(for identifiers: [ExerciseEntity.ID]) async throws -> [ExerciseEntity] {
        library().filter { identifiers.contains($0.id) }.map(ExerciseEntity.init)
    }

    /// Buscar mientras se escribe, como la Biblioteca: español, inglés, sinónimos, erratas y el músculo.
    @MainActor
    func entities(matching string: String) async throws -> [ExerciseEntity] {
        let library = library()
        let matcher = ExerciseMatcher(library: library.map { LibraryExercise(key: $0.id, name: $0.nombre, nameEN: $0.nombreEn, load: $0.carga,
                                                                                     tags: MuscleGroup(rawValue: $0.musculo)?.searchWords ?? []) },
                                      aliases: LibraryCatalog.allAliases)
        let byKey = Dictionary(library.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
        return matcher.search(string, limit: 10).compactMap { byKey[$0] }.map(ExerciseEntity.init)
    }

    /// Los que tienen historial, del más reciente al más viejo.
    @MainActor
    func suggestedEntities() async throws -> [ExerciseEntity] {
        guard let toolbox = CenitAgents.toolbox(actor: .user), let out = try? toolbox.leerRecords(LeerRecordsInput()) else { return [] }
        let byKey = Dictionary(library().map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
        return out.records.prefix(20).compactMap { byKey[$0.ejercicioId] }.map(ExerciseEntity.init)
    }
}

/// Una sesión del historial.
struct SessionEntity: AppEntity, Identifiable, Sendable {
    static let typeDisplayRepresentation = TypeDisplayRepresentation(name: "Sesión")
    static let defaultQuery = SessionQuery()

    var id: String
    var routine: String
    var date: Date
    var minutes: Int

    var displayRepresentation: DisplayRepresentation {
        DisplayRepresentation(title: "\(routine)", subtitle: "\(date.formatted(date: .abbreviated, time: .shortened)) · \(minutes) min")
    }

    init(_ session: SesionOut) {
        id = session.id
        routine = session.rutina
        date = session.inicio
        minutes = session.minutos
    }
}

struct SessionQuery: EntityStringQuery {
    @MainActor
    private func sessions(_ input: LeerHistorialInput) -> [SessionEntity] {
        guard let toolbox = CenitAgents.toolbox(actor: .user), let out = try? toolbox.leerHistorial(input) else { return [] }
        return out.sesiones.map(SessionEntity.init)
    }

    @MainActor
    func entities(for identifiers: [SessionEntity.ID]) async throws -> [SessionEntity] {
        sessions(LeerHistorialInput(limite: 200)).filter { identifiers.contains($0.id) }
    }

    @MainActor
    func entities(matching string: String) async throws -> [SessionEntity] {
        sessions(LeerHistorialInput(rutina: string, limite: 20))
    }

    @MainActor
    func suggestedEntities() async throws -> [SessionEntity] { sessions(LeerHistorialInput(limite: 10)) }
}

/// Un día de la semana, para mover el plan.
enum WeekdayChoice: Int, AppEnum, CaseIterable, Sendable {
    case lunes = 1, martes, miercoles, jueves, viernes, sabado, domingo

    static let typeDisplayRepresentation = TypeDisplayRepresentation(name: "Día de la semana")
    static let caseDisplayRepresentations: [WeekdayChoice: DisplayRepresentation] = [
        .lunes: "Lunes", .martes: "Martes", .miercoles: "Miércoles", .jueves: "Jueves", .viernes: "Viernes",
        .sabado: "Sábado", .domingo: "Domingo",
    ]
}

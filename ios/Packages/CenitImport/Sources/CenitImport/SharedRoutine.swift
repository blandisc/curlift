import Foundation
import CenitCore

/// CR: una rutina que se pasa de un iPhone a otro como archivo «.cenit» (WhatsApp, Mensajes, AirDrop). Lleva lo que la
/// rutina pide; nunca tus pesos ni tus notas. Al abrirse pasa por «Revisa tu plan», como cualquier plan.
public struct SharedRoutine: Codable, Hashable, Sendable {
    public struct Item: Codable, Hashable, Sendable {
        /// La clave del catálogo. Nil: un ejercicio propio, que quien la recibe busca o crea por su nombre.
        public var key: String?
        public var name: String
        public var sets: [Set]
        public var minReps: Int?
        public var maxReps: Int?
        public var rest: Int?
        public var superset: Int?
        public var progression: DeclaredProgression?

        public init(key: String?, name: String, sets: [Set], minReps: Int? = nil, maxReps: Int? = nil, rest: Int? = nil,
                    superset: Int? = nil, progression: DeclaredProgression? = nil) {
            self.key = key
            self.name = name
            self.sets = sets
            self.minReps = minReps
            self.maxReps = maxReps
            self.rest = rest
            self.superset = superset
            self.progression = progression
        }
    }

    public struct Set: Codable, Hashable, Sendable {
        public var kind: SetKind
        public var side: SetSide
        public var reps: Int?
        public var seconds: Int?
        public var rpe: Double?

        public init(kind: SetKind, side: SetSide = .both, reps: Int?, seconds: Int? = nil, rpe: Double? = nil) {
            self.kind = kind
            self.side = side
            self.reps = reps
            self.seconds = seconds
            self.rpe = rpe
        }
    }

    public static let fileExtension = "cenit"
    public static let typeIdentifier = "com.cenit.app.rutina"
    public static let currentVersion = 1
    /// Topes: un archivo de fuera no puede llenar la app.
    public static let maxBytes = 512 * 1024
    public static let maxExercises = 60
    public static let maxSets = 40
    public static let maxNameLength = 80

    public var version: Int
    public var name: String
    public var type: ImportedTrainingType
    public var items: [Item]

    public init(name: String, type: ImportedTrainingType, items: [Item]) {
        version = Self.currentVersion
        self.name = name
        self.type = type
        self.items = items
    }

    public enum ReadError: Error, Equatable {
        /// No es una rutina de Cénit, o llegó dañada.
        case unreadable
        /// La hizo una versión más nueva de Cénit.
        case newerVersion
    }

    public func data() throws -> Data { try JSONEncoder().encode(self) }

    public static func read(_ data: Data) throws(ReadError) -> SharedRoutine {
        struct Header: Decodable { var version: Int }
        guard data.count <= maxBytes, let header = try? JSONDecoder().decode(Header.self, from: data) else { throw .unreadable }
        guard header.version <= currentVersion else { throw .newerVersion }
        guard let routine = try? JSONDecoder().decode(SharedRoutine.self, from: data), routine.isValid else { throw .unreadable }
        return routine
    }

    /// Todo dentro de lo que la app sabe guardar.
    var isValid: Bool {
        guard version >= 1, !items.isEmpty, items.count <= Self.maxExercises else { return false }
        return items.allSatisfy { item in
            !Self.clean(item.name).isEmpty && (1...Self.maxSets).contains(item.sets.count)
                && [item.minReps, item.maxReps].allSatisfy { $0.map((1...999).contains) ?? true }
                && item.rest.map((0...3600).contains) ?? true
                && (item.progression?.incrementKg).map { $0.isFinite && (0...100).contains($0) } ?? true
                && item.sets.allSatisfy { set in
                    set.reps.map((0...999).contains) ?? true && set.seconds.map((0...7200).contains) ?? true
                        && set.rpe.map((0...10).contains) ?? true
                }
        }
    }

    static func clean(_ name: String) -> String {
        String(name.components(separatedBy: .controlCharacters).joined(separator: " ")
            .trimmingCharacters(in: .whitespacesAndNewlines).prefix(maxNameLength))
    }

    /// Como plan, para «Revisa tu plan». Sin pesos: cada quien pone los suyos en la primera serie.
    public var plan: ImportedPlan {
        let title = Self.clean(name)
        let exercises = items.map { item in
            ImportedExercise(name: Self.clean(item.name), libraryKey: item.key, sets: item.sets.map {
                ImportedSet(kind: $0.kind, side: $0.side, reps: $0.reps, seconds: $0.seconds, rpe: $0.rpe)
            }, repRange: item.minReps.flatMap { low in item.maxReps.map { RepRange(min: low, max: $0) } },
            restSeconds: item.rest, progression: item.progression, supersetGroup: item.superset)
        }
        return ImportedPlan(name: title, origin: .shared, routines: [ImportedRoutine(name: title, type: type, exercises: exercises)])
    }
}

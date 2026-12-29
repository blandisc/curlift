import Foundation
import SwiftData
import CenitCore

/// Lo escrito sobre una rutina (esquema V3): de qué se trata, según Cénit, y lo que anota la persona. Vive en su propia
/// tabla, unida a la rutina por su clave (`Routine.key`), para no cambiar la forma de `Routine`: cambiarle el nombre no la
/// pierde y las rutinas de antes quedan sin nota.
///
/// Lo de Cénit y lo de la persona van en campos distintos: traer el texto nuevo de un programa solo toca `explanationData`.
///
/// Nada de esto sale por los asistentes, los atajos ni al compartir la rutina (`RoutineNotesTests`): solo va al respaldo.
/// Listo para CloudKit: todo con valor por omisión, sin relaciones ni atributos únicos.
@Model
final class RoutineNote {
    /// `Routine.key`.
    var routineKey: String = ""
    /// La explicación de Cénit, copiada al empezar el programa (JSON de `RoutineExplanation`): sigue ahí aunque el programa cambie o
    /// se deje de ofrecer.
    var explanationData: Data?
    /// Cómo dejó la persona esa explicación, si la cambió.
    var editedExplanation: String?
    /// La nota de la persona.
    var note: String?
    var updatedAt: Date = Date.distantPast

    init(routineKey: String) { self.routineKey = routineKey }

    /// La de Cénit, como la escribió Cénit.
    var explanation: RoutineExplanation? {
        get { explanationData.flatMap { try? JSONDecoder().decode(RoutineExplanation.self, from: $0) } }
        set { explanationData = newValue.flatMap { try? JSONEncoder().encode($0) } }
    }

    var isEmpty: Bool { explanationData == nil && editedExplanation == nil && note == nil }
}

enum RoutineNoteSchema {
    static let models: [any PersistentModel.Type] = [RoutineNote.self]
}

/// La explicación de Cénit para una rutina que salió de un programa, completa: con ella no hace falta el catálogo.
struct RoutineExplanation: Codable, Hashable, Sendable {
    struct Study: Codable, Hashable, Sendable {
        var citation: ProgramText
        var title: String
        var pubMedID: String
    }

    struct Idea: Codable, Hashable, Sendable {
        var text: ProgramText
        var studies: [Study]
        /// Los ejercicios que nombra (`ProgramLibrary.named`).
        var names: [String]?
    }

    var programID: String
    var dayID: String
    var programName: ProgramText
    /// De qué se trata ese día.
    var about: ProgramText?
    /// Los ejercicios que nombra `about`.
    var aboutNames: [String]?
    var ideas: [Idea]

    /// Nil si el programa no trae explicación.
    init?(program: Program, day: ProgramDay) {
        guard let guide = ProgramGuide.guide(program.id) else { return nil }
        programID = program.id
        dayID = day.id
        programName = program.name
        about = guide.about(day, in: program)
        aboutNames = guide.named(day, in: program)
        ideas = guide.explanation.map { idea in
            Idea(text: idea.text, studies: idea.sources.map { Study(citation: $0.citation, title: $0.title, pubMedID: $0.pubMedID) }, names: idea.names)
        }
    }

    /// Lo que aplica a una rutina: el programa habla de toda la semana y la nota es de una sola rutina, así que lo que nombra un
    /// ejercicio que la rutina no trae no sale. Se compara por clave, no por palabras: da igual el idioma, y si le cambias los
    /// ejercicios a la rutina, la nota cambia con ella. Lo que no dice qué nombra tampoco sale: no se puede comprobar.
    func ideas(for exercises: Set<String>) -> [Idea] { ideas.filter { ProgramLibrary.shared.has($0.names, in: exercises) } }

    /// De qué se trata, si sigue siendo cierto para esta rutina.
    func about(for exercises: Set<String>) -> ProgramText? { ProgramLibrary.shared.has(aboutNames, in: exercises) ? about : nil }
}

/// Leer y escribir lo de una rutina. Nada aquí guarda solo: guarda quien llama, junto con lo suyo.
@MainActor
enum RoutineNotes {
    /// Todas las de una rutina, la más nueva primero. Debe haber una; con iCloud podrían llegar dos.
    private static func all(_ key: String, in context: ModelContext) -> [RoutineNote] {
        let found = (try? context.fetch(FetchDescriptor<RoutineNote>(predicate: #Predicate { $0.routineKey == key }))) ?? []
        return found.sorted { $0.updatedAt > $1.updatedAt }
    }

    static func note(for key: String, in context: ModelContext) -> RoutineNote? { all(key, in: context).first }

    /// Pone la explicación de Cénit, o la de ahora si cambió. Lo de la persona no se toca.
    static func explain(_ key: String, program: Program, day: ProgramDay, in context: ModelContext, now: Date = .now) {
        guard let explanation = RoutineExplanation(program: program, day: day) else { return }
        change(key, in: context, now: now) { $0.explanation = explanation }
    }

    /// La nota de la persona. Vacía, se quita.
    static func write(_ text: String, for key: String, in context: ModelContext, now: Date = .now) {
        change(key, in: context, now: now) { $0.note = clean(text) }
    }

    /// La explicación como la dejó la persona. Vacía, vuelve la de Cénit.
    static func editExplanation(_ text: String, for key: String, in context: ModelContext, now: Date = .now) {
        change(key, in: context, now: now) { $0.editedExplanation = clean(text) }
    }

    /// La copia de una rutina lleva lo mismo, y desde ahí cada una por su lado.
    static func copy(from key: String, to other: String, in context: ModelContext, now: Date = .now) {
        guard key != other, let source = note(for: key, in: context) else { return }
        change(other, in: context, now: now) {
            $0.explanationData = source.explanationData
            $0.editedExplanation = source.editedExplanation
            $0.note = source.note
        }
    }

    static func delete(for key: String, in context: ModelContext) {
        for note in all(key, in: context) { context.delete(note) }
    }

    private static func change(_ key: String, in context: ModelContext, now: Date, _ body: (RoutineNote) -> Void) {
        let existing = note(for: key, in: context)
        let note = existing ?? RoutineNote(routineKey: key)
        body(note)
        note.updatedAt = now
        if existing == nil, !note.isEmpty { context.insert(note) }
        if existing != nil, note.isEmpty { delete(for: key, in: context) }
    }

    private static func clean(_ text: String) -> String? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }
}

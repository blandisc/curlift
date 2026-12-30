import Testing
import Foundation
import SwiftData
import CenitCore
import CenitImport
import CenitTools
@testable import Cenit

/// Lo escrito sobre una rutina: sigue a su rutina y no sale del iPhone más que en el respaldo.
/// La actualización de las bases de antes la revisa `SchemaLockTests`; el respaldo, `BackupTests`.
@MainActor
@Suite("Notas de las rutinas")
struct RoutineNotesTests {
    private func count(_ context: ModelContext) throws -> Int { try context.fetchCount(FetchDescriptor<RoutineNote>()) }

    @Test("Al empezar un programa, cada rutina suya lleva la explicación de su día; las que ya tenías siguen sin nota")
    func programRoutinesAreExplained() throws {
        let context = try makeContext()
        let before = try context.fetch(FetchDescriptor<Routine>()).map(\.key)
        #expect(try count(context) == 0)
        for program in ProgramCatalog.all {
            let guide = try #require(ProgramGuide.guide(program.id))
            let enrolled = ProgramStore.start(program, context: context, now: canvasToday)
            for key in Set(enrolled.sortedDays.map(\.routineKey)) where !before.contains(key) {
                let explanation = try #require(RoutineNotes.note(for: key, in: context)?.explanation, "\(key) sin explicación")
                #expect(explanation.programID == program.id)
                #expect(explanation.about != nil, "\(key) no dice de qué se trata")
                #expect(explanation.ideas.map(\.text) == guide.explanation.map(\.text))
                #expect(explanation.ideas.allSatisfy { !$0.studies.isEmpty })
            }
        }
        for key in before { #expect(RoutineNotes.note(for: key, in: context) == nil) }
    }

    @Test("El texto nuevo de Cénit no toca lo que escribió la persona, y vaciar lo suyo deja lo de Cénit")
    func yoursAndOursAreApart() throws {
        let context = try makeContext()
        let program = try #require(ProgramCatalog.all.first)
        let days = program.rotation ?? program.days
        let key = Seed.pushKey
        RoutineNotes.explain(key, program: program, day: days[0], in: context)
        RoutineNotes.write("  Llegar con agua\n", for: key, in: context)
        RoutineNotes.editExplanation("A mi modo", for: key, in: context)
        RoutineNotes.explain(key, program: program, day: days[1], in: context)
        let note = try #require(RoutineNotes.note(for: key, in: context))
        #expect(note.note == "Llegar con agua")
        #expect(note.editedExplanation == "A mi modo")
        #expect(note.explanation?.dayID == days[1].id)
        RoutineNotes.write("", for: key, in: context)
        RoutineNotes.editExplanation(" ", for: key, in: context)
        #expect(note.note == nil && note.editedExplanation == nil && note.explanation != nil)
        #expect(try count(context) == 1)
        // Una nota vacía no deja fila.
        RoutineNotes.write("Algo", for: Seed.legsKey, in: context)
        RoutineNotes.write("", for: Seed.legsKey, in: context)
        #expect(RoutineNotes.note(for: Seed.legsKey, in: context) == nil)
    }

    @Test("Duplicar lleva la nota a la copia y desde ahí cada una por su lado; cambiar el nombre no la pierde")
    func followsTheRoutine() throws {
        let context = try makeContext()
        let routine = try pushRoutine(context)
        RoutineNotes.write("Llegar con agua", for: routine.key, in: context)
        let copy = RoutineDraft.duplicate(routine, existing: [routine.name], context: context, now: canvasToday)
        #expect(copy.key != routine.key)
        #expect(RoutineNotes.note(for: copy.key, in: context)?.note == "Llegar con agua")
        RoutineNotes.write("Otra cosa", for: copy.key, in: context)
        #expect(RoutineNotes.note(for: routine.key, in: context)?.note == "Llegar con agua")

        var draft = RoutineDraft(routine: routine)
        draft.name = "Pecho del lunes"
        draft.save(into: routine, context: context, now: canvasToday)
        #expect(RoutineNotes.note(for: routine.key, in: context)?.note == "Llegar con agua")

        // Sin nota, la copia tampoco lleva.
        let legs = try #require(try context.fetch(FetchDescriptor<Routine>()).first { $0.key == Seed.legsKey })
        let plain = RoutineDraft.duplicate(legs, existing: [], context: context, now: canvasToday)
        #expect(RoutineNotes.note(for: plain.key, in: context) == nil)
    }

    @Test("Borrar la rutina borra su nota y ninguna otra; borrar todo las borra todas")
    func deletedWithTheRoutine() throws {
        let context = try makeContext()
        RoutineNotes.write("Una", for: Seed.pushKey, in: context)
        RoutineNotes.write("Dos", for: Seed.legsKey, in: context)
        RoutineDeletion.delete(try pushRoutine(context), context: context)
        #expect(try context.fetch(FetchDescriptor<RoutineNote>()).map(\.routineKey) == [Seed.legsKey])

        let suite = "RoutineNotesTests.borrar"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        try isolatedGlobals { try DataReset.eraseAll(in: context, defaults: defaults, recordings: emptyTestRecordings()) }
        #expect(try count(context) == 0)
    }

    @Test("Ni la nota ni la explicación que cambiaste salen por los asistentes, al compartir la rutina o en las plantillas")
    func neverLeavesThePhone() throws {
        let context = try makeContext()
        let note = "NOTA-PRIVADA-7421", edited = "EXPLICACION-PRIVADA-7421"
        let program = try #require(ProgramCatalog.all.first)
        ProgramStore.start(program, context: context, now: canvasToday)
        let routines = try context.fetch(FetchDescriptor<Routine>())
        for routine in routines {
            RoutineNotes.write(note, for: routine.key, in: context)
            RoutineNotes.editExplanation(edited, for: routine.key, in: context)
        }
        try context.save()

        let backend = SwiftDataToolBackend(context: context, app: nil, clock: FixedClock(now: canvasToday))
        let actor = AgentActor.externalModel(provider: "deepseek", model: "deepseek-chat")
        let toolbox = CenitToolbox(backend: backend, actor: actor)
        var out: [String] = []
        // Una vuelta por todas las herramientas, cambios incluidos, y después lo que queda en el registro.
        out.append(toolbox.call("modificar_rutina", arguments: #"{"rutina": "Empuje B", "nombre": "Pecho"}"#))
        for tool in CenitToolName.allCases { out.append(toolbox.call(tool.rawValue, arguments: "{}")) }
        #expect(out.contains { $0.contains(Seed.pushKey) }, "Las herramientas sí respondieron")
        out += try routines.map { String(decoding: try SharedRoutine($0).data(), as: UTF8.self) }
        out.append(String(decoding: try PlanArchive.make(from: context, now: canvasToday).encoded(), as: UTF8.self))
        for text in out {
            #expect(!text.contains(note))
            #expect(!text.contains(edited))
        }
        // El respaldo sí las lleva: es el único.
        let backup = String(decoding: try BackupExport.make(from: context, now: canvasToday).encoded(), as: UTF8.self)
        #expect(backup.contains(note) && backup.contains(edited))
    }

    /// La prueba de arriba cubre lo que hoy responden las herramientas; esta, las que se agreguen: el código que habla con los
    /// asistentes no puede ni mencionar la tabla.
    @Test("El código de los asistentes no lee las notas de las rutinas")
    func assistantsCannotReadThem() throws {
        let ios = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
        let folders = ["Cenit/Agents", "Cenit/Features/Chat", "Cenit/Features/Asistente", "Packages/CenitTools/Sources",
                       "Packages/CenitConnect/Sources"]
        for folder in folders {
            let files = try #require(FileManager.default.enumerator(at: ios.appending(path: folder), includingPropertiesForKeys: nil))
                .compactMap { $0 as? URL }.filter { $0.pathExtension == "swift" }
            #expect(!files.isEmpty, "\(folder) sin archivos: la prueba no estaría revisando nada")
            for file in files {
                #expect(!(try String(contentsOf: file, encoding: .utf8)).contains("RoutineNote"),
                        "\(file.lastPathComponent) lee las notas: no deben salir del iPhone por un asistente")
            }
        }
    }
}

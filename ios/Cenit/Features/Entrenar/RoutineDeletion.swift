import Foundation
import SwiftData
import CenitCore

/// Borrar una rutina, desde el editor, el detalle o Entrenar: la quita de los días de la semana (los días son de la
/// rutina, así que quedan libres) y de los días del programa donde estaba enlazada (ese día se queda sin rutina hasta
/// que se enlace otra). El historial no se borra: los entrenamientos guardan su nombre y su llave.
@MainActor
enum RoutineDeletion {
    /// Lo que se va a tocar, para avisar en la confirmación.
    struct Impact: Equatable {
        /// Los días de la semana en que tocaba (quedan libres).
        var weekdays: Set<Int>
        /// El programa activo que la usa, si hay.
        var programName: String?
    }

    static func impact(of routine: Routine, context: ModelContext) -> Impact {
        let key = routine.key
        var program: String?
        if let enrolled = ProgramStore.active(in: context), enrolled.sortedDays.contains(where: { $0.routineKey == key }) {
            program = enrolled.program?.name.resolved(english: AppLanguage.isEnglish)
        }
        return Impact(weekdays: routine.weekdays, programName: program)
    }

    /// El texto de la confirmación: "Está en tu programa Empuje, tirón, pierna: ese día se queda sin rutina. Tu historial
    /// no se borra." Sin programa, solo lo del historial.
    static func message(_ impact: Impact) -> String {
        var parts: [String] = []
        if !impact.weekdays.isEmpty {
            parts.append(String(localized: "Quedan libres · \(RoutineDays.value(impact.weekdays))"))
        }
        if let name = impact.programName {
            parts.append(String(localized: "Está en tu programa \(name): ese día se queda sin rutina.",
                                comment: "Confirmación de borrar una rutina enlazada al programa activo"))
        }
        parts.append(String(localized: "Tu historial no se borra."))
        return parts.joined(separator: " ")
    }

    /// Borra la rutina, la desenlaza de los programas y quita los días que se le asignaron solo una semana (`DaySwap`):
    /// esos días vuelven a lo que tenían, sin quedar "planeados" con una rutina que ya no existe. Se va con lo escrito sobre ella.
    static func delete(_ routine: Routine, context: ModelContext) {
        let key = routine.key
        let days = (try? context.fetch(FetchDescriptor<EnrolledProgramDay>(predicate: #Predicate { $0.routineKey == key }))) ?? []
        for day in days { day.routineKey = "" }
        let assigned = (try? context.fetch(FetchDescriptor<DaySwap>(predicate: #Predicate { $0.routineKey == key }))) ?? []
        for swap in assigned { context.delete(swap) }
        RoutineNotes.delete(for: key, in: context)
        context.delete(routine)
        context.saveOrReport()
    }
}

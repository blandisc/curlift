import Foundation
import CenitCore

/// Los subflujos que salen de la sesión. Todos se presentan como hoja (`SessionSheets`). La Ficha v6 y Editar el ejercicio
/// (Nuevo ejercicio v1 en modo edición) viven en `Features/Ficha` y `Features/NuevoEjercicio`.
enum SessionDestination: Identifiable, Hashable {
    /// X: pausar, terminar y guardar o descartar (`pantalla: salir`).
    case exit
    /// Botón de lista arriba a la derecha: Plan de hoy (`pantalla: plan`).
    case plan
    /// Plan de hoy → "Agregar ejercicio" (`pantalla: agregar`).
    case addExercise
    /// Cápsula del descanso (`hoja: descanso`): tiempo, pulso o manual y su alcance.
    case rest(SetRef)
    /// Cápsula de la nota (`hoja: nota`).
    case note(slot: String)
    /// "···" del ejercicio (`MenuEjercicio`): reemplazar, cambiar el orden, agregar serie, ficha, editar, quitar.
    case exerciseMenu(slot: String)
    /// Menú → Reemplazar (`pantalla: reemplazar`).
    case replace(slot: String)
    /// La imagen del ejercicio o "Ver la ficha": la Ficha v6 (`SessionFichaSheet`).
    case exerciseInfo(slot: String)
    /// Menú → "Editar el ejercicio": Nuevo ejercicio v1 en modo edición.
    case editExercise(slot: String)
    /// Tocar una serie hecha (`pantalla: editarHecha`).
    case editDoneSet(SetRef)
    /// Tocar "sube 2 kg" en la pista de la placa: por qué (la explicación de `Progression`).
    case why(slot: String)
    /// Tocar la barra dibujada bajo el peso abre los discos por lado y los del gimnasio.
    case plates
    /// Tocar un punto que falta, o «Tipo de la serie» en el menú: qué es cada tipo y saltarla.
    case setKind(SetRef)

    var id: String {
        switch self {
        case .exit: "exit"
        case .plan: "plan"
        case .addExercise: "add"
        case .rest(let ref): "rest-\(ref)"
        case .note(let slot): "note-\(slot)"
        case .exerciseMenu(let slot): "menu-\(slot)"
        case .replace(let slot): "replace-\(slot)"
        case .exerciseInfo(let slot): "info-\(slot)"
        case .editExercise(let slot): "edit-exercise-\(slot)"
        case .editDoneSet(let ref): "edit-\(ref)"
        case .why(let slot): "why-\(slot)"
        case .plates: "plates"
        case .setKind(let ref): "kind-\(ref)"
        }
    }
}

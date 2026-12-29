import SwiftUI
import CenitCore
import CenitDesign

/// La Ficha v6 desde la sesión ("Ver la ficha" del menú ··· o tocar la imagen del ejercicio): arriba dice
/// "En Empuje B · ejercicio 2" y el menú empieza con "Reemplazar en esta sesión" (la hoja Reemplazar de la sesión).
/// Editar el ejercicio y la nota también usan las hojas de la sesión.
struct SessionFichaSheet: View {
    let model: SessionModel
    let slot: String

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            if let exercise = model.session.exercise(slot) {
                FichaView(key: exercise.exerciseID,
                          origin: .session(routine: model.session.routineName, number: Self.number(of: slot, in: model.session),
                                           routineKey: model.isFree ? nil : model.routineKey),
                          onClose: { dismiss() },
                          session: Self.hooks(model: model, slot: slot))
            }
        }
        // Tarjeta de dos alturas con su manija: se baja a media para ver la sesión y se cierra deslizando.
        .cenitTallSheet(background: CenitColor.background)
    }

    /// Reemplazar, editar y la nota abren las hojas de la sesión (la ficha se cierra y la sesión presenta la otra).
    static func hooks(model: SessionModel, slot: String) -> FichaSessionHooks {
        FichaSessionHooks(replace: { model.destination = .replace(slot: slot) },
                          edit: { model.destination = .editExercise(slot: slot) },
                          note: { model.destination = .note(slot: slot) })
    }

    /// "ejercicio 2": el lugar del bloque (una superserie cuenta como uno, como en la sesión).
    static func number(of slot: String, in session: WorkoutSession) -> Int {
        (session.blocks.firstIndex { $0.contains(slot) } ?? 0) + 1
    }
}

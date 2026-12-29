import SwiftUI
import SwiftData
import CenitCore
import CenitDesign
import CenitFigures

// La figura del maniquí de cada ejercicio, por su clave (`Exercise.key`, que es también el `exerciseID` de la sesión).
// Si no hay figura, `ExerciseImage` muestra el pictograma de respaldo de siempre. Las figuras salen de
// `ios/Tools/CenitFiguras`; la lista de claves con figura y las excepciones viven en `CenitFigures`.

extension Exercise {
    /// La figura del ejercicio; los propios (creados por el usuario) no tienen.
    var artwork: ExerciseArtwork? { isCustom ? nil : ExerciseArtwork.figure(for: key) }
}

extension SessionExercise {
    var artwork: ExerciseArtwork? { ExerciseArtwork.figure(for: exerciseID) }
}

extension LibraryEntry {
    var artwork: ExerciseArtwork? { isCustom ? nil : ExerciseArtwork.figure(for: key) }
}

/// La figura por clave, para donde solo se tiene la clave (una alternativa, un récord, lo importado).
enum Figures {
    static func of(_ key: String?) -> ExerciseArtwork? { key.flatMap(ExerciseArtwork.figure(for:)) }
}

/// La imagen redonda de un ejercicio a partir de su clave, igual en toda la app: su figura o, si lo creó la persona, el
/// dibujo de su movimiento (en unas pantallas salía un círculo vacío y en otras siempre un press).
struct ExerciseThumb: View {
    let size: ExerciseImage.Size
    let key: String
    var name: String?
    var animates = false
    var isElevated: Bool?

    var body: some View {
        if let artwork = Figures.of(key) {
            ExerciseImage(size: size, isElevated: isElevated, artwork: artwork, exerciseName: name, animates: animates)
        } else {
            OwnPose(key: key) { ExerciseImage(size: size, isElevated: isElevated, pose: $0) }
        }
    }
}

/// El dibujo del movimiento de un ejercicio propio, para los círculos que pintan la figura en gris.
struct OwnExercisePictogram: View {
    let key: String
    var body: some View { OwnPose(key: key) { ExercisePictogram($0) } }
}

/// Busca el movimiento de un ejercicio propio por su clave.
private struct OwnPose<Content: View>: View {
    @Query private var matches: [Exercise]
    private let content: (ExercisePose) -> Content

    init(key: String, @ViewBuilder content: @escaping (ExercisePose) -> Content) {
        _matches = Query(filter: #Predicate<Exercise> { $0.key == key })
        self.content = content
    }

    var body: some View { content(matches.first?.pose ?? .press) }
}

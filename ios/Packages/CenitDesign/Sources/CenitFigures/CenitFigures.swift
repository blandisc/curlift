import Foundation
import CenitDesign

// Las figuras del maniquí 3D (ver `ios/Tools/CenitFiguras`). Viven en su propio módulo para que solo la app las
// cargue: el reloj y la extensión de widgets usan CenitDesign pero no llevan estas imágenes.

extension ExerciseArtwork {
    /// La figura del ejercicio con esta clave (`Exercise.key`), o nil si se queda con el pictograma de respaldo.
    public static func figure(for key: String) -> ExerciseArtwork? {
        FigureCatalog.keys.contains(key) ? ExerciseArtwork(key: key, bundle: .module) : nil
    }

    /// Las claves que tienen figura.
    public static var keysWithFigure: Set<String> { FigureCatalog.keys }

    /// Las que se quedan con el pictograma a propósito, con el motivo.
    public static var keysWithoutFigure: [String: String] { FigureCatalog.exceptions }
}

import CenitDesign
import Foundation

// La figura del ejercicio en la Live Activity y la isla, sin red y sin `CenitFigures` (que la extensión no carga): un
// juego chico con solo el encuadre cerrado del inicio de cada figura (sombreado y máscara del equipo), en
// `Resources/FigurasCerradas.xcassets`. Lo arma `ios/scripts/figuras-widget.py` con enlaces a las imágenes de
// `CenitFigures` (no se duplican en git); en la extensión pesa ≈ 1.9 MB (`Assets.car`), y en memoria solo se cargan las
// dos imágenes de 144 × 144 del ejercicio de ahora.

extension ExerciseArtwork {
    /// La figura del ejercicio con esta clave para la Live Activity, o nil (ejercicio propio, sin figura o estado viejo):
    /// `ExerciseImage` dibuja entonces el pictograma de respaldo.
    public static func activityFigure(for key: String?) -> ExerciseArtwork? {
        guard let key, ActivityFigureCatalog.keys.contains(key) else { return nil }
        return ExerciseArtwork(key: key, bundle: .module)
    }

    /// Las claves con figura en el juego chico (pruebas).
    public static var activityFigureKeys: Set<String> { ActivityFigureCatalog.keys }
}

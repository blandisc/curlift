import Foundation
import CenitDesign

/// La biblioteca ampliada (noviembre de 2026): empezó con 147 ejercicios más; desde el 7 dic 2026 son 484 (tandas 6 a 17 y
/// la revisión que quitó 3 repetidos), 534 en toda la biblioteca con los 33 de la siembra y los 17 del diseño, para que
/// quien viene de Hevy o Strong encuentre sus básicos (extensión de pierna, remo en polea baja, curl predicador, peck deck,
/// abductor, encogimientos…).
///
/// Cada uno trae lo mismo que los de antes: nombre en español e inglés, músculo principal y secundarios, carga, cómo se
/// mide, si va por lado, el equipo cuando no basta la carga (Smith, barra Z, pesa rusa…), "Cómo se hace" y "Errores comunes"
/// (el inglés vive en `Localizable.xcstrings`) y sus sinónimos para buscar e importar (`ExerciseAliases` en CenitImport).
/// Todos tienen su figura del maniquí, dibujada por tandas (del 21, `EjerciciosAmpliados*.swift` en
/// `ios/Tools/CenitFiguras`); el pictograma de respaldo (`pose(key:name:muscle)`) queda para los ejercicios propios y el
/// press declinado. La regla de progresión y el descanso no se fijan aquí: como en los demás, salen de la carga y de los
/// ajustes.
///
/// Llegan a toda instalación, nueva o con datos, por `ensure(in:)`: en cada arranque agrega solo las claves que falten,
/// sin tocar los que ya están (ni sus ediciones, ni los ocultos, ni los propios).
extension LibraryCatalog {
    static let more: [Extra] = chest + back + shoulders + arms + legs + coreAndCardio + important + mobility

    static func moreGuide(_ key: String) -> Guide? {
        chestGuide(key) ?? backGuide(key) ?? shouldersGuide(key) ?? armsGuide(key) ?? legsGuide(key) ?? coreAndCardioGuide(key)
            ?? importantGuide(key) ?? mobilityGuide(key)
    }

    /// Los nuevos que se dibujan colgados o jalando hacia abajo (dominadas, jalones, colgados).
    nonisolated static let pullUpKeys: Set<String> = [
        "scapular-pull-up",
        "single-arm-machine-pulldown",
        "band-lat-pulldown",
        "negative-pull-up",
        "behind-neck-pulldown",
        "band-assisted-pull-up",
        "assisted-pull-up",
        "chin-up",
        "close-grip-lat-pulldown",
        "dead-hang",
        "hanging-knee-raise",
        "machine-lat-pulldown",
        "neutral-grip-lat-pulldown",
        "neutral-grip-pull-up",
        "reverse-grip-lat-pulldown",
        "single-arm-lat-pulldown",
        "straight-arm-pulldown",
        "toes-to-bar",
        "wide-grip-pull-up",
        "kneeling-single-arm-pulldown",
        "rope-straight-arm-pulldown",
    ]
}

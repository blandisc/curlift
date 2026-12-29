import simd

/// Una fase de un ejercicio: la postura del maniquí y el equipo que se ve.
struct Fase {
    var maniqui: Maniqui
    var equipo: [Equipo]
    /// Si hay piso (se dibuja la sombra de contacto). En dominadas la figura cuelga.
    var piso: Bool = true
    /// Giro de toda la escena sobre el eje vertical, en grados. Los ejercicios acostados con barra se giran
    /// 180° para que el disco más cercano a la cámara no tape la cabeza.
    var giro: Float = 0
    /// Falso solo para el catálogo de equipo.
    var cuerpo: Bool = true
}

/// El grupo muscular del ejercicio: ordena las hojas de revisión y elige el tipo con que se tiñen.
enum Grupo: String, CaseIterable {
    case pecho, hombro, brazos, espalda, pierna, core, cardio

    var nombre: String {
        switch self {
        case .pecho: "Pecho"; case .hombro: "Hombro"; case .brazos: "Brazos"; case .espalda: "Espalda"
        case .pierna: "Pierna y glúteo"; case .core: "Core"; case .cardio: "Cardio"
        }
    }

    /// El tipo de entrenamiento con que se tiñe en la hoja (`TrainingType` en CenitDesign: claro, oscuro).
    /// En la app el color sale del tipo de la rutina, nunca del músculo.
    var tipo: (nombre: String, claro: UInt32, oscuro: UInt32) {
        switch self {
        case .pecho, .hombro: ("Empuje", 0xB5573A, 0xD9805F)
        case .brazos, .espalda: ("Tirón", 0x4A6696, 0x8BA5D1)
        case .pierna: ("Pierna", 0x66794F, 0xA3B788)
        case .core: ("Full body", 0x7D5A86, 0xB993C2)
        case .cardio: ("Rápido", 0xA9842F, 0xD9B566)
        }
    }
}

struct Ejercicio {
    /// La clave del ejercicio en la app (`Exercise.key`): de aquí sale el nombre de los assets.
    let id: String
    let nombre: String
    let grupo: Grupo
    /// Lo que entra en el encuadre cerrado (40–48 pt). Por omisión: tronco, brazos y lo que se sujeta.
    var foco: Set<Parte> = [.tronco, .brazos, .carga]
    let inicio: Fase
    let final: Fase
}

/// El catálogo completo, en el orden de las hojas. Las posturas viven en un archivo por grupo
/// (`EjerciciosPecho.swift`, `EjerciciosEspalda.swift`…).
enum Ejercicios {
    static var todos: [Ejercicio] { pecho + hombro + brazos + espalda + pierna + core + cardio + ampliados }

    /// Los que no se dibujan (se quedan con el pictograma de respaldo en la app), con el motivo.
    /// La prueba de la app (`FigureCatalogTests`) lee esta misma lista.
    static let sinFigura: [(id: String, motivo: String)] = [
        ("decline-press", "Con la cabeza abajo, el disco o el banco la tapan desde la cámara 3/4 en las dos fases"),
    ]
}

// MARK: - Ayudas comunes

extension Maniqui {
    /// Dirección del pulgar de una mano con agarre neutro (martillo): perpendicular al antebrazo, hacia adelante.
    func pulgar(_ lado: Lado) -> V3 {
        let w = mundo()
        let c = w[(lado == .derecho ? Articulacion.codoD : .codoI).rawValue].pos
        let m = w[(lado == .derecho ? Articulacion.munecaD : .munecaI).rawValue].pos
        let d = simd_normalize(m - c)
        return simd_normalize(V3(-d.y, d.x, 0) + V3(0.0001, 0, 0))
    }

    /// Las dos mancuernas en las palmas, con el mango a lo largo de `eje` (el izquierdo se refleja en Z).
    func mancuernas(eje: V3) -> [Equipo] {
        [.mancuerna(centro: palma(.derecho), eje: eje), .mancuerna(centro: palma(.izquierdo), eje: espejo(eje))]
    }

    /// Las mancuernas con el mango atravesado en la mano (sigue la muñeca).
    func mancuernasEnLaMano() -> [Equipo] {
        mancuernas(eje: direccion(en: .munecaD, [0, 0, 1]))
    }
}

/// Un punto a cierta distancia de un origen, sin pasarse del alcance del brazo (para no estirar de más).
func alcance(_ origen: V3, hacia destino: V3, maximo: Float = 0.60) -> V3 {
    let d = destino - origen
    let l = simd_length(d)
    return l > maximo ? origen + d / l * maximo : destino
}

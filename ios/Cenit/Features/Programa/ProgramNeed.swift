import SwiftUI
import CenitCore
import CenitDesign

/// Para qué quieres un programa. Los 35 van en nueve grupos y cada grupo tiene su tela: la portada dice de un vistazo de qué
/// familia es. No va en la miniatura de «Tu programa».
enum ProgramNeed: String, CaseIterable, Identifiable {
    case start = "empezar", time = "tiempo", strength = "fuerza", strengthMuscle = "fuerza-musculo", muscle = "musculo",
         better = "mejor", home = "casa", focus = "foco", sport = "deporte"

    var id: String { rawValue }
    var cover: String { "portada-\(rawValue)" }

    var title: String {
        switch self {
        case .start: String(localized: "Empezar o volver", comment: "Grupo de programas")
        case .time: String(localized: "Poco tiempo", comment: "Grupo de programas")
        case .strength: String(localized: "Fuerza")
        case .strengthMuscle: String(localized: "Fuerza y músculo", comment: "Grupo de programas")
        case .muscle: String(localized: "Músculo", comment: "Grupo de programas")
        case .better: String(localized: "Sentirte mejor", comment: "Grupo de programas")
        case .home: String(localized: "En casa o de viaje", comment: "Grupo de programas")
        case .focus: String(localized: "Algo en especial", comment: "Grupo de programas")
        case .sport: String(localized: "Tu deporte", comment: "Grupo de programas")
        }
    }

    var programIDs: [String] {
        switch self {
        case .start: ["empezar", "solo-maquinas", "aprender-barra", "de-regreso"]
        case .time: ["poco-tiempo", "veinte-minutos", "mantener"]
        case .strength: ["fuerza-2", "fuerza-3", "fuerza-4"]
        case .strengthMuscle: ["fuerza-musculo-3", "fuerza-musculo-4"]
        case .muscle: ["musculo-3", "torso-pierna-4", "musculo-40", "musculo-5", "musculo-6"]
        case .better: ["condicion", "bajar-de-peso"]
        case .home: ["en-casa", "mancuernas-banco", "barra-en-casa", "pesa-rusa", "ligas", "solo-tu-cuerpo", "de-viaje"]
        case .focus: ["gluteo-pierna", "espalda", "pecho-hombro", "brazos", "primera-dominada", "primera-lagartija", "dominadas-lastre"]
        case .sport: ["correr", "deporte-cancha"]
        }
    }

    var programs: [Program] { programIDs.compactMap(ProgramCatalog.program) }

    /// El grupo de un programa del catálogo; nil si es tuyo o ya no se ofrece.
    static func of(_ programID: String) -> ProgramNeed? { allCases.first { $0.programIDs.contains(programID) } }

    /// Uno por grupo, para la fila de portadas.
    static let picks = ["empezar", "poco-tiempo", "fuerza-3", "fuerza-musculo-3", "musculo-3", "condicion", "en-casa", "gluteo-pierna", "correr"]
}

/// Una portada de tela que llena su lugar.
struct HoyCover: View {
    let name: String
    /// Qué parte de la foto se queda a la vista: su cresta va arriba.
    var alignment = Alignment.center

    var body: some View {
        Color.clear.overlay(alignment: alignment) { Image(name).resizable().scaledToFill() }.cenitClipped()
            .accessibilityHidden(true)
    }
}

/// La portada de su grupo arriba de la tarjeta de un programa. Uno tuyo no tiene.
struct ProgramCardCover: ViewModifier {
    let programID: String
    static let height: CGFloat = 96

    func body(content: Content) -> some View {
        if let need = ProgramNeed.of(programID) {
            VStack(spacing: 0) {
                HoyCover(name: need.cover).frame(height: Self.height)
                content
            }
            .cenitClip(RoundedRectangle(cornerRadius: CenitRadius.card, style: .continuous))
        } else { content }
    }
}

import Foundation
import CenitCore
import CenitDesign

// Lo que ofrece el recorrido inicial: cinco puertas, veinticuatro necesidades y el programa que abre cada una. Los
// programas, sus días, sus series y sus estudios salen de `ProgramCatalog`: aquí solo está cómo se presentan.

/// Lo que se enciende por versión.
enum RecorridoSwitch {
    /// La pantalla «La IA es 100 % opcional», con Claude y ChatGPT conectados a tu cuenta. Apagada hasta que esa conexión salga
    /// (`ConnectorServices.externalEnabled`): el recorrido pasa del récord a tu primer día. Copiar y pegar tu plan no depende de esto.
    static let connectsAI = false
}

/// Qué necesita quien empieza, y el programa que lo resuelve.
struct RecorridoNeed: Identifiable, Sendable {
    let id: String
    let programID: String
    let name: LocalizedStringResource
    /// Con qué se entrena.
    let gear: LocalizedStringResource
    /// La puerta donde está.
    let door: RecorridoDoor

    /// Cambian de programa según los días y la barra; las demás tienen uno solo.
    static let strength = "fuerza", muscle = "musculo"

    static func need(_ id: String?) -> RecorridoNeed? { id.flatMap { id in all.first { $0.id == id } } }

    static let all: [RecorridoNeed] = [
        .init(id: "cero", programID: "empezar", name: "Empezar de cero", gear: "En gimnasio", door: .start),
        .init(id: "maquinas", programID: "solo-maquinas", name: "Usar solo máquinas", gear: "Sin pesas libres", door: .start),
        .init(id: "barra", programID: "aprender-barra", name: "Aprender a usar la barra", gear: "Barra y rack", door: .start),
        .init(id: "regreso", programID: "de-regreso", name: "Volver después de una pausa", gear: "Poleas y máquinas", door: .start),
        .init(id: strength, programID: "fuerza-3", name: "Levantar más peso", gear: "Con barra", door: .strength),
        .init(id: muscle, programID: "musculo-3", name: "Ganar músculo", gear: "Poleas y máquinas", door: .strength),
        .init(id: "ambas", programID: "fuerza-musculo-3", name: "Fuerza y músculo a la vez", gear: "Barra y máquinas", door: .strength),
        .init(id: "gluteo", programID: "gluteo-pierna", name: "Glúteo y pierna", gear: "Barra y máquinas", door: .strength),
        .init(id: "espalda", programID: "espalda", name: "Más espalda", gear: "Poleas y máquinas", door: .strength),
        .init(id: "pecho", programID: "pecho-hombro", name: "Pecho y hombro", gear: "Mancuernas y poleas", door: .strength),
        .init(id: "brazos", programID: "brazos", name: "Más brazo", gear: "Mancuernas y poleas", door: .strength),
        .init(id: "poco", programID: "poco-tiempo", name: "Aprovechar poco tiempo", gear: "En gimnasio", door: .time),
        .init(id: "veinte", programID: "veinte-minutos", name: "Entrenar en 20 minutos", gear: "Mancuernas y banca", door: .time),
        .init(id: "comida", programID: "musculo-40", name: "Músculo a la hora de comida", gear: "Poleas y máquinas", door: .time),
        .init(id: "mantener", programID: "mantener", name: "Mantener lo ganado", gear: "Un mes ocupado", door: .time),
        .init(id: "casa", programID: "en-casa", name: "Entrenar en casa", gear: "Un par de mancuernas", door: .home),
        .init(id: "rusa", programID: "pesa-rusa", name: "Con una pesa rusa", gear: "Una sola pesa", door: .home),
        .init(id: "ligas", programID: "ligas", name: "Con ligas", gear: "Ligas y una puerta", door: .home),
        .init(id: "cuerpo", programID: "solo-tu-cuerpo", name: "Solo con tu cuerpo", gear: "Una barra para colgarte", door: .home),
        .init(id: "viaje", programID: "de-viaje", name: "De viaje", gear: "Sin equipo", door: .home),
        .init(id: "dominada", programID: "primera-dominada", name: "Tu primera dominada", gear: "Máquina asistida", door: .goal),
        .init(id: "lagartija", programID: "primera-lagartija", name: "Tu primera lagartija", gear: "En casa", door: .goal),
        .init(id: "correr", programID: "correr", name: "Fuerza para correr", gear: "Barra y poleas", door: .goal),
        .init(id: "deporte", programID: "deporte-cancha", name: "Fuerza para tu deporte", gear: "Barra y poleas", door: .goal),
    ]
}

/// Las cinco puertas de «¿Qué necesitas?».
enum RecorridoDoor: String, CaseIterable, Identifiable, Codable, Sendable {
    case start, strength, time, home, goal

    var id: String { rawValue }

    var title: LocalizedStringResource {
        switch self {
        case .start: "Empezar de cero"
        case .strength: "Fuerza y músculo"
        case .time: "Tengo poco tiempo"
        case .home: "Sin gimnasio"
        case .goal: "Tengo una meta"
        }
    }

    var line: LocalizedStringResource {
        switch self {
        case .start: "Primera vez o de regreso"
        case .strength: "Todo el cuerpo o una sola zona"
        case .time: "Sesiones desde 20 minutos"
        case .home: "En casa o de viaje"
        case .goal: "Una dominada, correr o tu deporte"
        }
    }

    /// El movimiento que la presenta.
    var figure: String {
        switch self {
        case .start: "goblet-squat"
        case .strength: "deadlift"
        case .time: "bent-over-db-row"
        case .home: "push-up"
        case .goal: "pull-up"
        }
    }

    var needs: [RecorridoNeed] { RecorridoNeed.all.filter { $0.door == self } }

    /// El color de su figura.
    var type: TrainingType {
        switch self {
        case .start: .full
        case .strength: .pierna
        case .time: .rapido
        case .home: .empuje
        case .goal: .tiron
        }
    }
}

/// «Empezar a tu modo»: sin programa, con tu rutina o con el plan que ya tienes.
enum RecorridoOwnWay: String, CaseIterable, Identifiable, Sendable {
    case free, routine, plan

    var id: String { rawValue }

    var title: LocalizedStringResource {
        switch self {
        case .free: "Sin programa"
        case .routine: "Armar mi rutina"
        case .plan: "Traer mi plan"
        }
    }

    var line: LocalizedStringResource {
        switch self {
        case .free: "Decides sobre la marcha"
        case .routine: "Tú pones los días y los ejercicios"
        case .plan: "De un papel, una foto o tu IA"
        }
    }

    var figure: String {
        switch self {
        case .free: "goblet-squat"
        case .routine: "machine-row"
        case .plan: "deadlift"
        }
    }

    /// Las tres se ven juntas: se mueven todas o ninguna, para que una quieta no parezca descompuesta.
    @MainActor static let moves = allCases.allSatisfy { ManiquiLibrary.video($0.figure) != nil }
}

/// Dónde acaba quien no escoge un programa.
enum RecorridoEmpty: String, Codable, CaseIterable, Sendable {
    case nothing, free, routine, plan, history

    var title: LocalizedStringResource {
        switch self {
        case .nothing: "Tu primer entrenamiento de fuerza"
        case .free: "Entrena sin programa"
        case .routine: "Arma tu rutina"
        case .plan: "Aquí llega tu plan"
        case .history: "Aquí llega tu historial"
        }
    }

    /// Al volver a verlo no llega nada: el título dice lo que se puede hacer, no que ya está ahí.
    var replayTitle: LocalizedStringResource {
        switch self {
        case .plan: "Trae tu plan"
        case .history: "Trae tu historial"
        default: title
        }
    }

    var line: LocalizedStringResource {
        switch self {
        case .nothing: "Dinos qué necesitas y te damos un programa"
        case .free: "Escoge un ejercicio, hazlo y anótalo"
        case .routine: "Escoge los ejercicios y en qué días van"
        case .plan: "Lo revisas antes de guardarlo"
        case .history: "Sigues con los pesos que ya levantas"
        }
    }

    var button: LocalizedStringResource {
        switch self {
        case .nothing: "Elegir mi programa"
        case .free: "Empezar ahora"
        case .routine: "Escoger ejercicios"
        case .plan: "Traer mi plan"
        case .history: "Traer mi historial"
        }
    }

    var figure: String {
        switch self {
        case .nothing: "kettlebell-swing"
        case .free: "bench-press"
        case .routine: "seated-cable-row"
        case .plan: "db-row"
        case .history: "deadlift"
        }
    }
}

/// Lo que cada programa enseña en el recorrido: la figura de su portada y la serie de práctica.
struct RecorridoShowcase: Sendable {
    /// El ejercicio del maniquí en la tarjeta del programa.
    let cover: String
    /// El ejercicio del primer día con el que se practica.
    let practice: Int
    /// El peso del ejemplo, en kilos. Nil: ese ejercicio va sin peso. Es de la práctica y nunca se guarda.
    let kilograms: Double?

    static func of(_ programID: String) -> RecorridoShowcase? { all[programID] }

    static let all: [String: RecorridoShowcase] = [
        "empezar": .init(cover: "goblet-squat", practice: 0, kilograms: 12),
        "solo-maquinas": .init(cover: "machine-chest-press", practice: 0, kilograms: 40),
        "aprender-barra": .init(cover: "bench-press", practice: 0, kilograms: 20),
        "de-regreso": .init(cover: "machine-row", practice: 0, kilograms: 80),
        "poco-tiempo": .init(cover: "leg-press", practice: 1, kilograms: 40),
        "veinte-minutos": .init(cover: "bent-over-db-row", practice: 2, kilograms: 10),
        "mantener": .init(cover: "db-shoulder-press", practice: 0, kilograms: 80),
        "fuerza-3": .init(cover: "squat", practice: 0, kilograms: 60),
        "fuerza-4": .init(cover: "bench-press", practice: 0, kilograms: 45),
        "fuerza-musculo-3": .init(cover: "deadlift", practice: 0, kilograms: 60),
        "musculo-3": .init(cover: "lat-pulldown", practice: 0, kilograms: 80),
        "torso-pierna-4": .init(cover: "machine-chest-press", practice: 0, kilograms: 40),
        "musculo-40": .init(cover: "machine-shoulder-press", practice: 1, kilograms: 40),
        "musculo-6": .init(cover: "db-bench-press", practice: 0, kilograms: 20),
        "en-casa": .init(cover: "push-up", practice: 0, kilograms: 12),
        "pesa-rusa": .init(cover: "kettlebell-swing", practice: 1, kilograms: nil),
        "ligas": .init(cover: "band-row", practice: 0, kilograms: nil),
        "solo-tu-cuerpo": .init(cover: "pull-up", practice: 0, kilograms: nil),
        "de-viaje": .init(cover: "single-leg-box-squat", practice: 2, kilograms: nil),
        "gluteo-pierna": .init(cover: "hip-thrust", practice: 0, kilograms: 60),
        "espalda": .init(cover: "seated-cable-row", practice: 0, kilograms: 40),
        "pecho-hombro": .init(cover: "db-bench-press", practice: 0, kilograms: 20),
        "brazos": .init(cover: "db-curl", practice: 0, kilograms: 40),
        "primera-dominada": .init(cover: "assisted-pull-up", practice: 1, kilograms: 40),
        "primera-lagartija": .init(cover: "incline-push-up", practice: 1, kilograms: 10),
        "correr": .init(cover: "romanian-deadlift", practice: 0, kilograms: 60),
        "deporte-cancha": .init(cover: "squat", practice: 0, kilograms: 60),
        // Estos no los abre ninguna puerta del recorrido: se escogen en Biblioteca o desde «Cambiar».
        "fuerza-2": .init(cover: "deadlift", practice: 0, kilograms: 60),
        "fuerza-musculo-4": .init(cover: "overhead-press", practice: 0, kilograms: 45),
        "musculo-5": .init(cover: "machine-row", practice: 0, kilograms: 40),
        "condicion": .init(cover: "goblet-squat", practice: 0, kilograms: 12),
        "bajar-de-peso": .init(cover: "leg-press", practice: 0, kilograms: 80),
        "mancuernas-banco": .init(cover: "db-row", practice: 0, kilograms: 20),
        "barra-en-casa": .init(cover: "squat", practice: 0, kilograms: 60),
        "dominadas-lastre": .init(cover: "pull-up", practice: 0, kilograms: nil),
    ]
}

/// Lo que encontró cada estudio, dicho como se lo contarías a alguien. La versión exacta (`ProgramClaim.text`) sale al abrir la
/// tarjeta: mismas cifras y mismas conclusiones, con sus «puede» y sus «parecido».
enum RecorridoPlain {
    static func text(_ claimID: String) -> LocalizedStringResource? {
        switch claimID {
        case "dias": "Lo recomendado: dos días o más por semana"
        case "fallo": "Puedes parar antes de agotarte"
        case "maquinas": "Máquinas o pesas: ganas parecido"
        case "tiempo": "Con poco tiempo, tres ejercicios alcanzan"
        case "practica": "Te haces fuerte en lo que practicas"
        case "primero": "Ganas más fuerza en lo que haces primero"
        case "volver": "Lo que pierdes en una pausa se recupera"
        case "pareja": "Alternar dos ejercicios te ahorra tiempo"
        case "mantener": "Un día por semana puede bastar para no perder"
        case "fuerza": "La fuerza pide peso alto y pocas series"
        case "descanso": "Descansar más de un minuto ayuda un poco"
        case "olas": "Alternar días pesados y ligeros podría ayudar un poco"
        case "musculo": "El músculo pide 10 series o más por semana"
        case "reparto": "Importa cuántas series haces, no cómo las repartes"
        case "casa": "Entrenar en casa también da fuerza"
        case "cerca": "Acabar casi al límite parece ayudar un poco"
        case "subirreps": "Subir reps o subir peso: los dos sirven"
        case "pesa": "En un estudio, los swings dieron más fuerza y salto"
        case "ligas": "Con ligas ganas fuerza parecido que con pesas"
        case "ligero": "Con peso ligero también crece el músculo"
        case "variantes": "Pasar a una variante más difícil también da fuerza"
        case "lagartija": "Las lagartijas pueden dar lo que una banca ligera"
        case "minimo": "Poco también sirve"
        case "gluteo": "Sentadilla o hip thrust: el glúteo creció parecido"
        case "sexo": "Mujeres y hombres ganan músculo parecido"
        case "brazos": "Para el bíceps, el curl ganó al remo"
        case "triceps": "El tríceps creció más con los brazos arriba"
        case "correr": "La fuerza puede ayudarte a correr mejor"
        case "juntos": "El cardio no te quita músculo"
        case "cancha": "Dos ejercicios que pueden cuidarte de lesiones"
        case "circuito": "En circuito ganas fuerza y condición a la vez"
        case "salud": "La OMS pide fuerza dos días y además moverte"
        case "deficit": "Comiendo menos sube tu fuerza, pero menos el músculo"
        case "grasa": "Las pesas bajan un poco la grasa, aun sin dieta"
        default: nil
        }
    }

    /// Quién necesita a un profesional antes que un programa.
    static let seeProfessional: [LocalizedStringResource] = [
        "embarazo y posparto", "una lesión o un dolor", "una enfermedad o una cirugía reciente", "menores de 18", "65 años o más",
    ]
    static var notForWhom: String { seeProfessional.map { String(localized: $0) }.joined(separator: ", ") }
}

/// Una idea de «Por qué funciona»: lo que encontró el estudio, lo que hace tu programa con ella y, si lo pides, el estudio.
struct RecorridoReason: Identifiable {
    let id: String
    /// Dicho como se lo contarías a alguien.
    let plain: String
    /// Lo que hace el programa.
    let here: String
    /// Lo que encontró, exacto.
    let exact: String
    /// A quién se estudió.
    let who: String
    let studies: [ProgramStudy]

    /// Las de un programa, en su orden.
    static func reasons(of programID: String, english: Bool = AppLanguage.isEnglish) -> [RecorridoReason] {
        guard let guide = ProgramGuide.guide(programID) else { return [] }
        return guide.explanation.enumerated().compactMap { index, idea in
            guard let claim = idea.claim.flatMap(ProgramClaim.claim) else { return nil }
            let exact = claim.text.resolved(english: english), whole = idea.text.resolved(english: english)
            // La explicación del programa es lo que encontró el estudio y luego lo que hace él: aquí van por separado.
            let here = whole.hasPrefix(exact) ? String(whole.dropFirst(exact.count)).trimmingCharacters(in: .whitespaces) : whole
            return .init(id: "\(index)-\(claim.id)", plain: RecorridoPlain.text(claim.id).map { String(localized: $0) } ?? exact,
                         here: here, exact: exact, who: claim.who.resolved(english: english), studies: idea.sources)
        }
    }

    /// Las que se guardaron con una rutina y aplican a los ejercicios que trae hoy. Si el programa sigue diciendo lo mismo, van como
    /// en su ficha; si ya cambió o ya no se ofrece, lo guardado: su texto y sus estudios.
    static func reasons(of explanation: RoutineExplanation, exercises: Set<String>, english: Bool = AppLanguage.isEnglish) -> [RecorridoReason] {
        let now = ProgramGuide.guide(explanation.programID)?.explanation ?? [], known = reasons(of: explanation.programID, english: english)
        return explanation.ideas(for: exercises).enumerated().map { index, idea in
            if let place = now.firstIndex(where: { $0.text == idea.text }), let reason = known.first(where: { $0.id.hasPrefix("\(place)-") }) { return reason }
            return .init(id: "guardada-\(index)", plain: "", here: idea.text.resolved(english: english), exact: "", who: "",
                         studies: idea.studies.map {
                ProgramStudy(id: $0.pubMedID, citation: $0.citation, title: $0.title, kind: $0.citation, pubMedID: $0.pubMedID, read: .abstract)
            })
        }
    }

    /// Por qué el peso sube hasta después de las reps.
    static func progression(english: Bool = AppLanguage.isEnglish) -> RecorridoReason? {
        guard let claim = ProgramClaim.claim("subirreps") else { return nil }
        let exact = claim.text.resolved(english: english)
        return .init(id: claim.id, plain: RecorridoPlain.text(claim.id).map { String(localized: $0) } ?? exact,
                     here: String(localized: "Primero más repeticiones. Luego más peso."), exact: exact,
                     who: claim.who.resolved(english: english), studies: claim.sources)
    }
}

import Foundation
import CenitCore

/// Lo que hay que saber de un programa antes de empezarlo: para quién es, qué pierdes, qué dice la ciencia y de qué se trata
/// cada día. Datos nada más, en español e inglés; los leen por igual Biblioteca, las tarjetas de «Cambiar» y la rutina.
/// Viven en `Resources/programas.json` (ver `ProgramLibrary`).
struct ProgramGuide: Codable, Identifiable, Hashable, Sendable {
    /// Una idea de la explicación y los estudios que la dicen (`ProgramStudy.id`).
    struct Idea: Codable, Hashable, Sendable {
        var text: ProgramText
        /// De qué afirmación sale (`ProgramClaim.id`): de ahí se lee a quién se estudió.
        var claim: String?
        var studies: [String]
        /// Los ejercicios que nombra (`ProgramLibrary.named`).
        var names: [String]

        /// A quién se estudió para decirlo: «Adultos sanos, muchos sin experiencia».
        var who: ProgramText? { claim.flatMap(ProgramClaim.claim)?.who }
        var sources: [ProgramStudy] { studies.compactMap(ProgramStudy.study) }
    }

    /// De qué se trata un día, en una línea.
    struct Day: Codable, Hashable, Sendable {
        /// El del día en el programa; si los días se alternan, el de `Program.rotation`.
        var id: String
        var about: ProgramText
        /// Los ejercicios que nombra (`ProgramLibrary.named`).
        var names: [String]
    }

    /// El id del programa (`ProgramCatalog`).
    var id: String
    /// Las semanas con las que se puede hacer, cada una con sus días (1 = lunes … 7 = domingo).
    var schedules: [[Int]]
    /// Para quién es.
    var audience: ProgramText
    /// Para quién no.
    var notFor: ProgramText?
    var how: ProgramText
    /// Qué ganas.
    var gains: ProgramText?
    /// Qué pierdes si escoges este.
    var tradeoff: ProgramText
    var level: ProgramText
    var equipment: ProgramText
    /// Cómo sube.
    var progression: ProgramText
    /// La explicación breve: qué dice la ciencia y cómo lo hace este programa.
    var explanation: [Idea]
    var days: [Day]
    /// Todas las afirmaciones en que se apoya (`ProgramClaim.id`), en orden.
    var claims: [String]

    var daysPerWeek: [Int] { schedules.map(\.count) }
    /// Las afirmaciones, con su texto, sus estudios y lo que no contestan.
    var evidence: [ProgramClaim] { claims.compactMap(ProgramClaim.claim) }

    /// De qué se trata un día del programa. Con días que se alternan, el lugar «3» del lunes a viernes es el día A o el B: por
    /// eso se busca por su nombre.
    func about(_ day: ProgramDay, in program: Program) -> ProgramText? { entry(day, in: program)?.about }
    func named(_ day: ProgramDay, in program: Program) -> [String]? { entry(day, in: program)?.names }

    private func entry(_ day: ProgramDay, in program: Program) -> Day? {
        let id = program.rotation?.first { $0.name == day.name }?.id ?? day.id
        return days.first { $0.id == id }
    }

    static let all: [ProgramGuide] = ProgramLibrary.shared.guides
    static func guide(_ programID: String) -> ProgramGuide? { all.first { $0.id == programID } }
}

/// Algo que afirmamos, con los estudios que lo dicen y lo que esos estudios no contestan.
struct ProgramClaim: Codable, Identifiable, Hashable, Sendable {
    var id: String
    var text: ProgramText
    /// A quién se estudió.
    var who: ProgramText
    /// Qué no contesta.
    var gap: ProgramText
    /// `ProgramStudy.id`.
    var studies: [String]

    var sources: [ProgramStudy] { studies.compactMap(ProgramStudy.study) }

    static let all: [ProgramClaim] = ProgramLibrary.shared.claims
    static func claim(_ id: String) -> ProgramClaim? { all.first { $0.id == id } }
}

/// Un estudio, con su ficha en PubMed. El título va en su idioma original.
struct ProgramStudy: Codable, Identifiable, Hashable, Sendable {
    /// Cuánto se leyó para citarlo.
    enum Read: String, Codable, Sendable { case abstract, partialText, fullText }

    var id: String
    var citation: ProgramText
    var title: String
    var kind: ProgramText
    var pubMedID: String
    var read: Read

    /// Su ficha en PubMed.
    var url: URL? { URL(string: "https://pubmed.ncbi.nlm.nih.gov/\(pubMedID)/") }

    static let all: [ProgramStudy] = ProgramLibrary.shared.studies
    static func study(_ id: String) -> ProgramStudy? { all.first { $0.id == id } }
}

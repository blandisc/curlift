import Foundation
import CenitCore

/// Los programas que ofrece Cénit y lo que hay que saber de cada uno. Todo sale de un solo archivo, `Resources/programas.json`:
/// agregar o cambiar un programa es cambiar ese archivo, sin tocar código.
///
/// - Ninguno trae peso de arranque ni promete cuánto vas a subir: cambia demasiado de una persona a otra.
/// - Ningún profesional los ha revisado: ningún texto puede decir que los hicieron especialistas ni que están probados.
/// - Los que salieron (5 × 5, 5/3/1, GZCLP…) ya no se ofrecen. Quien los sigue los conserva: la corrida guarda su propio
/// `Program` (`EnrolledProgram.programData`). Por eso un programa nuevo nunca usa el id de uno que salió.
enum ProgramCatalog {
    static let all: [Program] = ProgramLibrary.shared.programs
    /// Los del carrusel de Entrenar, en orden.
    static let featured: [String] = ProgramLibrary.shared.featured

    static func program(_ id: String) -> Program? { all.first { $0.id == id } }

    /// El programa con los días por semana que escogiste (`ProgramGuide.daysPerWeek`). Nil si no se hace con esos días.
    static func program(_ id: String, daysPerWeek: Int) -> Program? {
        guard var program = program(id), let guide = ProgramGuide.guide(id),
              let weekdays = guide.schedules.first(where: { $0.count == daysPerWeek }) else { return nil }
        if weekdays.count == program.days.count { return program }
        let turns = program.rotation ?? program.days
        program.rotation = turns
        program.days = weekdays.enumerated().map { index, weekday in
            var place = turns[index % turns.count]
            place.id = "\(index + 1)"
            place.preferredWeekday = weekday
            return place
        }
        return program
    }

    /// Los que se ofrecieron antes. Su id queda apartado: hay corridas y respaldos con él.
    static let retiredIDs: Set<String> = ["empuje-tiron-pierna", "531", "gzclp", "fuerza-5x5", "torso-pierna", "hipertrofia-6"]
}

/// El archivo de los programas, tal como se lee.
struct ProgramLibrary: Decodable, Sendable {
    var featured: [String] = []
    var programs: [Program] = []
    var guides: [ProgramGuide] = []
    var claims: [ProgramClaim] = []
    var studies: [ProgramStudy] = []
    /// Los ejercicios que nombran los textos: de cada nombre, las claves que lo cumplen («press-banca»: con barra, con pausa…).
    /// Se llenan al leer los textos en los dos idiomas.
    var named: [String: [String]] = [:]
    /// Lo que decide Cénit porque ningún estudio lo fija.
    var ownCriteria: [ProgramText] = []

    /// Una rutina con estos ejercicios trae todos los que se nombran.
    func has(_ names: [String]?, in exercises: Set<String>) -> Bool {
        guard let names else { return false }
        return names.allSatisfy { !exercises.isDisjoint(with: named[$0] ?? []) }
    }

    static let shared: ProgramLibrary = {
        do {
            return try read()
        } catch {
            // `ProgramasTests` lee el archivo de verdad: aquí solo se llega con una app mal armada.
            assertionFailure("programas.json no se pudo leer: \(error)")
            return ProgramLibrary()
        }
    }()

    static func read(_ bundle: Bundle = .main) throws -> ProgramLibrary {
        guard let url = bundle.url(forResource: "programas", withExtension: "json") else { throw CocoaError(.fileNoSuchFile) }
        return try JSONDecoder().decode(ProgramLibrary.self, from: Data(contentsOf: url))
    }
}

import Foundation
import CenitCore

// «Cómo usar Curlift»: lo que se explica. Los textos viven en `Resources/guia.json`, en los dos idiomas; qué pieza de la app
// enseña cada tema y cómo se mueve, en `GuideScripts`.

/// Lo que la guía y Novedades cuentan solo si ya está en la app:
/// `GuideFeatureTests` falla si la función ya está y esto sigue apagado, o al revés.
enum GuideFeature: String, Codable, CaseIterable, Sendable {
    /// Ajustes › Claude y ChatGPT. Sin la dirección del servicio ese renglón no existe para nadie, y aquí tampoco.
    case assistants
    /// Los programas en Biblioteca, «Cambiar de programa» y «Tu nota» en cada rutina.
    case libraryPrograms

    var isOn: Bool {
        switch self {
        case .assistants: AssistantServices.address != nil || LaunchFlags.bool("cenitGuiaAsistentes") // para revisarla en pantalla
        case .libraryPrograms: true
        }
    }
}

struct GuideGroup: Decodable, Identifiable, Equatable, Sendable {
    let id: String
    let title: ProgramText
    let subtitle: ProgramText
}

/// Algo que quieres hacer: cómo se hace y dónde está.
struct GuideTopic: Decodable, Identifiable, Equatable, Sendable {
    let id: String
    let group: String
    let title: ProgramText
    /// Otras palabras con las que alguien lo buscaría, en los dos idiomas.
    let words: String
    let steps: [ProgramText]
    /// Dónde está en la app: «Entrenar › Cambiar».
    let place: ProgramText
    var note: ProgramText?
    /// Solo sale con esta función en la app.
    var needs: GuideFeature?

    func isShown(_ on: (GuideFeature) -> Bool) -> Bool {
        needs.map(on) ?? true
    }
}

struct GuideBook: Decodable, Sendable {
    let groups: [GuideGroup]
    let topics: [GuideTopic]

    /// Todo lo escrito, también lo que espera a su función.
    static let whole: GuideBook = {
        guard let url = Bundle.main.url(forResource: "guia", withExtension: "json"), let data = try? Data(contentsOf: url),
              let book = try? JSONDecoder().decode(GuideBook.self, from: data) else { return GuideBook(groups: [], topics: []) }
        return book
    }()

    static let shared = whole.showing { $0.isOn }

    func showing(_ on: (GuideFeature) -> Bool) -> GuideBook {
        GuideBook(groups: groups, topics: topics.filter { $0.isShown(on) })
    }

    func topic(_ id: String) -> GuideTopic? { topics.first { $0.id == id } }
    func topics(in group: String) -> [GuideTopic] { topics.filter { $0.group == group } }

    /// El capítulo que sigue. Del último, ninguno.
    func group(after id: String) -> GuideGroup? {
        guard let index = groups.firstIndex(where: { $0.id == id }), groups.indices.contains(index + 1) else { return nil }
        return groups[index + 1]
    }

    /// Antes de escribir: lo que más se pregunta.
    var mostAsked: [GuideTopic] {
        ["cuanto", "cuantodescanso", "ocupada", "nopuedo", "salud", "respaldo"].compactMap(topic)
    }
}

extension ProgramText {
    var here: String { resolved(english: AppLanguage.isEnglish) }
}

// MARK: - Buscar

/// Buscar con tus palabras: sin acentos, en español o en inglés, y aunque la palabra venga en otra forma («descansar», «descanso»).
enum GuideSearch {
    private enum Points {
        static let title = 5, words = 3, steps = 1
        static let most = 8
        /// Lo menos que se compara de una palabra para dar por buena su raíz.
        static let root = 4
    }

    private static let empty: Set<String> = [
        "de", "la", "el", "los", "las", "un", "una", "mi", "mis", "me", "que", "en", "para", "por", "con", "al", "del", "y", "o", "a", "como",
        "se", "lo", "su", "quiero", "puedo", "hago", "the", "an", "my", "to", "of", "in", "on", "for", "with", "how", "do", "i", "is", "it", "can",
    ]

    static func plain(_ text: String) -> [String] {
        text.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "es"))
            .components(separatedBy: CharacterSet.alphanumerics.inverted).filter { !$0.isEmpty }
    }

    static func results(_ query: String, in book: GuideBook = .shared) -> [GuideTopic] {
        let typed = plain(query)
        let asked = typed.filter { !empty.contains($0) }
        let wanted = asked.isEmpty ? typed : asked
        guard !wanted.isEmpty else { return [] }
        let scored = book.topics.enumerated().compactMap { index, topic -> (topic: GuideTopic, score: Int, index: Int)? in
            let title = plain("\(topic.title.es) \(topic.title.en)"), words = plain(topic.words)
            let steps = topic.steps.flatMap { plain("\($0.es) \($0.en)") }
            var score = 0, found = 0
            for word in wanted {
                let points = title.contains { matches($0, word) } ? Points.title : words.contains { matches($0, word) } ? Points.words
                    : steps.contains { matches($0, word) } ? Points.steps : 0
                score += points
                if points > 0 { found += 1 }
            }
            return found * 2 >= wanted.count && found > 0 ? (topic, score, index) : nil
        }
        return scored.sorted { ($0.score, $1.index) > ($1.score, $0.index) }.prefix(Points.most).map(\.topic)
    }

    /// Empieza igual, o comparten la raíz.
    private static func matches(_ word: String, _ wanted: String) -> Bool {
        if word.hasPrefix(wanted) { return true }
        let root = max(Points.root, wanted.count - 2)
        return wanted.count > Points.root && word.count >= root && word.hasPrefix(wanted.prefix(root))
    }
}

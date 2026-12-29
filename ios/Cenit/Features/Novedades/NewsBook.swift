import Foundation
import CenitCore

// Novedades: lo que se nota al abrir una versión nueva. Una sola lista para la hoja que sale al actualizar y para el lugar
// fijo en Ajustes.

/// Algo nuevo: qué es, qué ganas y el tema de la guía que lo explica.
struct NewsItem: Identifiable, Equatable, Sendable {
    let id: String
    /// Cuánto importa: decide qué sale en la hoja si hay más de lo que cabe.
    let weight: Int
    let topic: String
    let title: ProgramText
    let gain: ProgramText
    var needs: GuideFeature?
}

/// Lo que trajo una versión.
struct NewsRelease: Identifiable, Equatable, Sendable {
    /// El número de novedades: sube de uno en uno y no tiene que ver con la versión de la App Store.
    let number: Int
    let month: ProgramText
    /// La versión en que salió. La última puede ir sin ella: es la que está instalada.
    var version: String?
    /// Vacío: la versión solo trajo arreglos.
    let items: [NewsItem]

    var id: Int { number }
}

struct NewsBook: Sendable {
    /// De la más nueva a la más vieja.
    let releases: [NewsRelease]

    /// Lo más que sale en la hoja; lo demás espera en Novedades.
    static let most = 3

    /// Al sacar una versión se agrega arriba con el número que sigue. Una función que se prende después de publicar va en un
    /// número nuevo, para que también le salga a quien ya vio los anteriores.
    static let whole = NewsBook(releases: [
        NewsRelease(number: 1, month: .init("Diciembre 2026", en: "December 2026"), items: [
            NewsItem(id: "inicio-abre", weight: 10, topic: "inicio",
                     title: .init("Tu Inicio se abre y se cierra", en: "Your home opens and closes"),
                     gain: .init("Cerrado, ves lo de hoy y tres datos. Abierto, todo lo demás.",
                                 en: "Closed, you see today and three numbers. Open, everything else.")),
            NewsItem(id: "programas-ciencia", weight: 9, topic: "programas",
                     title: .init("35 programas para escoger", en: "35 programs to choose from"),
                     gain: .init("Cada uno dice por qué está hecho así y en qué estudios se apoya.",
                                 en: "Each one says why it’s built that way and which studies it leans on."), needs: .libraryPrograms),
            NewsItem(id: "claude-chatgpt", weight: 8, topic: "claude",
                     title: .init("Conecta Claude o ChatGPT", en: "Connect Claude or ChatGPT"),
                     gain: .init("Ven tu plan y te proponen cambios; tú decides. ChatGPT, solo con Business, Enterprise o Edu.",
                                 en: "They see your plan and suggest changes; you decide. ChatGPT, only on Business, Enterprise or Edu."), needs: .assistants),
            NewsItem(id: "nota-en-rutina", weight: 5, topic: "notarutina",
                     title: .init("Una nota en cada rutina", en: "A note on each routine"),
                     gain: .init("Escribe lo que quieras recordar y sale al abrirla.",
                                 en: "Write what you want to remember and see it when you open it."), needs: .libraryPrograms),
        ]),
    ])

    static let shared = whole.showing { $0.isOn }

    func showing(_ on: (GuideFeature) -> Bool) -> NewsBook {
        NewsBook(releases: releases.map { release in
            NewsRelease(number: release.number, month: release.month, version: release.version,
                        items: release.items.filter { $0.needs.map(on) ?? true })
        })
    }

    var latest: Int { releases.map(\.number).max() ?? 0 }

    /// Lo que falta contar desde el último número visto, primero lo que más importa.
    func news(since seen: Int) -> [NewsItem] {
        releases.filter { $0.number > seen }.sorted { $0.number > $1.number }.flatMap(\.items)
            .enumerated().sorted { ($0.element.weight, $1.offset) > ($1.element.weight, $0.offset) }.map(\.element)
    }

    func version(of release: NewsRelease) -> String? {
        release.version ?? (release.number == latest ? Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String : nil)
    }
}

/// Hasta qué número de novedades viste.
struct NewsSeen {
    static let key = "novedadesVistas"
    var defaults: UserDefaults = .standard

    /// Sin número: vienes de una versión que no tenía Novedades.
    var number: Int { defaults.integer(forKey: Self.key) }

    func mark(_ number: Int) { if number > self.number { defaults.set(number, forKey: Self.key) } }
}

/// Lo que pasa en la pantalla en el momento de contar lo nuevo.
struct NewsMoment: Equatable {
    /// La primera vez que se abre la app: para ti todo es nuevo.
    var isWelcoming = false
    var hasSession = false
    /// Tú, una rutina que te pasaron, un aviso o cualquier otra hoja.
    var isCovered = false
    /// Llegaste por algo: el widget, la isla, un archivo.
    var cameFromOutside = false
}

enum NewsGate {
    /// Lo que sale en la hoja. Vacío si no hay nada que contar o si estorba.
    static func items(_ moment: NewsMoment, seen: Int, in book: NewsBook) -> [NewsItem] {
        guard !moment.isWelcoming, !moment.hasSession, !moment.isCovered, !moment.cameFromOutside else { return [] }
        return book.news(since: seen)
    }
}

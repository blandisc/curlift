import Foundation
import Network
import Observation
import CoreGraphics

/// Un video de técnica en YouTube, escogido a mano para un ejercicio (desde el 22 nov solo demostraciones sin voz de tres
/// canales).
struct ExerciseVideo: Hashable, Identifiable {
    /// Los únicos canales de donde salen, en el orden en que se muestran.
    enum Channel: String, CaseIterable, Comparable {
        case opex = "OPEX Fitness"
        case strengthLog = "StrengthLog"
        case pureGym = "PureGym"

        /// El nombre que se muestra (es el mismo en español y en inglés).
        var name: String { rawValue }

        static func < (a: Channel, b: Channel) -> Bool {
            allCases.firstIndex(of: a)! < allCases.firstIndex(of: b)!
        }
    }

    /// El id de YouTube (lo que va después de `watch?v=`).
    let id: String
    /// El título tal como está en YouTube (en inglés; no se muestra: la ficha usa nuestro nombre y el canal).
    let title: String
    let channel: Channel

    /// El enlace normal de YouTube: abre la app de YouTube si está instalada; si no, Safari. No hace falta pedir
    /// permiso para abrir otra app (`LSApplicationQueriesSchemes` solo aplica a `canOpenURL`).
    var url: URL { URL(string: "https://www.youtube.com/watch?v=\(id)")! }

    /// La miniatura pública del video (la que muestra YouTube; no es el video).
    var thumbnailURL: URL { URL(string: "https://i.ytimg.com/vi/\(id)/hqdefault.jpg")! }

    /// De portada, un cuadro de la mitad del propio video (1280 × 720, sin el letrero de la miniatura); si el video no lo
    /// tiene, la miniatura de siempre.
    var frameURL: URL { URL(string: "https://i.ytimg.com/vi/\(id)/maxres2.jpg")! }

    /// 16:9, el del reproductor.
    static let aspect: CGFloat = 16.0 / 9.0
    /// YouTube pide un reproductor de al menos 200 × 200 pt.
    static let minimumPlayer: CGFloat = 200
}

/// «Técnica en YouTube»: hasta tres demostraciones por ejercicio, una de cada canal (OPEX → StrengthLog → PureGym,
/// `ExerciseVideosCatalog`) y, de respaldo, la búsqueda. Van arriba de la ficha y se reproducen dentro con el reproductor
/// oficial (`FichaVideos`).
enum ExerciseVideos {
    /// Hasta cuántos por ejercicio (uno por canal).
    static let maximum = 3

    /// Los escogidos por clave (`Exercise.key`), en orden. Los que no están caen a la búsqueda. `-cenitSinVideos YES`
    /// (capturas) hace como si ninguno tuviera.
    static func curated(_ key: String) -> [ExerciseVideo] {
        LaunchFlags.bool("cenitSinVideos") ? [] : catalog[key] ?? []
    }

    /// Si un video falla (el dueño no deja insertarlo, se borró, error o no carga), el que sigue: el primero de la lista,
    /// en su orden, que todavía no ha fallado. Nil: ya no queda ninguno y se abre YouTube.
    static func next(in videos: [ExerciseVideo], failed: Set<String>) -> ExerciseVideo? {
        videos.first { !failed.contains($0.id) }
    }

    /// La búsqueda en YouTube del ejercicio, en el idioma de la app («Press de banca técnica»).
    static func searchURL(name: String) -> URL {
        let query = String(localized: "\(name) técnica")
        var parts = URLComponents(string: "https://www.youtube.com/results")!
        parts.queryItems = [URLQueryItem(name: "search_query", value: query)]
        return parts.url!
    }
}

/// Aceptar los términos de YouTube: una vez, y se recuerda en este iPhone. «Borrar todos mis datos» lo olvida. Los videos
/// nunca se cobran ni quedan detrás de un pago.
enum YouTubeTerms {
    static let acceptedKey = "videos.youtube.aceptado"

    /// La portada también se le pide a Google: antes de aceptar, ninguna.
    static func cover(_ url: URL, accepted: Bool) -> URL? { accepted ? url : nil }
}

/// Qué va arriba de la ficha, bajo el nombre: el video de técnica si hay videos escogidos y red; si no, la figura animada.
/// Sin red y con videos, la figura lleva «Cuando te conectes a internet, aquí verás videos de YouTube que explican la
/// técnica».
enum FichaTop: Equatable {
    case videos([ExerciseVideo])
    case figure(offlineNote: Bool)

    static func decide(videos: [ExerciseVideo], online: Bool) -> FichaTop {
        guard !videos.isEmpty else { return .figure(offlineNote: false) }
        return online ? .videos(videos) : .figure(offlineNote: true)
    }

    /// Si se ve la figura grande.
    var showsFigure: Bool { if case .figure = self { true } else { false } }
}

/// Si hay internet: sin conexión, los videos dejan su lugar a la figura y la búsqueda se apaga. `-cenitOffline YES`
/// (capturas) hace como si no hubiera red.
@MainActor @Observable
final class NetworkReach {
    private(set) var isOnline = !LaunchFlags.bool("cenitOffline")
    /// Uno nuevo cada vez: un `NWPathMonitor` cancelado ya no vuelve a arrancar (al regresar a la ficha).
    private var monitor: NWPathMonitor?

    func start() {
        guard monitor == nil, !LaunchFlags.bool("cenitOffline") else { return }
        let monitor = NWPathMonitor()
        monitor.pathUpdateHandler = { [weak self] path in
            let online = path.status == .satisfied
            Task { @MainActor in self?.isOnline = online }
        }
        monitor.start(queue: DispatchQueue(label: "cenit.red"))
        self.monitor = monitor
    }

    func stop() {
        monitor?.cancel()
        monitor = nil
    }
}

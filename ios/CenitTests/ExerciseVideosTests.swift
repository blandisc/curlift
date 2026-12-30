import Testing
import Foundation
import SwiftData
@testable import Cenit

/// Técnica en YouTube: los videos escogidos apuntan a ejercicios que existen, son de uno a tres (OPEX → StrengthLog →
/// PureGym desde el 22 nov 2026; si uno falla, el siguiente), y la búsqueda de respaldo lleva el nombre del ejercicio. Desde
/// el 21 nov 2026, el video va arriba de la ficha y se reproduce dentro con el reproductor oficial; la figura solo sin red o
/// sin video.
@MainActor
@Suite("Técnica en YouTube")
struct ExerciseVideosTests {
    @Test func curatedVideosPointToRealExercises() throws {
        let keys = Set(try makeFreshContext().fetch(FetchDescriptor<Exercise>()).map(\.key))
        for (key, videos) in ExerciseVideos.catalog {
            #expect(keys.contains(key), "Videos de una clave que no existe: \(key)")
            #expect((1...ExerciseVideos.maximum).contains(videos.count), "\(key): de uno a tres videos")
            for video in videos {
                #expect(video.id.count == 11, "\(key): id de YouTube raro \(video.id)")
                #expect(!video.title.isEmpty)
            }
        }
        let ids = ExerciseVideos.catalog.values.flatMap { $0.map(\.id) }
        #expect(Set(ids).count == ids.count, "Un mismo video repetido (en un ejercicio o en dos)")
    }

    /// Regla: los videos salen solo de OPEX, StrengthLog y PureGym, uno por canal, en ese orden; si un ejercicio lleva otro
    /// orden, está anotado en `orderExceptions` con el porqué.
    @Test func videosComeFromThreeChannelsInOrder() {
        #expect(ExerciseVideo.Channel.allCases.map(\.name) == ["OPEX Fitness", "StrengthLog", "PureGym"])
        #expect(ExerciseVideos.maximum == ExerciseVideo.Channel.allCases.count)
        for (key, videos) in ExerciseVideos.catalog {
            let channels = videos.map(\.channel)
            #expect(Set(channels).count == channels.count, "\(key): dos videos del mismo canal")
            if let why = ExerciseVideos.orderExceptions[key] {
                #expect(!why.isEmpty && channels != channels.sorted(), "\(key): excepción sin porqué o que no cambia nada")
            } else {
                #expect(channels == channels.sorted(), "\(key): el orden es OPEX → StrengthLog → PureGym")
            }
        }
        for key in ExerciseVideos.orderExceptions.keys {
            #expect(ExerciseVideos.catalog[key] != nil, "Excepción de una clave sin videos: \(key)")
        }
        // El catálogo cubre la gran mayoría de la biblioteca (tras la segunda revisión ficha por ficha: 195 de 212).
        #expect(ExerciseVideos.catalog.count >= 190)
    }

    /// Si un video falla, sigue el siguiente de la lista que no haya fallado; sin ninguno, nil (se abre YouTube).
    @Test func failedVideoSkipsToTheNext() throws {
        let videos = try #require(ExerciseVideos.catalog["bench-press"])
        #expect(videos.count == 3)
        #expect(ExerciseVideos.next(in: videos, failed: []) == videos[0])
        #expect(ExerciseVideos.next(in: videos, failed: [videos[0].id]) == videos[1])
        #expect(ExerciseVideos.next(in: videos, failed: [videos[0].id, videos[1].id]) == videos[2])
        // Si se tocó el de apoyo y falló, vuelve al principal que no ha fallado.
        #expect(ExerciseVideos.next(in: videos, failed: [videos[2].id]) == videos[0])
        #expect(ExerciseVideos.next(in: videos, failed: Set(videos.map(\.id))) == nil)
        #expect(ExerciseVideos.next(in: [], failed: []) == nil)
    }

    @Test func searchFallsBackToTheExerciseName() throws {
        let url = ExerciseVideos.searchURL(name: "Press de banca")
        let query = try #require(URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems?.first?.value)
        #expect(url.host == "www.youtube.com")
        #expect(query.hasPrefix("Press de banca"))
    }

    /// Regla: con videos y red, arriba van los videos y no la figura grande; sin red, la figura con su aviso; sin videos
    /// escogidos, la figura sola.
    @Test func videosGoOnTopOnlyWithNetwork() throws {
        let videos = try #require(ExerciseVideos.catalog["incline-db-press"])
        #expect(FichaTop.decide(videos: videos, online: true) == .videos(videos))
        #expect(!FichaTop.decide(videos: videos, online: true).showsFigure)
        #expect(FichaTop.decide(videos: videos, online: false) == .figure(offlineNote: true))
        #expect(FichaTop.decide(videos: [], online: true) == .figure(offlineNote: false))
        #expect(FichaTop.decide(videos: [], online: false) == .figure(offlineNote: false))
    }

    /// Las reglas de YouTube: el reproductor oficial en `youtube-nocookie.com`, en línea, sin relacionados de otros
    /// canales, con la app identificada (`origin` = el `baseURL` https propio), de al menos 200 pt; y nunca se descarga ni
    /// se toma el stream.
    @Test func playerIsTheOfficialEmbed() {
        let origin = ExerciseVideoPlayer.origin
        #expect(origin.hasPrefix("https://"))
        let html = ExerciseVideoPlayer.html(videoID: "abcdefghijk", origin: origin)
        #expect(html.contains("https://www.youtube.com/iframe_api"))
        #expect(html.contains("host: 'https://www.youtube-nocookie.com'"))
        #expect(html.contains("videoId: 'abcdefghijk'"))
        #expect(html.contains("playsinline: 1"))
        #expect(html.contains("rel: 0"))
        #expect(html.contains("origin: '\(origin)'"))
        #expect(html.contains("onError"))
        #expect(html.contains("send(-3)"), "Si el video no queda listo, también avisa (y la ficha salta al siguiente)")
        for forbidden in ["googlevideo", "videoplayback", ".mp4", "download"] {
            #expect(!html.contains(forbidden), "El reproductor no toma el video: \(forbidden)")
        }
        #expect(ExerciseVideo.minimumPlayer >= 200)
        let video = ExerciseVideo(id: "abcdefghijk", title: "t", channel: .opex)
        #expect(video.thumbnailURL.absoluteString == "https://i.ytimg.com/vi/abcdefghijk/hqdefault.jpg")
    }

    /// YouTube pide sus Términos y la privacidad de Google a la vista, y aceptar antes de usarlo.
    @Test func youTubeTermsAreShownInBothLanguages() throws {
        let bundle = try #require(Bundle.main.path(forResource: "en", ofType: "lproj").flatMap(Bundle.init(path:)))
        let url = try #require(bundle.url(forResource: "Localizable", withExtension: "strings"))
        let english = try #require(NSDictionary(contentsOf: url) as? [String: String])
        for start in ["Videos de YouTube. Al verlos", "Los videos son de YouTube y Curlift usa los servicios de la API"] {
            let key = try #require(english.keys.first { $0.hasPrefix(start) })
            for text in [key, try #require(english[key])] {
                #expect(text.contains("(https://www.youtube.com/t/terms)") && text.contains("(http://www.google.com/policies/privacy)"))
            }
        }
        #expect(english.contains { $0.key.contains("servicios de la API de YouTube") && $0.value.contains("YouTube API Services") })
    }

    @Test func nothingIsAskedOfYouTubeBeforeAccepting() throws {
        let video = try #require(ExerciseVideos.catalog["bench-press"]?.first)
        #expect(YouTubeTerms.cover(video.frameURL, accepted: false) == nil)
        #expect(YouTubeTerms.cover(video.frameURL, accepted: true) == video.frameURL)
        // Toda imagen de YouTube pasa por ahí.
        let ficha = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().appending(path: "Cenit/Features/Ficha")
        let source = try String(contentsOf: ficha.appending(path: "ExerciseVideoPlayer.swift"), encoding: .utf8)
        #expect(!source.contains("AsyncImage(url: video."))
    }

    @Test func erasingEverythingForgetsTheAcceptance() throws {
        let defaults = try #require(UserDefaults(suiteName: "cenit.pruebas.videos"))
        defer { defaults.removePersistentDomain(forName: "cenit.pruebas.videos") }
        defaults.set(true, forKey: YouTubeTerms.acceptedKey)
        try DataReset.eraseAll(in: makeFreshContext(), defaults: defaults, recordings: emptyTestRecordings())
        #expect(!defaults.bool(forKey: YouTubeTerms.acceptedKey))
    }

    /// Los círculos grises de la ficha usan el relleno de página, que se distingue del gris de fondo; el de la figura sigue
    /// al entorno (`CenitFill`), no un gris fijo.
    @Test func fichaCirclesStandOutOnTheGrayPage() throws {
        let ios = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
        let ficha = try String(contentsOf: ios.appending(path: "Cenit/Features/Ficha/FichaView.swift"), encoding: .utf8)
        #expect(ficha.contains(".environment(\\.cenitOnPage, true)"))
        let pieces = try String(contentsOf: ios.appending(path: "Packages/CenitDesign/Sources/CenitDesign/Components/LibraryPieces.swift"),
                                encoding: .utf8)
        #expect(!pieces.contains("CenitColor.fill, in: Circle()"))
        #expect(pieces.contains("CenitFill(), in: Circle()"))
    }

    /// En la hoja de la sesión no hay barra de estado encima, así que los botones de arriba llevan aire para no tocar el
    /// borde.
    @Test func fichaTopBarHasAirFromTheSheetEdge() {
        #expect(FichaView.topAir > 0)
    }
}

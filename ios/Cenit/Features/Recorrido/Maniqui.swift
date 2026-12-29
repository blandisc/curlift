import AVFoundation
import SwiftUI
import CenitDesign

// El maniquí articulado: cada ejercicio es un video corto con transparencia que empieza y acaba en el mismo cuadro, y ese
// cuadro es también su figura quieta. Las piezas viven en `Resources/Maniqui`, `articulado-<ejercicio>.mov` y `.heic`, y las
// hace `scripts/maniqui/convierte.swift`. Un ejercicio sin video se queda quieto en su postura; nunca se mueve como otro.

/// Las piezas que trae la app.
enum ManiquiLibrary {
    /// Dónde está la figura dentro de su cuadro, contando el movimiento completo: así nunca se corta ni salta de tamaño.
    struct Piece: Decodable, Sendable {
        /// Ancho y alto del cuadro.
        let size: [CGFloat]
        /// Izquierda, arriba, derecha y abajo del recorrido completo.
        let box: [CGFloat]
        /// Lo mismo, solo de la imagen fija.
        let still: [CGFloat]
        /// Lo que se ve en un renglón de quien usa un aparato: cabeza, brazos y lo que agarra.
        var bust: [CGFloat]?
        /// La línea del piso.
        let floor: CGFloat

        var frame: CGSize { CGSize(width: size[0], height: size[1]) }
        /// La figura, de su punto más alto al piso.
        var reach: CGRect { CGRect(x: box[0], y: box[1], width: box[2] - box[0], height: max(box[3], floor) - box[1]) }
        /// La figura de la imagen fija.
        var pose: CGRect {
            let box = bust ?? still
            return CGRect(x: box[0], y: box[1], width: box[2] - box[0], height: box[3] - box[1])
        }
        /// De pie o colgada; las demás van acostadas o sentadas.
        var isTall: Bool { frame.height > frame.width }
    }

    static let pieces: [String: Piece] = {
        guard let url = Bundle.main.url(forResource: "maniqui", withExtension: "json"),
              let data = try? Data(contentsOf: url) else { return [:] }
        return (try? JSONDecoder().decode([String: Piece].self, from: data)) ?? [:]
    }()

    static func video(_ key: String) -> URL? { Bundle.main.url(forResource: "articulado-\(key)", withExtension: "mov") }

    @MainActor private static let stills = NSCache<NSString, UIImage>()

    @MainActor static func still(_ key: String) -> UIImage? {
        if let kept = stills.object(forKey: key as NSString) { return kept }
        guard let url = Bundle.main.url(forResource: "articulado-\(key)", withExtension: "heic"),
              let image = UIImage(contentsOfFile: url.path) else { return nil }
        stills.setObject(image, forKey: key as NSString)
        return image
    }
}

/// La figura de un ejercicio, parada en la orilla de abajo de su lugar.
struct Maniqui: View {
    enum Crop {
        /// De cuerpo entero.
        case whole
        /// De la cintura para arriba, para renglones bajos. Las que van acostadas salen completas.
        case bust
    }

    let key: String
    var moves = true
    var crop = Crop.whole
    /// De qué lado se pega: 0, izquierda; 1, derecha.
    var side: CGFloat = 0.5
    /// El piso que queda debajo de los pies.
    var floor: CGFloat = 0

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase
    /// El video que ya se ve: hasta entonces la imagen fija ocupa su lugar, y nunca se ven los dos.
    @State private var showing: URL?
    @State private var savesPower = ProcessInfo.processInfo.isLowPowerModeEnabled

    /// La parte del cuerpo que se ve en los renglones bajos.
    private static let bust: CGFloat = 0.6
    /// Lo que la sombra se sale de la figura.
    private static let shade: CGFloat = 80

    var body: some View {
        Group {
            if let piece = ManiquiLibrary.pieces[key], let still = ManiquiLibrary.still(key) {
                GeometryReader { proxy in
                    let place = Self.place(piece, in: proxy.size, crop: crop, side: side, floor: floor)
                    let video = plays ? ManiquiLibrary.video(key) : nil
                    ZStack {
                        Image(uiImage: still).resizable().opacity(video != nil && video == showing ? 0 : 1)
                        if let video { ManiquiVideo(url: video, plays: scenePhase == .active) { showing = video } }
                    }
                    .frame(width: place.width, height: place.height)
                    // En un renglón, la columna del aparato no se asoma a medias.
                    .clipShape(ManiquiWindow(share: crop == .bust && piece.bust != nil ? piece.pose.minX / piece.frame.width ... piece.pose.maxX / piece.frame.width : nil))
                    .offset(x: place.minX, y: place.minY)
                }
                // De cuerpo entero no se recorta: su sombra pasa de la orilla.
                .clipShape(Rectangle().inset(by: crop == .bust ? 0 : -Self.shade))
            } else {
                Color.clear
            }
        }
        .accessibilityHidden(true)
        .allowsHitTesting(false)
        .onReceive(NotificationCenter.default.publisher(for: .NSProcessInfoPowerStateDidChange).receive(on: RunLoop.main)) { _ in
            savesPower = ProcessInfo.processInfo.isLowPowerModeEnabled
        }
    }

    /// Quieta con Reducir movimiento y en modo de bajo consumo.
    private var plays: Bool { moves && !reduceMotion && !savesPower }

    /// Dónde va el cuadro completo para que la figura llene su lugar con los pies en el piso.
    static func place(_ piece: ManiquiLibrary.Piece, in size: CGSize, crop: Crop, side: CGFloat, floor: CGFloat) -> CGRect {
        // De la cintura para arriba no se mueve: cuenta dónde está la cabeza en la imagen, con la escala de siempre.
        let isBust = crop == .bust, reach = isBust ? piece.pose : piece.reach
        let height = isBust && piece.isTall ? min(piece.reach.height * bust, reach.height) : reach.height
        let scale = min(size.width / reach.width, max(0, size.height - floor) / height)
        return CGRect(x: (size.width - reach.width * scale) * side - reach.minX * scale,
                      y: size.height - floor - height * scale - reach.minY * scale,
                      width: piece.frame.width * scale, height: piece.frame.height * scale)
    }
}

/// La parte del ancho que se ve; sin ella, todo.
private struct ManiquiWindow: Shape {
    let share: ClosedRange<CGFloat>?

    func path(in rect: CGRect) -> Path {
        guard let share else { return Path(rect) }
        return Path(CGRect(x: rect.width * share.lowerBound, y: 0, width: rect.width * (share.upperBound - share.lowerBound), height: rect.height))
    }
}

/// El video en ciclo, sin sonido y con su transparencia. Al quitarse de la pantalla se suelta.
private struct ManiquiVideo: UIViewRepresentable {
    let url: URL
    let plays: Bool
    /// Ya se ve el primer cuadro.
    let onReady: () -> Void

    func makeUIView(context: Context) -> Player { Player(url: url) }
    func updateUIView(_ view: Player, context: Context) {
        view.onReady = onReady
        view.show(url, plays: plays)
    }
    static func dismantleUIView(_ view: Player, coordinator: ()) { view.stop() }

    final class Player: UIView {
        override class var layerClass: AnyClass { AVPlayerLayer.self }
        private var url: URL
        private let player = AVQueuePlayer()
        private var looper: AVPlayerLooper?
        private var ready: NSKeyValueObservation?
        var onReady: () -> Void = {}

        init(url: URL) {
            self.url = url
            super.init(frame: .zero)
            isUserInteractionEnabled = false
            player.isMuted = true
            player.preventsDisplaySleepDuringVideoPlayback = false
            player.allowsExternalPlayback = false
            if let layer = layer as? AVPlayerLayer {
                layer.player = player
                layer.videoGravity = .resize
                // Sin esto la transparencia sale negra.
                layer.pixelBufferAttributes = [kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA]
            }
            ready = (layer as? AVPlayerLayer)?.observe(\.isReadyForDisplay) { [weak self] layer, _ in
                guard layer.isReadyForDisplay else { return }
                Task { @MainActor in self?.onReady() }
            }
            load()
        }

        @available(*, unavailable)
        required init?(coder: NSCoder) { fatalError("init(coder:)") }

        private func load() {
            looper?.disableLooping()
            player.removeAllItems()
            looper = AVPlayerLooper(player: player, templateItem: AVPlayerItem(url: url))
        }

        func show(_ next: URL, plays: Bool) {
            if next != url { url = next; load(); if (layer as? AVPlayerLayer)?.isReadyForDisplay == true { Task { onReady() } } }
            plays ? player.play() : player.pause()
        }

        func stop() {
            player.pause()
            ready = nil
            looper?.disableLooping()
            looper = nil
            player.removeAllItems()
        }
    }
}

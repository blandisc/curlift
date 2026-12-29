import SwiftUI

/// La figura de un ejercicio: el maniquí 3D de `ios/Tools/CenitFiguras`, en dos fases (inicio y final) y dos
/// encuadres (abierto y cerrado). Cada imagen viene en dos capas en gris: el sombreado (luz y sombras de todo) y la
/// máscara del equipo. Aquí se tiñen en vivo:
///
/// - el cuerpo, multiplicado por `bodyInk` (grafito en claro, casi blanco en oscuro);
/// - el equipo, multiplicado por el **color del tipo de entrenamiento** del entorno (`TrainingType`), nunca por el del
///   músculo. Toma el valor claro u oscuro según la apariencia; en la placa oscura y la Live Activity, el oscuro.
///
/// Así una sola imagen sirve para claro y oscuro y para los cinco tipos. Las imágenes viven en otro módulo
/// (`CenitFigures`, solo en la app) y llegan como `ExerciseArtwork`.
public struct ExerciseArtwork: Hashable, @unchecked Sendable {
    /// Encuadre: abierto (todo el movimiento, de 56 pt para arriba) o cerrado (tronco, brazos y la carga, para 48 pt
    /// o menos, recortado al círculo para que se lea a 40 pt).
    public enum Framing: String, Sendable {
        case open = "abierto"
        case closed = "cerrado"
    }

    /// La clave del ejercicio (`Exercise.key`).
    public let key: String
    /// El bundle con el catálogo de las figuras.
    public let bundle: Bundle

    public init(key: String, bundle: Bundle) {
        self.key = key
        self.bundle = bundle
    }

    /// Debajo de este diámetro se usa el encuadre cerrado.
    public static let closedBelow: CGFloat = 56

    /// El aire de la figura dentro de su círculo, por lado, como parte del diámetro. Las figuras llenan el 90 % de su
    /// cuadro; sin este aire, las poses anchas (el remo con mancuerna) tocan el borde y se ven recortadas. Lo usan la figura
    /// de la sesión y la de Entrenar (`ExerciseImage`, `HoyFigure`).
    public static let circleInset: CGFloat = 0.12

    public static func framing(for diameter: CGFloat) -> Framing {
        diameter < closedBelow ? .closed : .open
    }

    /// El nombre del asset: `figura-<clave>-<inicio|final>-<abierto|cerrado>[-equipo]`.
    public func assetName(_ phase: ExerciseFigure.Phase, _ framing: Framing, mask: Bool = false) -> String {
        "figura-\(key)-\(phase == .start ? "inicio" : "final")-\(framing.rawValue)\(mask ? "-equipo" : "")"
    }

    func shading(_ phase: ExerciseFigure.Phase, _ framing: Framing) -> Image {
        Image(assetName(phase, framing), bundle: bundle)
    }

    func mask(_ phase: ExerciseFigure.Phase, _ framing: Framing) -> Image {
        Image(assetName(phase, framing, mask: true), bundle: bundle)
    }

    /// El color del cuerpo, como multiplicador del sombreado (el mismo de `Tinta` en la herramienta).
    public static let bodyInk = Color(dynamic: DynamicHex(light: 0x7F8189, dark: 0xF4F4F6)) // diseño: libre — multiplica el sombreado del maniquí (la Tinta de la herramienta); no es un color de interfaz

    /// Una rep: inicio → final → inicio en unos 2 s (medio ciclo por fase, con el fundido incluido).
    public static let repSeconds: Double = 2
}

/// La figura teñida en una fase. Llena el marco que le den (las imágenes ya vienen recortadas al círculo).
public struct ExerciseArtworkView: View {
    public var artwork: ExerciseArtwork
    public var phase: ExerciseFigure.Phase
    public var framing: ExerciseArtwork.Framing

    @Environment(\.trainingType) private var type

    public init(_ artwork: ExerciseArtwork, phase: ExerciseFigure.Phase = .start, framing: ExerciseArtwork.Framing = .open) {
        self.artwork = artwork
        self.phase = phase
        self.framing = framing
    }

    public var body: some View {
        // Se compone en un diseño (y no con `colorMultiply` y `mask`): así sale igual en pantalla, en las capturas y en los
        // snapshots, que dibujan la capa sin sus filtros.
        let shading = artwork.shading(phase, framing)
        let mask = artwork.mask(phase, framing)
        let typeColor = type.color
        Canvas { context, size in
            let rect = CGRect(origin: .zero, size: size)
            let sombreado = context.resolve(shading)
            let mascara = context.resolve(mask)
            // El cuerpo (y todo lo demás): el sombreado por el color del cuerpo, solo donde hay figura.
            context.drawLayer { capa in
                capa.draw(sombreado, in: rect)
                capa.clipToLayer { $0.draw(sombreado, in: rect) }
                capa.blendMode = .multiply
                capa.fill(Path(rect), with: .color(ExerciseArtwork.bodyInk))
            }
            // El equipo encima: el mismo sombreado por el color del tipo, solo dentro de la máscara.
            context.drawLayer { capa in
                capa.clipToLayer { $0.draw(mascara, in: rect) }
                capa.draw(sombreado, in: rect)
                capa.blendMode = .multiply
                capa.fill(Path(rect), with: .color(typeColor))
            }
        }
        .aspectRatio(1, contentMode: .fit)
        .accessibilityHidden(true)
    }
}

/// La figura que pasa del inicio al final con un fundido, a ritmo de una rep. Con Reduce Motion (o `animates` en
/// falso) se queda en el inicio.
public struct ExerciseArtworkMotion: View {
    public var artwork: ExerciseArtwork
    public var framing: ExerciseArtwork.Framing
    public var animates: Bool

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public init(_ artwork: ExerciseArtwork, framing: ExerciseArtwork.Framing = .open, animates: Bool = true) {
        self.artwork = artwork
        self.framing = framing
        self.animates = animates
    }

    public var body: some View {
        if animates && !reduceMotion {
            PhaseAnimator([false, true]) { showsEnd in
                ExerciseArtworkCrossfade(artwork, showsEnd: showsEnd, framing: framing)
            } animation: { _ in
                // Cada medio ciclo: un fundido de 0.7 s y una pausa en la fase.
                .easeInOut(duration: ExerciseArtwork.repSeconds * 0.35).delay(ExerciseArtwork.repSeconds * 0.15)
            }
        } else {
            ExerciseArtworkView(artwork, phase: .start, framing: framing)
        }
    }
}

/// Las dos fases encimadas, una apagándose mientras la otra aparece (las figuras tienen huecos: si la de abajo no se
/// apagara, se verían las dos).
public struct ExerciseArtworkCrossfade: View {
    public var artwork: ExerciseArtwork
    public var showsEnd: Bool
    public var framing: ExerciseArtwork.Framing

    public init(_ artwork: ExerciseArtwork, showsEnd: Bool, framing: ExerciseArtwork.Framing = .open) {
        self.artwork = artwork
        self.showsEnd = showsEnd
        self.framing = framing
    }

    public var body: some View {
        ZStack {
            ExerciseArtworkView(artwork, phase: .start, framing: framing).opacity(showsEnd ? 0 : 1)
            ExerciseArtworkView(artwork, phase: .end, framing: framing).opacity(showsEnd ? 1 : 0)
        }
    }
}

/// La figura teñida de un solo color (Hoy v10: la fila de figuras de la tarjeta y las tarjetas de tus rutinas): el
/// sombreado completo multiplicado por `color` (por omisión, el del tipo del entorno), así conserva luz y sombra.
public struct ExerciseArtworkSilhouette: View {
    public var artwork: ExerciseArtwork
    public var framing: ExerciseArtwork.Framing
    public var color: Color?

    @Environment(\.trainingType) private var type

    public init(_ artwork: ExerciseArtwork, framing: ExerciseArtwork.Framing = .closed, color: Color? = nil) {
        self.artwork = artwork
        self.framing = framing
        self.color = color
    }

    public var body: some View {
        let shading = artwork.shading(.start, framing)
        let fill = color ?? type.color
        Canvas { context, size in
            let rect = CGRect(origin: .zero, size: size)
            let forma = context.resolve(shading)
            context.drawLayer { capa in
                capa.draw(forma, in: rect)
                capa.clipToLayer { $0.draw(forma, in: rect) }
                capa.blendMode = .multiply
                capa.fill(Path(rect), with: .color(fill))
            }
        }
        .aspectRatio(1, contentMode: .fit)
        .accessibilityHidden(true)
    }
}

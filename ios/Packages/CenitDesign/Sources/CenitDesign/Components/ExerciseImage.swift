import SwiftUI

/// La imagen de un ejercicio: siempre en círculo. Con récord lleva halo del color del tipo.
///
/// Lo que muestra, en orden: la foto (`image`), la figura del maniquí (`artwork`, teñida con el color del tipo) o, si el
/// ejercicio no tiene figura, el pictograma de respaldo. Debajo de 56 pt la figura usa el encuadre cerrado.
public struct ExerciseImage: View {
    public enum Size: Sendable, CaseIterable {
        /// 40: fila plegada de la lista.
        case row
        /// 44: el compañero de la superserie dentro de la placa.
        case superset
        /// 56: ejercicio en la lista y placa del tablero.
        case list
        /// 64: el ejercicio en curso (se eleva con sombra).
        case current
        /// 36: las tres caras de un músculo en la Biblioteca.
        case stack
        /// 48: un ejercicio en la lista de la Biblioteca.
        case library
        /// 72: "Los que más haces" en la Biblioteca.
        case top
        /// 52: el ejercicio en la Live Activity de la pantalla bloqueada.
        case activity

        public var diameter: CGFloat {
            switch self {
            case .row: 40; case .superset: 44; case .list: 56; case .current: 64
            case .stack: 36; case .library: 48; case .top: 72; case .activity: 52
            }
        }
        /// El pictograma ocupa este tanto del círculo.
        var pictogram: CGFloat {
            switch self {
            case .row: 30; case .superset: 34; case .list: 44; case .current: 50
            case .stack: 25; case .library: 34; case .top: 51; case .activity: 40
            }
        }
    }

    /// Separación y grosor del halo de récord.
    private static let haloGap: CGFloat = 3

    public var image: Image?
    public var size: Size
    public var isRecord: Bool
    public var isElevated: Bool
    /// El movimiento del pictograma de respaldo (cuando no hay foto ni figura).
    public var pose: ExercisePose
    /// La figura del ejercicio, si tiene.
    public var artwork: ExerciseArtwork?
    /// El nombre del ejercicio, para VoiceOver ("Figura de press banca").
    public var exerciseName: String?
    /// La figura pasa del inicio al final a ritmo de una rep (la placa de lo de ahora). Con Reduce Motion, quieta.
    public var animates: Bool

    @Environment(\.trainingType) private var type

    public init(_ image: Image? = nil, size: Size = .list, isRecord: Bool = false, isElevated: Bool? = nil,
                pose: ExercisePose = .press, artwork: ExerciseArtwork? = nil, exerciseName: String? = nil,
                animates: Bool = false) {
        self.image = image
        self.size = size
        self.isRecord = isRecord
        self.isElevated = isElevated ?? (size == .current)
        self.pose = pose
        self.artwork = artwork
        self.exerciseName = exerciseName
        self.animates = animates
    }

    public var body: some View {
        ZStack {
            Circle().fill(CenitFill())
            if let image {
                image.resizable().scaledToFill()
            } else if let artwork {
                // Con aire, como en Entrenar, para que una pose ancha no toque el borde del círculo.
                ExerciseArtworkMotion(artwork, framing: ExerciseArtwork.framing(for: size.diameter), animates: animates)
                    .padding(size.diameter * ExerciseArtwork.circleInset)
                    .frame(width: size.diameter, height: size.diameter)
            } else {
                ExercisePictogram(pose)
                    .frame(width: size.pictogram, height: size.pictogram)
            }
        }
        .frame(width: size.diameter, height: size.diameter)
        .cenitClip(Circle())
        .background {
            if isElevated { Circle().fill(CenitFill()).cenitShadow(.elevated) }
        }
        .overlay {
            if isRecord {
                Circle()
                    .stroke(type.color, lineWidth: CenitStroke.now)
                    .padding(-(Self.haloGap + CenitStroke.now / 2))
            }
        }
        .modifier(ExerciseImageAccessibility(label: accessibilityLabel))
    }

    private var accessibilityLabel: String? {
        guard image == nil, artwork != nil, let exerciseName else { return nil }
        return Self.figureLabel(exerciseName)
    }

    /// "Figura de press banca".
    public static func figureLabel(_ exerciseName: String) -> String {
        String(localized: "Figura de \(exerciseName)", bundle: .module, comment: "VoiceOver de la figura de un ejercicio")
    }
}

/// La figura con nombre se lee ("Figura de press banca"); el pictograma de respaldo se oculta, como antes, y la foto
/// queda a cargo de la pantalla.
private struct ExerciseImageAccessibility: ViewModifier {
    var label: String?

    func body(content: Content) -> some View {
        if let label {
            content
                .accessibilityElement(children: .ignore)
                .accessibilityAddTraits(.isImage)
                .accessibilityLabel(Text(label))
        } else {
            content.accessibilityHidden(true)
        }
    }
}

/// El movimiento que dibuja el pictograma provisional.
public enum ExercisePose: String, CaseIterable, Sendable {
    /// Empujar: press, fondos, aperturas de empuje.
    case press
    /// Sentadilla y lo de pierna.
    case squat
    /// Colgarse y jalar hacia arriba: dominadas, jalones.
    case pullUp
    /// Remar o jalar hacia el cuerpo: remos, aperturas, curls.
    case row
}

/// Pictograma provisional: una persona en movimiento, en grises del sistema, con la barra en el color del tipo. Dibujado en
/// una caja de 120 × 120. La dirección de imagen está pendiente.
public struct ExercisePictogram: View {
    @Environment(\.trainingType) private var type
    private static let box: CGFloat = 120
    private let pose: ExercisePose

    public init(_ pose: ExercisePose = .press) {
        self.pose = pose
    }

    public var body: some View {
        Canvas { context, size in
            let k = min(size.width, size.height) / Self.box
            context.scaleBy(x: k, y: k)
            let thin = StrokeStyle(lineWidth: 5, lineCap: .round)
            let limb = StrokeStyle(lineWidth: 6, lineCap: .round, lineJoin: .round)
            let bar = StrokeStyle(lineWidth: 8, lineCap: .round)
            func line(_ points: [[CGPoint]]) -> Path {
                var path = Path()
                for segment in points { path.addLines(segment) }
                return path
            }
            func head(_ x: CGFloat, _ y: CGFloat) {
                context.fill(Circle().path(in: CGRect(x: x - 9, y: y - 9, width: 18, height: 18)), with: .color(CenitColor.secondaryLabel))
            }
            switch pose {
            case .press:
                context.stroke(line([[CGPoint(x: 14, y: 104), CGPoint(x: 64, y: 62)], [CGPoint(x: 58, y: 104), CGPoint(x: 58, y: 70)]]),
                               with: .color(CenitColor.tertiaryLabel), style: thin)
                head(78, 46)
                context.stroke(line([[CGPoint(x: 70, y: 56), CGPoint(x: 36, y: 84)], [CGPoint(x: 56, y: 66), CGPoint(x: 58, y: 30)]]),
                               with: .color(CenitColor.label), style: limb)
                context.stroke(line([[CGPoint(x: 44, y: 28), CGPoint(x: 72, y: 28)]]), with: .color(type.color), style: bar)
            case .squat:
                head(60, 24)
                context.stroke(line([[CGPoint(x: 30, y: 36), CGPoint(x: 90, y: 36)]]), with: .color(type.color), style: bar)
                context.stroke(line([[CGPoint(x: 60, y: 34), CGPoint(x: 52, y: 66), CGPoint(x: 78, y: 74), CGPoint(x: 74, y: 102)],
                                     [CGPoint(x: 52, y: 66), CGPoint(x: 40, y: 100)]]),
                               with: .color(CenitColor.label), style: limb)
            case .pullUp:
                context.stroke(line([[CGPoint(x: 24, y: 16), CGPoint(x: 96, y: 16)]]), with: .color(type.color), style: bar)
                context.stroke(line([[CGPoint(x: 44, y: 18), CGPoint(x: 52, y: 44)], [CGPoint(x: 76, y: 18), CGPoint(x: 68, y: 44)]]),
                               with: .color(CenitColor.label), style: limb)
                head(60, 44)
                context.stroke(line([[CGPoint(x: 60, y: 54), CGPoint(x: 60, y: 84)], [CGPoint(x: 60, y: 84), CGPoint(x: 52, y: 108)],
                                     [CGPoint(x: 60, y: 84), CGPoint(x: 68, y: 108)]]),
                               with: .color(CenitColor.label), style: limb)
            case .row:
                head(34, 40)
                context.stroke(line([[CGPoint(x: 40, y: 50), CGPoint(x: 80, y: 62), CGPoint(x: 96, y: 98)],
                                     [CGPoint(x: 80, y: 62), CGPoint(x: 74, y: 100)]]),
                               with: .color(CenitColor.label), style: limb)
                context.stroke(line([[CGPoint(x: 52, y: 56), CGPoint(x: 56, y: 84)]]), with: .color(CenitColor.tertiaryLabel), style: thin)
                context.stroke(line([[CGPoint(x: 44, y: 88), CGPoint(x: 68, y: 88)]]), with: .color(type.color), style: bar)
            }
        }
        .accessibilityHidden(true)
    }
}

#Preview("Imagen de ejercicio · claro") {
    HStack(spacing: CenitSpacing.l) {
        ExerciseImage(size: .row)
        ExerciseImage(size: .list, isRecord: true)
        ExerciseImage(size: .current)
    }
    .padding()
    .cenitScreenBackground()
}

#Preview("Imagen de ejercicio · oscuro") {
    HStack(spacing: CenitSpacing.l) {
        ExerciseImage(size: .row)
        ExerciseImage(size: .list, isRecord: true)
        ExerciseImage(size: .current)
    }
    .padding()
    .cenitScreenBackground()
    .preferredColorScheme(.dark)
}

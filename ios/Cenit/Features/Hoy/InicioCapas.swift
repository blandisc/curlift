import SwiftUI
import CenitDesign

// Las capas se abren. Asomada, una tarjeta son cuatro telas apretadas: la portada de siempre, atrás, y tres telas de su
// mismo color delante. Al traerla al frente las tres se separan, giran y bajan, y dejan ver la portada completa, con su
// figura.
//
// Todo sale de cuánto va abierta la tarjeta: con el mismo número se ve siempre lo mismo, así que se puede detener, regresar
// o soltar a medio camino. La sombra entre telas ya viene en la foto; aquí solo se mueven.

/// Una de las tres telas de delante: qué foto es, de dónde se agarra, y dónde va cerrada y abierta.
struct HoyCloth: Equatable, Sendable {
    enum Sheet: String, CaseIterable, Sendable { case back = "atras", front = "frente" }

    struct Pose: Equatable, Sendable {
        var x: CGFloat
        /// En grados.
        var turn: CGFloat
        var size: CGFloat
    }

    let sheet: Sheet
    /// El punto de la foto que se queda en su lugar mientras la tela gira y crece: su cresta.
    let hold: UnitPoint
    let closed: Pose
    let open: Pose
    /// Hasta dónde baja esa cresta antes de irse, en una tarjeta de alto normal.
    let drop: CGFloat
    var flipped = false
}

extension HoyCloth {
    /// Las tres telas de cada tema, de atrás hacia delante. Las medidas son para una tarjeta de `card`.
    static let themes: [String: [HoyCloth]] = [
        "empuje": [
            .init(sheet: .back, hold: at(0.10, 0.52), closed: .init(x: -40, turn: 2, size: 1.1), open: .init(x: -150, turn: -3, size: 1.15), drop: 262),
            .init(sheet: .back, hold: at(0.10, 0.52), closed: .init(x: -40, turn: 1, size: 1.2), open: .init(x: -150, turn: 8, size: 1.4), drop: 330),
            .init(sheet: .front, hold: at(0.50, 0.50), closed: .init(x: 0, turn: -8, size: 1.3), open: .init(x: -40, turn: 8, size: 1.6), drop: 370),
        ],
        "tiron": [
            .init(sheet: .back, hold: at(0.50, 0.45), closed: .init(x: 0, turn: 0, size: 1.1), open: .init(x: -96, turn: 24, size: 1.15), drop: 176),
            .init(sheet: .back, hold: at(0.50, 0.45), closed: .init(x: 0, turn: 0, size: 1.2), open: .init(x: 96, turn: -24, size: 1.15), drop: 190),
            .init(sheet: .front, hold: at(0.50, 0.42), closed: .init(x: 0, turn: 0, size: 1.3), open: .init(x: 0, turn: 0, size: 1.6), drop: 330),
        ],
        "pierna": [
            .init(sheet: .front, hold: at(0.66, 0.36), closed: .init(x: 0, turn: 0, size: 1.1), open: .init(x: 76, turn: -5, size: 1.15), drop: 196),
            .init(sheet: .back, hold: at(0.33, 0.45), closed: .init(x: 0, turn: 0, size: 1.2), open: .init(x: -84, turn: 6, size: 1.25), drop: 292),
            .init(sheet: .front, hold: at(0.66, 0.36), closed: .init(x: 0, turn: 0, size: 1.4), open: .init(x: -30, turn: 6, size: 1.6), drop: 350),
        ],
        "full": [
            .init(sheet: .front, hold: at(0.45, 0.34), closed: .init(x: 0, turn: 0, size: 1.15), open: .init(x: -20, turn: 14, size: 1.15), drop: 140),
            .init(sheet: .back, hold: at(0.50, 0.23), closed: .init(x: 0, turn: 0, size: 1.2), open: .init(x: 10, turn: -12, size: 1.35), drop: 262),
            .init(sheet: .front, hold: at(0.45, 0.34), closed: .init(x: 0, turn: 0, size: 1.4), open: .init(x: 0, turn: 8, size: 1.6), drop: 340),
        ],
        "rapido": [
            .init(sheet: .front, hold: at(0.50, 0.45), closed: .init(x: 0, turn: -6, size: 1.15), open: .init(x: -20, turn: -12, size: 1.2), drop: 190),
            .init(sheet: .back, hold: at(0.35, 0.48), closed: .init(x: 0, turn: 0, size: 1.2), open: .init(x: -70, turn: -4, size: 1.3), drop: 280),
            .init(sheet: .front, hold: at(0.50, 0.45), closed: .init(x: 0, turn: 0, size: 1.4), open: .init(x: 0, turn: 6, size: 1.6), drop: 340),
        ],
        "pecho": [
            .init(sheet: .front, hold: at(0.70, 0.37), closed: .init(x: 0, turn: 0, size: 1.15), open: .init(x: 60, turn: -10, size: 1.2), drop: 176),
            .init(sheet: .back, hold: at(0.30, 0.14), closed: .init(x: 0, turn: 0, size: 1.15), open: .init(x: -60, turn: 8, size: 1.3), drop: 262),
            .init(sheet: .front, hold: at(0.70, 0.37), closed: .init(x: 0, turn: 0, size: 1.4), open: .init(x: 20, turn: -4, size: 1.6), drop: 340),
        ],
        "espalda": [
            .init(sheet: .front, hold: at(0.50, 0.43), closed: .init(x: 0, turn: 4, size: 1.15), open: .init(x: -20, turn: -10, size: 1.2), drop: 176),
            .init(sheet: .back, hold: at(0.50, 0.36), closed: .init(x: 0, turn: 0, size: 1.2), open: .init(x: 0, turn: 8, size: 1.3), drop: 262),
            .init(sheet: .front, hold: at(0.50, 0.43), closed: .init(x: 0, turn: 0, size: 1.4), open: .init(x: 0, turn: 6, size: 1.6), drop: 340, flipped: true),
        ],
        "hombros": [
            .init(sheet: .front, hold: at(0.50, 0.56), closed: .init(x: 0, turn: 0, size: 1.15), open: .init(x: -14, turn: -8, size: 1.2), drop: 190),
            .init(sheet: .back, hold: at(0.50, 0.13), closed: .init(x: 0, turn: 0, size: 1.15), open: .init(x: 20, turn: 8, size: 1.3), drop: 250),
            .init(sheet: .front, hold: at(0.50, 0.56), closed: .init(x: 0, turn: 0, size: 1.4), open: .init(x: 0, turn: 6, size: 1.6), drop: 350),
        ],
        "brazos": [
            .init(sheet: .front, hold: at(0.70, 0.38), closed: .init(x: 0, turn: 0, size: 1.15), open: .init(x: 60, turn: -8, size: 1.2), drop: 176),
            .init(sheet: .back, hold: at(0.35, 0.11), closed: .init(x: 0, turn: 0, size: 1.15), open: .init(x: -40, turn: 10, size: 1.3), drop: 250),
            .init(sheet: .front, hold: at(0.70, 0.38), closed: .init(x: 0, turn: 0, size: 1.4), open: .init(x: 20, turn: 6, size: 1.6), drop: 340),
        ],
        "gluteo": [
            .init(sheet: .front, hold: at(0.60, 0.55), closed: .init(x: 0, turn: 0, size: 1.15), open: .init(x: 20, turn: 10, size: 1.2), drop: 190),
            .init(sheet: .back, hold: at(0.50, 0.13), closed: .init(x: 0, turn: 0, size: 1.15), open: .init(x: -20, turn: -10, size: 1.3), drop: 250),
            .init(sheet: .front, hold: at(0.60, 0.55), closed: .init(x: 0, turn: 0, size: 1.4), open: .init(x: 0, turn: -6, size: 1.6), drop: 350, flipped: true),
        ],
        "core": [
            .init(sheet: .front, hold: at(0.40, 0.42), closed: .init(x: 0, turn: 0, size: 1.15), open: .init(x: -30, turn: 12, size: 1.2), drop: 176),
            .init(sheet: .back, hold: at(0.60, 0.47), closed: .init(x: 0, turn: 0, size: 1.2), open: .init(x: 40, turn: -12, size: 1.3), drop: 270),
            .init(sheet: .front, hold: at(0.40, 0.42), closed: .init(x: 0, turn: 0, size: 1.4), open: .init(x: 0, turn: 8, size: 1.6), drop: 340),
        ],
        "cardio": [
            .init(sheet: .front, hold: at(0.50, 0.41), closed: .init(x: 0, turn: 0, size: 1.15), open: .init(x: -20, turn: 6, size: 1.15), drop: 170),
            .init(sheet: .back, hold: at(0.50, 0.35), closed: .init(x: 0, turn: 0, size: 1.2), open: .init(x: 30, turn: -8, size: 1.3), drop: 262, flipped: true),
            .init(sheet: .front, hold: at(0.50, 0.41), closed: .init(x: 0, turn: 0, size: 1.4), open: .init(x: 0, turn: 4, size: 1.6), drop: 340, flipped: true),
        ],
        "descanso": [
            .init(sheet: .front, hold: at(0.50, 0.48), closed: .init(x: 0, turn: 0, size: 1.15), open: .init(x: -10, turn: 0, size: 1.15), drop: 148),
            .init(sheet: .back, hold: at(0.50, 0.28), closed: .init(x: 0, turn: 0, size: 1.2), open: .init(x: 14, turn: 0, size: 1.35), drop: 252, flipped: true),
            .init(sheet: .front, hold: at(0.50, 0.48), closed: .init(x: 0, turn: 0, size: 1.4), open: .init(x: 0, turn: 0, size: 1.6), drop: 330),
        ],
    ]

    /// A qué altura de cada portada, de 0 (arriba) a 1, va su tela en el centro: ahí se apilan las otras tres. La cuida
    /// `InicioCapasTests` midiendo la foto.
    static let middles: [String: CGFloat] = [
        "descanso-1": 0.27, "descanso-2": 0.16, "descanso-3": 0.22,
        "hero-brazos-1": 0.30, "hero-brazos-2": 0.14, "hero-cardio-1": 0.16, "hero-cardio-2": 0.21, "hero-core-1": 0.16, "hero-core-2": 0.30,
        "hero-empuje-1": 0.13, "hero-empuje-2": 0.16, "hero-espalda-1": 0.29, "hero-espalda-2": 0.28, "hero-full-1": 0.25, "hero-full-2": 0.24,
        "hero-gluteo-1": 0.12, "hero-gluteo-2": 0.08, "hero-hombros-1": 0.13, "hero-hombros-2": 0.39, "hero-pecho-1": 0.16, "hero-pecho-2": 0,
        "hero-pierna-1": 0.40, "hero-pierna-2": 0.21, "hero-rapido-1": 0.25, "hero-rapido-2": 0.22, "hero-tiron-1": 0.26, "hero-tiron-2": 0.36,
    ]

    private static func at(_ x: CGFloat, _ y: CGFloat) -> UnitPoint { UnitPoint(x: x, y: y) }

    /// `hero-tiron-1` → `tiron`; `descanso-2` → `descanso`.
    static func theme(of cover: String) -> String? {
        let parts = cover.split(separator: "-").map(String.init)
        let theme = parts.first == "hero" ? parts.dropFirst().first : parts.first
        return theme.flatMap { themes[$0] == nil ? nil : $0 }
    }

    static func image(_ theme: String, _ sheet: Sheet) -> String { "tela-\(theme)-\(sheet.rawValue)" }
}

// MARK: - El movimiento

/// Dónde va cada tela según cuánto va abierta la tarjeta. Son puras cuentas: la vista solo las dibuja.
enum HoyClothMotion {
    /// La tarjeta para la que se midieron las telas, y lo que mide la foto de una tela ahí.
    static let card = CGSize(width: 302, height: 348)
    static let photo = CGSize(width: 464, height: 348)
    /// Qué tan abajo de la portada va cada tela cerrada, y qué tan abajo queda al menos cuando se separan.
    static let stack: [CGFloat] = [20, 42, 68]
    static let spread: [CGFloat] = [64, 140, 190]
    /// Cuánta luz le toca a cada una, cerrada y abierta: hacia delante se apagan, para que mande la portada.
    static let closedLight: [CGFloat] = [0.86, 0.66, 0.46]
    static let openLight: [CGFloat] = [0.84, 0.56, 0.38]
    /// La portada asomada va un poco apagada y toma luz conforme se abre.
    static let coverLight: CGFloat = 0.86
    /// La más alta que puede quedar la primera tela.
    static let ceiling: CGFloat = 46
    /// Cuánto se adelanta cada tela a la de atrás al deslizar: la profundidad.
    static let depth: CGFloat = 16

    static func eased(_ value: CGFloat) -> CGFloat {
        let share = HoyCardPose.unit(value)
        return share * share * (3 - 2 * share)
    }

    struct Placed: Equatable, Sendable {
        var transform: CGAffineTransform
        var light: CGFloat
    }

    /// - Parameters:
    ///   - index: 0 la de atrás, 2 la de delante.
    ///   - open: cuánto va abierta la tarjeta.
    ///   - side: 1 si la tarjeta espera a la derecha, −1 si ya pasó a la izquierda.
    ///   - middle: a qué altura de la tarjeta va la portada en el centro.
    static func place(_ cloth: HoyCloth, index: Int, open: CGFloat, side: CGFloat, middle: CGFloat, in size: CGSize) -> Placed {
        let mix = HoyCardPose.mix, wide = size.width / card.width, tall = size.height / card.height, behind = CGFloat(2 - index)
        // Las de delante se sueltan primero y se van primero; las de atrás terminan al final.
        let apart = eased(open * 1.3 - behind * 0.1), leaves = 0.42 + 0.07 * behind
        let gone = eased((open - leaves) / (1 - leaves))
        let top = max(ceiling, middle)
        let spot = max(cloth.drop * tall, top + spread[index] * tall)
        let out = size.height + size.width * 0.6
        let x = size.width / 2 + (mix(cloth.closed.x, cloth.open.x, apart) + side * (1 - open) * CGFloat(index) * depth) * wide
        let y = mix(top + stack[index], spot, apart) + (out - spot) * gone
        let scale = mix(cloth.closed.size, cloth.open.size, apart)
        let transform = CGAffineTransform(translationX: x, y: y)
            .rotated(by: mix(cloth.closed.turn, cloth.open.turn, apart) * .pi / 180)
            .scaledBy(x: cloth.flipped ? -scale : scale, y: scale)
            .translatedBy(x: -cloth.hold.x * photo.width * wide, y: -cloth.hold.y * photo.height * wide)
        return Placed(transform: transform, light: mix(closedLight[index], openLight[index], apart))
    }

    /// A qué altura de una tarjeta de ese tamaño queda el centro de la portada.
    static func middle(of cover: String, in size: CGSize) -> CGFloat {
        let height = max(size.height, size.width * HoyPhoto.proportion)
        return height * (HoyCloth.middles[cover] ?? 0) - HoyPhoto.lift(cover, in: size)
    }

    static func coverLight(_ open: CGFloat) -> CGFloat { HoyCardPose.mix(coverLight, 1, eased(open)) }

    /// Cuánto ha regresado el velo: a medio camino no hay texto que leer, así que la tela llena la tarjeta.
    static func veil(_ open: CGFloat) -> CGFloat { eased((open - 0.76) / 0.24) }
}

// MARK: - Las fotos

/// Las fotos de las telas, ya descomprimidas: si se abrieran al dibujarlas, la primera deslizada se trabaría.
@MainActor
enum HoyClothPhotos {
    struct Pair: Equatable { let back: UIImage, front: UIImage }

    private static let kept: NSCache<NSString, Kept> = {
        let cache = NSCache<NSString, Kept>()
        cache.countLimit = 5
        return cache
    }()
    private final class Kept { let pair: Pair; init(_ pair: Pair) { self.pair = pair } }

    static func ready(_ theme: String) -> Pair? { kept.object(forKey: theme as NSString)?.pair }

    static func prepare(_ theme: String) async -> Pair? {
        if let pair = ready(theme) { return pair }
        async let back = UIImage(named: HoyCloth.image(theme, .back))?.byPreparingForDisplay()
        async let front = UIImage(named: HoyCloth.image(theme, .front))?.byPreparingForDisplay()
        guard let back = await back, let front = await front else { return nil }
        let pair = Pair(back: back, front: front)
        kept.setObject(Kept(pair), forKey: theme as NSString)
        return pair
    }
}

// MARK: - La vista

/// Las tres telas de delante. No recibe toques ni se lee: es adorno de la portada.
struct HoyCloths: View {
    let cover: String
    let theme: String
    let open: CGFloat
    let side: CGFloat
    @State private var photos: HoyClothPhotos.Pair?

    init(cover: String, theme: String, open: CGFloat, side: CGFloat) {
        self.cover = cover
        self.theme = theme
        self.open = open
        self.side = side
        _photos = State(initialValue: HoyClothPhotos.ready(theme))
    }

    var body: some View {
        GeometryReader { proxy in
            if let photos {
                let size = proxy.size, middle = HoyClothMotion.middle(of: cover, in: size), wide = size.width / HoyClothMotion.card.width
                ForEach(Array((HoyCloth.themes[theme] ?? []).enumerated()), id: \.offset) { index, cloth in
                    let place = HoyClothMotion.place(cloth, index: index, open: open, side: side, middle: middle, in: size)
                    Image(uiImage: cloth.sheet == .back ? photos.back : photos.front)
                        .resizable()
                        .frame(width: HoyClothMotion.photo.width * wide, height: HoyClothMotion.photo.height * wide)
                        .colorMultiply(Color(white: place.light)) // diseño: libre — la luz que le toca a cada tela
                        .transformEffect(place.transform)
                }
                .transition(.opacity)
            }
        }
        .task(id: theme) {
            let pair = await HoyClothPhotos.prepare(theme)
            guard photos != pair, !Task.isCancelled else { return }
            withAnimation(CenitMotion.reduced) { photos = pair }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

// MARK: - La luz del fondo

/// La luz tenue de la rutina que ves. Al pasar de tarjeta, la de una se cruza con la de la otra; en descanso se apaga.
struct HoyDeckLight: View {
    /// El color de cada tarjeta, en su orden. Nil: descanso.
    let colors: [Color?]
    let settled: Int
    let motion: HoyDeckMotion
    private var at: Int { motion.front(settled) }
    /// Cuánta luz y hasta dónde llega.
    let strength: Double
    let radius: CGFloat

    var body: some View {
        ZStack {
            ForEach(Array(colors.enumerated()), id: \.offset) { index, color in
                let near = Self.share(index, at: at, drag: motion.drag)
                if let color, abs(index - at) <= 2 {
                    RadialGradient(colors: [color.opacity(strength), .clear], center: .top, startRadius: 0, endRadius: radius).opacity(near)
                }
            }
        }
        .frame(height: radius * 2)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    static func share(_ index: Int, at: Int, drag: CGFloat) -> CGFloat { HoyCardPose.unit(1 - abs(CGFloat(index - at) - drag)) }
}

extension HoyDeckWeek {
    /// El color de una tarjeta: el de su rutina, y en la de hoy el del entrenamiento abierto, aunque no sea lo que tocaba. En
    /// descanso y en un entrenamiento libre, ninguno.
    func color(_ slot: HoySlot, session: SessionModel? = nil) -> Color? {
        if isToday(slot), let session, !session.isFinished, !session.isDiscarded { return session.isFree ? nil : session.type.color }
        return slot.day.kind == .rest ? nil : (slot.day.type ?? now.routine(slot.day.routineKey)?.trainingType)?.color
    }
}

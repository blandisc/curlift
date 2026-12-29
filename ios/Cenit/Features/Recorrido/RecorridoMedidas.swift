import SwiftUI
import CenitCore
import CenitDesign

/// Las medidas del recorrido, sacadas de la pantalla que haya: una sola tarjeta cambia de lugar y de alto entre un paso y otro,
/// y todas acaban a la misma distancia del botón. Con letra grande, lo que lleva texto crece y lo de adentro se desliza.
struct RecorridoFrame: Equatable {
    /// Toda la pantalla, con sus áreas del sistema.
    let size: CGSize
    let safe: EdgeInsets
    let margins: EdgeInsets
    /// Cuánto creció la letra: 1 con la de siempre.
    let type: CGFloat

    init(size: CGSize, safe: EdgeInsets, margins: EdgeInsets, type: CGFloat = 1) {
        self.size = size
        self.safe = safe
        self.margins = margins
        self.type = max(1, type)
    }

    /// Pantalla baja: el iPhone chico y el Duo cerrado.
    var isShort: Bool { size.height < 760 }
    /// Todavía más baja.
    var isVeryShort: Bool { size.height < 660 }
    /// La letra pide deslizar en vez de encajar.
    var isLargeType: Bool { type > 1.3 }

    /// La esquina de algo dentro de una tarjeta: concéntrica con la de 24, menos los 12 que las separan.
    static let inner: CGFloat = 12
    /// Lo más ancho que llega a medir la frase de la portada.
    static let widest: CGFloat = 560

    /// Aire entre renglones, y entre la tarjeta y lo que va debajo.
    static let gap = CenitSpacing.item, under = CenitSpacing.group, apart = CenitSpacing.stack
    /// Los altos de los botones de abajo.
    static let action = CenitButtonHeight.primary, text = CenitButtonHeight.compact, tall = CenitButtonHeight.session

    // MARK: Orillas

    var x: CGFloat { safe.leading + margins.leading }
    var width: CGFloat { size.width - x - safe.trailing - margins.trailing }
    /// La franja del sistema a un lado (Duo cerrado): ahí caben los controles.
    var rail: CGFloat { max(safe.leading, safe.trailing) }
    var hasRail: Bool { rail >= CenitButtonHeight.session && isShort }

    /// En el Duo cerrado «Saltar intro» va abajo en esa franja, a 16 del botón de al lado. Abierto sobra ancho: va arriba, en el
    /// renglón de regresar, como en los demás.
    var skipsInRail: Bool { hasRail && size.width < size.height }
    static let skipGap = CenitSpacing.screenMargin
    var skipX: CGFloat { safe.leading > safe.trailing ? x - Self.skipGap - Self.tall : x + width + Self.skipGap }

    /// Donde empieza lo primero, debajo de la hora.
    var top: CGFloat { max(safe.top, isShort ? 12 : 50) }
    /// Lo que queda libre abajo del botón.
    var bottom: CGFloat { max(safe.bottom, 16) }
    /// La orilla de arriba del botón de abajo.
    var button: CGFloat { size.height - bottom - Self.action }

    /// La esquina del nombre de la app.
    var brand: CGPoint { CGPoint(x: x, y: top + 8) }

    // MARK: Título y tarjeta

    var title: CGFloat { top + 50 }
    private var titleHeight: CGFloat { (isShort ? 38 : 50) * type }
    var card: CGFloat { title + titleHeight }
    /// El alto de las tarjetas que llegan hasta el botón.
    var tall: CGFloat { button - 16 - card }

    struct Slot: Equatable { var y: CGFloat, height: CGFloat }

    /// Dónde va la tarjeta en cada paso.
    func slot(_ step: RecorridoModel.Step, sheet: Bool = false, ready: Bool = false, extraRow: Bool = false) -> Slot {
        if sheet { return .init(y: top, height: size.height - top - (isShort ? 10 : 20)) }
        switch step {
        case .cover, .needs: return .init(y: card, height: door)
        case .program: return .init(y: card, height: (isShort ? 236 : 292) * programGrowth)
        case .set, .rest, .raise, .record, .ai: return .init(y: card, height: tall)
        case .ownWay: return .init(y: card, height: size.height - max(isShort ? 12 : 34, safe.bottom) - card)
        case .day: return .init(y: week, height: dayHeight(extraRow: extraRow) - (ready ? 40 : 0))
        case .empty: return .init(y: week, height: dayHeight(extraRow: false) + (isLargeType ? 0 : isShort ? 24 : 44))
        case .first: return .init(y: card, height: isLargeType ? tall : isShort ? min(330, tall) : 404)
        }
    }

    /// Con letra grande la tarjeta del programa crece hasta donde deja ver qué sigue abajo.
    private var programGrowth: CGFloat { min(type, 1.35) }

    // MARK: ¿Qué necesitas?

    var doorsTop: CGFloat { title + (isShort ? 40 : 56) * type }
    /// Aire entre las puertas y «Empezar a tu modo».
    var ownWayGap: CGFloat { isShort ? 14 : 20 }
    var ownWayHeight: CGFloat { (isShort ? 60 : 64) * type }
    static let doors = CGFloat(RecorridoDoor.allCases.count)
    /// Las cinco puertas miden lo mismo y llenan lo que haya.
    var door: CGFloat {
        let free = size.height - bottom - doorsTop - ownWayGap - ownWayHeight - 4 - Self.text - (Self.doors - 1) * Self.gap
        return max(min((free / Self.doors).rounded(), 92), 52 * type)
    }

    /// El renglón de una puerta; sin puerta, el de «Empezar a tu modo». De ahí crece la tarjeta.
    func row(_ opened: RecorridoDoor?) -> Slot {
        guard let opened, let index = RecorridoDoor.allCases.firstIndex(of: opened) else {
            return .init(y: doorsTop + Self.doors * (door + Self.gap) - Self.gap + ownWayGap, height: ownWayHeight)
        }
        return .init(y: doorsTop + CGFloat(index) * (door + Self.gap), height: door)
    }

    // MARK: Tu primer día

    /// Donde empieza la tarjeta del día, debajo de tu semana.
    var week: CGFloat { top + (isShort ? 110 : 126) }
    /// El centro de los días.
    var days: CGFloat { top + (isShort ? 72 : 84) }
    private func dayHeight(extraRow: Bool) -> CGFloat {
        let below: CGFloat = hasRail ? 14 : isShort ? 72 : 172
        let height = min(max(size.height - week - 12 - 76 - below, isShort ? 236 : 300), 420)
        return isLargeType ? size.height - week - bottom - Self.tall : max(236, height - (extraRow ? 44 : 0))
    }
    /// «Cómo vas» solo sale si cabe completo arriba de las pestañas.
    func fitsProgress(at y: CGFloat) -> Bool {
        !isLargeType && y + 46 <= size.height - max(safe.bottom, hasRail ? 8 : 34) - (hasRail ? 0 : 62)
    }
    /// El centro de un día (1 = lunes).
    func day(_ weekday: Int) -> CGFloat { x + 22 + CGFloat(weekday - 1) * (width - 44) / 6 }
}

/// El nombre de un programa y su figura, lado a lado: entre los dos siempre quedan 12 de aire. Si el nombre no cabe así, baja a otro
/// renglón; si ni una palabra cabe, la figura se recorre.
@MainActor
struct RecorridoTitleRoom: Equatable {
    /// Lo ancho del texto.
    let text: CGFloat
    /// Donde empieza el lugar de la figura.
    let figure: CGFloat
    /// Donde empieza la figura, contando todo su movimiento.
    let edge: CGFloat
    /// La figura cabe. Con letra grande y una palabra larga no: el nombre se queda con todo el ancho antes que partirse.
    let hasFigure: Bool

    static let air: CGFloat = 12
    /// La figura se carga a la derecha de su lugar.
    static let side: CGFloat = 0.75
    private static let half: CGFloat = 0.5, titled: CGFloat = 0.64, step: CGFloat = 2, farthest: CGFloat = 0.75
    /// `CenitTextStyle` cierra sus títulos esto por cada punto.
    private static let tracking: CGFloat = -0.02

    /// En la tarjeta: el nombre arriba, y abajo los estudios y el botón.
    static func card(_ program: Program, frame: RecorridoFrame, height: CGFloat) -> RecorridoTitleRoom {
        let rows = 2 * (RecorridoFrame.action + CenitSpacing.item) // diseño: libre — lo que ocupan los estudios y el botón
        return .init(name: program.recorridoName, size: frame.isShort ? 22 : 28, type: frame.type, cover: RecorridoShowcase.of(program.id)?.cover,
                     box: CGSize(width: frame.width - 2 * CenitSpacing.group - CenitSpacing.inline, height: height - 2 * CenitSpacing.group - rows - CenitSpacing.item), // diseño: libre — el lugar de la figura
                     start: frame.width * half, leading: CenitSpacing.inline, widest: frame.width * titled - CenitSpacing.inline) // diseño: libre — el texto empieza un poco adentro
    }

    /// En la ficha: el nombre abajo, junto a los pies de la figura.
    static func sheet(_ program: Program, frame: RecorridoFrame, header: CGFloat) -> RecorridoTitleRoom {
        .init(name: program.recorridoName, size: frame.isShort ? 28 : 34, type: frame.type, cover: RecorridoShowcase.of(program.id)?.cover,
              box: CGSize(width: frame.width - 2 * CenitSpacing.cardPadding - CenitSpacing.block, height: header - CenitSpacing.block), // diseño: libre — el lugar de la figura
              start: frame.width * half, leading: 0, widest: frame.width * half)
    }

    private init(name: String, size: CGFloat, type: CGFloat, cover: String?, box: CGSize, start: CGFloat, leading: CGFloat, widest: CGFloat) {
        guard let piece = cover.flatMap({ ManiquiLibrary.pieces[$0] }) else {
            (text, figure, self.edge, hasFigure) = (widest, start, box.width, false)
            return
        }
        func edge(_ start: CGFloat) -> CGFloat {
            let place = Maniqui.place(piece, in: CGSize(width: max(1, box.width - start), height: max(1, box.height)), crop: .whole, side: Self.side, floor: 0)
            return start + place.minX + piece.reach.minX * place.width / piece.frame.width
        }
        let word = name.split(separator: " ").map { Self.width(of: String($0), size: size * type) }.max() ?? 0
        var start = start
        while edge(start) < leading + word + Self.air, start < box.width * Self.farthest { start += Self.step }
        figure = start
        hasFigure = edge(start) >= leading + word + Self.air
        guard hasFigure else {
            (text, self.edge) = (box.width - leading, box.width + Self.air)
            return
        }
        self.edge = edge(start)
        // Una palabra larga («Mancuernas») se queda entera aunque pase del ancho normal.
        text = min(max(widest, word), self.edge - leading - Self.air)
    }

    static func width(of text: String, size: CGFloat) -> CGFloat {
        (text as NSString).size(withAttributes: [.font: UIFont.systemFont(ofSize: size, weight: .bold), .kern: size * tracking]).width.rounded(.up)
    }
}

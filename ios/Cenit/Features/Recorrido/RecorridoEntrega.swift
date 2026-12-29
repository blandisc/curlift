import CoreGraphics

/// Lo que el recorrido le deja al Inicio al salir por «Hoy no, déjalo listo»: que viene de ahí y dónde quedó la tarjeta, para que lo
/// que ya se ve no se borre. Vive en memoria y se lee una vez (`AppModel.takeWalkthroughHandoff`).
struct RecorridoHandoff: Equatable {
    /// La pantalla en que se midió. Si ya es otra (se abrió o se cerró el Duo), el lugar no sirve.
    let screen: CGSize
    /// La tarjeta de tu primer día, desde la esquina de la pantalla.
    let card: CGRect
    /// El ejercicio de su figura.
    let figure: String?

    init(frame: RecorridoFrame, extraRow: Bool, figure: String?) {
        let slot = frame.slot(.day, ready: true, extraRow: extraRow)
        screen = frame.size
        card = CGRect(x: frame.x, y: slot.y, width: frame.width, height: slot.height)
        self.figure = figure
    }

    /// La misma pantalla, sin contar decimales.
    func fits(_ size: CGSize) -> Bool { abs(size.width - screen.width) < 1 && abs(size.height - screen.height) < 1 }
}

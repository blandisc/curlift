import SwiftUI
import UIKit

/// Regla de toda pantalla empujada (pedido del fundador): deslizar desde la orilla izquierda regresa. Las pantallas de Cénit
/// esconden la barra del sistema (`ownHeader`) para poner su propio encabezado, y eso apaga el gesto de regresar del
/// sistema. Aquí se vuelve a encender para todas a la vez: el gesto funciona siempre que haya a dónde regresar.
///
/// Con el Duo cerrado las hojas empiezan unos puntos adentro de la pantalla, y el gesto de la orilla pide las dos cosas:
/// tocar la orilla de la pantalla y tocar la hoja. Nunca empezaba. Ahí se usa el gesto de iOS que regresa desde el
/// contenido, solo si el dedo empieza en la orilla de la hoja: las gráficas y listas de adentro siguen igual.
extension UINavigationController: @retroactive UIGestureRecognizerDelegate {
    /// Hasta dónde llega la orilla de una hoja metida.
    private static let edgeReach: CGFloat = 32

    override open func viewDidLoad() {
        super.viewDidLoad()
        interactivePopGestureRecognizer?.delegate = self
        interactiveContentPopGestureRecognizer?.delegate = self
    }

    /// El del contenido, solo en una hoja metida y si el dedo empieza en su orilla.
    public func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldReceive touch: UITouch) -> Bool {
        guard gestureRecognizer == interactiveContentPopGestureRecognizer else { return true }
        return view.convert(CGPoint.zero, to: nil).x > 0 && touch.location(in: view).x <= Self.edgeReach
    }

    public func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
        if gestureRecognizer == interactivePopGestureRecognizer { return viewControllers.count > 1 }
        guard gestureRecognizer == interactiveContentPopGestureRecognizer else { return true }
        // Al preguntar, el recorrido todavía es cero: que va de lado y no de arriba abajo se sabe por la velocidad.
        let speed = (gestureRecognizer as? UIPanGestureRecognizer)?.velocity(in: view) ?? .zero
        return viewControllers.count > 1 && speed.x >= abs(speed.y)
    }
}

extension View {
    /// La pantalla trae su propio encabezado, con su flecha: se esconde la barra del sistema y también su «atrás». Con el
    /// Duo cerrado iOS lo pasa al costado aunque la barra no se vea, y quedaban dos flechas.
    func ownHeader() -> some View {
        toolbar(.hidden, for: .navigationBar)
            .navigationBarBackButtonHidden()
    }
}

/// Una pantalla que se quita ella misma. La que la abrió está tapada, y si es ella quien la quita, a veces no recibe el
/// cambio y la flecha de regresar no hace nada (la Biblioteca tras abrir y cerrar el Duo).
struct ClosesItself<Content: View>: View {
    @ViewBuilder let content: (_ close: @escaping () -> Void) -> Content
    @Environment(\.dismiss) private var dismiss
    var body: some View { content { dismiss() } }
}

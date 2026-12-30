import SwiftUI
import UIKit
import CenitDesign

/// Quitar deslizando (auditoría): la fila se desliza a la izquierda y deja ver "Quitar" en rojo; si se suelta pasada la
/// mitad (o con impulso), se quita sola. Funciona dentro de un `ScrollView` (no es una `List`): el gesto solo empieza cuando
/// el dedo va más de lado que hacia arriba o abajo, así el desplazamiento y el toque siguen igual.
extension View {
    func cenitSwipeToRemove(onRemove: @escaping () -> Void) -> some View {
        modifier(SwipeToRemove(onRemove: onRemove))
    }
}

private struct SwipeToRemove: ViewModifier {
    let onRemove: () -> Void

    /// Lo que queda abierto: el botón "Quitar" del ancho de un toque cómodo.
    static let revealWidth: CGFloat = 88
    /// Pasada esta fracción del ancho, al soltar se quita.
    static let removeFraction: CGFloat = 0.55
    /// Con este impulso (pt/s) basta un deslizamiento corto para abrir o cerrar.
    static let flickVelocity: CGFloat = 600

    @State private var offset: CGFloat = 0
    @State private var settled: CGFloat = 0
    @State private var width: CGFloat = 0
    @State private var pastThreshold = false

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    // La fila se acomoda (abre, cierra o se va): `settle`, sin rebote.
    private var motion: Animation { CenitMotion.animation(CenitMotion.settle, reduceMotion: reduceMotion) }

    func body(content: Content) -> some View {
        content
            .offset(x: offset)
            .overlay {
                // Abierta, tocar la fila la cierra (no la abre).
                if settled < 0 {
                    Color.clear.contentShape(Rectangle()).onTapGesture { close() }
                        .padding(.trailing, Self.revealWidth)
                }
            }
            .background(alignment: .trailing) {
                if offset < 0 {
                    Button(role: .destructive) { remove() } label: {
                        Label { Text("Quitar") } icon: { Image(systemName: "trash") }
                            .labelStyle(.iconOnly)
                            .cenitIcon(.inButton)
                            .foregroundStyle(CenitColor.onImageLabel)
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                            .background(CenitColor.destructive, in: RoundedRectangle(cornerRadius: CenitRadius.row, style: .continuous))
                    }
                    .buttonStyle(.plain)
                    .frame(width: -offset)
                    .accessibilityHidden(true)
                }
            }
            .clipped()
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
            .gesture(HorizontalPan(onChange: changed, onEnd: ended, onCancel: close))
            .sensoryFeedback(.impact(weight: .medium), trigger: pastThreshold) { _, new in new }
    }

    private func changed(_ translation: CGFloat) {
        // Solo a la izquierda; a la derecha, lo justo para cerrar.
        offset = min(0, settled + translation)
        pastThreshold = width > 0 && -offset > width * Self.removeFraction
    }

    private func ended(_ translation: CGFloat, _ velocity: CGFloat) {
        if pastThreshold || (velocity < -Self.flickVelocity * 3 && settled < 0) {
            remove()
        } else if velocity < -Self.flickVelocity || -offset > Self.revealWidth / 2, velocity < Self.flickVelocity {
            withAnimation(motion) { offset = -Self.revealWidth }
            settled = -Self.revealWidth
        } else {
            close()
        }
    }

    private func close() {
        withAnimation(motion) { offset = 0 }
        settled = 0
        pastThreshold = false
    }

    private func remove() {
        withAnimation(motion) {
            offset = -width
            onRemove()
        }
        settled = 0
        pastThreshold = false
    }
}

/// Un arrastre de lado que no le quita el desplazamiento vertical al `ScrollView` ni el toque al botón.
struct HorizontalPan: UIGestureRecognizerRepresentable {
    var onChange: (CGFloat) -> Void
    var onEnd: (CGFloat, CGFloat) -> Void
    var onCancel: (() -> Void)? = nil

    func makeCoordinator(converter: CoordinateSpaceConverter) -> Coordinator { Coordinator() }

    func makeUIGestureRecognizer(context: Context) -> UIPanGestureRecognizer {
        let pan = UIPanGestureRecognizer()
        pan.delegate = context.coordinator
        return pan
    }

    func handleUIGestureRecognizerAction(_ recognizer: UIPanGestureRecognizer, context: Context) {
        let translation = recognizer.translation(in: recognizer.view).x
        switch recognizer.state {
        case .began, .changed: onChange(translation)
        case .ended: onEnd(translation, recognizer.velocity(in: recognizer.view).x)
        case .cancelled, .failed:
            if let onCancel { onCancel() } else { onEnd(translation, 0) }
        default: break
        }
    }

    @MainActor
    final class Coordinator: NSObject, UIGestureRecognizerDelegate {
        /// Más de lado que vertical, por este factor: si no, es desplazar la pantalla.
        static let horizontalBias: CGFloat = 1.5

        func gestureRecognizerShouldBegin(_ recognizer: UIGestureRecognizer) -> Bool {
            guard let pan = recognizer as? UIPanGestureRecognizer else { return false }
            let velocity = pan.velocity(in: pan.view)
            return abs(velocity.x) > abs(velocity.y) * Self.horizontalBias
        }
    }
}

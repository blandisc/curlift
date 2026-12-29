import SwiftUI
import CenitDesign

// Cómo se cambia de contraído a extendido: las dos flechitas y el dedo.

/// Las dos flechitas: extiende o contrae, y también se jala. No se mueve de lugar en ningún modo.
struct HoyModeButton: View {
    let motion: HoyModeMotion
    let onMode: (Bool) -> Void

    static let mark = CGSize(width: 16, height: 20)

    var body: some View {
        Button { onMode(!motion.isExtended) } label: {
            HoyModeArrows(p: motion.p)
                .stroke(CenitColor.label, style: StrokeStyle(lineWidth: CenitStroke.now, lineCap: .round, lineJoin: .round))
                .frame(width: Self.mark.width, height: Self.mark.height)
                .frame(width: CenitButtonHeight.row, height: CenitButtonHeight.row)
                .frame(maxHeight: .infinity)
                .cenitRaisedCard(cornerRadius: HoyRow.radius)
                .contentShape(Rectangle())
        }
        .buttonStyle(.cenitPress)
        .fixedSize(horizontal: true, vertical: false)
        .gesture(HoyModePan(onChange: { motion.hold($0, from: $1, screen: $2) }, onEnd: { if let extended = motion.release(velocity: $0) { onMode(extended) } }))
        .sensoryFeedback(.selection, trigger: motion.isExtended)
        .accessibilityLabel(motion.isExtended ? Text("Contraer", comment: "Inicio: el botón de las dos flechitas") : Text("Extender", comment: "Inicio: el botón de las dos flechitas"))
        .accessibilityIdentifier("inicio.modo")
    }
}

/// Se separan para extender y se juntan para contraer.
struct HoyModeArrows: Shape {
    var p: CGFloat
    var animatableData: CGFloat { get { p } set { p = newValue } }

    func path(in rect: CGRect) -> Path {
        var path = Path()
        let bend = 2.3 * (1 - 2 * p)
        for (y, way) in [(rect.minY + rect.height * 0.29, -bend), (rect.minY + rect.height * 0.71, bend)] {
            path.move(to: CGPoint(x: rect.minX + 3, y: y - way))
            path.addLine(to: CGPoint(x: rect.midX, y: y + way))
            path.addLine(to: CGPoint(x: rect.maxX - 3, y: y - way))
        }
        return path
    }
}

/// Jala la zona hacia abajo o hacia arriba. Si el gesto no es suyo, la página se desplaza como siempre.
struct HoyModePan: UIGestureRecognizerRepresentable {
    var isOn = true
    /// Contraída, solo hacia abajo: hacia arriba, el dedo mueve la página.
    var onlyDown = false
    /// Cuánto lleva, desde qué altura de la pantalla y cuánto mide la pantalla.
    var onChange: (CGFloat, CGFloat, CGFloat) -> Void
    var onEnd: (CGFloat) -> Void

    func makeCoordinator(converter: CoordinateSpaceConverter) -> Coordinator { Coordinator() }

    func makeUIGestureRecognizer(context: Context) -> UIPanGestureRecognizer {
        let pan = UIPanGestureRecognizer()
        pan.delegate = context.coordinator
        pan.maximumNumberOfTouches = 1
        update(context.coordinator)
        return pan
    }

    func updateUIGestureRecognizer(_ recognizer: UIPanGestureRecognizer, context: Context) { update(context.coordinator) }

    private func update(_ coordinator: Coordinator) {
        coordinator.isOn = isOn
        coordinator.onlyDown = onlyDown
    }

    func handleUIGestureRecognizerAction(_ recognizer: UIPanGestureRecognizer, context: Context) {
        let window = recognizer.view?.window
        switch recognizer.state {
        case .began, .changed:
            let moved = recognizer.translation(in: window).y
            onChange(moved, recognizer.location(in: window).y - moved, window?.bounds.height ?? 0)
        case .ended: onEnd(recognizer.velocity(in: window).y)
        case .cancelled, .failed: onEnd(0)
        default: break
        }
    }

    @MainActor
    final class Coordinator: NSObject, UIGestureRecognizerDelegate {
        var isOn = true
        var onlyDown = false

        func gestureRecognizerShouldBegin(_ recognizer: UIGestureRecognizer) -> Bool {
            guard isOn, let pan = recognizer as? UIPanGestureRecognizer else { return false }
            return Self.begins(pan.velocity(in: pan.view), onlyDown: onlyDown)
        }

        static func begins(_ velocity: CGPoint, onlyDown: Bool) -> Bool {
            abs(velocity.y) > abs(velocity.x) && (!onlyDown || velocity.y > 0)
        }

        /// La página espera a saber si el gesto era de la franja: si no, se movían las dos.
        func gestureRecognizer(_ recognizer: UIGestureRecognizer, shouldBeRequiredToFailBy other: UIGestureRecognizer) -> Bool {
            isOn && other is UIPanGestureRecognizer && other.view is UIScrollView
        }
    }
}

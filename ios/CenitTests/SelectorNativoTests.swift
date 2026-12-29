import Testing
import UIKit
import SwiftUI
import CenitDesign

/// Elegir entre 2 a 5 opciones es el selector segmentado de iOS, no uno dibujado a mano.
@MainActor
@Suite("Selector nativo")
struct SelectorNativoTests {
    @Test func segmentedCapsuleIsTheSystemControl() {
        let host = UIHostingController(rootView: SegmentedCapsule(selection: .constant(1), options: [
            .init(0, title: Text(verbatim: "Esta serie")), .init(1, title: Text(verbatim: "Siempre")),
        ]))
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 390, height: 120))
        window.rootViewController = host
        window.makeKeyAndVisible()
        host.view.layoutIfNeeded()
        #expect(Self.contains(UISegmentedControl.self, in: host.view), "SegmentedCapsule ya no es el selector de iOS")
    }

    private static func contains<T: UIView>(_ type: T.Type, in view: UIView) -> Bool {
        view is T || view.subviews.contains { contains(type, in: $0) }
    }
}

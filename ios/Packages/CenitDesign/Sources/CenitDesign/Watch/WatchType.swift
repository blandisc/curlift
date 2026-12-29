import SwiftUI

// La letra mientras entrenas: el héroe grande (64 · 76 · 80 según el reloj), el segundo número debajo a 0.6, el título de 19
// a 22, la lectura de 16 a 18 al 70 %; nunca más de tres papeles en una pantalla y nada por debajo de 15 pt. Los tamaños
// viven en `WatchMetrics` y las letras en `Tokens/WatchFonts.swift`. Fuera del entrenamiento son los mismos papeles, con la
// nota.

extension WatchMetrics {
    /// Lo más que se encoge un texto de ese tamaño sin bajar de 15 pt (`trainingMinimumText`).
    public static func minimumScale(for size: CGFloat) -> CGFloat {
        min(1, trainingMinimumText / max(size, 1))
    }

    /// El tamaño de ese papel en ese reloj, antes de Dynamic Type.
    public static func size(_ role: WatchTextRole, for size: CGSize) -> CGFloat {
        switch role {
        case .title: title(for: size)
        case .reading: reading(for: size)
        case .note: note(for: size)
        }
    }
}

/// Los tres papeles de letra del reloj (además de las cifras, `Font.watchFigure`).
public enum WatchTextRole: Sendable {
    case title, reading, note

    func font(_ size: CGFloat) -> Font {
        switch self {
        case .title: .watchTitle(size)
        case .reading: .watchReading(size)
        case .note: .watchNote(size)
        }
    }
}

extension View {
    /// La letra de ese papel, al tamaño de este reloj y con la letra del reloj (Dynamic Type, con tope por modelo).
    public func watchFont(_ role: WatchTextRole) -> some View { modifier(WatchFont(role: role)) }
}

private struct WatchFont: ViewModifier {
    let role: WatchTextRole
    @Environment(\.watchScreenSize) private var screenSize
    @ScaledMetric(relativeTo: .headline) private var scale: CGFloat = 100

    func body(content: Content) -> some View {
        content.font(role.font(WatchMetrics.size(role, for: screenSize) * scale / 100))
    }
}

extension Text {
    /// Las cifras apretadas del reloj sin cortar la última. Apretar le quita a la última cifra su lugar, y la animación de
    /// los números (`numericText`) recorta justo en la orilla del texto: el «8» salía mocho. Se aprietan todas menos la
    /// última. Toda letra apretada del reloj pasa por aquí (lo revisa `WatchTightTests`).
    public init(watchTight value: String, _ em: CGFloat, size: CGFloat) {
        guard let last = value.last else {
            self.init(verbatim: "")
            return
        }
        self = Text(verbatim: String(value.dropLast())).tracking(em * size) + Text(verbatim: String(last))
    }
}

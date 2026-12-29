import SwiftUI
#if os(iOS)
import UIKit
#endif

// Lo propio del recorrido inicial: el campo de color de su portada, su frase que llena el ancho y sus tiempos. Lo demás sale
// de los mismos tokens que toda la app.

extension CenitColor {
    /// La portada del recorrido: un campo de color con una luz al centro. Igual en claro y en oscuro.
    public enum Cover {
        public static let field = HexColor(0xB993C2)
        public static let glow = HexColor(0xD3B3DC)
        /// El nombre de la app encima del campo.
        public static let ink = HexColor(0x1D1220)
    }

    /// El reloj dibujado (`CenitWatchDrawing`): su caja, su correa y los grises de su pantalla.
    public enum WatchDrawing {
        public static let steel = [HexColor(0x5A5A60), HexColor(0x1E1E21), HexColor(0x2C2C30), HexColor(0x4B4B50)]
        public static let strap = HexColor(0x1B1B1E)
        public static let gray = HexColor(0xA5A5AA)
        public static let off = HexColor(0x48484C)
        public static let key = HexColor(0x2C2C2E)
    }
}

extension CenitMotion {
    /// Algo que llega y se frena: sale rápido y se asienta sin rebote. Las entradas del recorrido.
    public static func arrive(_ seconds: Double, after delay: Double = 0) -> Animation {
        .timingCurve(0.23, 1, 0.32, 1, duration: seconds).delay(delay)
    }

    /// Algo que se va: aguanta un poco y se apaga, para que lo que llega lo alcance antes de que quede el hueco.
    public static func leave(_ seconds: Double) -> Animation {
        .timingCurve(0.25, 0.1, 0.25, 1, duration: seconds)
    }

    /// Una línea que se dibuja: arranca con calma y termina con calma.
    public static func draw(_ seconds: Double, after delay: Double = 0) -> Animation {
        .timingCurve(0.45, 0.1, 0.2, 1, duration: seconds).delay(delay)
    }

    /// El reloj de un ejemplo que corre solo: parejo de principio a fin.
    public static func run(_ seconds: Double) -> Animation { .linear(duration: seconds) }

    /// Un cambio de pantalla entero: lo que llega empieza cuando lo que se va ya casi no se ve. Ni se leen dos a la vez ni queda vacío.
    /// Con Reducir movimiento es igual: solo se funde, nada se mueve.
    public static func swap(waits: Double = 0.1) -> AnyTransition {
        .asymmetric(insertion: .opacity.animation(animation(arrive(0.32, after: waits), reduceMotion: false)),
                    removal: .opacity.animation(animation(leave(0.16), reduceMotion: false)))
    }
}

#if os(iOS)
/// La frase de la portada: cada renglón es una idea y el más largo llena el ancho.
public struct CenitCoverPhrase: View {
    private let lines: [String]
    private let width: CGFloat
    private let limit: CGFloat
    private let arrived: Bool
    private let reduceMotion: Bool

    /// - Parameters:
    ///   - limit: lo más grande que puede quedar la letra.
    ///   - arrived: los renglones ya subieron a su lugar.
    public init(_ lines: [String], width: CGFloat, limit: CGFloat, arrived: Bool = true, reduceMotion: Bool = false) {
        self.lines = lines
        self.width = width
        self.limit = limit
        self.arrived = arrived
        self.reduceMotion = reduceMotion
    }

    private static let tracking: CGFloat = -0.034
    /// Se escribe a 100 para saber cuánto ocupa a cualquier tamaño.
    private static let sample: CGFloat = 100

    private var size: CGFloat {
        let font = UIFont.systemFont(ofSize: Self.sample, weight: .bold)
        let widest = lines.map { ($0 as NSString).size(withAttributes: [.font: font, .kern: Self.tracking * Self.sample]).width }.max() ?? 1
        return min(limit, (width / widest * Self.sample).rounded(.down) - 1)
    }

    public var body: some View {
        let size = size
        VStack(alignment: .leading, spacing: 0) {
            ForEach(Array(lines.enumerated()), id: \.offset) { index, line in
                Text(verbatim: line)
                    .font(.system(size: size, weight: .bold))
                    .tracking(Self.tracking * size)
                    .lineLimit(1)
                    .fixedSize()
                    .offset(y: arrived || reduceMotion ? 0 : size * 1.3)
                    .opacity(arrived || !reduceMotion ? 1 : 0)
                    .animation(CenitMotion.animation(CenitMotion.arrive(0.72, after: 0.52 + Double(index) * 0.11), reduceMotion: reduceMotion), value: arrived)
                    .frame(height: size * 1.12, alignment: .center)
                    .clipped()
            }
        }
        .foregroundStyle(CenitColor.label)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: lines.joined(separator: " ")))
        .accessibilityAddTraits(.isHeader)
    }
}
#endif

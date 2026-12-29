import SwiftUI

// Los números cuentan al llegar.

/// Un número que, al aparecer, rueda desde cero hasta su valor (los dígitos giran, `numericText`) y, si cambia después,
/// rueda al nuevo. Con
/// Reducir movimiento aparece ya puesto. El formato y la letra los pone quien lo usa (`.cenitFont` sobre la vista).
public struct CenitCountUp: View {
    private let value: Double
    private let format: @Sendable (Double) -> String

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var shown: Double?

    /// Lo que tarda en contar.
    public static let duration: Double = 0.9

    public init(_ value: Double, format: @escaping @Sendable (Double) -> String) {
        self.value = value
        self.format = format
    }

    public var body: some View {
        let current = shown ?? (reduceMotion ? value : 0)
        Text(verbatim: format(current))
            .monospacedDigit()
            .contentTransition(.numericText(value: current))
            .onAppear {
                guard shown == nil else { return }
                if reduceMotion { shown = value; return }
                shown = 0
                withAnimation(.easeOut(duration: Self.duration)) { shown = value }
            }
            .onChange(of: value) { _, new in
                withAnimation(reduceMotion ? nil : .easeOut(duration: Self.duration / 2)) { shown = new }
            }
            .accessibilityLabel(Text(verbatim: format(value)))
    }
}

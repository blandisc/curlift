import SwiftUI

/// Marcas de descanso: 24 marcas = 2:00, una cada 5 s. Se encienden al pasar el tiempo.
public struct RestTicks: View {
    public enum Style: Sendable {
        /// 14 pt: el tablero y las filas.
        case compact
        /// 22 pt: la placa de la sesión.
        case regular
        /// 16 pt: la Live Activity y la isla (sobre la placa oscura).
        case activity

        var litHeight: CGFloat {
            switch self { case .compact: 14; case .regular: 22; case .activity: 16 }
        }
        var unlitHeight: CGFloat {
            switch self { case .compact: 7; case .regular: 10; case .activity: 6 }
        }
        var spacing: CGFloat { self == .regular ? 3 : 2 }
    }

    /// Siempre 24 marcas.
    public nonisolated static let count = 24

    public var elapsed: Duration
    public var total: Duration
    public var style: Style

    @Environment(\.trainingType) private var type

    public init(elapsed: Duration, total: Duration = .seconds(120), style: Style = .regular) {
        self.elapsed = elapsed
        self.total = total
        self.style = style
    }

    /// Cuántas marcas están encendidas.
    public var litCount: Int {
        guard total > .zero else { return 0 }
        let ratio = elapsed / total
        return min(max(Int((ratio * Double(Self.count)).rounded(.down)), 0), Self.count)
    }

    private var unlit: Color {
        style == .activity ? Color(darkPlate: CenitColor.DarkPlate.track) : CenitColor.tertiaryLabel
    }

    public var body: some View {
        HStack(alignment: .bottom, spacing: style.spacing) {
            ForEach(0..<Self.count, id: \.self) { i in
                let lit = i < litCount
                RoundedRectangle(cornerRadius: CenitRadius.tick, style: .continuous)
                    .fill(lit ? type.color : unlit)
                    .frame(maxWidth: .infinity)
                    .frame(height: lit ? style.litHeight : style.unlitHeight)
            }
        }
        .frame(height: style.litHeight, alignment: .bottom)
        .accessibilityElement()
        .accessibilityLabel(Text(accessibilityText))
    }

    private var accessibilityText: String {
        let pattern = Duration.TimeFormatStyle(pattern: .minuteSecond)
        return String(localized: "Han pasado \(elapsed.formatted(pattern)) de \(total.formatted(pattern))", bundle: .module)
    }
}

#Preview("Marcas de descanso · claro") {
    VStack(spacing: CenitSpacing.l) {
        RestTicks(elapsed: .seconds(72), style: .compact)
        RestTicks(elapsed: .seconds(72))
    }
    .padding()
    .cenitScreenBackground()
}

#Preview("Marcas de descanso · oscuro") {
    VStack(spacing: CenitSpacing.l) {
        RestTicks(elapsed: .seconds(72), style: .compact)
        RestTicks(elapsed: .seconds(72))
    }
    .padding()
    .cenitScreenBackground()
    .preferredColorScheme(.dark)
}

// MARK: - Marcas que corren solas (Live Activity e isla)

/// Las marcas del descanso fuera de la app, donde la vista no se vuelve a dibujar cada segundo.
///
/// La Live Activity solo se redibuja cuando la app la actualiza. Para que las marcas avancen solas,
/// las encendidas se dibujan completas y se recortan con un `ProgressView(timerInterval:)`, que el sistema
/// anima sin actualizaciones. Debajo quedan las marcas apagadas. El recorte avanza de forma continua,
/// así que la marca de en medio se ve encendida a medias.
public struct RestTicksTimer: View {
    public enum Style: Sendable {
        /// La placa de la Live Activity y de la isla expandida: 24 marcas de 16 y 6.
        case activity
        /// La isla compacta: 6 marcas de 3 de ancho, de 12 y 5.
        case island

        public var count: Int { self == .activity ? RestTicks.count : 6 }
        public var litHeight: CGFloat { self == .activity ? 16 : 12 }
        public var unlitHeight: CGFloat { self == .activity ? 6 : 5 }
        public var spacing: CGFloat { 2 }
        /// Ancho fijo de cada marca; `nil` reparte el ancho disponible.
        public var tickWidth: CGFloat? { self == .activity ? nil : 3 }
        var radius: CGFloat { self == .activity ? CenitRadius.tick : 1 }
        /// Ancho total cuando las marcas son de ancho fijo (isla compacta); `nil` toma el disponible.
        public var totalWidth: CGFloat? {
            tickWidth.map { $0 * CGFloat(count) + spacing * CGFloat(count - 1) }
        }
    }

    private enum Source {
        case interval(ClosedRange<Date>)
        case fraction(Double)
    }

    private let source: Source
    public var style: Style

    @Environment(\.trainingType) private var type

    /// Marcas vivas: se encienden solas de `interval.lowerBound` a `interval.upperBound`.
    public init(interval: ClosedRange<Date>, style: Style = .activity) {
        self.source = .interval(interval)
        self.style = style
    }

    /// Marcas congeladas en una fracción (0 a 1): vistas previas y snapshots.
    public init(fraction: Double, style: Style = .activity) {
        self.source = .fraction(min(max(fraction, 0), 1))
        self.style = style
    }

    public var body: some View {
        ZStack(alignment: .bottomLeading) {
            bars(lit: false)
            bars(lit: true).mask(alignment: .leading) { reveal }
        }
        .frame(width: style.totalWidth, height: style.litHeight, alignment: .bottom)
        .accessibilityElement()
        .accessibilityLabel(accessibilityText)
    }

    private func bars(lit: Bool) -> some View {
        HStack(alignment: .bottom, spacing: style.spacing) {
            ForEach(0..<style.count, id: \.self) { _ in
                RoundedRectangle(cornerRadius: style.radius, style: .continuous)
                    .fill(lit ? type.color : Color(darkPlate: style == .activity ? CenitColor.DarkPlate.track : CenitColor.DarkPlate.pending))
                    .frame(width: style.tickWidth, height: lit ? style.litHeight : style.unlitHeight)
                    .frame(maxWidth: style.tickWidth == nil ? .infinity : nil)
            }
        }
    }

    /// Lo que deja ver las marcas encendidas: opaco hasta donde va el descanso, transparente después.
    @ViewBuilder private var reveal: some View {
        switch source {
        case .fraction(let f):
            GeometryReader { proxy in
                Rectangle().frame(width: proxy.size.width.isFinite ? proxy.size.width * f : 0)
            }
        case .interval(let interval):
            // La pista de la barra lineal no es del todo transparente: se recorta dos veces con la misma
            // barra para que su opacidad (≈ 0.2) quede en ≈ 0.04 y no se note.
            timerBar(interval).mask { timerBar(interval) }
        }
    }

    private func timerBar(_ interval: ClosedRange<Date>) -> some View {
        GeometryReader { proxy in
            // La Live Activity puede medir con tamaños no finitos: se acotan para no romper el layout.
            let width = proxy.size.width.isFinite ? proxy.size.width : 0
            let height = proxy.size.height.isFinite ? max(proxy.size.height, 1) : style.litHeight
            ProgressView(timerInterval: interval, countsDown: false) {
                EmptyView()
            } currentValueLabel: {
                EmptyView()
            }
            .progressViewStyle(.linear)
            .labelsHidden()
            .tint(.white) // diseño: libre — es una máscara: el blanco puro solo recorta, no se ve
            .frame(width: width)
            // La barra lineal mide 4 de alto: se estira para cubrir las marcas.
            .scaleEffect(x: 1, y: height, anchor: .center)
            .frame(width: width, height: height)
        }
    }

    private var accessibilityText: Text {
        switch source {
        case .interval(let interval):
            Text("Descanso: termina a las \(Text(interval.upperBound, style: .time))", bundle: .module)
        case .fraction(let f):
            Text("Descanso: va en \(CenitFormat.percent(f))", bundle: .module)
        }
    }
}

#Preview("Marcas vivas") {
    let now = Date.now
    VStack(spacing: CenitSpacing.l) {
        RestTicksTimer(interval: now.addingTimeInterval(-72)...now.addingTimeInterval(48))
        RestTicksTimer(fraction: 0.6)
        RestTicksTimer(interval: now.addingTimeInterval(-72)...now.addingTimeInterval(48), style: .island)
    }
    .padding()
    .background(Color(darkPlate: CenitColor.DarkPlate.base))
}

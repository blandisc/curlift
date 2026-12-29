import SwiftUI

/// Un punto es una serie (y también un día). Lleno es hecho, aro es pendiente; su forma dice el tipo de serie.
///
/// Toma el color del tipo de entrenamiento del entorno (`.trainingType(_:)`).
public struct SetDot: View {
    public enum Status: String, CaseIterable, Sendable {
        case done, now, pending, skipped
    }

    public enum Kind: String, CaseIterable, Sendable {
        /// Serie de trabajo.
        case normal
        /// Calentamiento: más chico y gris.
        case warmup
        /// Drop set: lleva un puntito a la derecha.
        case drop
        /// Al fallo: lleva un "+".
        case failure
        /// Por lado: mitad y mitad.
        case perSide
        /// Por tiempo: se ve como la serie normal; cambia lo que se anota (segundos).
        case timed
    }

    public enum Size: Sendable {
        /// 10 pt: en las filas de la lista.
        case small
        /// 16 pt: en la placa y en la leyenda.
        case large

        var diameter: CGFloat { self == .small ? 10 : 16 }
        /// El calentamiento mide el 62 %.
        var warmupDiameter: CGFloat { self == .small ? 6 : 10 }
        /// Desplazamiento y diámetro del puntito del drop.
        var dropOffset: CGFloat { self == .small ? 6 : 9 }
        var dropDiameter: CGFloat { self == .small ? 4 : 8 }
        var glyphSize: CGFloat { self == .small ? 8 : 11 }
    }

    /// El aro del récord llega después del lleno (el lleno a los 100 ms, el aro a los 300).
    private static let ringDelay: Double = 0.2
    /// Separación entre el punto y el halo del récord.
    private static let haloGap: CGFloat = 2
    /// Lo que el aro sale del punto por lado.
    public static var ringOverflow: CGFloat { haloGap + CenitStroke.hairline }
    /// El espacio entre puntos de series en toda fila (lista, placa, Fin, historial): cabe el aro de los dos lados y aún
    /// queda aire. Lo vigila `SetDotSpacingTests`.
    public static let rowSpacing: CGFloat = CenitSpacing.xs
    /// En una fila cada punto ocupa el mismo lugar (el del punto con su aro de récord), así los centros quedan a la misma
    /// distancia aunque unos sean chicos y otros lleven aro.
    public static func slot(_ size: Size) -> CGFloat { size.diameter + 2 * ringOverflow }
    /// Entre los lugares de una fila parejo: el aire que queda entre dos aros de récord juntos.
    public static let slotSpacing: CGFloat = CenitSpacing.xxs
    /// De qué tamaño llega el halo del récord antes de cerrarse sobre el punto (de 1.9 a 1).
    private static let burst: CGFloat = 1.9
    /// De qué tamaño nace el lleno al marcar la serie (de 0.6 a 1, desde el centro).
    private static let fillFrom: CGFloat = 0.6

    public var status: Status
    public var kind: Kind
    public var isRecord: Bool
    public var size: Size
    /// El aro del récord se cierra al aparecer, una sola vez por serie: solo el punto que se acaba de marcar lo pide. Al
    /// reaparecer (al desplazar, al abrir el plan) el aro ya está puesto.
    public var celebrates: Bool

    @Environment(\.trainingType) private var type
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// El halo del récord ya llegó (el récord se celebra cuando pasa).
    @State private var celebrated = false

    public init(_ status: Status, kind: Kind = .normal, isRecord: Bool = false, size: Size = .large, celebrates: Bool = false) {
        self.status = status
        self.kind = kind
        self.isRecord = isRecord
        self.size = size
        self.celebrates = celebrates
    }

    /// Al marcar, el lleno nace desde el centro (de 0.6 a 1, con su opacidad); al deshacer, se vacía igual al revés. Con
    /// Reducir movimiento, solo el fundido.
    private var fillTransition: AnyTransition {
        CenitMotion.transition(.scale(scale: Self.fillFrom).combined(with: .opacity), reduceMotion: reduceMotion)
    }

    private var diameter: CGFloat { kind == .warmup ? size.warmupDiameter : size.diameter }
    private var accent: Color { kind == .warmup ? CenitColor.secondaryLabel : type.color }
    private var ringColor: Color { status == .now ? type.color : CenitColor.tertiaryLabel }
    private var ringWidth: CGFloat { status == .now ? CenitStroke.now : CenitStroke.hairline }

    public var body: some View {
        ZStack {
            switch status {
            case .skipped:
                Text(verbatim: "–")
                    .font(.system(size: size.glyphSize, weight: .heavy)) // diseño: libre — el glifo es parte del dibujo del punto (8 u 11 según su diámetro)
                    .foregroundStyle(CenitColor.tertiaryLabel)
            case .done:
                Group {
                    if kind == .perSide {
                        HalfFill(left: type.color, right: type.color(opacity: .next))
                    } else {
                        Circle().fill(accent)
                    }
                }
                .transition(fillTransition)
            case .now, .pending:
                Circle().strokeBorder(ringColor, lineWidth: ringWidth)
                if kind == .perSide {
                    HalfFill(left: ringColor, right: .clear)
                }
            }
            if kind == .failure, status != .skipped {
                Text(verbatim: "+")
                    .font(.system(size: size.glyphSize, weight: .heavy)) // diseño: libre — el glifo es parte del dibujo del punto (8 u 11 según su diámetro)
                    // La cruz va en el color del tipo dentro del aro gris; hecha, sobre el lleno.
                    .foregroundStyle(status == .done ? CenitColor.background : type.color)
            }
        }
        .frame(width: diameter, height: diameter)
        .overlay(alignment: .center) {
            if kind == .drop, status != .skipped {
                Circle()
                    .fill(status == .done ? type.color : CenitColor.tertiaryLabel)
                    .frame(width: size.dropDiameter, height: size.dropDiameter)
                    .offset(x: size.dropOffset)
            }
        }
        .overlay {
            if isRecord, status == .done {
                // Llega grande y se cierra sobre el punto (celebrate, 0.6 s), solo la vez que se marca. Sin resplandor
                // ("nada brilla").
                let settled = celebrated || reduceMotion || !celebrates
                Circle()
                    .stroke(CenitColor.Topic.record, lineWidth: CenitStroke.hairline)
                    .padding(-(Self.haloGap + CenitStroke.hairline / 2))
                    .scaleEffect(settled ? 1 : Self.burst)
                    .opacity(settled ? 1 : 0)
                    .onAppear {
                        guard celebrates, !celebrated, !reduceMotion else { return }
                        // Después del lleno y del dorado del número (el aro llega a los 300 ms).
                        withAnimation(CenitMotion.animation(CenitMotion.celebrate.delay(Self.ringDelay), reduceMotion: reduceMotion)) { celebrated = true }
                    }
            }
        }
        .accessibilityElement()
        .accessibilityLabel(Text(accessibilityText))
    }

    var accessibilityText: String {
        var parts: [String] = []
        switch status {
        case .done: parts.append(String(localized: "hecha", bundle: .module))
        case .now: parts.append(String(localized: "ahora", bundle: .module))
        case .pending: parts.append(String(localized: "pendiente", bundle: .module))
        case .skipped: parts.append(String(localized: "saltada", bundle: .module))
        }
        switch kind {
        case .normal: break
        case .warmup: parts.append(String(localized: "calentamiento", bundle: .module))
        case .drop: parts.append(String(localized: "drop", bundle: .module))
        case .failure: parts.append(String(localized: "al fallo", bundle: .module))
        case .perSide: parts.append(String(localized: "por lado", bundle: .module))
        case .timed: parts.append(String(localized: "por tiempo", bundle: .module))
        }
        if isRecord { parts.append(String(localized: "récord", bundle: .module)) }
        return parts.joined(separator: ", ")
    }
}

/// Medio círculo lleno a la izquierda y otro a la derecha.
private struct HalfFill: View {
    var left: Color
    var right: Color
    var body: some View {
        HStack(spacing: 0) {
            Rectangle().fill(left)
            Rectangle().fill(right)
        }
        .clipShape(Circle())
    }
}

/// Los diez casos de la leyenda "Un punto es una serie".
public enum SetDotSample: String, CaseIterable, Sendable, Identifiable {
    case done, now, pending, record, warmup, drop, failure, perSide, timed, skipped

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .done: String(localized: "Hecha", bundle: .module)
        case .now: String(localized: "Ahora", bundle: .module)
        case .pending: String(localized: "Pendiente", bundle: .module)
        case .record: String(localized: "Récord", bundle: .module)
        case .warmup: String(localized: "Calentamiento", bundle: .module)
        case .drop: String(localized: "Drop", bundle: .module)
        case .failure: String(localized: "Al fallo", bundle: .module)
        case .perSide: String(localized: "Por lado", bundle: .module)
        case .timed: String(localized: "Por tiempo", bundle: .module)
        case .skipped: String(localized: "Saltada", bundle: .module)
        }
    }

    @MainActor public var dot: SetDot {
        switch self {
        case .done: SetDot(.done)
        case .now: SetDot(.now)
        case .pending: SetDot(.pending)
        case .record: SetDot(.done, isRecord: true)
        case .warmup: SetDot(.done, kind: .warmup)
        case .drop: SetDot(.done, kind: .drop)
        case .failure: SetDot(.pending, kind: .failure)
        case .perSide: SetDot(.done, kind: .perSide)
        case .timed: SetDot(.pending, kind: .timed)
        case .skipped: SetDot(.skipped)
        }
    }
}

/// La leyenda de los diez puntos en dos columnas, como en el tablero `Sistema3`.
public struct SetDotLegend: View {
    public init() {}

    private let columns = [GridItem(.flexible(), spacing: CenitSpacing.s, alignment: .leading),
                           GridItem(.flexible(), spacing: CenitSpacing.s, alignment: .leading)]
    /// La columna del punto mide 22 pt para que el halo del récord no se corte.
    private let dotColumn: CGFloat = 22

    public var body: some View {
        LazyVGrid(columns: columns, alignment: .leading, spacing: CenitSpacing.s) {
            ForEach(SetDotSample.allCases) { sample in
                HStack(spacing: CenitSpacing.s) {
                    sample.dot.frame(width: dotColumn)
                    Text(sample.title)
                        .cenitFont(.supporting)
                        .foregroundStyle(CenitColor.label)
                }
                .accessibilityElement(children: .combine)
            }
        }
    }
}

#Preview("Puntos · claro") {
    SetDotLegend().padding().cenitScreenBackground()
}

#Preview("Puntos · oscuro") {
    SetDotLegend().padding().cenitScreenBackground().preferredColorScheme(.dark)
}

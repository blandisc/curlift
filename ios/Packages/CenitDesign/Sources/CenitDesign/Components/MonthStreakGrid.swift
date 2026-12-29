import SwiftUI

// MARK: - Tu mes

/// Tu mes: el calendario del mes sin números. Cada día entrenado es un punto menta; cuando la semana se cumple sus puntos se
/// vuelven ámbar y su fila se enciende; las semanas cumplidas seguidas se funden en una franja que sube y se desvanece si la
/// racha viene de antes. La semana en curso que todavía alcanza lleva un contorno ámbar punteado; un mes ya cumplido entero,
/// un marco ámbar.
///
/// Recibe las filas ya resueltas (`MonthCalendar` en CenitCore): aquí solo se dibuja.
public struct MonthStreakGrid: View {
    public enum Mark: Hashable, Sendable { case trained, today, planned, missed, future }

    public struct Day: Hashable, Sendable {
        public var mark: Mark
        /// De otro mes: al 55 %.
        public var outside: Bool
        /// Lo que dice VoiceOver si el día se puede tocar (un día con sesión); nil: no se toca.
        public var label: String?

        public init(mark: Mark, outside: Bool = false, label: String? = nil) {
            self.mark = mark
            self.outside = outside
            self.label = label
        }
    }

    public struct Row: Hashable, Sendable {
        public var days: [Day]
        /// Va dentro de la franja (cumplida o en pausa).
        public var lit: Bool
        /// En pausa: la franja a media intensidad y sus puntos sin volverse ámbar.
        public var paused: Bool
        /// La semana en curso que todavía alcanza: "por encender".
        public var pending: Bool

        public init(days: [Day], lit: Bool = false, paused: Bool = false, pending: Bool = false) {
            self.days = days
            self.lit = lit
            self.paused = paused
            self.pending = pending
        }
    }

    private let rows: [Row]
    private let weekdays: [String]
    private let carriesIn: Bool
    private let complete: Bool
    private let onTap: (_ row: Int, _ column: Int) -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ScaledMetric(relativeTo: .caption) private var rowHeight: CGFloat = 30
    /// Cuántos puntos entrenados ya se pintaron (la entrada, uno tras otro).
    @State private var revealed: Int
    @State private var breathing = false
    private let animates: Bool

    static let dot: CGFloat = 10
    static let ring: CGFloat = 12
    static let speck: CGFloat = 4
    static let outsideOpacity = 0.55
    static let bandOpacity = 0.14
    static let pausedBand = 0.5
    /// El halo de hoy respira entre 0.1 y 0.28.
    static let breathIn = 0.28
    static let breathOut = 0.1
    /// Lo que sube la franja por encima de la primera fila cuando la racha viene de antes.
    static let carryRise: CGFloat = 14
    static let dash: [CGFloat] = [3, 3]
    /// La entrada completa no pasa de lo que tarda `cenitReveal`.
    static let revealTotal = 0.9
    static let breath = 2.4

    public init(rows: [Row], weekdays: [String], carriesIn: Bool = false, complete: Bool = false,
                animates: Bool = true, onTap: @escaping (_ row: Int, _ column: Int) -> Void = { _, _ in }) {
        self.rows = rows
        self.animates = animates
        _revealed = State(initialValue: animates ? 0 : .max)
        self.weekdays = weekdays
        self.carriesIn = carriesIn
        self.complete = complete
        self.onTap = onTap
    }

    public var body: some View {
        let order = trainedOrder
        VStack(spacing: 0) {
            HStack(spacing: 0) {
                ForEach(Array(weekdays.enumerated()), id: \.offset) { _, initial in
                    Text(verbatim: initial).cenitText(.meta).frame(maxWidth: .infinity)
                }
            }
            // La franja que viene de antes sube en este aire, sin meterse en las iniciales.
            .padding(.bottom, Self.carryRise)
            .accessibilityHidden(true)
            VStack(spacing: 0) {
                ForEach(Array(rows.enumerated()), id: \.offset) { index, row in
                    rowView(row, index: index, order: order)
                }
            }
            .background(alignment: .top) { carry }
            .overlay {
                if complete {
                    RoundedRectangle(cornerRadius: CenitRadius.row, style: .continuous)
                        .strokeBorder(CenitColor.Progress.advance.color, lineWidth: CenitStroke.hairline)
                        .allowsHitTesting(false)
                }
            }
        }
        .onAppear(perform: enter)
    }

    // MARK: Las filas

    private func rowView(_ row: Row, index: Int, order: [Int: Int]) -> some View {
        let above = index == 0 ? carriesIn : rows[index - 1].lit
        let below = index + 1 < rows.count && rows[index + 1].lit
        return HStack(spacing: 0) {
            ForEach(Array(row.days.enumerated()), id: \.offset) { column, day in
                cell(day, lit: row.lit && !row.paused, shown: (order[index * 7 + column] ?? 0) < revealed)
                    .frame(maxWidth: .infinity, minHeight: rowHeight)
                    .contentShape(Rectangle())
                    .onTapGesture { if day.label != nil { onTap(index, column) } }
                    .accessibilityElement()
                    .accessibilityLabel(Text(verbatim: day.label ?? ""))
                    .accessibilityAddTraits(day.label != nil ? .isButton : [])
                    .accessibilityHidden(day.label == nil)
            }
        }
        .background {
            if row.lit {
                UnevenRoundedRectangle(topLeadingRadius: above ? 0 : CenitRadius.row,
                                       bottomLeadingRadius: below ? 0 : CenitRadius.row,
                                       bottomTrailingRadius: below ? 0 : CenitRadius.row,
                                       topTrailingRadius: above ? 0 : CenitRadius.row, style: .continuous)
                    .fill(CenitColor.Progress.advance.color.opacity(Self.bandOpacity * (row.paused ? Self.pausedBand : 1)))
                    .opacity(bandShown ? 1 : 0)
            }
        }
        .overlay {
            if row.pending {
                RoundedRectangle(cornerRadius: CenitRadius.row, style: .continuous)
                    .strokeBorder(CenitColor.Progress.advance.color,
                                  style: StrokeStyle(lineWidth: CenitStroke.outline, dash: Self.dash))
                    .allowsHitTesting(false)
            }
        }
        .animation(CenitMotion.animation(CenitMotion.settle, reduceMotion: reduceMotion), value: row.lit)
    }

    /// La franja que sube y se desvanece: la racha viene de antes del mes.
    @ViewBuilder
    private var carry: some View {
        if carriesIn, rows.first?.lit == true {
            LinearGradient(colors: [CenitColor.Progress.advance.color.opacity(0), CenitColor.Progress.advance.color.opacity(Self.bandOpacity)],
                           startPoint: .top, endPoint: .bottom)
                .frame(height: Self.carryRise)
                .offset(y: -Self.carryRise)
                .opacity(bandShown ? 1 : 0)
                .allowsHitTesting(false)
        }
    }

    @ViewBuilder
    private func cell(_ day: Day, lit: Bool, shown: Bool) -> some View {
        let mint = CenitColor.Progress.week.color
        Group {
            switch day.mark {
            case .trained:
                Circle().fill(lit ? CenitColor.Progress.advance.color : mint)
                    .frame(width: Self.dot, height: Self.dot)
                    .scaleEffect(shown ? 1 : 0.4)
                    .opacity(shown ? 1 : 0)
            case .today:
                ZStack {
                    Circle().fill(mint.opacity(breathing ? Self.breathIn : Self.breathOut))
                        .frame(width: Self.ring * 2, height: Self.ring * 2)
                        .scaleEffect(breathing ? 1 : 0.8)
                    Circle().strokeBorder(mint, lineWidth: CenitStroke.now).frame(width: Self.ring, height: Self.ring)
                }
            case .planned:
                Circle().strokeBorder(mint, style: StrokeStyle(lineWidth: CenitStroke.outline, dash: Self.dash))
                    .frame(width: Self.ring, height: Self.ring)
            case .missed:
                Circle().fill(CenitColor.Chart.muted.color).frame(width: Self.speck, height: Self.speck)
            case .future:
                Circle().fill(CenitColor.Chart.track.color).frame(width: Self.speck, height: Self.speck)
            }
        }
        .opacity(day.outside ? Self.outsideOpacity : 1)
        .animation(CenitMotion.animation(CenitMotion.settle, reduceMotion: reduceMotion), value: lit)
    }

    // MARK: La entrada

    /// La franja entra cuando ya se pintó el último punto.
    private var bandShown: Bool { revealed >= trainedOrder.count }

    /// El orden en que se pintan los días entrenados: de arriba a abajo y de izquierda a derecha.
    private var trainedOrder: [Int: Int] {
        var order: [Int: Int] = [:]
        for (r, row) in rows.enumerated() {
            for (c, day) in row.days.enumerated() where day.mark == .trained { order[r * 7 + c] = order.count }
        }
        return order
    }

    private func enter() {
        guard animates else { return }
        guard !reduceMotion else {
            revealed = .max
            return
        }
        do {
            // diseño: libre — el halo de hoy respira despacio, sin fin
            withAnimation(.easeInOut(duration: Self.breath / 2).repeatForever(autoreverses: true)) { breathing = true }
        }
        let count = trainedOrder.count
        guard count > 0 else { return }
        let step = Self.revealTotal / Double(count)
        for index in 1...count {
            // diseño: libre — cada punto entra uno tras otro dentro de los 0.9 s de cenitReveal
            withAnimation(CenitMotion.animation(CenitMotion.tick.delay(step * Double(index - 1)), reduceMotion: reduceMotion)) { revealed = index }
        }
    }
}

// MARK: - Muestra

extension MonthStreakGrid {
    /// Octubre 2026 visto el jueves 22: dos semanas cumplidas que vienen de septiembre, una sin cumplir y la en curso por
    /// encender, con hoy que te toca y el sábado planeado.
    public static var sample: MonthStreakGrid {
        func row(_ marks: [Mark], outsideFirst: Int = 0, outsideLast: Int = 0) -> [Day] {
            marks.enumerated().map { index, mark in
                Day(mark: mark, outside: index < outsideFirst || index >= 7 - outsideLast,
                    label: mark == .trained ? "Día \(index + 1)" : nil)
            }
        }
        let rows = [
            Row(days: row([.missed, .trained, .trained, .trained, .trained, .missed, .missed], outsideFirst: 3), lit: true),
            Row(days: row([.trained, .trained, .missed, .trained, .missed, .missed, .missed]), lit: true),
            Row(days: row([.trained, .missed, .trained, .missed, .missed, .missed, .missed])),
            Row(days: row([.trained, .trained, .missed, .today, .future, .planned, .future]), pending: true),
            Row(days: row([.future, .future, .future, .future, .future, .future, .future], outsideLast: 1)),
        ]
        return MonthStreakGrid(rows: rows, weekdays: ["L", "M", "M", "J", "V", "S", "D"], carriesIn: true, animates: false)
    }
}

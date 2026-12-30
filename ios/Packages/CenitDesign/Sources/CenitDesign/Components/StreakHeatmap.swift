import SwiftUI

// MARK: - Historial tipo GitHub

/// El historial. Una columna por semana y un cuadrito por día, de lunes arriba a domingo abajo. Tus días en blanco, más
/// intensos cuantas más series; la semana en que cumpliste tu meta se enciende en ámbar y, debajo, una línea ámbar une las
/// semanas cumplidas seguidas: esa línea es tu racha. Abajo, esta semana como una cadena que se llena día con día y, al
/// cumplir, se vuelve ámbar con su palomita. Sin números.
///
/// Reusa los días y semanas ya resueltos de `MonthStreakGrid` (los arma `MonthCalendar` en CenitCore).
public struct StreakHeatmap: View {
    /// Cada semana, con sus siete días; `level` de cada día entrenado va de 0 a 1 (sus series contra las del día más
    /// cargado).
    public struct Column: Hashable, Sendable {
        public var days: [MonthStreakGrid.Day]
        public var levels: [Double]
        public var lit: Bool
        public var paused: Bool

        public init(days: [MonthStreakGrid.Day], levels: [Double], lit: Bool = false, paused: Bool = false) {
            self.days = days
            self.levels = levels
            self.lit = lit
            self.paused = paused
        }
    }

    private let columns: [Column]
    private let weekdays: [String]
    private let onCell: ((Int, Int, CGRect) -> Void)?
    private let onTap: (_ column: Int, _ row: Int) -> Void
    /// Lo que dice bajo la cadena cuando la semana se cumplió ("Semana cumplida"); lo pone la app.
    private let metLabel: Text?
    /// "Esta semana", arriba de los siete días.
    private let weekLabel: Text?
    /// La semana en curso ("2026-W47"). Con ella, la primera vez que la ves cumplida se celebra: los cuadritos se llenan uno
    /// tras otro, entra la pastilla y el iPhone vibra de éxito. Una vez por semana.
    private let celebrationPeriod: String?
    /// Qué quiere decir cada color, bajo el mapa.
    private let legend: Legend?
    /// Los siete días de esta semana debajo del mapa; sin ellos, donde la semana ya se dice arriba.
    private let showsWeek: Bool

    /// Las tres palabras de la leyenda; las pone la app en su idioma.
    public struct Legend {
        public var trained: Text
        public var met: Text
        public var streak: Text

        public init(trained: Text, met: Text, streak: Text) {
            self.trained = trained
            self.met = met
            self.streak = streak
        }
    }
    /// Cuántos días hechos van encendidos durante la celebración (nil: todos).
    @State private var lit: Int?
    @State private var chipShown = true
    @State private var cheers = 0
    @State private var weekVisible = false

    @Environment(\.layoutDirection) private var layoutDirection
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var shown: Bool

    static let gap: CGFloat = 3
    static let radius: CGFloat = 3
    /// Lo más tenue de un día entrenado (pocas series); el día más cargado va lleno.
    static let floor = 0.22
    /// La línea de la racha bajo las columnas.
    static let streakLine: CGFloat = 4
    /// Lo cumplido en pausa va a media luz.
    static let pausedOpacity = 0.5
    static let stagger = 0.03
    /// El cuadrito de un día de esta semana: como los del mapa, más grande y con su letra.
    static let day: CGFloat = 36

    public init(columns: [Column], weekdays: [String], metLabel: Text? = nil, weekLabel: Text? = nil, animates: Bool = true,
                celebrationPeriod: String? = nil, legend: Legend? = nil, showsWeek: Bool = true,
                onCell: ((Int, Int, CGRect) -> Void)? = nil, onTap: @escaping (_ column: Int, _ row: Int) -> Void = { _, _ in }) {
        self.celebrationPeriod = celebrationPeriod
        self.legend = legend
        self.showsWeek = showsWeek
        self.metLabel = metLabel
        self.weekLabel = weekLabel
        self.columns = columns
        self.weekdays = weekdays
        self.onCell = onCell
        self.onTap = onTap
        _shown = State(initialValue: !animates)
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: CenitSpacing.group) {
            grid
            if let legend { key(legend) }
            if showsWeek {
                Divider().overlay(CenitColor.separator)
                if let week = columns.last { thisWeek(week) }
            }
        }
        .onAppear {
            guard !shown else { return }
            if reduceMotion { shown = true; return }
            withAnimation(CenitMotion.animation(CenitMotion.settle, reduceMotion: reduceMotion)) { shown = true }
        }
    }

    // MARK: La cuadrícula

    private var grid: some View {
        GeometryReader { proxy in
            let count = CGFloat(max(columns.count, 1))
            let cell = max(0, (proxy.size.width - Self.gap * (count - 1)) / count)
            VStack(alignment: .leading, spacing: Self.gap * 2) {
                HStack(alignment: .top, spacing: Self.gap) {
                    ForEach(Array(columns.enumerated()), id: \.offset) { index, column in
                        VStack(spacing: Self.gap) {
                            ForEach(Array(column.days.enumerated()), id: \.offset) { row, day in
                                square(day, level: column.levels.indices.contains(row) ? column.levels[row] : 1, column: column)
                                    .frame(width: cell, height: cell)
                                    .contentShape(Rectangle())
                                    .onTapGesture {
                                        guard day.label != nil else { return }
                                        guard let onCell else { return onTap(index, row) }
                                        let grid = proxy.frame(in: .global), pitch = cell + Self.gap
                                        let x = layoutDirection == .rightToLeft ? grid.maxX - cell - CGFloat(index) * pitch : grid.minX + CGFloat(index) * pitch
                                        onCell(index, row, CGRect(x: x, y: grid.minY + CGFloat(row) * pitch, width: cell, height: cell))
                                    }
                                    .accessibilityElement()
                                    .accessibilityLabel(Text(verbatim: day.label ?? ""))
                                    .accessibilityAddTraits(day.label != nil ? .isButton : [])
                                    .accessibilityHidden(day.label == nil)
                            }
                        }
                        // Las semanas entran una tras otra, de la más vieja a la de hoy.
                        .opacity(shown ? 1 : 0)
                        .animation(CenitMotion.animation(CenitMotion.settle.delay(Double(index) * Self.stagger),
                                                         reduceMotion: reduceMotion), value: shown)
                    }
                }
                streak(cell: cell)
            }
        }
        .aspectRatio(CGFloat(max(columns.count, 1)) / 7, contentMode: .fit)
        .padding(.bottom, Self.streakLine + Self.gap * 2)
    }

    /// La racha: una línea ámbar bajo cada tramo de semanas cumplidas seguidas (una pausa no la corta).
    private func streak(cell: CGFloat) -> some View {
        Canvas { context, size in
            var start: Int?
            for index in 0...columns.count {
                let lit = index < columns.count && columns[index].lit
                if lit, start == nil { start = index }
                if !lit, let first = start {
                    let x = CGFloat(first) * (cell + Self.gap)
                    let width = CGFloat(index - first) * (cell + Self.gap) - Self.gap
                    let bar = Path(roundedRect: CGRect(x: x, y: 0, width: width, height: Self.streakLine),
                                   cornerRadius: Self.streakLine / 2)
                    context.fill(bar, with: .color(CenitColor.Progress.advance.color))
                    start = nil
                }
            }
        }
        .frame(height: Self.streakLine)
        .opacity(shown ? 1 : 0)
        .animation(CenitMotion.animation(CenitMotion.settle.delay(0.5), reduceMotion: reduceMotion), value: shown)
        .accessibilityHidden(true)
    }

    // MARK: La leyenda

    /// "■ entrenaste · ■ semana cumplida · ▬ racha", con los colores del mapa (`CenitLegend`).
    private func key(_ legend: Legend) -> some View {
        CenitLegend([.init(.square(CenitColor.label), legend.trained),
                     .init(.square(CenitColor.Progress.advance.color), legend.met),
                     .init(.line(CenitColor.Progress.advance.color), legend.streak)])
            .opacity(shown ? 1 : 0)
            .accessibilityHidden(true)
    }

    @ViewBuilder
    private func square(_ day: MonthStreakGrid.Day, level: Double, column: Column) -> some View {
        let shape = RoundedRectangle(cornerRadius: Self.radius, style: .continuous)
        switch day.mark {
        case .trained:
            let base = column.lit ? CenitColor.Progress.advance.color : CenitColor.label
            shape.fill(base.opacity((Self.floor + (1 - Self.floor) * min(1, max(0, level))) * (column.paused ? Self.pausedOpacity : 1)))
        case .today:
            shape.strokeBorder(CenitColor.label, lineWidth: CenitStroke.hairline)
        case .planned:
            shape.strokeBorder(CenitColor.secondaryLabel, lineWidth: CenitStroke.hairline)
        case .missed:
            shape.fill(CenitColor.Chart.track.color)
        case .future:
            shape.strokeBorder(CenitColor.Chart.track.color, lineWidth: CenitStroke.outline)
        }
    }

    // MARK: Esta semana

    /// Esta semana: los siete días como los cuadritos del mapa (mismo ámbar, mismas esquinas, más grandes y con su letra),
    /// sin la línea que los volvía un collar. Arriba, "Esta semana" y, al cumplir tu meta, la pastilla "✓ Semana cumplida".
    private func thisWeek(_ week: Column) -> some View {
        let met = week.lit
        let tint = met ? CenitColor.Progress.advance.color : CenitColor.label
        return VStack(alignment: .leading, spacing: CenitSpacing.item) {
            HStack(spacing: CenitSpacing.item) {
                if let weekLabel { weekLabel.cenitText(.meta) }
                Spacer(minLength: 0)
                if met, chipShown, let metLabel {
                    CenitPill(metLabel, icon: "checkmark", tint: CenitColor.Progress.advance.color)
                    .transition(CenitMotion.transition(.opacity, reduceMotion: reduceMotion))
                }
            }
            .frame(minHeight: Self.day / 1.5)
            HStack(spacing: 0) {
                ForEach(Array(week.days.enumerated()), id: \.offset) { index, day in
                    daySquare(Self.celebrating(day.mark, index: index, in: week, lit: lit), tint: tint,
                              letter: weekdays.indices.contains(index) ? weekdays[index] : "")
                        .frame(maxWidth: .infinity)
                        .contentShape(Rectangle())
                        .onTapGesture { if day.label != nil { onTap(columns.count - 1, index) } }
                }
            }
        }
        .animation(CenitMotion.animation(CenitMotion.settle, reduceMotion: reduceMotion), value: met)
        .onAppear { if met, celebrationPending { prepareCelebration(week) } }
        .onChange(of: met) { _, now in if now, celebrationPending { prepareCelebration(week) } }
        .onScrollVisibilityChange(threshold: Self.celebrationVisible) { visible in
            weekVisible = visible
            if visible, lit == 0 { celebrate(week) }
        }
        .sensoryFeedback(.success, trigger: cheers)
        .accessibilityHidden(true)
    }

    // MARK: La celebración

    /// Cuánto de la semana tiene que verse para celebrar; el paso entre un cuadrito y el siguiente.
    static let celebrationVisible = 0.9
    static let celebrationStep: Double = 0.08

    private var celebrationPending: Bool {
        guard let celebrationPeriod, !reduceMotion else { return false }
        return CenitOnce.pending("semana-cumplida", period: celebrationPeriod)
    }

    /// Antes de verse: los días hechos apagados y sin pastilla, esperando a que la semana entre a la vista.
    private func prepareCelebration(_ week: Column) {
        var quiet = Transaction()
        quiet.disablesAnimations = true
        withTransaction(quiet) {
            lit = 0
            chipShown = false
        }
        // Si ya está a la vista (la cumpliste con la pantalla abierta), se celebra de una vez.
        if weekVisible { celebrate(week) }
    }

    private func celebrate(_ week: Column) {
        guard let celebrationPeriod, CenitOnce.first("semana-cumplida", period: celebrationPeriod) else {
            lit = nil
            chipShown = true
            return
        }
        let trained = week.days.filter { $0.mark == .trained }.count
        Task { @MainActor in
            for step in 1...max(trained, 1) {
                try? await Task.sleep(for: .seconds(Self.celebrationStep))
                withAnimation(CenitMotion.animation(CenitMotion.tick, reduceMotion: reduceMotion)) { lit = step }
            }
            try? await Task.sleep(for: .seconds(Self.celebrationStep))
            withAnimation(CenitMotion.animation(CenitMotion.celebrate, reduceMotion: reduceMotion)) {
                lit = nil
                chipShown = true
            }
            cheers += 1
        }
    }

    /// Durante la celebración, los días hechos se encienden en orden; los que aún no, se ven como el mapa vacío.
    static func celebrating(_ mark: MonthStreakGrid.Mark, index: Int, in week: Column, lit: Int?) -> MonthStreakGrid.Mark {
        guard let lit, mark == .trained else { return mark }
        let order = week.days.prefix(index).filter { $0.mark == .trained }.count
        return order < lit ? .trained : .missed
    }

    /// Las esquinas del cuadrito de un día: las del mapa, a su tamaño.
    static let dayRadius: CGFloat = CenitRadius.tight

    /// Un día de esta semana: hecho, lleno con la letra en blanco; hoy, su borde; lo que te toca, un borde tenue; lo demás, el
    /// gris del mapa.
    private func daySquare(_ mark: MonthStreakGrid.Mark, tint: Color, letter: String) -> some View {
        let shape = RoundedRectangle(cornerRadius: Self.dayRadius, style: .continuous)
        let text = Text(verbatim: letter).cenitFont(.meta, weight: .semibold)
        return ZStack {
            switch mark {
            case .trained:
                shape.fill(tint)
                text.foregroundStyle(CenitColor.card)
            case .today:
                shape.strokeBorder(tint, lineWidth: CenitStroke.now)
                text.foregroundStyle(tint)
            case .planned:
                shape.strokeBorder(CenitColor.secondaryLabel, lineWidth: CenitStroke.hairline)
                text.foregroundStyle(CenitColor.secondaryLabel)
            case .missed, .future:
                shape.fill(CenitColor.Chart.track.color)
                text.foregroundStyle(CenitColor.tertiaryLabel)
            }
        }
        .frame(width: Self.day, height: Self.day)
        .dynamicTypeSize(...DynamicTypeSize.xLarge)
    }
}

// MARK: - Muestra

extension StreakHeatmap {
    /// 17 semanas vistas el jueves: la mayoría cumplidas, una sin cumplir y la en curso con hoy y el sábado por hacer.
    public static var sample: StreakHeatmap {
        let pattern: [MonthStreakGrid.Mark] = [.trained, .missed, .trained, .missed, .trained, .trained, .missed]
        var columns: [Column] = (0..<16).map { week in
            let marks = pattern.enumerated().map { day, mark in (week + day) % 5 == 0 ? .missed : mark }
            let trained = marks.filter { $0 == .trained }.count
            return Column(days: marks.map { MonthStreakGrid.Day(mark: $0, label: $0 == .trained ? "día" : nil) },
                          levels: (0..<7).map { Double(($0 + week) % 3 + 1) / 3 }, lit: trained >= 3 && week != 9)
        }
        let current: [MonthStreakGrid.Mark] = [.trained, .trained, .missed, .today, .future, .planned, .future]
        columns.append(Column(days: current.map { MonthStreakGrid.Day(mark: $0) }, levels: [1, 0.6, 0, 0, 0, 0, 0]))
        return StreakHeatmap(columns: columns, weekdays: ["L", "M", "X", "J", "V", "S", "D"], metLabel: Text(verbatim: "Semana cumplida"),
                             weekLabel: Text(verbatim: "Esta semana"), animates: false,
                             legend: Legend(trained: Text(verbatim: "entrenaste"), met: Text(verbatim: "semana cumplida"),
                                            streak: Text(verbatim: "racha")))
    }
}

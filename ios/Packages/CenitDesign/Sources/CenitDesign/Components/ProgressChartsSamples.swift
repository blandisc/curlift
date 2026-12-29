import SwiftUI

// MARK: - Muestras (galería y snapshots)

extension GoalMeter {
    public static var sample: GoalMeter {
        GoalMeter(done: 211, pending: 50, goal: 250, accessibilityLabel: Text(verbatim: "211 de 250 minutos"))
    }
}

extension StrengthLine {
    static let sampleValues: [Double] = [100, 100, 100, 100.5, 101, 101, 102, 104, 107, 110, 113, 119]

    public static var sampleCompact: StrengthLine {
        StrengthLine(values: sampleValues, ring: CenitColor.card,
                     axis: [Text(verbatim: "Julio · punto de partida"), Text(verbatim: "Hoy")],
                     accessibilityLabel: Text(verbatim: "Tu fuerza: de 100 a 119"))
    }

    public static var sampleFull: StrengthLine {
        StrengthLine(values: sampleValues, height: fullHeight, ring: CenitColor.background,
                     baselineLabel: Text(verbatim: "Julio = 100"), endLabel: Text(verbatim: "119 hoy"),
                     axis: ["Jul", "Ago", "Sep", "Oct"].map { Text(verbatim: $0) },
                     accessibilityLabel: Text(verbatim: "Tu fuerza: de 100 a 119"))
    }
}

extension DayColumns {
    public static let sampleDays: [Day] = [
        Day(id: 0, label: "L", value: 58, valueText: "58", state: .done, accessibilityLabel: "Lunes, 58 min"),
        Day(id: 1, label: "M", value: 51, valueText: "51", state: .done, accessibilityLabel: "Martes, 51 min"),
        Day(id: 2, label: "X", value: 47, valueText: "47", state: .done, accessibilityLabel: "Miércoles, 47 min"),
        Day(id: 3, label: "J", value: 55, valueText: "55", state: .done, isToday: true, accessibilityLabel: "Hoy, 55 min"),
        Day(id: 4, label: "V", value: 0, valueText: nil, state: .rest, accessibilityLabel: "Viernes, descanso"),
        Day(id: 5, label: "S", value: 50, valueText: "50", state: .planned, accessibilityLabel: "Sábado, 50 min planeados"),
        Day(id: 6, label: "D", value: 0, valueText: nil, state: .rest, accessibilityLabel: "Domingo, descanso"),
    ]
}

extension WeekColumns {
    public static func sample(selection: Binding<Int?>) -> WeekColumns {
        let values: [Double] = [38, 42, 40, 47, 35, 44, 50, 46, 52, 49, 55, 31]
        return WeekColumns(weeks: values.enumerated().map { index, value in
            Week(id: index, value: value, valueText: "\(Int(value))",
                 state: index == 11 ? .current : index == 10 ? .highlight : .past, accessibilityLabel: "\(Int(value)) series")
        }, average: 45, axis: ["Ago", "Sep", "Oct", "Esta semana"].map { Text(verbatim: $0) }, selection: selection)
    }
}

extension ChangeBars {
    public static var sample: ChangeBars {
        ChangeBars(rows: [
            Row(id: "squat", title: "Sentadilla", changeText: "+12%", change: 0.12, detail: "125 → 140 kg"),
            Row(id: "pull-up", title: "Dominadas", changeText: "+11%", change: 0.11, detail: "lastre +10 → +20 kg"),
            Row(id: "bench", title: "Press banca", changeText: "+9%", change: 0.09, detail: "92 → 100 kg"),
        ])
    }
}

extension TargetBars {
    public static var sample: TargetBars {
        TargetBars(rows: [
            Row(id: "legs", title: "Piernas", value: 6, isShort: true, valueText: "faltan 4"),
            Row(id: "shoulders", title: "Hombros", value: 8, isShort: true, valueText: "faltan 2"),
            Row(id: "arms", title: "Brazos", value: 10, isShort: false, valueText: "10 de 10"),
            Row(id: "chest", title: "Pecho", value: 12, isShort: false, valueText: "12 de 10"),
        ], goal: 10, accessibilityLabel: Text(verbatim: "Por músculo"))
    }
}

extension BalanceBars {
    public static func sample(compact: Bool = false) -> BalanceBars {
        BalanceBars(rows: [
            Row(id: "legs", title: "Piernas", value: 23, level: .over, valueText: "23 · 3 de más"),
            Row(id: "chest", title: "Pecho", value: 12, level: .even, valueText: "12"),
            Row(id: "shoulders", title: "Hombros", value: 10, level: .even, valueText: "10"),
            Row(id: "arms", title: "Brazos", value: 9, level: .short, valueText: "9 · faltan 1"),
            Row(id: "back", title: "Espalda", value: 4, level: .short, valueText: "4 · faltan 6"),
            Row(id: "core", title: "Core", value: 0, level: .short, valueText: "0 · faltan 10"),
        ], floor: 10, ceiling: 20, compact: compact, accessibilityLabel: Text(verbatim: "Por músculo"))
    }
}

extension StreakBars {
    public static var sample: StreakBars {
        StreakBars(weeks: [.missed, .met, .missed, .met] + Array(repeating: .streak, count: 8))
    }
}

extension ActivityHeatmap {
    public static var sample: ActivityHeatmap {
        let columns: [[Cell]] = (0..<17).map { week in
            (0..<7).map { day in
                if week == 16 && day > 3 { return .future }
                return ((week * 7 + day) * 37 % 11) < 5 && day < 6 ? .trained : .rest
            }
        }
        return ActivityHeatmap(columns: columns, months: [0: "Jul", 4: "Ago", 9: "Sep", 13: "Oct"],
                               accessibilityLabel: Text(verbatim: "17 semanas"))
    }
}

#Preview("Gráficas de Tu progreso") {
    @Previewable @State var day: Int? = nil
    @Previewable @State var week: Int? = nil
    ScrollView {
        VStack(alignment: .leading, spacing: CenitSpacing.block) {
            GoalMeter.sample
            StrengthLine.sampleCompact.padding(CenitSpacing.m).cenitSurface(.card)
            StrengthLine.sampleFull
            DayColumns(days: DayColumns.sampleDays, scale: 60, selection: $day)
            ChartLegend([(.filled, Text(verbatim: "Hecho")), (.dashed, Text(verbatim: "Planeado"))])
            WeekColumns.sample(selection: $week)
            ChangeBars.sample
            TargetBars.sample
            StreakBars.sample
            ActivityHeatmap.sample
        }
        .padding(CenitSpacing.screenMargin)
    }
    .cenitTabPage()
}

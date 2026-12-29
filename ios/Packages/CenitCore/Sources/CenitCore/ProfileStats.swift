import Foundation

/// Las cifras de Tú y de Metas de la semana, calculadas de las fechas de lo guardado.
public enum ProfileStats {
    /// "Tu mejor racha": la mayor cantidad de semanas seguidas con al menos una sesión.
    public static func bestWeekStreak(_ dates: [Date], calendar: Calendar) -> Int {
        let weeks = Set(dates.compactMap { calendar.dateInterval(of: .weekOfYear, for: $0)?.start })
        guard !weeks.isEmpty else { return 0 }
        let sorted = weeks.sorted()
        var best = 1
        var run = 1
        for (previous, current) in zip(sorted, sorted.dropFirst()) {
            let next = calendar.date(byAdding: .weekOfYear, value: 1, to: previous)
            if let next, calendar.isDate(next, inSameDayAs: current) {
                run += 1
                best = max(best, run)
            } else {
                run = 1
            }
        }
        return best
    }

    /// Promedio por semana de las últimas `weeks` semanas completas antes de la semana de `now` (las semanas sin nada
    /// cuentan como cero). "La raya es tu promedio de las últimas 8 semanas".
    public static func weeklyAverage(_ values: [(date: Date, value: Double)], weeks: Int, now: Date, calendar: Calendar) -> Double {
        guard weeks > 0, let thisWeek = calendar.dateInterval(of: .weekOfYear, for: now)?.start,
              let start = calendar.date(byAdding: .weekOfYear, value: -weeks, to: thisWeek) else { return 0 }
        let total = values.filter { $0.date >= start && $0.date < thisWeek }.reduce(0) { $0 + $1.value }
        return total / Double(weeks)
    }
}

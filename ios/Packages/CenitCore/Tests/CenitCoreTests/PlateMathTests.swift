import Foundation
import Testing
@testable import CenitCore

@Suite("Discos por lado")
struct PlateMathTests {
    private let gym = [25, 20, 15, 10, 5, 2.5, 1.25].map { PlateStock(weight: $0) }

    @Test("100 kg en barra de 20: 25 y 15 por lado")
    func hundred() {
        #expect(PlateMath.perSide(total: 100, bar: 20, plates: gym) == [25, 15])
    }

    @Test("97.5 kg usa el de 1.25")
    func withSmallPlate() {
        #expect(PlateMath.perSide(total: 97.5, bar: 20, plates: gym) == [25, 10, 2.5, 1.25])
    }

    @Test("Solo la barra y menos que la barra")
    func barOnly() {
        #expect(PlateMath.perSide(total: 20, bar: 20, plates: gym) == [])
        #expect(PlateMath.perSide(total: 15, bar: 20, plates: gym) == nil)
    }

    @Test("Sin el de 1.25 no se arma 97.5")
    func missingPlate() {
        let noSmall = gym.filter { $0.weight != 1.25 }
        #expect(PlateMath.perSide(total: 97.5, bar: 20, plates: noSmall) == nil)
        #expect(PlateMath.perSide(total: 95, bar: 20, plates: noSmall) == [25, 10, 2.5])
    }

    @Test("Respeta cuántos pares hay")
    func limitedPairs() {
        let home = [PlateStock(weight: 20, pairs: 1), PlateStock(weight: 10, pairs: 2), PlateStock(weight: 5, pairs: 1)]
        #expect(PlateMath.perSide(total: 100, bar: 20, plates: home) == [20, 10, 10])
        #expect(PlateMath.perSide(total: 120, bar: 20, plates: home) == nil)
        // La barra Z de 10 kg.
        #expect(PlateMath.perSide(total: 40, bar: 10, plates: home) == [10, 5])
    }

    @Test("Los menos discos posibles")
    func fewest() {
        let odd = [PlateStock(weight: 15), PlateStock(weight: 10), PlateStock(weight: 5)]
        // 20 por lado: 15 + 5 (dos discos), no 10 + 5 + 5.
        #expect(PlateMath.perSide(total: 60, bar: 20, plates: odd) == [15, 5])
    }
}

@Suite("Cifras de Tú")
struct ProfileStatsTests {
    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.firstWeekday = 2
        calendar.timeZone = TimeZone(identifier: "America/Mexico_City")!
        return calendar
    }

    private func day(_ month: Int, _ day: Int) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: month, day: day, hour: 19))!
    }

    @Test("La mejor racha cuenta semanas seguidas con al menos una sesión")
    func streak() {
        // Semanas del 5, 12 y 19 de octubre seguidas; luego un hueco y dos semanas más.
        let dates = [day(10, 6), day(10, 8), day(10, 13), day(10, 20), day(11, 3), day(11, 10)]
        #expect(ProfileStats.bestWeekStreak(dates, calendar: calendar) == 3)
        #expect(ProfileStats.bestWeekStreak([], calendar: calendar) == 0)
        #expect(ProfileStats.bestWeekStreak([day(10, 6)], calendar: calendar) == 1)
    }

    @Test("El promedio de 8 semanas no cuenta la semana en curso y suma las vacías como cero")
    func average() {
        let now = day(10, 22)
        let values: [(date: Date, value: Double)] = [(day(10, 13), 3), (day(10, 6), 5), (day(10, 20), 100), (day(8, 1), 50)]
        #expect(ProfileStats.weeklyAverage(values, weeks: 8, now: now, calendar: calendar) == 1)
    }
}

@Suite("Lo que va en la barra (G2)")
struct PlateLoadingTests {
    private let gym = [25, 20, 15, 10, 5, 2.5, 1.25].map { PlateStock(weight: $0) }

    @Test("Exacto: los discos de un lado y el mismo total")
    func exact() throws {
        let loading = try #require(PlateMath.loading(total: 82.5, bar: 20, plates: gym))
        #expect(loading.isExact && loading.total == 82.5 && loading.perSide == [25, 5, 1.25])
    }

    @Test("Sin el de 1.25, 97.5 se arma con lo más cercano y el empate va al más ligero")
    func nearest() throws {
        let noSmall = gym.filter { $0.weight != 1.25 }
        let loading = try #require(PlateMath.loading(total: 97.5, bar: 20, plates: noSmall))
        #expect(!loading.isExact && loading.total == 95 && loading.perSide == [25, 10, 2.5])
        // 96 está más cerca de 95 que de 100.
        #expect(PlateMath.loading(total: 96, bar: 20, plates: noSmall)?.total == 95)
        #expect(PlateMath.loading(total: 99, bar: 20, plates: noSmall)?.total == 100)
    }

    @Test("Menos que la barra o la barra sola")
    func barOnly() {
        #expect(PlateMath.loading(total: 15, bar: 20, plates: gym) == PlateLoading(perSide: [], total: 20, isExact: false))
        #expect(PlateMath.loading(total: 20, bar: 20, plates: gym) == PlateLoading(perSide: [], total: 20, isExact: true))
    }

    @Test("Con pocos pares, lo más pesado que se arma")
    func limitedPairs() {
        let home = [PlateStock(weight: 20, pairs: 1), PlateStock(weight: 10, pairs: 1)]
        #expect(PlateMath.loading(total: 120, bar: 20, plates: home)?.total == 80)
    }

    @Test("En libras: 140 lb con discos de 45 a 2.5 se arma con 135 o 140")
    func pounds() throws {
        let plates = [45, 35, 25, 10, 5, 2.5].map { PlateStock(weight: $0) }
        let lb = WeightUnit.pounds
        let exact = try #require(PlateMath.loading(total: lb.kilograms(140), bar: 45, plates: plates, unit: lb))
        #expect(exact.isExact && exact.perSide == [45, 2.5])
        let near = try #require(PlateMath.loading(total: lb.kilograms(137), bar: 45, plates: plates, unit: lb))
        #expect(!near.isExact && near.total == 135)
    }
}

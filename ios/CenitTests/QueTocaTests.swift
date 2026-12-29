import Testing
import Foundation
import SwiftData
import CenitActivity
import CenitCore
import CenitDesign
import CenitMotion
@testable import Cenit

/// El reloj, el widget y los atajos dicen lo mismo que Hoy (ignoraban un día movido).
@MainActor
@Suite("Qué toca, igual en todas partes")
struct QueTocaTests {
    @Test("Un día movido en Hoy se mueve también en el reloj, el widget y los atajos")
    func diaMovido() throws {
        let context = try makeContext()
        let before = HoyData.load(in: context, now: canvasToday)
        let from = before.todayIndex
        let to = try #require(before.days.indices.first { $0 != from && before.canMove(from: from, to: $0) })
        context.insert(DaySwap(weekStart: before.weekStart, from: from + 1, to: to + 1))
        try context.save()
        let hoy = HoyData.load(in: context, now: canvasToday)
        let key = hoy.days[from].routineKey
        #expect(key != before.days[from].routineKey)
        #expect(WatchPlanBuilder.plan(context: context, now: canvasToday).today?.key == key)
        let widget = TodayWidgetWriter.glance(context: context, now: canvasToday)
        #expect(widget.days[from].routine?.name == hoy.routine(key)?.localizedName)
        let week = SwiftDataToolBackend(context: context, clock: TestClock(canvasToday)).week(containing: canvasToday)
        #expect(week.dias[from].toca?.rutinaId == key)
    }
}

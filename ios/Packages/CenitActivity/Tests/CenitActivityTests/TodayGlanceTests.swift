#if canImport(UIKit)
import CenitActivity
import CenitDesign
import Foundation
import SwiftUI
import Testing
@testable import CenitActivityUI

@MainActor
@Suite("El widget de hoy")
struct TodayGlanceTests {
    private let calendar: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "America/Mexico_City")!
        return c
    }()
    /// Miércoles 13 de mayo de 2026, 9:00.
    private var now: Date { calendar.date(from: DateComponents(year: 2026, month: 5, day: 13, hour: 9))! }

    @Test("Pasa solo al día siguiente y a la otra semana")
    func avanzaSolo() {
        let glance = TodayGlance.sample(now: now, calendar: calendar)
        guard case .today(let routine) = glance.content(at: now, calendar: calendar).moment else { Issue.record("hoy toca"); return }
        #expect(routine.name == "Empuje B")
        let dates = glance.dates(from: now, calendar: calendar)
        #expect(dates.count == 8)
        #expect(glance.content(at: dates[1], calendar: calendar).todayIndex == 3)
        let monday = glance.content(at: dates[5], calendar: calendar)
        #expect(monday.todayIndex == 0 && monday.done == 0)
        let old = glance.content(at: now.addingTimeInterval(40 * 86_400), calendar: calendar)
        #expect(old.moment == .empty)
    }

    @Test("Una sesión olvidada deja de salir «En curso» a las cuatro horas, sin abrir la app")
    func sesionOlvidada() {
        var glance = TodayGlance.sample(now: now, calendar: calendar)
        let push = TodayGlance.Routine(name: "Empuje B", type: .empuje, exercises: 5, minutes: 52)
        glance.openSession = push
        glance.openedAt = now
        let end = now.addingTimeInterval(TodayGlance.openLimit)
        #expect(glance.content(at: end.addingTimeInterval(-1), calendar: calendar).moment == .training(push))
        #expect(glance.content(at: end, calendar: calendar).moment == .today(push))
        #expect(glance.dates(from: now, calendar: calendar).contains(end))
        #expect(glance.dates(from: now, calendar: calendar) == glance.dates(from: now, calendar: calendar).sorted())
    }

    @Test("Así se ve", arguments: Appearance.allCases)
    func seVe(_ appearance: Appearance) {
        let base = TodayGlance.sample(now: now, calendar: calendar)
        var done = base; done.days[2].isDone = true
        var rest = base; rest.days[2].routine = nil
        let empty = TodayGlance(days: [], goal: 0)
        for (name, glance) in [("toca", base), ("hecho", done), ("descanso", rest), ("vacio", empty)] {
            let content = glance.content(at: now, calendar: calendar)
            snapshot(TodayWidgetView(content, size: .small).padding(16).background { TodayWidgetBackground() }, appearance,
                     size: CGSize(width: 158, height: 158), name: "chico-\(name)-\(appearance.rawValue)")
            snapshot(TodayWidgetView(content, size: .medium).padding(16).background { TodayWidgetBackground() }, appearance,
                     size: CGSize(width: 338, height: 158), name: "mediano-\(name)-\(appearance.rawValue)")
        }
    }
}
#endif

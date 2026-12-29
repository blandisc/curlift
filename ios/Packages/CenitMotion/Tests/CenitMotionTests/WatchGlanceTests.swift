import Testing
import Foundation
import CenitCore
@testable import CenitMotion

/// La línea de tiempo de la carátula (Smart Stack y complicaciones).
@Suite("Reloj: la carátula")
struct WatchGlanceTests {
    var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/Mexico_City")!
        return calendar
    }

    /// A las `hour`:`minute` en Ciudad de México.
    func date(day: Int = 25, _ hour: Int, _ minute: Int = 0) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 11, day: day, hour: hour, minute: minute))!
    }

    func routine(_ name: String, day: Int) -> WatchGlance.Routine {
        WatchGlance.Routine(name: name, trainingType: "empuje", day: date(day: day, 0), exerciseCount: 5, setCount: 16)
    }

    func session(restingUntil end: Date? = nil, since start: Date? = nil, phoneLeads: Bool = false,
                 finished: Bool = false) -> WatchGlance.Session {
        WatchGlance.Session(routineName: "Empuje B", trainingType: "empuje", clockStart: date(9), exercise: "Press banca",
                            setNumber: 3, setCount: 4, load: WatchLoad(weight: 34, reps: 10), unit: .kilograms,
                            restStartedAt: start, restEndsAt: end, isFinished: finished, setsDone: 6, setsTotal: 16,
                            phoneLeads: phoneLeads)
    }

    func glance(_ session: WatchGlance.Session? = nil, updatedAt: Date? = nil, usual: [Int] = []) -> WatchGlance {
        WatchGlance(updatedAt: updatedAt ?? date(9, 30), session: session, today: routine("Empuje B", day: 25),
                    next: routine("Tirón A", day: 27), timeZoneID: "America/Mexico_City", usualStarts: usual)
    }

    @Test("Fuera del entrenamiento: la rutina de hoy, y a medianoche cambia sola")
    func idleChangesAtMidnight() throws {
        let moments = glance().moments(from: date(9, 30))
        #expect(moments.count == 2)
        guard case .idle(let today, let done) = moments[0].kind else { Issue.record("no es idle"); return }
        #expect(today?.name == "Empuje B")
        #expect(done == nil)
        #expect(moments[1].date == date(day: 26, 0))
        // El 26 no toca nada nuevo: la de hoy del plan sigue siendo lo último que se sabe (la regla del reloj).
        guard case .idle(let tomorrow, _) = moments[1].kind else { Issue.record("no es idle"); return }
        #expect(tomorrow?.name == "Empuje B")
        // El 27 ya toca la siguiente.
        #expect(glance().routine(on: date(day: 27, 8))?.name == "Tirón A")
    }

    @Test("Descansando: el descanso ahora y, al acabar, la serie que sigue (sin esperar a la app)")
    func restThenWorking() {
        let end = date(9, 32)
        let moments = glance(session(restingUntil: end, since: date(9, 30))).moments(from: date(9, 30))
        #expect(moments.count == 2)
        guard case .resting = moments[0].kind, case .working(let next) = moments[1].kind else {
            Issue.record("no es descanso y luego serie"); return
        }
        #expect(moments[1].date == end)
        #expect(next.isResting == false)
        #expect(next.setNumber == 3)
        #expect(moments[0].relevance == WatchGlance.sessionRelevance)
        #expect(moments[0].relevanceDuration == 120)
    }

    @Test("Con el iPhone al mando, el widget no pide subir: la Live Activity ya está en el Smart Stack")
    func phoneLeadsNoRelevance() {
        let moments = glance(session(phoneLeads: true)).moments(from: date(9, 30))
        #expect(moments.allSatisfy { $0.relevance == 0 })
        guard case .working = moments[0].kind else { Issue.record("no es serie"); return }
    }

    @Test("Una sesión que se quedó escrita horas atrás no se queda en la carátula")
    func staleSessionFallsBack() {
        let moments = glance(session(), updatedAt: date(5)).moments(from: date(9, 30))
        guard case .idle = moments[0].kind else { Issue.record("debió volver a la rutina de hoy"); return }
    }

    @Test("A la hora de siempre la tarjeta sube; si ya entrenaste hoy, no")
    func usualHour() {
        // Sueles empezar a las 18:00 (mediana de 17:30, 18:00, 19:00).
        let usual = [17 * 60 + 30, 18 * 60, 19 * 60]
        let moments = glance(usual: usual).moments(from: date(9, 30))
        let rising = moments.first { $0.relevance > 0 }
        #expect(rising?.date == date(17, 45))
        #expect(rising?.relevanceDuration == WatchGlance.usualWindow)

        // Dentro de la ventana: el momento de ahora ya sube.
        let now = glance(usual: usual).moments(from: date(18, 10))
        #expect(now[0].relevance == WatchGlance.usualRelevance)

        var done = glance(usual: usual)
        done.lastFinished = WatchGlance.Finished(routineName: "Empuje B", trainingType: "empuje", startedAt: date(7),
                                                 endedAt: date(8), sets: 16)
        let after = done.moments(from: date(9, 30))
        #expect(after.allSatisfy { $0.relevance == 0 })
        guard case .idle(_, let finished) = after[0].kind else { Issue.record("no es idle"); return }
        #expect(finished?.sets == 16)
    }

    @Test("La hora de siempre: hacen falta tres entrenamientos y se recuerdan los últimos diez")
    func remembersStarts() {
        var g = glance()
        g.remember(start: date(18))
        g.remember(start: date(18, 30))
        #expect(g.usualStart == nil)
        g.remember(start: date(19))
        #expect(g.usualStart == 18 * 60 + 30)
        for _ in 0..<20 { g.remember(start: date(7)) }
        #expect(g.usualStarts.count == WatchGlance.usualStartsKept)
        #expect(g.usualStart == 7 * 60)
    }

    @Test("Sin cambios que se vean no se recargan los widgets")
    func sameContentIgnoresTimestamp() {
        let a = glance(updatedAt: date(9))
        var b = a
        b.updatedAt = date(10)
        #expect(a.sameContent(as: b))
        b.session = session()
        #expect(!a.sameContent(as: b))
    }

    @Test("Del display del reloj: el descanso, la serie que sigue y el avance de la sesión")
    func fromDisplay() {
        let rest = WatchSetDisplay.Rest(startedAt: date(9, 30), endsAt: date(9, 32))
        var display = WatchSetDisplay(trainingType: "empuje", phase: .resting, clockStart: date(9), exercise: "Press banca",
                                      setNumber: 3, setCount: 4, exerciseNumber: 1, exerciseCount: 5, dots: [],
                                      load: WatchLoad(weight: 34, reps: 10), unit: .kilograms, rest: rest)
        display.exercises = [
            WatchSetDisplay.ExerciseRow(slot: "a", name: "Press banca", done: 2, total: 4, isCurrent: true),
            WatchSetDisplay.ExerciseRow(slot: "b", name: "Fondos", done: 0, total: 3, isCurrent: false),
        ]
        let s = WatchGlance.Session(routineName: "Empuje B", display: display, phoneLeads: false)
        #expect(s.isResting)
        #expect(s.restEndsAt == date(9, 32))
        #expect(s.setsDone == 2)
        #expect(s.setsTotal == 7)
        var working = display
        working.phase = .working
        #expect(WatchGlance.Session(routineName: "Empuje B", display: working, phoneLeads: false).isResting == false)
    }

    @Test("Se guarda y se lee igual")
    func roundTrip() throws {
        let g = glance(session(restingUntil: date(9, 32), since: date(9, 30)), usual: [600, 610, 620])
        let data = try #require(WatchGlanceStore.encode(g))
        #expect(WatchGlanceStore.decode(data) == g)
        #expect(!WatchGlanceStore.save(g), "Sin el grupo en el Info.plist no guarda (y no truena)")
    }
}

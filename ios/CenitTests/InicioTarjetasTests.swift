import Testing
import Foundation
import SwiftUI
import SwiftData
import CenitCore
import CenitDesign
import CenitMotion
@testable import Cenit

/// La parte de arriba del Inicio: una tarjeta por entrenamiento.
@MainActor
private func day(_ day: Int, month: Int = 12, hour: Int = 9) -> Date {
    WeekPlan.calendar.date(from: DateComponents(year: 2026, month: month, day: day, hour: hour))!
}

@MainActor
private func likeHis(today: Date) throws -> ModelContext {
    let context = ModelContext(try CenitSchema.makeContainer(inMemory: true))
    try Seed.run(in: context, now: day(27))
    HoyDemo.restToday(context: context, today: day(27))
    try context.save()
    return context
}

@MainActor
private func deck(_ context: ModelContext, _ now: Date) -> HoyDeckWeek {
    HoyDeckWeek(now: .load(in: context, now: now), next: .load(in: context, now: now, weekOffset: 1))
}

/// Qué rutina toca cada día de las dos semanas, de hoy en adelante.
@MainActor
private func ahead(_ week: HoyDeckWeek) -> [String: Int] {
    (week.now.days + week.next.days).filter { [.today, .planned].contains($0.kind) }.compactMap(\.routineKey).reduce(into: [:]) { $0[$1, default: 0] += 1 }
}

/// Termina `key` en ese momento: todas sus series, o solo una si la dejaste a la mitad (el programa no la cuenta).
@MainActor
private func train(_ key: String, at date: Date, whole: Bool = true, in context: ModelContext) throws {
    let routine = try #require(try context.fetch(FetchDescriptor<Routine>(predicate: #Predicate { $0.key == key })).first)
    let model = SessionModel(routine: routine, context: context, clock: TestClock(date))
    let count = whole ? model.progress.total : 1
    for _ in 0..<count where !model.isFinished {
        model.primaryAction()
        if model.isResting { model.endRest(ready: false) }
    }
    if !model.isFinished { model.finish() }
    try context.save()
}

// MARK: - Qué tarjetas hay

@MainActor
@Suite("Inicio: qué tarjetas hay")
struct InicioTarjetasTests {
    @Test("Al cambiar de ancho se conserva el primer día visible aunque no se haya tocado")
    func reelAcrossWidths() {
        var frame = ReelFrame()
        #expect(frame.leadingDay(selected: 0, first: -3, last: 4) == 21)
        for width: CGFloat in [320, 680, 320] {
            frame.width = width
            frame.x = frame.pitch * 9.02
            #expect(frame.leadingDay(selected: 0, first: -3, last: 4) == 9)
            frame.x = frame.pitch * 52
            #expect(frame.leadingDay(selected: 0, first: -3, last: 4) == 49)
        }
    }


    @Test("Cada marca se calcula una vez por día y contenido")
    func marksByDay() throws {
        let week = deck(try likeHis(today: day(27)), day(27))
        let slots = week.slots
        for _ in 0..<5 {
            for slot in slots {
                _ = HoyTop.mark(slot, week: week, session: nil)
                _ = HoyTop.ink(slot, week: week, session: nil, broke: false)
            }
        }
        #expect(week.now.labels.marks.count == slots.count)
        #expect(week.now.labels.inks.count == slots.count)
        var changed = try #require(slots.first)
        changed.day.kind = changed.day.kind == .rest ? .planned : .rest
        _ = HoyTop.mark(changed, week: week, session: nil)
        #expect(week.now.labels.marks.count == slots.count + 1)
    }


    @Test("Domingo de descanso sin nada por delante: hoy y lo que viene, en orden y sin repetir")
    func restSunday() throws {
        let week = deck(try likeHis(today: day(27)), day(27))
        let slots = week.slots
        #expect(slots.first == week.todaySlot)
        #expect(slots.first?.day.kind == .rest)
        #expect(slots.count == 5)
        #expect(slots.dropFirst().allSatisfy { $0.day.kind == .planned && $0.week == 1 })
        #expect(slots.map(\.id) == slots.map(\.id).sorted())
        #expect(week.when(slots[1].day) == "Mañana")
    }

    @Test("Con algo por delante, la semana entera: lo hecho, hoy y lo planeado; los descansos no tienen tarjeta")
    func trainingWeek() throws {
        let week = deck(try makeContext(), canvasToday)
        #expect(week.slots.map(\.day.kind) == [.done, .done, .done, .today, .planned])
        #expect(week.slots.allSatisfy { $0.week == 0 })
        #expect(week.slots.first?.day.pastSets ?? 0 > 0, "Lo hecho dice sus series")
    }

    @Test("Al traer la de mañana a un domingo de descanso, las demás siguen a la vista; mañana ya no la repite")
    func broughtFromNextWeek() throws {
        let context = try likeHis(today: day(27))
        let before = deck(context, day(27)), tomorrow = before.slots[1]
        _ = try #require(DaySwap.bringToToday(tomorrow.day.routineKey ?? "", from: tomorrow.day.date, now: day(27), in: context))
        let after = deck(context, day(27))
        #expect(after.today.routineKey == tomorrow.day.routineKey)
        #expect(after.slots.map(\.day.routineKey) == [tomorrow.day.routineKey] + before.slots.dropFirst(2).map(\.day.routineKey))
    }

    @Test("Un descanso elegido en la semana entra en su fecha")
    func chosenRest() throws {
        let week = deck(try makeContext(), canvasToday)
        let friday = HoySlot(day: week.now.days[4], week: 0, index: 4)
        #expect(friday.day.kind == .rest)
        let slots = week.slots(with: friday)
        #expect(slots.count == week.slots.count + 1)
        #expect(slots.firstIndex(of: friday) == 4)
        #expect(week.slots(with: week.todaySlot) == week.slots)
    }

    @Test("La foto del descanso y las tarjetas de otro día no llevan marco; lo hecho no ofrece hacerse hoy")
    func offers() throws {
        let week = deck(try makeContext(), canvasToday)
        #expect(week.slots.filter(week.canDoToday).map(\.day.kind) == [.planned])
        let context = try makeContext()
        try train(Seed.pushKey, at: canvasToday.addingTimeInterval(-7_200), in: context)
        let done = deck(context, canvasToday)
        #expect(done.today.isDoneToday)
        #expect(done.slots.filter(done.canDoToday).isEmpty, "Si hoy ya entrenaste, no se ofrece «Hacerla hoy»")
    }
}

// MARK: - Dónde va cada tarjeta

@Suite("Inicio: el mazo")
struct InicioMazoTests {
    private func pose(_ index: Int, at position: CGFloat, of count: Int, card: CGFloat = 300) -> HoyCardPose {
        let end = CGFloat(count - 1), inside = min(max(position, 0), end)
        return HoyCardPose(ahead: CGFloat(index) - inside, left: end - inside, over: position - inside,
                           place: count < 2 ? .only : index == count - 1 ? .last : index == count - 2 ? .nextToLast : .inner, card: card)
    }

    @Test("Parado, una va entera y la que sigue se asoma con su hueco; al final, la penúltima se asoma a la izquierda")
    func resting() {
        for front in 0..<4 {
            let poses = (0..<5).map { pose($0, at: CGFloat(front), of: 5) }
            #expect(poses.map(\.open) == (0..<5).map { $0 == front ? 1 : 0 })
            #expect(poses[front].x == 0)
            #expect(poses[front + 1].x == 300 + HoyCardPose.gap)
            #expect(poses[front + 1].opacity == 1)
        }
        let last = (0..<5).map { pose($0, at: 4, of: 5) }
        #expect(last[3].x == 0 && last[3].open == 0 && last[3].opacity == 1)
        #expect(last[4].x == HoyCardPose.peek + HoyCardPose.gap && last[4].open == 1)
        #expect(last[2].opacity < 0.001)
        #expect(pose(0, at: 0, of: 1).open == 1)
    }

    @Test("Nada brinca en ningún punto del recorrido", arguments: [2, 3, 5, 7])
    func continuous(count: Int) {
        let step: CGFloat = 0.01
        for index in 0..<count {
            var before = pose(index, at: -0.5, of: count)
            for tick in 1...Int((CGFloat(count) + 0.0) / step) {
                let now = pose(index, at: -0.5 + CGFloat(tick) * step, of: count)
                #expect(abs(now.open - before.open) <= step * 1.01)
                #expect(abs(now.x - before.x) <= 340 * step * 1.5)
                #expect(abs(now.opacity - before.opacity) <= 0.03)
                before = now
            }
        }
    }

    @Test("Las dos que se ven nunca se enciman")
    func neverOverlap() {
        for tick in 0...400 {
            let position = CGFloat(tick) / 100
            let left = min(Int(position), 3), a = pose(left, at: position, of: 5), b = pose(left + 1, at: position, of: 5)
            guard a.opacity > 0.5 else { continue }
            #expect(a.x + a.width(card: 300) <= b.x + 1, "en \(position)")
        }
    }

    @Test("Soltar va a la más cercana, nunca salta más de una, y en las orillas cede")
    @MainActor func landing() {
        #expect(HoyDeckMotion.landing(at: 1, drag: 0.4, velocity: 0, count: 5) == 1)
        // Con Reducir movimiento, el mazo que se va se funde donde lo soltó el dedo; el que llega ya está en su lugar.
        let motion = HoyDeckMotion()
        motion.drag = 0.6
        motion.shown.drag = 0.6
        motion.leave(1)
        motion.drag = 0
        #expect(motion.drag(at: 1) == 0.6 && motion.drag(at: 2) == 0)
        #expect(motion.shown.drag == 0, "La que llega se agarraría desde donde se soltó la otra")
        #expect(HoyDeckMotion.landing(at: 1, drag: 0.6, velocity: 0, count: 5) == 2)
        #expect(HoyDeckMotion.landing(at: 1, drag: 0.1, velocity: 3, count: 5) == 2, "Un toque rápido basta")
        #expect(HoyDeckMotion.landing(at: 1, drag: 0.9, velocity: 20, count: 5) == 2)
        #expect(HoyDeckMotion.landing(at: 0, drag: -0.3, velocity: -9, count: 5) == 0)
        #expect(HoyDeckMotion.landing(at: 4, drag: 0.9, velocity: 9, count: 5) == 4)
        #expect(abs(HoyDeckMotion.pull(at: 0, drag: -1, count: 5) + 0.35) < 0.001)
        #expect(abs(HoyDeckMotion.pull(at: 4, drag: 1, count: 5) - 0.35) < 0.001)
        #expect(HoyDeckMotion.pull(at: 1, drag: 0.7, count: 5) == 0.7)
    }

    @Test("«Tu peso» no espera a Salud: enseguida si nunca lo tuvo, y a más tardar en 2 segundos")
    func weightDoesNotWait() {
        #expect(BodyWeightWait.patience(known: false) <= .milliseconds(300))
        #expect(BodyWeightWait.patience(known: true) > .seconds(1) && BodyWeightWait.patience(known: true) <= .seconds(2))
    }

    @Test("La imagen de una tarjeta se dibuja en un solo lugar, que recibe cuánto va abierta")
    func oneArt() throws {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().appending(path: "Cenit/Features/Hoy")
        let deck = try String(contentsOf: root.appending(path: "InicioMazo.swift"), encoding: .utf8)
        let cards = try String(contentsOf: root.appending(path: "InicioArriba.swift"), encoding: .utf8)
        #expect(deck.components(separatedBy: "HoyCardArt(picture: look.art, open: pose.open, ").count == 2)
        #expect(!cards.contains("Image(\""))
        #expect(!cards.contains(".resizable()"))
    }
}

// MARK: - Hacerla hoy

@MainActor
@Suite("Inicio: hacerla hoy no pierde ni repite nada")
struct HacerlaHoyTests {
    private func bring(_ slot: HoySlot, now: Date, in context: ModelContext) throws -> DaySwap.Today {
        let key = try #require(slot.day.routineKey)
        return try #require(DaySwap.bringToToday(key, from: slot.day.date, now: now, in: context))
    }

    @Test("Hoy descanso: la de otro día de esta semana pasa a hoy, su día queda libre y Deshacer la regresa")
    func fromThisWeek() throws {
        let context = try likeHis(today: day(27))
        let friday = day(25), before = deck(context, friday)
        #expect(before.today.kind == .rest)
        let saturday = try #require(before.slots.first { $0.week == 0 && $0.day.kind == .planned })
        let done = try bring(saturday, now: friday, in: context)
        let after = deck(context, friday)
        #expect(done.moved == nil)
        #expect(after.today.routineKey == saturday.day.routineKey)
        #expect(after.now.days[saturday.index].kind == .rest)
        #expect(ahead(after) == ahead(before))
        DaySwap.undo(done.swaps, in: context)
        #expect(deck(context, friday).now.days == before.now.days)
        #expect(try context.fetchCount(FetchDescriptor<DaySwap>()) == 0)
    }

    @Test("Hoy ya tenía rutina: las dos cambian de lugar")
    func swapsWithToday() throws {
        let context = try likeHis(today: day(27))
        let thursday = day(24), before = deck(context, thursday)
        let mine = try #require(before.today.routineKey), saturday = try #require(before.slots.first { $0.day.kind == .planned })
        let done = try bring(saturday, now: thursday, in: context)
        let after = deck(context, thursday)
        #expect(done.moved?.routine.key == mine)
        #expect(after.today.routineKey == saturday.day.routineKey)
        #expect(after.now.days[saturday.index].routineKey == mine)
        #expect(ahead(after) == ahead(before))
    }

    @Test("Domingo: la del lunes que viene pasa a hoy y no se repite mañana; las demás siguen en su día")
    func fromNextWeek() throws {
        let context = try likeHis(today: day(27))
        let before = deck(context, day(27)), monday = before.slots[1]
        let key = try #require(monday.day.routineKey)
        _ = try bring(monday, now: day(27), in: context)
        let after = deck(context, day(27))
        #expect(after.today.routineKey == key && after.today.kind == .today)
        #expect(after.next.days[monday.index].kind == .rest)
        #expect(ahead(after) == ahead(before))
        #expect(after.next.days.dropFirst().map(\.routineKey) == before.next.days.dropFirst().map(\.routineKey))

        // La hiciste: el lunes no se repite, ni el lunes mismo ni ningún otro día de esa semana.
        try train(key, at: day(27, hour: 10), in: context)
        for date in [day(27, hour: 20), day(28), day(30)] {
            let later = deck(context, date), week = date < day(28, hour: 0) ? later.next : later.now
            #expect(week.days[0].kind == .rest, "\(date)")
        }
        // La semana de después vuelve a la normalidad.
        #expect(deck(context, day(28)).next.days[0].routineKey == key)
    }

    @Test("Domingo: la trajiste a hoy y no la hiciste; el lunes te sigue esperando")
    func broughtButNotDone() throws {
        let context = try likeHis(today: day(27))
        let monday = deck(context, day(27)).slots[1]
        _ = try bring(monday, now: day(27), in: context)
        let next = deck(context, day(28))
        #expect(next.today.routineKey == monday.day.routineKey && next.today.kind == .today)
    }

    @Test("Domingo: la trajiste y luego escogiste otra, o mejor descanso: regresa a su día")
    func changedMind() throws {
        let context = try likeHis(today: day(27))
        let before = deck(context, day(27)), monday = before.slots[1], other = try #require(before.slots[2].day.routineKey)
        _ = try bring(monday, now: day(27), in: context)
        DaySwap.assign(weekStart: before.now.weekStart, weekday: 7, routineKey: other, in: context)
        let changed = deck(context, day(27))
        #expect(changed.today.routineKey == other)
        #expect(changed.next.days[0].routineKey == monday.day.routineKey)
        DaySwap.restToday(now: day(27), in: context)
        #expect(deck(context, day(27)).now.days == before.now.days)
        #expect(deck(context, day(27)).next.days == before.next.days)
        #expect(try context.fetchCount(FetchDescriptor<DaySwap>()) == 0)
    }

    @Test("Traer de la semana que viene cuando hoy ya tenía rutina: la de hoy se va a ese día")
    func fromNextWeekWithTodayTaken() throws {
        let context = try likeHis(today: day(27))
        let saturday = day(26), before = deck(context, saturday), mine = try #require(before.today.routineKey)
        let monday = HoySlot(day: before.next.days[0], week: 1, index: 0), key = try #require(monday.day.routineKey)
        #expect(before.canDoToday(monday))
        let done = try bring(monday, now: saturday, in: context)
        #expect(done.moved?.routine.key == mine)
        #expect(ahead(deck(context, saturday)) == ahead(before))
        try train(key, at: saturday, in: context)
        #expect(deck(context, day(28)).today.routineKey == mine, "La que hoy tenías te espera el lunes")
    }

    @Test("Si hoy ya entrenaste o ese día ya cambió, no hace nada")
    func revalidates() throws {
        let context = try likeHis(today: day(27))
        let monday = deck(context, day(27)).slots[1], key = try #require(monday.day.routineKey)
        #expect(DaySwap.bringToToday(key, from: day(29), now: day(27), in: context) == nil)
        try train(Seed.legsKey, at: day(27, hour: 8), in: context)
        #expect(DaySwap.bringToToday(key, from: monday.day.date, now: day(27), in: context) == nil)
        #expect(try context.fetchCount(FetchDescriptor<DaySwap>()) == 0)
    }

    @Test("El respaldo conserva lo que hiciste con «Hacerla hoy»")
    func survivesBackup() throws {
        let context = try likeHis(today: day(27))
        _ = try bring(deck(context, day(27)).slots[1], now: day(27), in: context)
        let expected = deck(context, day(27))
        let other = ModelContext(try CenitSchema.makeContainer(inMemory: true))
        Seed.catalog(in: other)
        LibraryCatalog.ensure(in: other)
        try BackupRestore.apply(try CenitBackup.read(try BackupExport.make(from: context, now: day(27)).encoded()), to: other)
        let restored = deck(other, day(27))
        #expect(restored.now.days.map(\.routineKey) == expected.now.days.map(\.routineKey))
        #expect(restored.next.days.map(\.routineKey) == expected.next.days.map(\.routineKey))
    }

    // MARK: Con un programa

    /// Empuje, tirón y pierna en lunes, miércoles y viernes (o como los ponga el programa).
    private func program(_ start: Date) throws -> (ModelContext, Set<String>) {
        let context = try makeContext()
        for routine in try context.fetch(FetchDescriptor<Routine>()) { routine.weekdays = [] }
        ProgramStore.start(RetiredPrograms.pushPullLegs, context: context, now: start)
        let keys = Set(try #require(ProgramStore.active(in: context)?.program).days.compactMap(\.routineKey))
        return (context, keys)
    }

    /// Fecha → rutina, de lo que falta y de lo que ya se hizo, en las dos semanas.
    private func plan(_ week: HoyDeckWeek) -> [String?] { (week.now.days + week.next.days).map(\.routineKey) }

    @Test("Con programa: traer cualquier día a hoy, hacerlo y seguir; en la semana salen todas, una vez cada una")
    func programWeek() throws {
        // 9 de noviembre de 2026 es lunes.
        let start = day(9, month: 11)
        for today in 0..<7 {
            for target in today + 1..<7 {
                let (context, keys) = try program(start)
                let now = day(9 + today, month: 11), before = deck(context, now)
                let slot = HoySlot(day: before.now.days[target], week: 0, index: target)
                guard slot.day.kind == .planned, let key = slot.day.routineKey else { continue }
                let expected = Set(before.now.days.dropFirst(today).compactMap(\.routineKey))
                _ = try bring(slot, now: now, in: context)
                func check(_ week: HoyDeckWeek, _ moment: String) {
                    let shown = week.now.days.dropFirst(today).filter { $0.kind != .missed }.compactMap(\.routineKey)
                    #expect(Set(shown).count == shown.count, "Hoy \(today), traída \(target), \(moment): se repite \(shown)")
                    #expect(Set(shown) == expected, "Hoy \(today), traída \(target), \(moment): \(shown) contra \(expected)")
                }
                check(deck(context, now), "al traerla")
                #expect(deck(context, now).today.routineKey == key)
                try train(key, at: now, in: context)
                check(deck(context, now.addingTimeInterval(7_200)), "hecha")
                check(deck(context, day(9 + min(6, today + 1), month: 11)), "al día siguiente")
                #expect(expected.isSubset(of: keys))
            }
        }
    }

    @Test("Con programa: la trajiste a hoy y la dejaste a la mitad; las demás no se pierden")
    func programHalfDone() throws {
        let start = day(9, month: 11), (context, _) = try program(start)
        let before = deck(context, start), expected = Set(before.now.days.compactMap(\.routineKey))
        let tuesday = HoySlot(day: before.now.days[1], week: 0, index: 1), key = try #require(tuesday.day.routineKey)
        _ = try bring(tuesday, now: start, in: context)
        try train(key, at: start, whole: false, in: context)
        for date in [start.addingTimeInterval(7_200), day(10, month: 11)] {
            #expect(Set(deck(context, date).now.days.compactMap(\.routineKey)) == expected, "\(date)")
        }
    }

    @Test("Con programa, semana cumplida: el domingo adelantas la del lunes y la semana que viene no la repite ni pierde otra")
    func programNextWeek() throws {
        let start = day(9, month: 11)
        let (context, keys) = try program(start)
        for offset in 0..<6 {
            let now = day(9 + offset, month: 11)
            if let key = deck(context, now).today.routineKey, !deck(context, now).today.isDoneToday { try train(key, at: now, in: context) }
        }
        let sunday = day(15, month: 11), before = deck(context, sunday)
        let first = try #require(before.next.days.indices.first { before.next.days[$0].kind == .planned })
        let slot = HoySlot(day: before.next.days[first], week: 1, index: first), key = try #require(slot.day.routineKey)
        try #require(before.today.kind == .rest)
        _ = try bring(slot, now: sunday, in: context)
        let after = deck(context, sunday)
        #expect(after.today.routineKey == key)
        #expect(!after.next.days.compactMap(\.routineKey).contains(key), "Se repite: \(after.next.days.map(\.routineKey))")
        try train(key, at: sunday, in: context)
        for date in [sunday.addingTimeInterval(7_200), day(16, month: 11)] {
            let later = deck(context, date), week = date < day(16, month: 11, hour: 0) ? later.next : later.now
            let shown = week.days.compactMap(\.routineKey)
            #expect(Set(shown) == keys.subtracting([key]) && shown.count == Set(shown).count, "\(date): \(shown)")
        }
    }
}

// MARK: - Descartar

@MainActor
@Suite("Inicio: descartar el entrenamiento abierto")
struct DescartarInicioTests {
    private func open(in context: ModelContext, sets: Int) throws -> SessionModel {
        let routine = try #require(try context.fetch(FetchDescriptor<Routine>()).first { $0.key == Seed.pushKey })
        let model = SessionModel(routine: routine, context: context, clock: TestClock(canvasToday))
        for _ in 0..<sets {
            model.primaryAction()
            if model.isResting { model.endRest(ready: false) }
        }
        return model
    }

    @Test("Dice cuántas series se borran, y si el reloj está lejos, qué pasa con las que no han llegado")
    func words() {
        #expect(HoyDiscardSheet.message(sets: 7, logged: true, watchAway: false) == "Se borran las 7 series que ya hiciste. No se puede deshacer.")
        #expect(HoyDiscardSheet.message(sets: 1, logged: true, watchAway: false) == "Se borra la serie que ya hiciste. No se puede deshacer.")
        #expect(HoyDiscardSheet.message(sets: 0, logged: false, watchAway: false).contains("sin series no cuenta"))
        #expect(HoyDiscardSheet.message(sets: 7, logged: true, watchAway: true).contains("si seguiste entrenando allá, eso sí se guarda"))
    }

    @Test("La luz del fondo es la del entrenamiento abierto, aunque hoy tocara otra cosa o descanso")
    func lightFollowsTheOpenWorkout() throws {
        for (context, now) in [(try makeContext(), canvasToday), (try likeHis(today: day(27)), day(27))] {
            let week = deck(context, now), today = week.todaySlot, planned = week.color(today)
            let routine = try #require(try context.fetch(FetchDescriptor<Routine>()).first { $0.trainingType.color != planned })
            let model = SessionModel(routine: routine, context: context, clock: TestClock(now))
            #expect(week.color(today, session: model) == model.type.color && model.type.color != planned)
            for other in week.slots where other != today { #expect(week.color(other, session: model) == week.color(other)) }
            model.discard()
            #expect(week.color(today, session: model) == planned, "Al descartar regresa la de hoy")
        }
    }

    @Test("Descartar borra ese entrenamiento y nada más: el historial, sus series y la semana quedan igual")
    func onlyThatWorkout() throws {
        let context = try makeContext()
        func finished() throws -> [Date: Int] {
            Dictionary(uniqueKeysWithValues: try context.fetch(FetchDescriptor<Workout>()).filter { $0.endedAt != nil }.map { ($0.startedAt, $0.sortedSets.count) })
        }
        let history = try finished(), week = HoyData.load(in: context, now: canvasToday).days, all = try context.fetchCount(FetchDescriptor<WorkoutSet>())
        let model = try open(in: context, sets: 3)
        #expect(model.progress.done == 3)
        #expect(try context.fetchCount(FetchDescriptor<WorkoutSet>()) == all + 3)
        model.discard()
        #expect(try finished() == history)
        #expect(try context.fetchCount(FetchDescriptor<WorkoutSet>()) == all)
        #expect(try context.fetch(FetchDescriptor<Workout>()).allSatisfy { $0.endedAt != nil }, "No queda abierto")
        #expect(HoyData.load(in: context, now: canvasToday).days == week)
    }

    @Test("Descartar aquí no pierde lo que el reloj hizo lejos: al volver entra como su propio entrenamiento, sin tocar los demás")
    func whatTheWatchDidStays() throws {
        let context = try makeContext()
        let before = try context.fetch(FetchDescriptor<Workout>()).count
        try open(in: context, sets: 2).discard()
        #expect(try context.fetch(FetchDescriptor<Workout>()).count == before)
        let plan = WatchPlanBuilder.plan(context: context, now: canvasToday), start = canvasToday.addingTimeInterval(600)
        var watch = OfflineWorkout(routine: try #require(plan.today), unit: plan.unit, startedAt: start)
        for turn in 1...3 { watch.complete(source: .manual, at: start.addingTimeInterval(TimeInterval(60 * turn))) }
        for log in watch.session.logs {
            let item = try #require(watch.item(for: log.ref))
            #expect(WatchOfflineImporter.apply(item, context: context) != .failed)
        }
        let workouts = try context.fetch(FetchDescriptor<Workout>())
        #expect(workouts.count == before + 1)
        #expect(workouts.first { $0.startedAt == start }?.sortedSets.count == 3)
    }

    @Test("Una sesión de cualquier rutina, y también libre, se ve en la tarjeta de hoy con lo que llevas")
    func placeInWords() throws {
        let model = try open(in: try makeContext(), sets: 2)
        let name = try #require(model.currentExercise?.name)
        #expect(HoySessionWords.place(model, now: canvasToday).contains(name))
        #expect(HoySessionWords.place(model, now: canvasToday.addingTimeInterval(4 * 3_600)) == "Te quedaste en \(name)")
        #expect(HoySessionWords.moment(model, now: canvasToday.addingTimeInterval(4 * 3_600)).contains("A medias"))
    }
}

// MARK: - Lo que lee VoiceOver

@MainActor
@Suite("Inicio: lo que lee VoiceOver en las tarjetas")
struct InicioVozTests {
    private struct Slot: Identifiable { let id: String }

    /// Todo lo que VoiceOver alcanza, en su orden.
    private func spoken(_ element: Any) -> [String] {
        guard let object = element as? NSObject else { return [] }
        // SwiftUI entrega también lo escondido, con su marca: VoiceOver se lo salta y la herramienta de pruebas no.
        if object.accessibilityElementsHidden || (object as? UIView)?.isHidden == true { return [] }
        if object.isAccessibilityElement { return [object.accessibilityLabel ?? ""] }
        if let children = object.accessibilityElements, !children.isEmpty { return children.flatMap(spoken) }
        let count = object.accessibilityElementCount()
        if count != NSNotFound, count > 0 { return (0..<count).compactMap { object.accessibilityElement(at: $0) }.flatMap(spoken) }
        return (object as? UIView)?.subviews.flatMap(spoken) ?? []
    }

    /// SwiftUI no arma lo que lee VoiceOver hasta que alguien lo pide: aquí se enciende como si VoiceOver estuviera prendido.
    private func turnOnVoice(_ on: Bool) throws {
        let library = try #require(dlopen("/usr/lib/libAccessibility.dylib", RTLD_NOW))
        let symbol = try #require(dlsym(library, "_AXSApplicationAccessibilitySetEnabled"))
        unsafeBitCast(symbol, to: (@convention(c) (Int32) -> Void).self)(on ? 1 : 0)
    }

    @Test("La de enfrente se lee completa; de la que se asoma, solo su día y su rutina; las demás, nada")
    func onlyTheFront() throws {
        try turnOnVoice(true)
        defer { try? turnOnVoice(false) }
        let slots = ["Uno", "Dos", "Tres"].map(Slot.init)
        let deck = HoyDeck(slots: slots, settled: 0, motion: HoyDeckMotion(), look: { slot in
            HoyCardLook(art: .init(layers: ["descanso-1"]), label: "Lun", spoken: "Trae \(slot.id)", opens: "Abrir \(slot.id)")
        }, zooms: { _ in false }, onSelect: { _ in }, onPhoto: { _ in }, menu: { _ in EmptyView() }) { slot in
            VStack { Text(verbatim: "Palabras \(slot.id)"); Text(verbatim: "Adorno").accessibilityHidden(true); Button("Empezar \(slot.id)") {} }
        }
        let said = try read(deck)
        #expect(Set(said) == ["Palabras Uno", "Empezar Uno", "Abrir Uno", "Trae Dos"], "\(said)")
    }

    private func read(_ view: some View) throws -> [String] {
        let scene = try #require(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        let host = UIHostingController(rootView: view), window = UIWindow(windowScene: scene)
        window.frame = CGRect(x: 0, y: 0, width: 390, height: 400)
        window.rootViewController = host
        window.isHidden = false
        host.view.layoutIfNeeded()
        RunLoop.main.run(until: Date().addingTimeInterval(0.5))
        defer { window.isHidden = true }
        return spoken(host.view as Any)
    }

    @Test("Los círculos de la semana se leen con hoy enfrente; apagados, ninguno", arguments: [true, false])
    func marksOnlyWhenTheyShow(isLive: Bool) throws {
        try turnOnVoice(true)
        defer { try? turnOnVoice(false) }
        let marks = HoyMarks(slots: ["Uno", "Dos"].map(Slot.init), at: 0, step: 24, isLive: isLive, motion: HoyDeckMotion(),
                             mark: { .init(color: .green, style: .done, letter: "L", spoken: $0.id) }, onSelect: { _ in })
        let said = try read(marks)
        #expect(said == (isLive ? ["Uno", "Dos"] : []), "\(said)")
    }

    private struct LastIsToday: View {
        @Namespace private var zoom
        var body: some View {
            HoyDeck(slots: ["Ayer", "Hoy"].map(Slot.init), settled: 1, motion: HoyDeckMotion(), look: { slot in
                HoyCardLook(art: .init(layers: []), frame: slot.id == "Hoy" ? .green : nil, label: slot.id, spoken: slot.id)
            }, zooms: { $0.id == "Hoy" }, onSelect: { _ in }, onPhoto: { _ in }, menu: { _ in EmptyView() }) { _ in Color.clear }
                .environment(\.sessionZoom, zoom)
        }
    }

    /// Con hoy al final de la semana, su tarjeta salía cortada; el sistema recortaba el origen del zoom.
    @Test("Si la de hoy es la última, se ve completa hasta su orilla derecha")
    func lastCardIsWhole() throws {
        let scene = try #require(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        let host = UIHostingController(rootView: LastIsToday()), window = UIWindow(windowScene: scene)
        window.frame = CGRect(x: 0, y: 0, width: 390, height: 500)
        window.rootViewController = host
        window.isHidden = false
        host.view.layoutIfNeeded()
        RunLoop.main.run(until: Date().addingTimeInterval(0.5))
        defer { window.isHidden = true }
        let image = UIGraphicsImageRenderer(bounds: host.view.bounds).image { _ in host.view.drawHierarchy(in: host.view.bounds, afterScreenUpdates: true) }
        let strip = try #require(image.cgImage?.cropping(to: CGRect(x: (390 - 12) * image.scale, y: 250 * image.scale, width: 12 * image.scale, height: 1)))
        var pixels = [UInt8](repeating: 0, count: strip.width * 4)
        let context = try #require(CGContext(data: &pixels, width: strip.width, height: 1, bitsPerComponent: 8, bytesPerRow: strip.width * 4,
                                             space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        context.draw(strip, in: CGRect(x: 0, y: 0, width: strip.width, height: 1))
        #expect(stride(from: 0, to: pixels.count, by: 4).contains { pixels[$0 + 1] > 150 && pixels[$0] < 120 }, "No se ve su marco en la orilla")
    }
}

/// Los números sobre la gráfica de la hoja de una marca: completos, dentro del margen y sin encimarse, también en libras.
@MainActor
@Suite("Los números de la gráfica de una marca")
struct InicioGraficaNumerosTests {
    /// De la hoja en un iPhone de 375 a la del Duo abierto, con medios pixeles de por medio.
    private static let widths = Array(stride(from: CGFloat(350), through: 640, by: 11.37))
    private static let height: CGFloat = 176

    private static func size(_ text: String) -> CGSize {
        let font = UIFont.monospacedDigitSystemFont(ofSize: UIFont.preferredFont(forTextStyle: .footnote).pointSize, weight: .semibold)
        return (text as NSString).size(withAttributes: [.font: font])
    }

    /// Cuatro récords seguidos y lo de hoy muy cerca del último: el caso más apretado.
    private static func wanted(_ texts: [String], width: CGFloat, today: Bool) -> [HoyChartNumbers.Wanted] {
        let left: CGFloat = 24, right = width - 34, last = today ? right - 9 : right
        let dots = texts.indices.map { index in
            let place = CGFloat(index) / CGFloat(max(1, texts.count - 1))
            return CGPoint(x: left + (last - left) * place, y: 140 - 106 * place * place)
        }
        let records = zip(texts, dots).reversed().enumerated().map { HoyChartNumbers.Wanted(text: $1.0, dot: $1.1, isGold: $0 == 0) }
        return (today ? [HoyChartNumbers.Wanted(text: texts[texts.count - 1], dot: CGPoint(x: right, y: 34))] : []) + records
    }

    private static func line(_ wanted: [HoyChartNumbers.Wanted]) -> [CGPoint] { wanted.map(\.dot).sorted { $0.x < $1.x } }

    @Test("Ninguno sale del margen ni se encima, ni con «1,102.3»", arguments: [["1,064.8", "1,075.9", "1,091.3", "1,102.3"], ["264.6", "270.1", "275.6", "286.6"], ["120", "122.5", "125", "130"]], [false, true])
    func inPlace(_ texts: [String], _ today: Bool) throws {
        for width in Self.widths {
            let wanted = Self.wanted(texts, width: width, today: today), sizes = wanted.map { Self.size($0.text) }
            let places = HoyChartNumbers.places(wanted, sizes: sizes, line: Self.line(wanted), width: width)
            _ = try #require(places.first ?? nil, "El más importante siempre se escribe")
            let shown = zip(places, sizes).compactMap { place, size in place.map { ($0, size) } }
            for (index, one) in shown.enumerated() {
                #expect(one.0.width >= one.1.width, "Más angosto que su texto")
                #expect(one.0.minX >= HoyChart.bleed - 0.01 && one.0.maxX <= width - HoyChart.bleed + 0.01 && one.0.minY >= 0, "Se sale a \(width): \(one.0)")
                for other in shown[(index + 1)...] { #expect(!one.0.insetBy(dx: -HoyChartNumbers.gap + 0.01, dy: 0).intersects(other.0), "Se enciman a \(width)") }
            }
            if !today { #expect(shown.count == texts.count, "A \(width) falta un número que sí cabía: \(shown.count)") }
        }
    }

    /// Cortado, «286.6» se escribe «286…»: el último lugar se queda sin tinta en su mitad de arriba.
    @Test("Se dibuja completo caiga donde caiga", arguments: ["286.6", "275.6", "1,102.3"])
    func drawnWhole(_ text: String) throws {
        let size = Self.size(text), canvas = CGSize(width: 160, height: 80)
        for step in 0..<24 {
            let dot = CGPoint(x: 80 + CGFloat(step) * 0.29, y: 60)
            let wanted = [HoyChartNumbers.Wanted(text: text, dot: dot)]
            let rect = try #require(HoyChartNumbers.places(wanted, sizes: [size], line: [], width: canvas.width).first ?? nil)
            let digit = Self.size("6").width
            #expect(try ink(HoyChartNumbers(wanted: wanted, line: []), canvas, CGRect(x: rect.maxX - digit, y: rect.minY, width: digit, height: rect.height / 2)), "A \(dot.x) falta el final de «\(text)»")
            #expect(try !ink(HoyChartNumbers(wanted: [.init(text: String(text.dropLast()) + "…", dot: dot)], line: []), canvas,
                             CGRect(x: rect.maxX - digit, y: rect.minY, width: digit, height: rect.height / 2)), "La medida no distingue un número cortado")
        }
    }

    private func ink(_ view: some View, _ canvas: CGSize, _ area: CGRect) throws -> Bool {
        let renderer = ImageRenderer(content: view.frame(width: canvas.width, height: canvas.height).environment(\.colorScheme, .dark))
        renderer.scale = 3
        let image = try #require(renderer.cgImage), width = image.width, height = image.height
        var pixels = [UInt8](repeating: 0, count: width * height * 4)
        let context = try #require(CGContext(data: &pixels, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4,
                                             space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
        for y in Int(area.minY * 3)..<Int(area.maxY * 3) { for x in Int(area.minX * 3)..<Int(area.maxX * 3) where pixels[(y * width + x) * 4 + 3] > 128 { return true } }
        return false
    }
}

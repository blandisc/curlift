import Testing
import Foundation
import SwiftUI
import SwiftData
import CenitCore
import CenitDesign
@testable import Cenit

/// Los dos modos del Inicio.
@MainActor
@Suite("Inicio: contraído y extendido")
struct InicioModosTests {
    private static let day: TimeInterval = 86_400

    private func panorama(_ context: ModelContext, now: Date = canvasToday, goal: Int = 5) throws -> HoyPanorama {
        let routines = try context.fetch(FetchDescriptor<Routine>(sortBy: [SortDescriptor(\.createdAt)]))
        let workouts = try context.fetch(FetchDescriptor<Workout>(sortBy: [SortDescriptor(\.startedAt)]))
        let data = HoyData(now: now, routines: routines, workouts: workouts), today = data.days[data.todayIndex]
        return HoyPanorama(now: now, routines: routines, workouts: workouts, progress: HoyProgress(now: now, routines: routines, workouts: workouts, goal: goal),
                           week: TrainingWeekData(now: now, routines: routines, workouts: workouts, goals: .init()), days: data.days,
                           reachable: HoyReachableRecord.pick(data: data, day: today, now: now))
    }

    @Test("Las líneas caben solas y juntas, sin contar la meta")
    func markFrames() {
        let sets: [[Double]] = [[0, -12.5], [40, 40], [100, 105], [-5, -20, -10], [-8]]
        let marks = sets.map { values in
            HoyLiftMark(id: "", name: "", short: "", type: .empuje,
                        points: values.map { .init(date: canvasToday, value: $0, said: "") }, possible: 500)
        }
        #expect(marks.map(\.spread) == [12.5, 1, 5, 15, 1])
        for mark in marks {
            for scale in [mark.spread, marks.map(\.spread).max() ?? 1] {
                for height: CGFloat in [13, 36, 42] {
                    let box = CGRect(x: 4, y: 6, width: 90, height: height)
                    let line = mark.lineFrame(in: box, scale: scale)
                    #expect(line.height / height <= 1 && line.minY >= box.minY && line.maxY <= box.maxY)
                    if mark.low == mark.points.map(\.value).max() { #expect(line.midY == box.midY) }
                }
            }
        }
    }

    // MARK: Dónde va cada tarjeta

    nonisolated private static let plans: [HoyZonePlan] = [(366.0, 1.0), (311, 1), (366, 1.5), (608, 1), (430, 1.2)].flatMap { size in
        [(4, 5, true), (1, 1, true), (0, 1, false), (4, 2, true)].map { counts in
            HoyZonePlan(width: size.0, unit: size.1, marks: counts.0, weeks: counts.1, hasSeries: counts.2, hasDone: counts.0 == 4)
        }
    }

    @Test("A ningún paso hay una tarjeta encima de otra, fuera de la pantalla ni sin tamaño", arguments: plans)
    func nothingOverlaps(plan: HoyZonePlan) {
        for step in 0...100 {
            let p = CGFloat(step) / 100, box = plan.boxes(p), seen = box.all
            for (index, one) in seen.enumerated() {
                #expect(one.width > 0 && one.height > 0 && one.minX >= -0.01 && one.maxX <= plan.width + 0.01, "\(p): \(one)")
                for other in seen.dropFirst(index + 1) {
                    let shared = one.intersection(other)
                    #expect(shared.isNull || shared.width < 0.5 || shared.height < 0.5, "\(p): \(one) y \(other)")
                }
            }
            #expect(box.height >= max(box.marks.maxY, box.week.maxY) - 0.01)
        }
    }

    @Test("Contraído son tres tercios de una franja; extendido, nada queda fuera del alto de la zona", arguments: plans)
    func ends(plan: HoyZonePlan) {
        let strip = plan.boxes(0), cards = plan.boxes(1)
        #expect(strip.height == plan.strip && abs(strip.marks.maxX - strip.week.minX) < 0.01 && abs(strip.week.maxX - strip.weight.minX) < 0.01)
        #expect(Set([strip.marks, strip.week, strip.weight].map(\.minY)) == [0])
        #expect(abs(cards.height - cards.history.maxY) < 0.01)
        #expect(plan.cellWidth > 0 && plan.cell(week: plan.weeks - 1, day: 6).maxX <= plan.width - HoyZonePlan.side + 0.01)
        #expect(plan.cell(week: plan.weeks - 1, day: 6).maxY <= plan.history - HoyZonePlan.side + 0.01)
    }

    @Test("Una traba no cuenta: las piezas salen con lo que le falta a la hoja", arguments: [0, 40, 100, 300, 1000])
    func retoma(ms: Int) {
        let elapsed = Double(ms) / 1000
        for step in stride(from: 0.0, through: 0.36, by: 0.04) {
            let shown = HoyPaneOpening.spring.value(target: 1.0, time: step) / HoyPaneOpening.spring.value(target: 1.0, time: HoyPaneOpening.duration)
            #expect(abs(HoyPaneOpening.drawn(at: shown) - step) < 0.005)
        }
        var clock = HoyPaneOpening.Clock()
        clock.advance(to: elapsed)
        #expect(clock.drawn <= 1.0 / 30)
        let previous = clock.drawn
        clock.advance(to: elapsed + 1.0 / 60)
        #expect(abs(clock.drawn - previous - 1.0 / 60) < 0.0001)
    }

    @Test func elUltimoTramoNoCambiaElAlto() throws {
        let pane = HoyPane(.history, from: nil, tile: "")
        let rows = Array(1...50)
        let title = HoyStageLayer.handleRoom + CenitButtonHeight.roundInRow
        for limit: CGFloat in [320, 700, 1024] {
            let first = pane.firstRows(rows, tallest: limit) { CGFloat($0 * 4) }
            let height = title + CGFloat(first.reduce(0, +) * 4)
            let last = try #require(first.last)
            #expect(first.count < rows.count && height >= limit)
            #expect(height - CGFloat(last * 4) < limit)
        }
        #expect(pane.firstRows([1], tallest: 700).count == 1)
        pane.showsTail = true
        #expect(pane.firstRows(rows, tallest: 700).count == rows.count)
    }

    @Test func agarrarAlRetomarYCerrar() throws {
        let stage = HoyStage(), board = HoyBoard()
        stage.resize(screen: CGSize(width: 390, height: 800), tallest: 700)
        board.tiles["peso"] = .init(rect: CGRect(x: 10, y: 300, width: 180, height: 100), radius: 16)
        stage.open(.weight, from: board, tile: "peso")
        let pane = try #require(stage.top)
        stage.launch(pane)
        pane.launchedAt = CACurrentMediaTime() - 1
        pane.shown.p = 0.04
        stage.measured(pane, height: 420)
        let turn = pane.turn
        // La medida pone en marcha las piezas. La meta y el cuadro visible
        // solo coinciden cuando el dedo detiene el viaje.
        #expect(pane.p == 1)
        #expect(pane.flight == 1)
        #expect(!pane.showsTail)
        #expect(pane.shown.p == 0.04)
        #expect(pane.shown.flight == 0)
        stage.hold(pane, 0)
        #expect(pane.turn > turn)
        #expect(pane.grab != nil)
        #expect(!pane.showsTail)
        #expect(pane.p == 0.04)
        #expect(pane.flight == 0)
        #expect(pane.pull == 0)
        stage.close(pane)
        stage.release(pane, velocity: -500)
        #expect(pane.isClosing && pane.grab == nil && pane.p == 0 && pane.flight == 0)
    }

    @Test func recuperarCancelaEmpezar() async throws {
        let stage = HoyStage(), board = HoyBoard()
        stage.resize(screen: CGSize(width: 390, height: 800), tallest: 700)
        stage.open(.routine("A"), from: board, tile: "A")
        let pane = try #require(stage.top)
        stage.measured(pane, height: 420)
        pane.shown.p = 1
        pane.shown.flight = 1
        var started = false
        stage.finish { started = true }
        stage.reopen(pane)
        #expect(stage.top === pane)
        stage.close(pane)
        pane.shown.p = 0
        pane.shown.flight = 0
        for _ in 0..<60 where !stage.panes.isEmpty { await HoyFrame.next() }
        #expect(stage.panes.isEmpty)
        #expect(!started)
    }

    @Test func detallesSinDesplazamiento() throws {
        let stage = HoyStage()
        stage.reduceMotion = true
        stage.resize(screen: CGSize(width: 390, height: 800), tallest: 700)
        stage.open(.weight, from: nil, tile: "peso")
        let parent = try #require(stage.top)
        stage.measured(parent, height: 360)
        stage.replace(.panel(.body), from: parent, rect: .zero)
        let pane = try #require(stage.top)
        #expect(pane.isDetail)
        stage.measured(pane, height: 420)
        #expect(pane.start == stage.end(pane))
        #expect(pane.journey == nil)
        stage.close(pane)
        #expect(pane.start == stage.end(pane))
    }

    @Test func cierreEnElPrimerCuadro() throws {
        let stage = HoyStage(), board = HoyBoard()
        stage.resize(screen: CGSize(width: 390, height: 800), tallest: 700)
        board.tiles["peso"] = .init(rect: CGRect(x: 10, y: 300, width: 180, height: 100), radius: 16)
        stage.open(.weight, from: board, tile: "peso")
        let pane = try #require(stage.top)
        stage.launch(pane)
        pane.launchedAt = CACurrentMediaTime() - 1
        stage.measured(pane, height: 420)
        stage.close(pane)
        let turn = pane.turn
        #expect(pane.isClosing && pane.p == 0 && pane.flight == 0)
        stage.reopen(pane)
        #expect(stage.top === pane && pane.turn > turn && pane.p == 1 && pane.flight == 1)
        pane.shown.p = 1
        pane.shown.flight = 0.75
        stage.close(pane)
        #expect(pane.isClosing && pane.p == 1 && pane.flight == 0.75)
        let gone = HoyPane(.weight, from: board, tile: "peso")
        gone.isClosing = true
        stage.reopen(gone)
        #expect(gone.isClosing && gone.p == 0)
    }

    @Test func reabrirDuranteLaMedida() throws {
        let stage = HoyStage(), board = HoyBoard()
        stage.resize(screen: CGSize(width: 390, height: 800), tallest: 700)
        board.tiles["peso"] = .init(rect: CGRect(x: 10, y: 300, width: 180, height: 100), radius: 16)
        stage.open(.weight, from: board, tile: "peso")
        let pane = try #require(stage.top)
        stage.launch(pane)
        pane.shown.p = 0.3
        stage.close(pane)
        stage.measured(pane, height: 420)
        stage.reopen(pane)
        #expect(!pane.measuring && pane.height == 420 && pane.flight == 1 && !pane.isClosing)
    }

    @Test func salidaAntesDeMedir() throws {
        let stage = HoyStage(), board = HoyBoard()
        stage.resize(screen: CGSize(width: 390, height: 800), tallest: 700)
        board.tiles["sem"] = .init(rect: CGRect(x: 10, y: 300, width: 180, height: 100), radius: 16)
        func piece(_ rect: CGRect, _ text: String) -> HoyBoard.Piece { .init(rect: rect, look: .words(HoyWords(text: text))) }
        let names = ["t:sem", "k:sem"]
        for (i, key) in names.enumerated() {
            board.pieces[.init(tile: "sem", key: key)] = piece(CGRect(x: 20, y: 310 + i * 30, width: 50, height: 20), key)
        }
        stage.open(.week, from: board, tile: "sem")
        let pane = try #require(stage.top)
        stage.launch(pane)
        #expect(pane.p == 1 && !pane.buildsContent && pane.measuring)
        #expect(pane.journey?.trips.count == 2 && board.hidden.count == 2)
        #expect(HoyPane.measured(head: 50, list: 300, foot: 0, needsFoot: true, tall: false, limit: 500) == 0)
        for (i, key) in names.enumerated() {
            pane.head.pieces[.init(tile: "", key: key)] = piece(CGRect(x: 20, y: 30 + i * 40, width: 50, height: 20), key)
        }
        pane.shown.p = 0.25
        stage.measured(pane, height: 410)
        #expect(pane.height == 410 && !pane.measuring)
        #expect(pane.head.hidden.count == 2)
        let trips = try #require(pane.journey?.trips)
        #expect(Set(trips.map(\.id)) == Set(names))
        #expect(trips.allSatisfy { $0.to.rect != $0.from.rect })
        #expect(pane.flight == 1)
        pane.shown.flight = 0.1
        stage.hold(pane, 0)
        #expect(abs(pane.flight - 0.1) < 0.001)
        stage.release(pane, velocity: 600)
        stage.close(pane)
        stage.measured(pane, height: 300)
        #expect(pane.p == 0 && pane.height == 410)
    }

    @Test("El alto nunca brinca: entre un cuadro y el siguiente se mueve poco")
    func heightIsSmooth() {
        let plan = Self.plans[0], heights = (0...200).map { plan.boxes(CGFloat($0) / 200).height }
        let steps = zip(heights, heights.dropFirst()).map { abs($1 - $0) }
        #expect((steps.max() ?? 0) < (plan.boxes(1).height - plan.strip) / 25)
    }

    @Test("Los inicios rápidos nunca se leen arriba y abajo a la vez, y en cada modo hay uno")
    func quickStartsTrade() {
        for step in 0...100 {
            let p = CGFloat(step) / 100, above = HoyQuickSlot<EmptyView>.share(p, isAbove: true), below = HoyQuickSlot<EmptyView>.share(p, isAbove: false)
            #expect(min(above.opacity, below.opacity) == 0)
        }
        #expect(HoyQuickSlot<EmptyView>.share(1, isAbove: true) == (1, 1) && HoyQuickSlot<EmptyView>.share(1, isAbove: false) == (0, 0))
        #expect(HoyQuickSlot<EmptyView>.share(0, isAbove: true) == (0, 0) && HoyQuickSlot<EmptyView>.share(0, isAbove: false) == (1, 1))
    }

    @Test("Una, dos o seis lecturas caben incluso con una meta lejana")
    func sparseCharts() {
        for values: [Double] in [[-5], [0, 0], [-5, -20], [-8, -8, -8, -8, -8, -8], [-4, 0, -3, 1, 5, -2]] {
            let points = values.enumerated().map { IndexPoint(date: canvasToday.addingTimeInterval(Double($0.offset)), value: $0.element) }
            let range = HoyStrengthChart.bounds(values)
            let chart = HoyChart(key: "", points: points.map { .init(date: $0.date, value: $0.value) }, ink: .primary,
                                 goal: .init(date: canvasToday.addingTimeInterval(1000), value: 20), now: canvasToday,
                                 number: { $0.formatted() }, index: .constant(nil))
            let frame = chart.frame(300)
            for point in points {
                let y = HoyStrengthChart.y(point.value, low: range.lowerBound, high: range.upperBound, height: 140)
                #expect((0...140).contains(y) && (0...300).contains(HoyStrengthChart.x(point, points, 300)))
                if Set(values).count == 1 { #expect(abs(y - 70) < 0.001) }
                #expect((frame.top...frame.base).contains(frame.y(point.value)))
                #expect((frame.left...frame.right).contains(frame.x(point.date)))
            }
            if points.count > 1, let last = points.last {
                #expect((frame.x(last.date) - frame.left) / (frame.right - frame.left) >= 2.0 / 3 - 0.0001)
            }
            #expect(frame.x(canvasToday.addingTimeInterval(1000)) == frame.right)
        }
    }

    // MARK: El dedo

    @Test func soloAterrizaLaUltimaTarjeta() {
        let motion = HoyDeckMotion()
        var writes = [Int]()
        let first = motion.interrupt()
        motion.destination = 1
        #expect(motion.front(0) == 1)
        let second = motion.interrupt()
        motion.destination = HoyDeckMotion.landing(at: motion.front(0), drag: 0.8, velocity: 0, count: 4)
        motion.land(first) { writes.append($0) }
        #expect(writes.isEmpty)
        #expect(motion.front(0) == 2)
        motion.land(second) { writes.append($0) }
        motion.land(second) { writes.append($0) }
        #expect(writes == [2])
        #expect(motion.front(2) == 2)
    }

    @Test("Soltar a medio camino va al modo más cercano, contando la velocidad")
    func landing() {
        #expect(!HoyModeMotion.landsExtended(0.4, velocity: 0) && HoyModeMotion.landsExtended(0.6, velocity: 0))
        #expect(HoyModeMotion.landsExtended(0.2, velocity: 3) && !HoyModeMotion.landsExtended(0.8, velocity: -3))
        #expect(HoyModeMotion.room(below: 100, screen: 800) == 240 && HoyModeMotion.room(below: 780, screen: 800) == 110)
    }

    private func defaults(_ name: String) throws -> UserDefaults {
        let defaults = try #require(UserDefaults(suiteName: name))
        defaults.removePersistentDomain(forName: name)
        return defaults
    }

    @Test("Se agarra donde va y no se sale de sus orillas")
    func holding() throws {
        let motion = HoyModeMotion(screen: .short, defaults: try defaults("inicio-modos-dedo"))
        motion.hold(10, from: 100, screen: 800)
        #expect(motion.p == 0)
        motion.hold(130, from: 100, screen: 800)
        #expect(abs(motion.p - 0.5) < 0.001)
        motion.hold(2_000, from: 100, screen: 800)
        #expect(motion.p == 1)
        #expect(motion.release(velocity: 0) == true && motion.release(velocity: 0) == nil)
    }

    @Test("El Duo cerrado abre contraído y las demás pantallas extendidas; cada una recuerda lo suyo")
    func remembers() throws {
        #expect(HoyModeMotion.Screen.of(CGSize(width: 466, height: 678)) == .short)
        for size in [CGSize(width: 402, height: 874), CGSize(width: 375, height: 667), CGSize(width: 440, height: 956), CGSize(width: 932, height: 678), CGSize(width: 678, height: 932)] {
            #expect(HoyModeMotion.Screen.of(size) == .tall, "\(size)")
        }
        let defaults = try defaults("inicio-modos")
        #expect(HoyModeMotion(screen: .tall, defaults: defaults).isExtended)
        let motion = HoyModeMotion(screen: .short, defaults: defaults)
        #expect(!motion.isExtended && !motion.isBusy)
        motion.settle(extended: true)
        #expect(motion.isExtended && motion.p == 1 && motion.isBusy)
        #expect(HoyModeMotion(screen: .short, defaults: defaults).isExtended)
        motion.move(to: .tall)
        motion.settle(extended: false)
        motion.move(to: .short)
        #expect(motion.isExtended && motion.p == 1)
        #expect(!HoyModeMotion(screen: .tall, defaults: defaults).isExtended)
    }

    @Test("Contraída, hacia arriba el dedo mueve la página; de lado, las tarjetas")
    func whoGetsTheFinger() {
        #expect(HoyModePan.Coordinator.begins(CGPoint(x: 10, y: 300), onlyDown: true))
        #expect(!HoyModePan.Coordinator.begins(CGPoint(x: 10, y: -300), onlyDown: true))
        #expect(HoyModePan.Coordinator.begins(CGPoint(x: 10, y: -300), onlyDown: false))
        #expect(!HoyModePan.Coordinator.begins(CGPoint(x: 300, y: 100), onlyDown: false))
    }

    // MARK: Lo que dice

    @Test("Los récords del título son la cuenta única de la app y los de la gráfica salen de ella")
    func oneRecordCount() throws {
        let context = try makeContext()
        let workouts = try context.fetch(FetchDescriptor<Workout>())
        for now in [canvasToday, canvasToday.addingTimeInterval(60 * Self.day), canvasToday.addingTimeInterval(200 * Self.day)] {
            let panorama = try panorama(context, now: now), all = RecordsData(workouts: workouts, period: .threeMonths, now: now).all
            #expect(panorama.recordCount == all.count)
            for mark in panorama.marks {
                #expect(mark.points.count(where: \.isRecord) == all.count { $0.exerciseID == mark.id })
            }
            // Si ninguno de los de la lista tiene récord, la hoja dice que son de otros ejercicios.
            let isElsewhere = panorama.recordCount > 0 && !panorama.marks.contains { mark in panorama.records.contains { $0.exercise == mark.id } }
            #expect(panorama.recordsDetail.contains("otros ejercicios") == isElsewhere)
            #expect(panorama.recordDays == Set(all.map { WeekPlan.calendar.startOfDay(for: $0.date) }))
        }
    }

    @Test("Sin series no se dice que los músculos suman más que tus 0 series")
    func noSeriesNote() {
        #expect(!HoyPanorama.seriesCounted(0).contains("suman más") && HoyPanorama.seriesCounted(12).contains("tus 12 series"))
    }

    @Test("Banca y el nombre más largo comparten escala y el nombre cabe entero")
    func markNames() throws {
        let context = try makeContext()
        let longest = try #require(Seed.catalog(in: context).all.values.map(\.localizedName).max { $0.count < $1.count })
        let names = ["Banca", longest]
        let labels = names.map { HoyWords(text: $0, style: .supporting, lines: 2) }
        let widths = labels.map { UIHostingController(rootView: HoyWordsView(words: $0)).sizeThatFits(in: CGSize(width: 2000, height: 500)).width }
        let layout = HoyMarkNames(longest: widths.max() ?? 0, available: 90, limit: 170)
        #expect(layout.scale == CenitShrink.standard)
        for label in labels {
            let size = CGSize(width: layout.width / layout.scale, height: 500)
            var full = label
            full.lines = nil
            let measured = UIHostingController(rootView: HoyWordsView(words: label)).sizeThatFits(in: size)
            let needed = UIHostingController(rootView: HoyWordsView(words: full)).sizeThatFits(in: size)
            #expect(measured.height == needed.height && measured.width <= size.width + 1)
        }
    }

    @Test("Tus marcas: hasta cuatro, sin repetir, con su serie más pesada de cada día y la de hoy primero")
    func marks() throws {
        let context = try makeContext(), panorama = try panorama(context), marks = panorama.marks
        #expect(!marks.isEmpty && marks.count <= HoyPanorama.maxMarks && Set(marks.map(\.id)).count == marks.count)
        #expect(marks.allSatisfy { mark in mark.points == mark.points.sorted { $0.date < $1.date } && mark.points.allSatisfy { $0.date >= panorama.since } })
        // El récord a tu alcance hoy manda: es el que se ve en la franja.
        if let possible = marks.first(where: { $0.possible != nil }) { #expect(marks.first?.id == possible.id && possible.possible ?? 0 > possible.last) }
        let bench = try #require(marks.first { $0.id == "bench-press" })
        let sets = try context.fetch(FetchDescriptor<WorkoutSet>()).filter { $0.exercise?.key == "bench-press" && $0.kind.countsForRecords && $0.workout?.endedAt != nil }
        #expect(bench.points.map(\.value).max() == sets.map(\.weight).max())
    }

    @Test("Peso abre en su ficha incluso mientras responde Salud", arguments: [true, false])
    func weightWithoutReadings(loaded: Bool) throws {
        let stage = HoyStage(), context = try makeContext()
        stage.facts = HoyFacts(now: canvasToday, panorama: try panorama(context), series: HoySeries(goal: 10, rows: [], done: 0, ahead: 0),
                               week: [], weight: nil, weightLoaded: loaded, inSession: false, routines: [], workouts: [],
                               program: nil, programID: nil, todayKey: nil, next: nil)
        var bodyOpened = false
        stage.actions.body = { bodyOpened = true }
        HoyZone.present(.weight, stage: stage, board: HoyBoard(), tile: "peso")
        #expect(stage.top?.route == .weight && !bodyOpened)
        let facts = try #require(stage.facts)
        #expect(facts.canLogWeight == loaded)
        guard loaded else { return }
        let profile = UserProfile.current(in: context)
        profile.bodyMassKilograms = nil
        #expect(BodyWeightEditor.initial(today: nil, latest: nil, in: context) == nil)
        profile.bodyMassKilograms = 90
        try context.save()
        for unit in [MassUnit.kilograms, .pounds] {
            let initial = try #require(BodyWeightEditor.initial(today: nil, latest: nil, in: context))
            let shown = BodyWeightEditor.shown(initial, unit: unit)
            #expect(shown == (unit == .pounds ? 198.4 : 90))
            let value = try #require(BodyWeightEditor.kilograms(shown, original: initial, unit: unit))
            #expect(BodyWeightLog.record(value, now: canvasToday, in: context, health: nil) != nil)
            let other = ModelContext(context.container)
            #expect(BodyWeightLog.entry(on: canvasToday, in: other)?.kilograms == 90)
            #expect(UserProfile.current(in: other).bodyMassKilograms == 90)
        }
    }

    @Test func openDayReturnsToTraining() throws {
        let stage = HoyStage(), context = try makeContext()
        let day = WeekPlan.calendar.startOfDay(for: canvasToday)
        let active = HoyPatchDay(date: day, state: .open(0.25), name: "Empuje B", isToday: true)
        stage.facts = HoyFacts(now: canvasToday, panorama: try panorama(context), series: HoySeries(goal: 10, rows: [], done: 0, ahead: 0),
                               week: [active], weight: nil, weightLoaded: true, inSession: true, routines: [], workouts: [],
                               program: nil, programID: nil, todayKey: nil, next: nil)
        var shown: [Date] = []
        stage.actions.show = { shown.append($0) }
        HoyZone.present(.day(day), stage: stage, board: HoyBoard(), tile: "day")
        #expect(shown == [day] && stage.top == nil)
        let yesterday = day.addingTimeInterval(-Self.day)
        HoyZone.present(.day(yesterday), stage: stage, board: HoyBoard(), tile: "yesterday")
        #expect(stage.top?.route == .day(yesterday))
    }

    @Test("Un día sin peso anotado no entra a la gráfica como 0 kg")
    func noWeightIsNoPoint() throws {
        let context = try makeContext(), before = try #require(try panorama(context).marks.first { $0.id == "bench-press" })
        let last = try #require(before.points.last)
        for set in try context.fetch(FetchDescriptor<WorkoutSet>()) where set.exercise?.key == "bench-press" && set.workout?.persistentModelID == last.workoutID { set.weight = 0 }
        let after = try #require(try panorama(context).marks.first { $0.id == "bench-press" })
        #expect(after.points.count == before.points.count - 1 && after.points.allSatisfy { $0.value > 0 })
    }

    @Test("Solo hoy se empieza, solo en el pasado se registra")
    func dayAction() {
        for count in [-1, 0, 1] {
            let date = canvasToday.addingTimeInterval(Double(count) * Self.day)
            for empty in [true, false] {
                let action = HoyDaySheet.action(date, now: canvasToday, empty: empty, planned: true)
                #expect((action == .start) == (empty && count == 0))
                #expect((action == .log) == (count < 0))
                #expect((action == .preview) == (empty && count > 0))
            }
            #expect(HoyDaySheet.action(date, now: canvasToday, empty: true, planned: false) != .start)
        }
    }

    @Test("En un día ya hecho, un ejercicio sin peso anotado dice «3 × 6», no «0 kg»")
    func doneDayWithoutWeight() throws {
        let context = try makeContext()
        let routines = try context.fetch(FetchDescriptor<Routine>()), workouts = try context.fetch(FetchDescriptor<Workout>(sortBy: [SortDescriptor(\.startedAt)]))
        let workout = try #require(workouts.last { workout in workout.endedAt != nil && workout.sortedSets.contains { $0.exercise?.key == "bench-press" && $0.kind.isWorking } })
        let facts = HoyFacts(now: canvasToday, panorama: try panorama(context), series: HoySeries(goal: 10, rows: [], done: 0, ahead: 0), week: [], weight: nil, weightLoaded: true, inSession: false,
                             routines: routines, workouts: workouts, program: nil, programID: nil, todayKey: nil, next: nil)
        let sheet = HoyDoneSheet(date: workout.startedAt, facts: facts, stage: HoyStage(), pane: HoyPane(.day(workout.startedAt), from: nil, tile: ""), tallest: 500)
        func said() throws -> String { try #require(sheet.lines(workout).first { $0.id == "bench-press" }).plan }
        #expect(try said().contains(MassText.symbol()))
        let sets = workout.sortedSets.filter { $0.exercise?.key == "bench-press" && $0.kind.isWorking }
        for set in sets { set.weight = 0 }
        #expect(try said() == "\(sets.count) × \(sets.map(\.reps).max() ?? 0)")
    }

    /// Al cerrar el Duo la zona seguía midiendo lo de abierto y empujaba la página entera fuera de la pantalla.
    @Test("Al cerrar el Duo, la zona de Tus marcas mide lo que la pantalla", arguments: [true, false])
    func zoneFollowsItsPlace(extended: Bool) throws {
        let context = try makeContext()
        let facts = HoyFacts(now: canvasToday, panorama: try panorama(context), series: HoySeries(goal: 10, rows: [], done: 0, ahead: 0), week: [], weight: nil, weightLoaded: true, inSession: false,
                             routines: [], workouts: [], program: nil, programID: nil, todayKey: nil, next: nil)
        let defaults = try #require(UserDefaults(suiteName: "zona-\(extended)"))
        defaults.set(extended, forKey: HoyModeMotion.Screen.tall.rawValue)
        defer { defaults.removePersistentDomain(forName: "zona-\(extended)") }
        let scene = try #require(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        let host = UIHostingController(rootView: VStack { HoyZone(facts: facts, motion: HoyModeMotion(defaults: defaults), onMode: { _ in }) }), window = UIWindow(windowScene: scene)
        window.rootViewController = host
        window.isHidden = false
        defer { window.isHidden = true }
        for width in [CGFloat(466), 951, 466, 951, 466] {
            window.frame = CGRect(x: 0, y: 0, width: width, height: 900)
            host.view.layoutIfNeeded()
            RunLoop.main.run(until: Date().addingTimeInterval(0.4))
            let asked = host.sizeThatFits(in: CGSize(width: width, height: 5_000)).width
            #expect(asked <= width + 0.5, "En \(width) pide \(asked)")
        }
    }

    @Test("El de hoy primero; los demás, juntos por rutina")
    func order() {
        func mark(_ id: String, _ type: TrainingType, _ from: Double, _ to: Double) -> HoyLiftMark {
            HoyLiftMark(id: id, name: id, short: id, type: type, points: [.init(date: canvasToday.addingTimeInterval(-10 * Self.day), value: from, said: ""), .init(date: canvasToday, value: to, said: "")])
        }
        let all = [mark("a", .pierna, 100, 105), mark("b", .empuje, 90, 100), mark("c", .pierna, 80, 90), mark("d", .tiron, 70, 71)]
        #expect(HoyPanorama.ordered(all, today: .tiron, now: canvasToday).map(\.id) == ["d", "c", "a", "b"])
        #expect(HoyPanorama.ordered(all, today: nil, now: canvasToday).map(\.id) == ["c", "b", "a", "d"])
        #expect(HoyPanorama.ordered([], today: .pierna, now: canvasToday).isEmpty)
    }

    @Test("Las semanas: cinco como mucho, de lunes a domingo, solo desde que empezaste; esta, la última")
    func weeks() throws {
        let panorama = try panorama(try makeContext())
        #expect(panorama.weeks.count <= HoyPanorama.weeksShown && panorama.weeks.allSatisfy { $0.count == 7 })
        #expect(panorama.weeks.last?.filter(\.isToday).count == 1)
        #expect(panorama.weeks.dropLast().joined().allSatisfy { !$0.isAhead && !$0.isToday })
        #expect(panorama.weeks.first?.contains { !$0.isEmpty } == true)
    }

    @Test("Las dos listas coinciden, también cuando hay empates")
    func muscleOrder() throws {
        let context = try makeContext()
        let series = TrainingWeekData(now: canvasToday, routines: try context.fetch(FetchDescriptor<Routine>()), workouts: try context.fetch(FetchDescriptor<Workout>()), goals: .init()).series(light: [])
        let facts = HoyFacts(now: canvasToday, panorama: try panorama(context), series: series, week: [], weight: nil, weightLoaded: true,
                             inSession: false, routines: [], workouts: [], program: nil, programID: nil, todayKey: nil, next: nil)
        let panel = HoySeriesPanel(series: series, now: canvasToday)
        #expect(!facts.muscles.isEmpty && panel.ordered.map(\.id) == facts.muscles.map(\.id))
        #expect(panel.ordered.map(\.total) == panel.ordered.map(\.total).sorted(by: >))
    }

    @Test("Las series de tus días suman lo mismo que el título, sin repetir la que ayuda")
    func seriesByDay() throws {
        let context = try makeContext()
        let series = TrainingWeekData(now: canvasToday, routines: try context.fetch(FetchDescriptor<Routine>()), workouts: try context.fetch(FetchDescriptor<Workout>()), goals: .init()).series(light: [])
        #expect(series.days.values.reduce(0) { $0 + $1.done } == series.done && series.done > 0)
        #expect(series.days.values.reduce(0) { $0 + $1.ahead } == series.ahead && series.ahead > 0)
    }

    @Test("Ponerte un peso meta no cambia tu meta de la semana; y verlo no crea nada")
    func weightGoalKeepsTheWeek() throws {
        let context = try makeContext()
        for goals in try context.fetch(FetchDescriptor<WeeklyGoals>()) { context.delete(goals) }
        try context.save()
        let routines = try context.fetch(FetchDescriptor<Routine>()), workouts = try context.fetch(FetchDescriptor<Workout>())
        let before = HoyProgress.streaks(now: canvasToday, routines: routines, workouts: workouts, goal: nil).goal
        WeeklyGoals.setBodyWeight(75, now: canvasToday, in: context)
        let goals = try #require(try context.fetch(FetchDescriptor<WeeklyGoals>()).first)
        #expect(goals.bodyWeightGoal == 75 && goals.workouts == before)
        goals.workouts = 6
        WeeklyGoals.setBodyWeight(74, now: canvasToday, in: context)
        #expect(goals.workouts == 6)
    }

    @Test("Sin empezar la semana el cero solo sale diciendo de qué habla")
    func onlyFacts() throws {
        let context = try makeContext()
        for workout in try context.fetch(FetchDescriptor<Workout>()) where workout.startedAt > WeekPlan.week(containing: canvasToday)[0] { context.delete(workout) }
        try context.save()
        let panorama = try panorama(context), said = panorama.weekSaid(inSession: false)
        #expect(said.number == inRunLanguage("Empiezas", en: "You start"))
        #expect(said.detail == inRunLanguage("0 de 5 para tu meta", en: "0 of 5 toward your goal"))
        #expect(panorama.stripSaid.number > 0)
    }
}

/// Las hojas que crecen desde su ficha.
@MainActor
@Suite("Inicio: las hojas que crecen")
struct InicioCreceTests {
    private func piece(_ rect: CGRect, _ text: String) -> HoyBoard.Piece { .init(rect: rect, look: .words(HoyWords(text: text))) }

    @Test("Lo que viaja sale exacto de su ficha y llega exacto a su hoja; lo que solo está en un lado no viaja")
    func journeyEnds() throws {
        let from = CGRect(x: 30, y: 400, width: 60, height: 20), to = CGRect(x: 48, y: 120, width: 120, height: 40)
        let journey = HoyJourney(from: .zero, radius: 24, start: ["k:a": piece(from, "100"), "n:a": piece(from, "Banca")], end: ["k:a": piece(to, "100"), "l:a": piece(to, "x")])
        #expect(journey.trips.map(\.id) == ["k:a"])
        let trip = try #require(journey.trips.first)
        for (p, rect) in [(CGFloat(0), from), (1, to)] {
            #expect(abs(trip.center(p).x - rect.minX) < 0.01 && abs(trip.center(p).y - rect.midY) < 0.01 && trip.size(p) == rect.size)
        }
    }

    @Test("Un número que comparte orilla con su título la comparte todo el camino; uno que cruza de lado sigue su curva")
    func sharesItsEdge() throws {
        func rect(_ x: CGFloat, _ y: CGFloat) -> CGRect { CGRect(x: x, y: y, width: 60, height: 20) }
        let journey = HoyJourney(from: CGRect(x: 190, y: 380, width: 170, height: 180), radius: 24,
                                 start: ["t:peso": piece(rect(206, 400), "Tu peso"), "k:peso": piece(rect(207, 430), "78.5"), "k:a": piece(rect(300, 430), "100")],
                                 end: ["t:peso": piece(rect(32, 200), "Tu peso"), "k:peso": piece(rect(32, 240), "78.5"), "k:a": piece(rect(32, 240), "100")])
        let trips = Dictionary(uniqueKeysWithValues: journey.trips.map { ($0.id, $0) })
        let title = try #require(trips["t:peso"]), number = try #require(trips["k:peso"]), other = try #require(trips["k:a"])
        #expect(number.isAligned && !other.isAligned)
        for step in 0...50 { #expect(abs(title.center(CGFloat(step) / 50).x - number.center(CGFloat(step) / 50).x) <= 1.01) }
        // Lo de adentro de la hoja también empieza en esa orilla.
        let end = CGRect(x: 8, y: 180, width: 350, height: 460)
        for p in [CGFloat(0.35), 0.6, 1] {
            let left = HoyEase.mix(190, end.minX, p), scale = HoyEase.mix(170, 350, p) / 350
            #expect(abs(left + 24 * scale + journey.shift(p, scale: scale, end: end) - title.center(p).x) < 0.01)
        }
    }

    @Test("Con un solo día dice «Primera vez», o «Solo un día» si ya lo hacías; nunca «Igual», y no cuenta como récord")
    func firstTime() {
        var mark = HoyLiftMark(id: "a", name: "Press banca", short: "Banca", type: .empuje, points: [.init(date: canvasToday, value: 60, said: "60 kg")])
        #expect(mark.isSingle && mark.change(to: 60) == inRunLanguage("Primera vez", en: "First time"))
        mark.hasOlder = true
        #expect(mark.change(to: 60) == inRunLanguage("Solo un día", en: "Just one day"))
        mark.points.append(.init(date: canvasToday, value: 60, said: "60 kg"))
        #expect(!mark.isSingle && mark.change(to: 60) == inRunLanguage("Igual", en: "Same"))
        let sets = [LoggedSet(exerciseID: "a", kind: .normal, performance: SetPerformance(weight: 60, reps: 6))]
        #expect(RecordTimeline(workouts: [LoggedWorkout(id: 1, startedAt: canvasToday, duration: 60, kind: "a", sets: sets)]).highlights().isEmpty)
    }

    @Test("Dos nombres distintos nunca se leen a la vez")
    func oneNameAtATime() {
        for step in 0...1000 {
            let p = CGFloat(step) / 1000
            for swaps in [HoyPaneMotion.swapAt, 0.2, HoyPaneMotion.latestSwap] {
                #expect(min(HoyPaneMotion.leaves(p, swaps: swaps), HoyPaneMotion.enters(p, swaps: swaps)) == 0)
            }
        }
        // Lo que las piezas cruzan llega cuando ya pasaron; lo de adentro, cuando la hoja ya tapó a su ficha.
        #expect(HoyPaneMotion.late.0 >= HoyPaneMotion.content.1 && HoyPaneMotion.content.0 > HoyPaneMotion.covers)
    }

    @Test("El viaje de una marca y el de Rutinas no enciman nada, y la revisión sí ve lo que se encima")
    func nothingReadsOverAnother() {
        func words(_ text: String, _ x: CGFloat, _ y: CGFloat, _ width: CGFloat, _ height: CGFloat) -> HoyBoard.Piece {
            .init(rect: CGRect(x: x, y: y, width: width, height: height), look: .words(HoyWords(text: text)))
        }
        let from = CGRect(x: 16, y: 320, width: 364, height: 77), end = CGRect(x: 8, y: 480, width: 450, height: 190)
        let clean = HoyJourney(from: from, to: end, radius: 24, start: ["n:a": words("Banca", 32, 337, 46, 20), "k:a": words("97.5", 285, 330, 79, 34), "g:a": words("+7.5", 300, 363, 64, 20)],
                               end: ["n:a": words("Press banca", 32, 516, 115, 28), "k:a": words("97.5", 32, 552, 98, 57), "g:a": words("+7.5", 320, 580, 106, 28)])
        #expect(clean.faults(to: end).isEmpty, "\(clean.faults(to: end))")
        let crossed = HoyJourney(from: from, to: end, radius: 24, start: ["n:a": words("Banca", 32, 337, 46, 20), "s:a": words("Hoy", 32, 363, 40, 20)],
                                 end: ["n:a": words("Banca", 32, 580, 46, 20), "s:a": words("Hoy", 32, 516, 40, 20)])
        #expect(!crossed.faults(to: end).isEmpty)
    }

    @Test("La lista de la hoja espera debajo de lo que viaja: la barra del día no tapa el primer ejercicio")
    func listWaitsBelow() {
        let from = CGRect(x: 300, y: 480, width: 44, height: 40), end = CGRect(x: 8, y: 280, width: 450, height: 390), last = CGRect(x: 32, y: 402, width: 402, height: 6)
        let bar = HoyLook.figure(HoyFigure(fill: .blue, radius: 3))
        let journey = HoyJourney(from: from, to: end, radius: 8, list: 384, start: ["d:12": .init(rect: from, look: bar)], end: ["d:12": .init(rect: last, look: bar)])
        for step in 0...100 {
            let p = CGFloat(step) / 100, scale = HoyPaneMotion.scale(HoyEase.mix(from.width, end.width, p), of: end.width)
            let row = HoyEase.mix(from.minY, end.minY, p) + (last.maxY - end.minY + journey.push(p, end: end)) * scale + 0.01
            #expect(row >= journey.trips[0].center(p).y + journey.trips[0].size(p).height / 2)
        }
        #expect(journey.push(1, end: end) == 0)
    }

    @Test("Lo de adentro que nadie cruza entra con la hoja; lo que una pieza cruza espera a que pase, y nunca llega tarde")
    func insideWaitsOnlyWhenCrossed() throws {
        func words(_ text: String, _ rect: CGRect) -> HoyBoard.Piece { .init(rect: rect, look: .words(HoyWords(text: text))) }
        let from = CGRect(x: 16, y: 520, width: 364, height: 77), end = CGRect(x: 8, y: 160, width: 450, height: 510)
        let journey = HoyJourney(from: from, to: end, radius: 24, start: ["k:a": words("97.5", CGRect(x: 32, y: 540, width: 79, height: 34))],
                                 end: ["k:a": words("97.5", CGRect(x: 32, y: 240, width: 98, height: 57))])
        #expect(journey.clears(CGRect(x: 300, y: 420, width: 100, height: 20)) == nil)
        let waits = stride(from: CGFloat(40), through: 100, by: 4).compactMap { journey.clears(CGRect(x: 24, y: $0, width: 200, height: 18)) }
        #expect(!waits.isEmpty && waits.allSatisfy { $0 > HoyPaneMotion.content.0 && $0 <= HoyPaneMotion.latest })
        #expect(HoyPaneMotion.latest + HoyPaneMotion.clearing <= 1)
    }

    @Test("Toda lista se desvanece si continúa y vuelve a verse completa al final")
    func listFades() {
        #expect(HoyListFade.share(remaining: 100) == 1)
        #expect(HoyListFade.share(remaining: HoyListFade.height / 2) == 0.5)
        #expect(HoyListFade.share(remaining: 0) == 0)
        #expect(HoyListFade.share(remaining: -20) == 0)
        #expect(HoyListFade.shown(500, bottom: 500, share: 1) == 0 && HoyListFade.shown(500 - HoyListFade.height, bottom: 500, share: 1) == 1)
        #expect(HoyListFade.shown(500, bottom: 500, share: 0) == 1)
    }

    @Test("El borde superior empieza limpio y se desvanece al mismo ritmo que el inferior")
    func listTopFade() {
        let window = CGRect(x: 0, y: 100, width: 320, height: 400)
        let start = HoyListFade.Edges(bottom: 1)
        #expect(start.shown(100, in: window) == 1)
        let middle = HoyListFade.Edges(top: 1, bottom: 1)
        let half = HoyListFade.height / 2
        #expect(middle.shown(100, in: window) == 0)
        #expect(middle.shown(100 + half, in: window) == 0.5)
        #expect(middle.shown(500 - half, in: window) == 0.5)
        #expect(middle.shown(300, in: window) == 1)
        let end = HoyListFade.Edges(top: 1)
        #expect(end.shown(500, in: window) == 1)
    }

    @Test("El pie de la hoja solo se ve cuando ya cabe completo: la orilla no corta su botón")
    func footFits() {
        let from = CGRect(x: 16, y: 520, width: 360, height: 62), end = CGRect(x: 8, y: 460, width: 450, height: 210), journey = HoyJourney(from: from, to: end, radius: 24, start: [:], end: [:])
        for step in 0...100 {
            let p = CGFloat(step) / 100, scale = HoyPaneMotion.scale(HoyEase.mix(from.width, end.width, p), of: end.width)
            let fits = (end.height - 16) * scale <= HoyEase.mix(from.height, end.height, p) + 0.01
            #expect(fits || journey.foot(p, end: end, air: 16) == 0)
        }
        #expect(journey.foot(1, end: end, air: 16) == 1 && journey.foot(0, end: end, air: 16) == 0)
    }

    @Test("Un nombre más largo espera a caber: nunca se lee encima de la ficha de al lado")
    func longNameWaits() throws {
        func words(_ text: String, _ rect: CGRect) -> HoyBoard.Piece { .init(rect: rect, look: .words(HoyWords(text: text)), natural: rect.size) }
        let from = CGRect(x: 240, y: 120, width: 76, height: 76), end = CGRect(x: 8, y: 158, width: 450, height: 512)
        let trip = try #require(HoyJourney(from: from, to: end, radius: 24, start: ["t:r": words("Rutinas", CGRect(x: 252, y: 160, width: 50, height: 20))],
                                           end: ["t:r": words("Rutinas y programas", CGRect(x: 32, y: 180, width: 200, height: 28))]).trips.first)
        #expect(trip.swaps > HoyPaneMotion.swapAt && trip.swaps < HoyPaneMotion.latestSwap)
        let p = trip.swaps
        #expect(trip.center(p).x + 200 * trip.size(p).height / 28 <= HoyEase.mix(from.maxX, end.maxX, p))
    }

    @Test("El número va al paso del nombre si lo alcanzaría: nunca le pasa encima", arguments: [CGFloat(70), 180, 250, 330], [CGFloat(140), 300, 420, 560])
    func numberClearsTheName(width: CGFloat, top: CGFloat) throws {
        func words(_ text: String, _ rect: CGRect) -> HoyBoard.Piece { .init(rect: rect, look: .words(HoyWords(text: text)), natural: rect.size) }
        let from = CGRect(x: 16, y: top, width: 356, height: 80), end = CGRect(x: 8, y: 60, width: 450, height: 610)
        let journey = HoyJourney(from: from, to: end, radius: 24, start: ["n:b": words("Banca", CGRect(x: 32, y: top + 12, width: 44, height: 20)), "k:b": words("152.5", CGRect(x: 262, y: top + 8, width: 96, height: 30))],
                                 end: ["n:b": words("Press de banca", CGRect(x: 32, y: 88, width: width, height: 28)), "k:b": words("152.5", CGRect(x: 32, y: 122, width: 160, height: 50))])
        #expect(journey.faults(to: end).isEmpty, "\(journey.faults(to: end))")
    }

    @Test("El título de una hoja alta no pasa sobre la ficha de arriba; el de una corta sigue igual")
    func titleStaysUnderTheCardAbove() throws {
        func title(_ y: CGFloat) -> HoyBoard.Piece { .init(rect: CGRect(x: 24, y: y, width: 140, height: 26), look: .words(HoyWords(text: "Historial"))) }
        let from = CGRect(x: 16, y: 560, width: 366, height: 200), ceiling: CGFloat = 505
        let tall = CGRect(x: 8, y: 150, width: 450, height: 520), low = CGRect(x: 8, y: 540, width: 450, height: 130)
        let trip = try #require(HoyJourney(from: from, to: tall, radius: 24, ceiling: ceiling, start: ["t:h": title(520)], end: ["t:h": title(178)]).trips.first)
        #expect(trip.lag > 1)
        for step in 0...100 {
            let p = CGFloat(step) / 100
            #expect(trip.ink(p).minY >= ceiling || trip.ink(p).minY >= HoyEase.mix(from.minY, tall.minY, p))
        }
        #expect(HoyJourney(from: from, to: low, radius: 24, ceiling: ceiling, start: ["t:h": title(520)], end: ["t:h": title(568)]).trips.first?.lag == 1)
    }

    /// Las hojas cuyo título está afuera de su ficha, con lo que viaja en cada una: de la ficha a la hoja, contando desde su esquina.
    enum Titled: String, CaseIterable { case series, marks, history }
    /// Una ventana: la orilla y el ancho de sus fichas, su hoja más alta y hasta dónde llega la pantalla.
    struct Room: Sendable { var name: String, x: CGFloat, width: CGFloat, sheet: CGRect, floor: CGFloat }
    nonisolated static let rooms = [Room(name: "Duo abierto", x: 487, width: 363, sheet: CGRect(x: 195, y: 56, width: 558, height: 604), floor: 669),
                        Room(name: "Duo cerrado", x: 16, width: 360, sheet: CGRect(x: 8, y: 158, width: 450, height: 512), floor: 678),
                        Room(name: "iPhone", x: 16, width: 370, sheet: CGRect(x: 8, y: 200, width: 386, height: 660), floor: 874)]

    @Test("Nada alcanza al título que sube despacio, esté la ficha donde esté: si algo lo alcanzaría, todo sube con él",
          arguments: Titled.allCases, rooms)
    func nothingReachesTheTitle(sheet: Titled, room: Room) throws {
        let end = room.sheet
        func words(_ text: String, _ x: CGFloat, _ y: CGFloat, _ width: CGFloat, _ height: CGFloat) -> HoyBoard.Piece {
            .init(rect: CGRect(x: x, y: y, width: width, height: height), look: .words(HoyWords(text: text)), natural: CGSize(width: width, height: height))
        }
        func figure(_ x: CGFloat, _ y: CGFloat, _ width: CGFloat, _ height: CGFloat) -> HoyBoard.Piece { .init(rect: CGRect(x: x, y: y, width: width, height: height), look: .figure(HoyFigure(fill: .green))) }
        var together = 0
        for top in stride(from: CGFloat(110), through: room.floor - 60, by: 10) {
            let from = CGRect(x: room.x, y: top, width: room.width, height: 236), x = from.minX, left = end.minX + 24
            var start = ["t:a": words("Series por músculo", x, top - 54, 150, 26)], ends = ["t:a": words("Series por músculo", left, end.minY + 28, 150, 26)]
            switch sheet {
            case .series:
                for column in 0..<6 {
                    let a = x + 12 + CGFloat(column) * (from.width - 24) / 6, b = left + CGFloat(column) * (end.width - 48) / 6, low = CGFloat(column) * 12
                    start["sn:\(column)"] = words("18½", a + 8, top + 12 + low, 36, 22); ends["sn:\(column)"] = words("18½", b + 14, end.minY + 94 + low, 36, 22)
                    start["sf:\(column)"] = words("faltan 14", a, top + 34 + low, 48, 14); ends["sf:\(column)"] = words("faltan 14", b + 8, end.minY + 116 + low, 48, 14)
                    start["co:\(column)"] = figure(a + 6, top + 54 + low, 40, 120 - low); ends["co:\(column)"] = figure(b + 12, end.minY + 136 + low, 40, 168 - low)
                    start["sm:\(column)"] = words("Espalda", a + 4, top + 180, 44, 14); ends["sm:\(column)"] = words("Espalda", b + 10, end.minY + 312, 44, 14)
                }
            case .marks:
                for row in 0..<3 {
                    let a = top + 12 + CGFloat(row) * 74, b = end.minY + 104 + CGFloat(row) * 126
                    start["n:\(row)"] = words("Banca", x + 16, a, 46, 20); ends["n:\(row)"] = words("Banca", left, b + 16, 46, 20)
                    start["l:\(row)"] = figure(x + 100, a + 6, 90, 34); ends["l:\(row)"] = figure(left + 105, b, 290, 40)
                    start["k:\(row)"] = words("197.5", from.maxX - 96, a - 4, 80, 30); ends["k:\(row)"] = words("197.5", end.maxX - 116, b, 92, 34)
                }
            case .history:
                for cell in 0..<28 {
                    let across = CGFloat(cell % 7), down = CGFloat(cell / 7)
                    start["d:\(cell)"] = figure(x + 14 + across * (from.width - 28) / 7, top + 40 + down * 44, 40, 36)
                    ends["d:\(cell)"] = figure(left + across * (end.width - 48) / 7, end.minY + 120 + down * 46, 46, 38)
                }
            }
            let ceiling = top - 84, journey = HoyJourney(from: from, to: end, radius: 24, ceiling: ceiling, start: start, end: ends), title = try #require(journey.trips.first { $0.id == "t:a" })
            #expect(journey.faults(to: end).filter { $0.contains("t:a") }.isEmpty, "ficha en \(top): \(journey.faults(to: end))")
            for step in 0...100 {
                let p = CGFloat(step) / 100, bottom = HoyEase.mix(from.maxY, end.maxY, p), reads = title.reads(p)
                for trip in journey.trips where trip.id != "t:a" {
                    #expect(!trip.covers(p).contains { box in reads.contains { $0.insetBy(dx: 1, dy: 1).intersects(box) } }, "ficha en \(top), \(step) %: \(trip.id) pasa sobre el título")
                    #expect(trip.ink(p).maxY <= bottom + 1, "ficha en \(top), \(step) %: \(trip.id) se sale por abajo")
                }
            }
            if sheet == .series {
                for column in 0..<6 {
                    let note = try #require(journey.trips.first { $0.id == "sf:\(column)" }), bar = try #require(journey.trips.first { $0.id == "co:\(column)" })
                    #expect((0...100).allSatisfy { note.ink(CGFloat($0) / 100).maxY <= (bar.covers(CGFloat($0) / 100).first?.minY ?? 0) + 1 }, "ficha en \(top): la barra \(column) tapa su texto")
                }
            }
            // O todo a su paso de siempre, o todo al del título.
            let others = Set(journey.trips.filter { $0.id != "t:a" }.map(\.lag))
            #expect(others == [1] || others == [title.lag])
            guard title.lag > 1, others == [title.lag] else { continue }
            together += 1
            // Sin subir juntos, sí lo alcanzaba.
            var apart = journey
            for index in apart.trips.indices where apart.trips[index].id != "t:a" { apart.trips[index].lag = 1 }
            #expect((0...100).contains { step in
                let p = CGFloat(step) / 100, reads = title.reads(p)
                return apart.trips.contains { trip in trip.id != "t:a" && trip.covers(p).contains { box in reads.contains { $0.intersects(box) } } }
            })
        }
        if sheet == .series, room.name == "Duo abierto" { #expect(together > 0, "En Duo abierto las barras sí lo alcanzaban") }
    }

    @Test("Con dos meses en la hoja, noviembre no cruza a diciembre: aparece en su lugar; con uno, todos viajan")
    func monthsDoNotCross() {
        func day(_ column: Int, _ y: CGFloat, _ width: CGFloat) -> HoyBoard.Piece { .init(rect: CGRect(x: 20 + CGFloat(column) * (width + 8), y: y, width: width, height: 36), look: .figure(HoyFigure(fill: .green, face: HoyDayFace(number: 1, ink: .white)))) }
        // En la ficha, cinco semanas seguidas: la del 23 de noviembre primero. En la hoja, diciembre arriba.
        var start: [String: HoyBoard.Piece] = [:], both: [String: HoyBoard.Piece] = [:], one: [String: HoyBoard.Piece] = [:]
        for column in 0..<7 {
            for week in 0..<5 {
                let key = "d:\(week)-\(column)", isNovember = week == 0 || week == 1 && column == 0
                start[key] = day(column, 420 + CGFloat(week) * 42, 40)
                both[key] = day(column, isNovember ? 420 + CGFloat(week) * 42 : 120 + CGFloat(week) * 42, 60)
                if !isNovember { one[key] = both[key] }
            }
        }
        let from = CGRect(x: 16, y: 400, width: 360, height: 230), end = CGRect(x: 8, y: 60, width: 500, height: 600)
        let two = HoyJourney(from: from, to: end, radius: 24, start: start, end: both)
        #expect(Set(two.trips.map(\.id)) == Set(one.keys))
        #expect(two.faults(to: end).isEmpty, "\(two.faults(to: end))")
        #expect(HoyJourney(from: from, to: end, radius: 24, start: start, end: one).trips.count == one.count)
        // El mes que se queda en la ficha no se enseña mientras los días del otro le pasan por encima, ni al abrir ni al cerrar.
        var quiet = HoyQuiet()
        quiet.tileDays = start.filter { one[$0.key] == nil }.mapValues(\.rect)
        #expect(quiet.tileDays.count == 8)
        #expect(two.crossings(to: end, quiet: quiet).isEmpty, "\(two.crossings(to: end, quiet: quiet))")
        #expect(HoyJourney.shows(0, past: two.rests) == 1)
        #expect(HoyJourney.shows(HoyPaneMotion.covers, past: two.rests) == 0)
    }

    @Test("El remate de la línea no pasa sobre su número: se le pone debajo antes de alcanzarlo", arguments: [CGFloat(150), 306, 470])
    func lineClearsItsNumber(top: CGFloat) {
        func words(_ rect: CGRect) -> HoyBoard.Piece { .init(rect: rect, look: .words(HoyWords(text: "197.5"))) }
        func line(_ rect: CGRect) -> HoyBoard.Piece { .init(rect: rect, look: .trace(HoyTrace([(0, 180), (0.5, 190), (1, 197.5)], ink: .orange))) }
        let from = CGRect(x: 16, y: top, width: 360, height: 78), end = CGRect(x: 8, y: 150, width: 450, height: 520)
        let journey = HoyJourney(from: from, to: end, radius: 24, start: ["k:b": words(CGRect(x: 270, y: top + 8, width: 96, height: 32)), "l:b": line(CGRect(x: 138, y: top + 26, width: 92, height: 24))],
                                 end: ["k:b": words(CGRect(x: 150, y: 206, width: 110, height: 40)), "l:b": line(CGRect(x: 48, y: 262, width: 330, height: 80))])
        #expect(journey.crossings(to: end, quiet: HoyQuiet()).isEmpty, "\(journey.crossings(to: end, quiet: HoyQuiet()))")
    }

    @Test("La línea de una marca no se sale de su hoja mientras crece ni mientras se va, y tampoco pasa sobre su número", arguments: [CGFloat(150), 190, 230, 306, 470])
    func lineStaysInItsSheet(top: CGFloat) {
        func words(_ rect: CGRect) -> HoyBoard.Piece { .init(rect: rect, look: .words(HoyWords(text: "197.5"))) }
        func line(_ rect: CGRect) -> HoyBoard.Piece { .init(rect: rect, look: .trace(HoyTrace([(0, 180), (0.5, 190), (1, 197.5)], ink: .orange))) }
        let from = CGRect(x: 16, y: top, width: 376, height: 78), end = CGRect(x: 8, y: 150, width: 450, height: 520)
        let journey = HoyJourney(from: from, to: end, radius: 24, start: ["k:b": words(CGRect(x: 276, y: top + 8, width: 96, height: 32)), "l:b": line(CGRect(x: 149, y: top + 26, width: 88, height: 30))],
                                 end: ["k:b": words(CGRect(x: 24, y: 206, width: 110, height: 40)), "l:b": line(CGRect(x: 48, y: 380, width: 330, height: 190))])
        #expect(journey.faults(to: end).isEmpty, "\(journey.faults(to: end))")
        #expect(journey.crossings(to: end, quiet: HoyQuiet()).isEmpty, "\(journey.crossings(to: end, quiet: HoyQuiet()))")
    }

    @Test("El título de la primera sección no sube sobre la fila del aviso, que está en otro tablero")
    func firstTitleHasACeiling() throws {
        let board = HoyBoard()
        board.pieces[.init(tile: HoyBoard.title("marks"), key: "t:marks")] = .init(rect: CGRect(x: 0, y: 17, width: 100, height: 26), look: .words(HoyWords(text: "Tus marcas")))
        #expect(board.ceiling(over: "marks") == 0)
        // Con una ficha encima, manda esa.
        board.tiles["week"] = .init(rect: CGRect(x: 0, y: -300, width: 200, height: 290), radius: 24)
        #expect(board.ceiling(over: "marks") == -10)
        #expect(board.ceiling(over: "otra") == nil)
    }

    @Test("El nombre largo de la rutina cabe al abrir y volver, también con letra grande", arguments: [false, true])
    func longRoutineName(large: Bool) throws {
        let key = "rn:empuje-b", name = "Empuje pesado con énfasis en hombro"
        let row = CGRect(x: 32, y: 300, width: 320, height: large ? 160 : 88)
        let sheet = CGRect(x: 8, y: 120, width: 368, height: 500)
        let first = CGRect(x: 76, y: 312, width: large ? 240 : 170, height: large ? 96 : 40)
        let last = CGRect(x: 32, y: 148, width: 280, height: large ? 34 : 26)
        let a = HoyWords(text: name, lines: large ? nil : 2)
        let b = HoyWords(text: name, style: .sectionTitle)
        let journey = HoyJourney(from: row, to: sheet, radius: 24,
                                 start: [key: .init(rect: first, look: .words(a))],
                                 end: [key: .init(rect: last, look: .words(b))])
        let faults = journey.faults(to: sheet)
        #expect(faults.isEmpty)
        let trip = try #require(journey.trips.first)
        for step in 0...200 {
            let p = CGFloat(100 - abs(100 - step)) / 100
            let box = trip.ink(p).insetBy(dx: -0.01, dy: -0.01)
            let fits = trip.reads(p).allSatisfy { box.contains($0) }
            #expect(fits, "Cuadro \(step)")
        }
    }

    @Test("El color de una rutina se encoge a un punto y se abre como barra debajo del nombre, sin pasarle por atrás", arguments: [60, 180, 250] as [CGFloat])
    func inkClearsTheName(width: CGFloat) throws {
        func ink(_ rect: CGRect) -> HoyBoard.Piece { .init(rect: rect, look: .figure(HoyFigure(fill: .orange))) }
        let from = CGRect(x: 24, y: 300, width: 380, height: 62), to = CGRect(x: 8, y: 150, width: 396, height: 480)
        let circle = CGRect(x: 24, y: 315, width: 32, height: 32), bar = CGRect(x: 24, y: 232, width: 364, height: 6)
        let journey = HoyJourney(from: from, to: to, radius: 24,
                                 start: ["rc:a": ink(circle), "rn:a": piece(CGRect(x: 70, y: 312, width: width, height: 20), "Empuje")],
                                 end: ["rc:a": ink(bar), "rn:a": piece(CGRect(x: 24, y: 172, width: width * 1.2, height: 24), "Empuje")])
        #expect(journey.faults(to: to).isEmpty)
        let trip = try #require(journey.trips.first { $0.id == "rc:a" })
        #expect(trip.size(0) == circle.size && trip.size(1) == bar.size && trip.center(0) == CGPoint(x: circle.minX, y: circle.midY) && trip.center(1) == CGPoint(x: bar.minX, y: bar.midY))
        #expect(trip.size(0.45).width == bar.height && trip.size(0.45).height == bar.height)
    }

    @Test("La portada de un programa cede lo justo para que el último día quede a medias arriba del botón; si caben todos, nada", arguments: [CGFloat(330), 361, 390, 410])
    func programShowsThereIsMore(room: CGFloat) {
        let row = CenitButtonHeight.minTapTarget, top: CGFloat = 281, yields = HoyProgramSheet.yields(room: room, top: top, days: 5)
        #expect(yields >= 0 && yields < row)
        let last = (room - top + yields).truncatingRemainder(dividingBy: row)
        #expect(last > row / 2 && last < row)
        #expect(HoyProgramSheet.yields(room: 600, top: top, days: 5) == 0 && HoyProgramSheet.yields(room: .infinity, top: top, days: 5) == 0)
    }

    @Test("Un peso sin anotar no es cero: «4 × 8»; con tu peso sigue su regla")
    func noWeightIsNotZero() {
        func item(_ weight: Double, bodyweight: Bool = false) -> RoutineDraft.DraftItem {
            .init(exerciseKey: "x", name: "Remo", muscle: .back, loadKind: .machine, isBodyweight: bodyweight, sets: (0..<4).map { _ in .init(spec: SetSpec(kind: .normal, weight: weight, reps: 8)) })
        }
        #expect(RoutineDraft.planLine(item(0)) == "4 × 8")
        #expect(RoutineDraft.planLine(item(60)).hasPrefix("4 × 8 · 60"))
        #expect(RoutineDraft.planLine(item(0, bodyweight: true)) != "4 × 8")
    }

    @Test("Si la página se corre de lado, todo se vuelve a medir; al bajarla, no")
    func measuresAgain() {
        let board = HoyBoard()
        board.placed(CGPoint(x: 82, y: 0), inSheet: .zero, isPage: true)
        let turn = board.turn
        board.placed(CGPoint(x: 82, y: -300), inSheet: .zero, isPage: true)
        #expect(board.turn == turn)
        board.placed(CGPoint(x: 0, y: -300), inSheet: .zero, isPage: true)
        #expect(board.turn == turn + 1 && board.onScreen == CGPoint(x: 0, y: -300))
    }

    @Test("La manija no se ve mientras el título de la página la cruza")
    func grabWaits() {
        let from = CGRect(x: 16, y: 520, width: 360, height: 62), end = CGRect(x: 8, y: 460, width: 450, height: 210)
        let title = [CGRect(x: 16, y: 484, width: 180, height: 26), CGRect(x: 32, y: 488, width: 180, height: 26)].map { HoyBoard.Piece(rect: $0, look: .words(HoyWords(text: "Series por músculo"))) }
        let journey = HoyJourney(from: from, to: end, radius: 24, start: ["t:series": title[0]], end: ["t:series": title[1]])
        #expect(journey.grab(0.5, end: end, room: 28) == 0 && journey.grab(1, end: end, room: 28) == 1)
        #expect(HoyJourney(from: from, radius: 24, start: [:], end: [:]).grab(0.5, end: end, room: 28) == 1)
    }

    @Test("Se cierra al soltarla pasado el 30 % del camino o a 550 pt/s; hacia arriba se queda")
    func closing() {
        #expect(HoyPaneMotion.closes(p: 0.69, speed: 0) && !HoyPaneMotion.closes(p: 0.71, speed: 0))
        #expect(HoyPaneMotion.closes(p: 0.95, speed: 551) && !HoyPaneMotion.closes(p: 0.95, speed: 549))
        #expect(!HoyPaneMotion.closes(p: 0.4, speed: -300))
        #expect(HoyStage.held(p: 1, translation: -100, travel: 400) < 1.05 && HoyStage.held(p: 1, translation: 9_000, travel: 400) == 0.12)
    }

    @Test func detalleReemplazaSinApilar() throws {
        let rect = CGRect(x: 72, y: 490, width: 140, height: 44)
        for kind in [BentoSheet.strength, .body, .streak] {
            let stage = HoyStage()
            stage.open(.week, from: nil, tile: "week")
            let first = try #require(stage.top)
            first.p = 1
            stage.replace(.panel(kind), from: first, rect: rect)
            let detail = try #require(stage.top)
            #expect(stage.panes.count == 1)
            #expect(detail.route == .detail(.panel(kind)))
            #expect(detail.board?.tiles[detail.tile]?.rect == rect)
            stage.replace(.panel(.strength), from: first, rect: rect)
            #expect(stage.top === detail)
            if kind == .streak {
                detail.p = 1
                stage.replace(.date(canvasToday), from: detail, rect: rect)
                #expect(stage.panes.count == 1)
                #expect(stage.top?.previous === detail)
            }
        }
    }

    @Test("Dos toques seguidos no abren dos hojas, y una hoja puede abrir otra")
    func oneSheetPerTap() {
        let stage = HoyStage(), page = HoyBoard()
        stage.open(.week, from: page, tile: "week")
        stage.open(.weight, from: page, tile: "weight")
        #expect(stage.panes.map(\.route) == [.week])
        stage.open(.day(canvasToday), from: stage.panes[0].list, tile: "x")
        #expect(stage.panes.count == 2)
    }

    @Test("Una misma pieza en dos fichas no se confunde: cada hoja toma la que está en la suya")
    func piecesByTile() {
        let board = HoyBoard()
        board.pieces[.init(tile: "week", key: "d:1")] = piece(CGRect(x: 10, y: 10, width: 20, height: 20), "a")
        board.pieces[.init(tile: "history", key: "d:1")] = piece(CGRect(x: 10, y: 300, width: 20, height: 20), "b")
        #expect(board.pieces(in: CGRect(x: 0, y: 0, width: 100, height: 100))["d:1"]?.name.tile == "week")
        #expect(board.pieces(in: CGRect(x: 0, y: 250, width: 100, height: 100))["d:1"]?.name.tile == "history")
        // El título de la sección va arriba de su ficha y viaja con ella, y solo con ella.
        board.pieces[.init(tile: HoyBoard.title("history"), key: "t:history")] = piece(CGRect(x: 10, y: 230, width: 60, height: 20), "Historial")
        #expect(board.pieces(of: "history", in: CGRect(x: 0, y: 250, width: 100, height: 100))["t:history"] != nil)
        #expect(board.pieces(of: "week", in: CGRect(x: 0, y: 0, width: 100, height: 100))["t:history"] == nil)
    }

    @Test("El punto va siempre encima de la línea y avisa una vez por sesión")
    func scrub() {
        let trace = HoyTrace([(0, 100), (0.5, 105), (1, 102.5)], ink: .red), size = CGSize(width: 200, height: 50)
        #expect(trace.nearest(0.1) == 0 && trace.nearest(0.3) == 1 && trace.nearest(0.9) == 2)
        #expect(trace.place(at: 0, in: size) == CGPoint(x: 0, y: 50) && trace.place(at: 0.5, in: size) == CGPoint(x: 100, y: 0))
        #expect(abs(trace.place(at: 0.25, in: size).y - 25) < 0.01)
        var steps: [Int] = []
        for x in stride(from: CGFloat(1), through: 0, by: -0.01) where steps.last != trace.nearest(x) { steps.append(trace.nearest(x)) }
        #expect(steps == [2, 1, 0])
    }

    @Test("Tu peso: el promedio de cada semana, y el cambio es la resta de lo que se lee", arguments: [MassUnit.kilograms, .pounds])
    func weeklyWeight(unit: MassUnit) throws {
        let day: TimeInterval = 86_400
        let readings = (0..<90).map { BodyMassReading(date: canvasToday.addingTimeInterval(Double($0 - 89) * day), kilograms: 80.04 - Double($0) * 0.0137 + ($0.isMultiple(of: 2) ? 0.31 : -0.27)) }
        let weight = try #require(HoyWeeklyWeight(readings, now: canvasToday, unit: unit))
        let first = (unit.value(weight.first) * 10).rounded() / 10, latest = (unit.value(weight.latest) * 10).rounded() / 10
        let change = unit.value(try #require(weight.change))
        #expect(abs(unit.value(weight.latest) - latest) < 1e-6 && abs(change - (latest - first)) < 1e-6)
        #expect(weight.scale.upperBound - weight.scale.lowerBound >= HoyWeeklyWeight.least - 1e-9)
        #expect(weight.places.first?.at == 0 && weight.places.last?.at == 1)
        #expect(HoyWeeklyWeight([], now: canvasToday, unit: unit) == nil)
        #expect(HoyWeeklyWeight([readings[0]], now: canvasToday, unit: unit)?.change == nil)
    }
}

/// Las portadas de tela de los programas.
@MainActor
@Suite("Portadas de los programas")
struct PortadasTests {
    @Test("Cada uno de los 35 programas tiene su grupo, uno solo, y su portada existe")
    func everyProgramHasItsCover() {
        #expect(ProgramCatalog.all.count == 35)
        for program in ProgramCatalog.all { #expect(ProgramNeed.allCases.count { $0.programIDs.contains(program.id) } == 1, "\(program.id)") }
        for need in ProgramNeed.allCases {
            #expect(need.programs.count == need.programIDs.count, "\(need.rawValue) nombra un programa que no existe")
            #expect(UIImage(named: need.cover) != nil, "Falta la portada \(need.cover)")
        }
        #expect(ProgramNeed.picks.compactMap(ProgramNeed.of) == [.start, .time, .strength, .strengthMuscle, .muscle, .better, .home, .focus, .sport])
    }
}

@MainActor
struct InicioSueltaTests {
    @Test("Al cerrarla con el dedo sale de donde se soltó y llega derecha a su ficha antes de volverse transparente", arguments: [0.12, 0.2, 0.4, 0.69, 1.0])
    func llegaDerecha(dropped: Double) {
        let dropped = CGFloat(dropped)
        #expect(abs(HoyPaneMotion.pull(80, p: dropped, dropped: dropped) - 80) < 0.01)
        #expect(HoyPaneMotion.pull(80, p: min(HoyPaneMotion.covers * 1.5, dropped * 0.6), dropped: dropped) == 0)
        #expect(HoyPaneMotion.pull(80, p: 0.5, dropped: nil) == 80)
    }
}

/// El Duo cerrado mide 466 × 678: contraído, la tarjeta se ajusta para que la fila, la zona y los inicios rápidos quepan completos.
@MainActor
struct InicioDuoCabeTests {
    @Test("Con aviso o sin él, y en un descanso, todo termina en el mismo lugar y antes de la orilla")
    func todoCabe() {
        let place = HoyEntryPlace(top: HoyView.shortEdge, isShort: true), row = CenitButtonHeight.row, gap = HoyRhythm.neighbor, zone: CGFloat = 100
        let start = place.date + CenitButtonHeight.minTapTarget + place.fall
        var ends: Set<CGFloat> = []
        for notice in [true, false] {
            for quick in [true, false] {
                let card = HoyCardFrame<EmptyView>.short(notice: notice, quick: quick)
                ends.insert(start + card + gap + (notice ? HoyRow.tall : row) + gap + zone + (quick ? gap + row : 0))
            }
        }
        #expect(ends.count == 1)
        #expect((ends.first ?? .infinity) + HoyView.shortEdge <= 678)
    }
}

extension InicioModosTests {
    @Test("Las seis barras comparten base con letra normal y grande", arguments: [DynamicTypeSize.large, .xxxLarge])
    func muscleBases(size: DynamicTypeSize) throws {
        let regions: [MuscleRegion] = [.back, .arms, .shoulders, .legs, .chest, .core]
        let done = [18.5, 11.5, 6, 19.5, 0, 3]
        let ahead = [14.0, 18, 14, 0, 8.5, 0]
        let rows = regions.enumerated().map { i, region in
            HoySeries.Row(region: region, sources: [
                .init(id: "done", name: "", day: canvasToday, sets: done[i], isDone: true),
                .init(id: "ahead", name: "", day: canvasToday, sets: ahead[i], isDone: false)
            ])
        }
        let board = HoyBoard()
        let chart = HoyMuscleColumns(rows: rows, showsStatus: true, picked: .constant(nil))
            .frame(width: 402).dynamicTypeSize(size).hoyBoard(board)
        let scene = try #require(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        let host = UIHostingController(rootView: chart)
        let window = UIWindow(windowScene: scene)
        window.rootViewController = host
        window.isHidden = false
        defer { window.isHidden = true }
        host.view.layoutIfNeeded()
        RunLoop.main.run(until: Date().addingTimeInterval(0.4))
        let bases = board.pieces.filter { $0.key.key.hasPrefix("co:") }.values.map(\.rect.maxY)
        #expect(bases.count == 6)
        let first = try #require(bases.min())
        let last = try #require(bases.max())
        #expect(last - first <= 0.5)
    }

    @Test func hojaBajoCamara() {
        let size = CGSize(width: 466, height: 678)
        for bottom: CGFloat in [0, 34] {
            let height = HoySheetLimit.height(in: size, bottom: bottom, content: 2000)
            let top = size.height - bottom - height - HoyStage.margin
            #expect(top == HoyStageLayer.camera)
            #expect(HoySheetLimit.height(in: size, bottom: bottom, content: 150) == 150)
        }
    }
}

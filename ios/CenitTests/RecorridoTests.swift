import Testing
import Foundation
import SwiftUI
import SwiftData
import AVFoundation
import CenitCore
import CenitDesign
@testable import Cenit

/// El recorrido inicial.
@MainActor
@Suite("Recorrido inicial")
struct RecorridoTests {
    private func fresh() throws -> (ModelContext, UserDefaults) {
        let name = "recorrido-\(UUID().uuidString)"
        return (try makeFreshContext(), try #require(UserDefaults(suiteName: name)))
    }

    // MARK: Lo que se ofrece

    @Test func everyNeedOpensAProgramWithItsFigureAndExample() throws {
        #expect(RecorridoNeed.all.count == 24)
        #expect(Set(RecorridoNeed.all.map(\.id)).count == 24)
        for need in RecorridoNeed.all {
            for days in 1...6 {
                for usesBarbell in [true, false] {
                    let id = RecorridoModel.programID(need: need, days: days, usesBarbell: usesBarbell)
                    let program = try #require(ProgramCatalog.program(id), "\(need.id) abre \(id), que no existe")
                    #expect(RecorridoShowcase.of(id) != nil, "\(id) no tiene figura")
                    for unit in [MassUnit.kilograms, .pounds] {
                        let example = try #require(RecorridoExample(program: program, unit: unit), "\(id) no tiene ejemplo")
                        #expect(example.sets > 0 && example.rest > 0)
                    }
                }
            }
        }
        #expect(RecorridoDoor.allCases.allSatisfy { !$0.needs.isEmpty })
    }

    @Test func everyProgramExplainsItselfWithRealStudies() throws {
        for id in RecorridoShowcase.all.keys {
            let reasons = RecorridoReason.reasons(of: id)
            #expect(!reasons.isEmpty, "\(id) no dice por qué funciona")
            for reason in reasons {
                #expect(!reason.here.isEmpty && !reason.exact.isEmpty && !reason.who.isEmpty, "\(id): \(reason.id)")
                #expect(!reason.studies.isEmpty, "\(id): \(reason.id) no tiene estudio")
                #expect(RecorridoPlain.text(reason.id.components(separatedBy: "-").last ?? "") != nil, "\(reason.id) no está en palabras simples")
            }
        }
        #expect(RecorridoReason.progression() != nil)
    }

    /// Ningún lugar pide un ejercicio que el maniquí no tenga en su lista: donde falte, no se ve nada, nunca otro movimiento.
    @Test func everyFigureHasItsPiece() {
        let keys = Set(RecorridoShowcase.all.values.map(\.cover) + RecorridoDoor.allCases.map(\.figure) + RecorridoOwnWay.allCases.map(\.figure)
            + RecorridoEmpty.allCases.map(\.figure) + ["overhead-press"])
        let missing = keys.filter { ManiquiLibrary.pieces[$0] == nil || ManiquiLibrary.still($0) == nil }.sorted()
        #expect(missing.isEmpty, "Faltan: \(missing.joined(separator: ", "))")
    }

    /// El muñeco completo: 28 posturas y 17 que se mueven. Quien llega a un ejercicio de estos lo ve moverse.
    @Test func everyPieceIsInTheApp() {
        let moving: Set = ["squat", "goblet-squat", "lat-pulldown", "machine-chest-press", "leg-press", "overhead-press", "push-up", "bent-over-db-row",
                           "pull-up", "machine-row", "hip-thrust", "db-bench-press", "db-row", "band-chest-press", "superman", "deadlift", "db-curl"]
        #expect(ManiquiLibrary.pieces.count == 28)
        #expect(ManiquiLibrary.pieces.keys.filter { ManiquiLibrary.still($0) == nil }.sorted() == [])
        #expect(Set(ManiquiLibrary.pieces.keys.filter { ManiquiLibrary.video($0) != nil }) == moving)
    }

    /// Al empezar a moverse la figura no brinca: el primer cuadro del video es su imagen quieta. Falla si alguien cambia una y no la otra.
    @Test func everyVideoStartsOnItsStill() async throws {
        for key in ManiquiLibrary.pieces.keys.sorted() {
            guard let url = ManiquiLibrary.video(key) else { continue }
            let still = try #require(ManiquiLibrary.still(key)?.cgImage, "\(key) no tiene imagen quieta")
            let video = AVAssetImageGenerator(asset: AVURLAsset(url: url))
            video.requestedTimeToleranceBefore = .zero
            video.requestedTimeToleranceAfter = .zero
            let first = try await video.image(at: .zero).image
            #expect(first.width == still.width && first.height == still.height, "\(key): el video y la imagen no miden lo mismo")
            let share = Self.changed(still, first)
            #expect(share < 0.002, "\(key): cambia \(share * 100) % de la figura al empezar a moverse")
        }
    }

    /// Qué parte de la figura se ve distinta entre dos imágenes, las dos sobre el mismo gris.
    private static func changed(_ a: CGImage, _ b: CGImage) -> Double {
        let w = 240, h = 240 * a.height / a.width
        func gray(_ image: CGImage) -> [UInt8] {
            var px = [UInt8](repeating: 0, count: w * h)
            px.withUnsafeMutableBytes {
                let context = CGContext(data: $0.baseAddress, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w,
                                        space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.none.rawValue)!
                context.setFillColor(gray: 0.35, alpha: 1)
                context.fill(CGRect(x: 0, y: 0, width: w, height: h))
                context.interpolationQuality = .high
                context.draw(image, in: CGRect(x: 0, y: 0, width: w, height: h))
            }
            return px
        }
        let one = gray(a), other = gray(b), back = Int(one[0])
        let figure = one.indices.filter { abs(Int(one[$0]) - back) > 12 || abs(Int(other[$0]) - back) > 12 }
        return Double(figure.filter { abs(Int(one[$0]) - Int(other[$0])) > 24 }.count) / Double(max(figure.count, 1))
    }

    @Test func aiStaysOff() { #expect(RecorridoSwitch.connectsAI == false) }

    // MARK: Lo que se guarda

    @Test func finishingSavesProgramDaysAndGoal() throws {
        let (context, defaults) = try fresh()
        let model = RecorridoModel(context: context, defaults: defaults, now: { firstDayToday })
        model.open(.strength)
        model.choose(try #require(RecorridoNeed.need("musculo")))
        #expect(model.program?.id == "musculo-3")
        #expect(model.weekdays == [1, 3, 5])
        let routine = try #require(model.saveProgram())
        let active = try #require(ProgramStore.active(in: context))
        #expect(active.program?.id == "musculo-3")
        #expect(active.program?.days.compactMap(\.preferredWeekday) == [1, 3, 5])
        #expect((active.days ?? []).contains { $0.routineKey == routine.key })
        #expect(OnboardingState.existing(in: context)?.plannedWeekdays == [1, 3, 5])
        #expect(WeeklyGoals.current(in: context).workouts == 3)
        #expect(!FirstRun.needsOnboarding(in: context))
        #expect(defaults.data(forKey: RecorridoModel.progressKey) == nil)
    }

    /// «Hoy no, déjalo listo» y después «Empezar» no deja dos programas.
    @Test func savingTwiceKeepsOneProgram() throws {
        let (context, defaults) = try fresh()
        let model = RecorridoModel(context: context, defaults: defaults, now: { firstDayToday })
        model.open(.start)
        model.keepReady()
        model.saveReady(try #require(model.readyID))
        let count = try context.fetchCount(FetchDescriptor<Routine>())
        #expect(model.isReady && count > 0)
        model.saveProgram()
        #expect(try context.fetchCount(FetchDescriptor<Routine>()) == count)
    }

    /// Tu programa se guarda una sola vez y completo. Si la app se cierra antes, no quedó nada y el recorrido sigue; si se cierra
    /// después, abre con todo: sus días con rutina, el día de cada una y la bienvenida terminada.
    @Test func closingWhileSavingLeavesNothingHalfway() throws {
        let (context, defaults) = try fresh()
        let model = RecorridoModel(context: context, defaults: defaults, now: { firstDayToday })
        model.open(.start)
        model.keepReady()
        let days = try #require(model.scheduled).days.count
        let container = context.container, mine = ObjectIdentifier(container), seen = Saves()
        let before = try Self.saved(in: container)
        #expect(before.programs.isEmpty && before.routines.isEmpty && FirstRun.needsOnboarding(in: before.context))

        // Se revisa el almacén cada vez que algo se guarda: en ninguna está a medias.
        let watch = NotificationCenter.default.addObserver(forName: ModelContext.didSave, object: nil, queue: nil) { note in
            guard (note.object as? ModelContext).map({ ObjectIdentifier($0.container) }) == mine else { return }
            MainActor.assumeIsolated {
                seen.count += 1
                guard let after = try? Self.saved(in: container) else { Issue.record("No se pudo leer"); return }
                #expect(after.programs.count == 1 && after.programs.first?.days?.count == days && after.programs.first?.weeks?.isEmpty == false)
                for day in after.programs.first?.days ?? [] {
                    let routine = after.routines.first { $0.key == day.routineKey }
                    #expect(routine?.items?.isEmpty == false && routine?.weekdays.isEmpty == false)
                }
                #expect(!FirstRun.needsOnboarding(in: after.context))
            }
        }
        defer { NotificationCenter.default.removeObserver(watch) }
        model.saveReady(try #require(model.readyID))
        #expect(seen.count == 1 && !context.hasChanges && model.firstRoutineKey != nil)

        // «Empezar» después de dejarlo listo sigue en el mismo programa.
        #expect(model.saveProgram()?.key == model.firstRoutineKey)
        #expect(try Self.saved(in: container).programs.count == 1)
    }

    @MainActor private final class Saves { var count = 0 }
    /// Lo que encontraría la app al volver a abrir: solo lo que ya está en el almacén.
    private static func saved(in container: ModelContainer) throws -> (programs: [EnrolledProgram], routines: [Routine], context: ModelContext) {
        let opened = ModelContext(container)
        return (try opened.fetch(FetchDescriptor<EnrolledProgram>()), try opened.fetch(FetchDescriptor<Routine>()), opened)
    }

    @Test func practiceIsNeverSaved() throws {
        let (context, defaults) = try fresh()
        let model = RecorridoModel(context: context, defaults: defaults, now: { firstDayToday })
        model.open(.strength)
        model.go(.set)
        model.nudgeWeight(3)
        model.nudgeReps(2)
        let practiced = model.weight
        for step in [RecorridoModel.Step.rest, .raise, .record, .day] { model.go(step) }
        #expect(try context.fetchCount(FetchDescriptor<Workout>()) == 0)
        let routine = try #require(model.saveProgram())
        #expect(try context.fetchCount(FetchDescriptor<Workout>()) == 0)
        // Tampoco se cuela como el peso con el que empiezas.
        #expect(practiced > 0)
        #expect(routine.sortedItems.flatMap { $0.sets ?? [] }.allSatisfy { $0.weight == 0 })
    }

    // MARK: Retomar

    @Test func resumesWhereYouWere() throws {
        let (context, defaults) = try fresh()
        let model = RecorridoModel(context: context, defaults: defaults, now: { firstDayToday })
        model.open(.strength)
        model.choose(try #require(RecorridoNeed.need("fuerza")))
        model.go(.set)
        model.nudgeWeight(1)
        model.toggle(6)
        model.go(.record)
        let again = RecorridoModel(context: context, defaults: defaults, now: { firstDayToday })
        #expect(again.step == .record)
        #expect(again.need?.id == "fuerza" && again.door == .strength)
        #expect(again.weekdays == [1, 3, 5, 6])
        #expect(again.program?.id == model.program?.id)
        #expect(again.weight == model.weight && again.reps == model.reps)
        // El descanso del ejemplo empieza otra vez desde su serie.
        model.go(.rest)
        #expect(RecorridoModel(context: context, defaults: defaults).step == .set)
        RecorridoModel.forget(defaults)
        #expect(RecorridoModel(context: context, defaults: defaults).step == .cover)
    }

    @Test func resumesOnTheEmptyScreen() throws {
        let (context, defaults) = try fresh()
        let model = RecorridoModel(context: context, defaults: defaults)
        model.go(.needs)
        model.finish(without: .routine)
        let again = RecorridoModel(context: context, defaults: defaults)
        #expect(again.step == .empty && again.empty == .routine && again.back == .ownWay)
    }

    // MARK: A quién no le sale

    @Test func neverForWhoeverAlreadyTrains() throws {
        let (context, _) = try fresh()
        #expect(FirstRun.needsOnboarding(in: context))
        // Una sesión que llegó del reloj o de iCloud basta.
        context.insert(Workout(startedAt: firstDayToday, routineName: "Empuje", routineKey: "empuje", type: .empuje))
        #expect(!FirstRun.needsOnboarding(in: context))
    }

    /// Restaurar un respaldo a la mitad del recorrido lo da por terminado y olvida dónde ibas.
    @Test func restoringABackupEndsIt() throws {
        let source = try makeFreshContext()
        try Seed.run(in: source, now: canvasToday)
        let backup = try CenitBackup.read(try BackupExport.make(from: source, now: canvasToday).encoded())
        let (context, defaults) = try fresh()
        let model = RecorridoModel(context: context, defaults: defaults)
        model.open(.strength)
        model.go(.set)
        #expect(FirstRun.needsOnboarding(in: context))
        let app = AppModel(clock: FixedClock(now: canvasToday))
        app.welcomeRequested = true
        try app.restoreBackup(backup, context: context, defaults: defaults)
        #expect(!FirstRun.needsOnboarding(in: context))
        #expect(!app.welcomeRequested)
        #expect(defaults.data(forKey: RecorridoModel.progressKey) == nil)
    }

    /// Lo que llega del iCloud o del reloj a la mitad lo quita, en cualquier paso; lo que tú acabas de guardar, no.
    @Test func dataFromElsewhereEndsItAtAnyStep() throws {
        let (context, defaults) = try fresh()
        let model = RecorridoModel(context: context, defaults: defaults)
        #expect(model.yieldsToData)
        model.open(.strength)
        for step in [RecorridoModel.Step.program, .set, .rest, .raise, .record, .day] {
            model.go(step)
            #expect(model.yieldsToData, "\(step)")
        }
        model.go(.first)
        #expect(!model.yieldsToData)
    }

    // MARK: Los días

    @Test func daysSpreadAndChangeTheProgram() throws {
        #expect(RecorridoModel.spread([1, 2, 3, 4, 5], count: 3) == [1, 3, 5])
        #expect(RecorridoModel.spread([2, 4], count: 3) == [2, 4])
        #expect(RecorridoModel.spread([2, 4], count: 1) == [2])
        let (context, defaults) = try fresh()
        let model = RecorridoModel(context: context, defaults: defaults)
        model.choose(try #require(RecorridoNeed.need("fuerza")))
        #expect(model.program?.id == "fuerza-3")
        model.toggle(6)
        #expect(model.program?.id == "fuerza-4")
        model.toggleBarbell()
        #expect(model.program?.id == "empezar")
        // Siempre queda un día y nunca los siete.
        for weekday in 1...7 where !model.weekdays.contains(weekday) { model.toggle(weekday) }
        #expect(model.weekdays.count == 6)
        for weekday in model.weekdays { model.toggle(weekday) }
        #expect(model.weekdays.count == 1)
        #expect(model.scheduled != nil)
    }

    // MARK: El ejemplo

    @Test func exampleClimbsToARecord() throws {
        for id in RecorridoShowcase.all.keys {
            let example = try #require(ProgramCatalog.program(id).flatMap { RecorridoExample(program: $0, unit: .kilograms) })
            for reps in [1, example.range.lowerBound, example.startReps, example.range.upperBound, 30] {
                let weeks = example.weeks(weight: example.base ?? 0, reps: reps)
                #expect(weeks.count == 6 && weeks.last?.level == .record)
                #expect(weeks.map(\.level.rawValue) == weeks.map(\.level.rawValue).sorted())
                #expect(weeks[0].reps == reps)
            }
        }
        #expect(RecorridoPulse.beats(at: 0) == RecorridoPulse.peak)
        #expect(RecorridoPulse.beats(at: RecorridoPulse.length) == RecorridoPulse.goal)
    }

    // MARK: Volver a verlo

    /// Desde Ajustes es solo para verlo: por donde vayas y salgas donde salgas, tus datos quedan idénticos y el avance de un
    /// recorrido de verdad sigue donde estaba.
    @Test func watchingItAgainChangesNothing() throws {
        let context = try makeFreshContext()
        try Seed.run(in: context, now: canvasToday)
        let (_, defaults) = try fresh()
        let progress = Data("a medias".utf8)
        defaults.set(progress, forKey: RecorridoModel.progressKey)
        let before = try data(in: context)
        let app = AppModel(clock: FixedClock(now: canvasToday))
        for need in RecorridoNeed.all {
            let model = RecorridoModel(context: context, defaults: defaults, now: { canvasToday }, isReplay: true)
            #expect(model.step == .cover && model.need == nil)
            model.go(.needs)
            model.open(need.door)
            model.choose(need)
            for step in [RecorridoModel.Step.set, .rest, .raise, .record, .day] {
                model.go(step)
                model.nudgeWeight(2)
                model.nudgeReps(-1)
            }
            model.toggle(7)
            if need.id == RecorridoNeed.strength { model.toggleBarbell() }
            // Ni aunque algo llegara a pedirlo.
            #expect(model.saveProgram() == nil)
            model.keepReady()
            model.saveReady(UUID())
            model.complete()
            #expect(!model.isReady && !model.yieldsToData)
        }
        for way in RecorridoEmpty.allCases {
            let model = RecorridoModel(context: context, defaults: defaults, isReplay: true)
            model.go(.ownWay)
            model.finish(without: way)
            // De todas se regresa a escoger otra cosa.
            #expect(model.back != nil)
            model.change()
            #expect(model.step == .needs)
        }
        #expect(!context.hasChanges)
        #expect(try data(in: context) == before)
        #expect(defaults.data(forKey: RecorridoModel.progressKey) == progress)
        #expect(app.session == nil && app.walkthroughHandoff == nil)
    }

    /// Todo lo que entra en un respaldo, sin que cuente el orden en que se leyó.
    private func data(in context: ModelContext) throws -> String {
        func sorted(_ value: Any) -> String {
            switch value {
            case let list as [Any]: "[" + list.map(sorted).sorted().joined(separator: ",") + "]"
            case let object as [String: Any]: "{" + object.map { "\($0.key):\(sorted($0.value))" }.sorted().joined(separator: ",") + "}"
            default: "\(value)"
            }
        }
        return sorted(try JSONSerialization.jsonObject(with: BackupExport.make(from: context, now: canvasToday).encoded()))
    }

    // MARK: La salida al Inicio

    /// El Inicio sabe una sola vez que vienes del recorrido y dónde quedó la tarjeta; si la pantalla cambió, no.
    @Test func handsTheCardToHomeOnce() {
        let app = AppModel(), size = CGSize(width: 466, height: 678)
        let frame = RecorridoFrame(size: size, safe: EdgeInsets(top: 0, leading: 0, bottom: 21, trailing: 78), margins: EdgeInsets(top: 0, leading: 16, bottom: 0, trailing: 0))
        let handoff = RecorridoHandoff(frame: frame, extraRow: true, figure: "squat")
        #expect(handoff.card.minX == 16 && handoff.card.maxX == size.width - 78 && handoff.card.maxY < size.height)
        app.walkthroughHandoff = handoff
        #expect(app.takeWalkthroughHandoff(screen: size) == handoff)
        #expect(app.takeWalkthroughHandoff(screen: size) == nil)
        app.walkthroughHandoff = handoff
        #expect(app.takeWalkthroughHandoff(screen: CGSize(width: 930, height: 662)) == nil)
        #expect(app.walkthroughHandoff == nil)
    }

    /// En cada momento del viaje hay una tarjeta completa: la del recorrido no empieza a apagarse hasta que la del Inicio ya está
    /// debajo, y para entonces las dos ocupan el mismo lugar. Lo mismo con tu programa y su renglón.
    @Test(arguments: [0, 1])
    func theCardIsNeverMissing(ahead: Int) {
        typealias Beat = RecorridoLanding.Beat
        let from = CGRect(x: 16, y: 122, width: 372, height: 340)
        var places = RecorridoLanding.Places(deck: CGRect(x: 16, y: 110, width: 372, height: 334), row: CGRect(x: 16, y: 460, width: 372, height: 56), brand: .zero, count: 3, ahead: ahead)
        #expect(places.isMeasured && places.card.maxX <= places.deck.maxX && places.card.height == 334)
        let share = HoyLandingShare(p: 0, ahead: ahead), front = share.beat(ahead: 0), next = share.beat(ahead: 1)
        #expect(!front.enters && next.enters == (ahead == 0))
        for step in 0...1000 {
            let p = CGFloat(step) / 1000, ours = 1 - RecorridoLanding.share(p, Beat.cover), home = RecorridoLanding.share(p, Beat.lands)
            #expect(ours == 1 || home == 1, "En \(p) no hay una tarjeta completa")
            // La de enfrente está siempre: o la cubre la del recorrido o ya se ve.
            #expect(ours == 1 || RecorridoLanding.share(p, front.beat) == 1)
            if home > 0 { #expect(RecorridoLanding.place(p, from: from, to: places.card) == places.card, "En \(p) se verían dos tarjetas") }
            // Nunca va vacía: su botón sigue entero hasta que la de hoy ya se ve completa.
            #expect(RecorridoLanding.share(p, Beat.button) == 0 || ours == 0, "En \(p) la tarjeta va vacía")
        }
        #expect(RecorridoLanding.place(0, from: from, to: places.card) == from)
        // Con Reducir movimiento las palabras se van antes de que se lean las de ahora.
        #expect(RecorridoLanding.share(Beat.stillWords.upperBound, Beat.still) < 0.02 && RecorridoLanding.share(1, Beat.still) == 1)
        for beat in [Beat.lands, Beat.line, Beat.below, Beat.enters, front.beat, next.beat] { #expect(RecorridoLanding.share(1, beat) == 1) }
        #expect(HoyLandingShare() == HoyLandingShare(p: 1, ahead: 0))
        places.count = 1
        #expect(places.card.width == (ahead == 0 ? places.deck.width : HoyCardPose.peek))
    }

    /// Sin medidas o en otra pantalla no hay viaje: el recorrido solo se funde en el Inicio, que ya está completo.
    @Test func landingOnlyTravelsWhenItKnowsWhere() throws {
        let (context, defaults) = try fresh(), model = RecorridoModel(context: context, defaults: defaults)
        let frame = RecorridoFrame(size: CGSize(width: 466, height: 678), safe: EdgeInsets(), margins: EdgeInsets())
        let measured = RecorridoLanding.Places(deck: CGRect(x: 0, y: 100, width: 300, height: 334), row: CGRect(x: 0, y: 440, width: 300, height: 56))
        for (places, keeps, carries) in [(measured, true, true), (measured, false, false), (RecorridoLanding.Places(), true, false)] {
            let landing = RecorridoLanding(model: model, frame: frame)
            landing.places = places
            #expect(!landing.isReady && landing.p == 0)
            landing.ready(keeps: keeps)
            #expect(landing.isReady && landing.carries == carries)
        }
        #expect(!RecorridoLanding(model: model, frame: nil).carries)
    }

    // MARK: Las medidas

    @Test(arguments: [CGSize(width: 390, height: 844), CGSize(width: 375, height: 667), CGSize(width: 466, height: 678), CGSize(width: 930, height: 662), CGSize(width: 440, height: 956)])
    func everythingFits(size: CGSize) {
        let isClosed = size == CGSize(width: 466, height: 678)
        let safe = EdgeInsets(top: isClosed ? 0 : 50, leading: 0, bottom: 21, trailing: isClosed ? 78 : 0)
        let frame = RecorridoFrame(size: size, safe: safe, margins: EdgeInsets(top: 0, leading: 16, bottom: 0, trailing: isClosed ? 0 : 16))
        for step in [RecorridoModel.Step.program, .ownWay, .set, .rest, .raise, .record, .day, .empty, .first] {
            let slot = frame.slot(step)
            #expect(slot.height > 200 && slot.y >= frame.top && slot.y + slot.height <= size.height, "\(step) en \(size)")
        }
        let last = frame.row(nil)
        #expect(last.y + last.height + 48 <= size.height)
        #expect(frame.row(.start).y == frame.doorsTop)
        #expect(frame.day(7) + 22 <= size.width - safe.trailing)
        // «Saltar intro»: en la franja del Duo cerrado, a 16 del botón y sin salirse; en los demás, arriba.
        #expect(frame.skipsInRail == isClosed)
        if isClosed { #expect(frame.skipX - (frame.x + frame.width) == 16 && frame.skipX + RecorridoFrame.tall <= size.width) }
    }
}

extension RecorridoTests {
    @Test func onlyTheLastLaterTapCanSave() throws {
        let (context, defaults) = try fresh()
        let model = RecorridoModel(context: context, defaults: defaults, now: { firstDayToday })
        model.open(.strength)
        model.skip()
        model.keepReady()
        let first = try #require(model.readyID)
        model.toggle(1)
        model.toggle(2)
        model.keepReady()
        let last = try #require(model.readyID)
        #expect(!model.saveReady(first))
        let before = try Self.saved(in: context.container)
        #expect(before.programs.isEmpty && before.routines.isEmpty && FirstRun.needsOnboarding(in: before.context))
        #expect(model.saveReady(last))
        model.toggle(1)
        #expect(model.weekdays == [2, 3, 5])
        let after = try Self.saved(in: context.container)
        #expect(after.programs.count == 1)
        #expect(OnboardingState.existing(in: after.context)?.plannedWeekdays == [2, 3, 5])
        let program = try #require(after.programs.first?.program)
        #expect(program.days.compactMap(\.preferredWeekday) == [2, 3, 5])
        for day in program.days {
            let routine = try #require(after.routines.first { $0.key == day.routineKey })
            let weekday = try #require(day.preferredWeekday)
            #expect(routine.weekdays == [weekday])
        }
    }

    @Test func failedWriteKeepsTheDayAndRetriesAfterRelaunch() throws {
        let (context, defaults) = try fresh()
        let model = RecorridoModel(context: context, defaults: defaults, now: { firstDayToday })
        model.open(.strength)
        model.skip()
        model.toggle(1)
        model.toggle(2)
        model.keepReady()
        let id = try #require(model.readyID)
        let previous = SaveProblems.current
        SaveProblems.current = SaveProblems()
        defer { SaveProblems.current = previous }
        let failed = FailingSaveTarget()
        #expect(!model.saveReady(id, target: failed))
        #expect(SaveProblems.current.notice != nil)
        #expect(failed.attempts == 1 && !model.isReady && !model.hasSaved && model.step == .day)
        #expect(!context.hasChanges && FirstRun.needsOnboarding(in: context))
        let reopened = try Self.saved(in: context.container)
        #expect(reopened.routines.isEmpty && reopened.programs.isEmpty && FirstRun.needsOnboarding(in: reopened.context))
        let retry = RecorridoModel(context: reopened.context, defaults: defaults, now: { firstDayToday })
        #expect(retry.step == .day && retry.weekdays == [2, 3, 5])
        retry.keepReady()
        let retryID = try #require(retry.readyID)
        #expect(retry.saveReady(retryID))
        #expect(SaveProblems.current.notice == nil)
        let saved = try Self.saved(in: context.container)
        #expect(saved.programs.count == 1 && !FirstRun.needsOnboarding(in: saved.context))
        #expect(OnboardingState.existing(in: saved.context)?.plannedWeekdays == [2, 3, 5])
        #expect(defaults.data(forKey: RecorridoModel.progressKey) == nil)
    }

    @Test(arguments: [false, true])
    func incomingDataWinsAfterCancel(importing: Bool) throws {
        let (context, defaults) = try fresh()
        let model = RecorridoModel(context: context, defaults: defaults)
        let other = ModelContext(context.container)
        if importing {
            model.go(.ownWay)
            other.insert(Workout(startedAt: firstDayToday, routineName: "Reloj", routineKey: "", type: .full))
        } else {
            model.open(.strength)
            model.skip()
            model.keepReady()
            model.toggle(1)
            other.insert(Routine(key: "nube", name: "Nube", nameEN: "Cloud", type: .full, estimatedMinutes: 30))
        }
        try other.save()
        let incoming = try Self.saved(in: context.container)
        let workouts = try incoming.context.fetchCount(FetchDescriptor<Workout>())
        let hasData = !incoming.routines.isEmpty || workouts > 0
        if importing { #expect(!model.shouldYield(hasData: hasData, importing: true)) }
        #expect(model.shouldYield(hasData: hasData, importing: false))
        #expect(model.complete())
        let opened = try Self.saved(in: context.container)
        #expect(opened.programs.isEmpty && !FirstRun.needsOnboarding(in: opened.context))
        #expect(OnboardingState.existing(in: opened.context)?.completedAt != nil)
        #expect(defaults.data(forKey: RecorridoModel.progressKey) == nil)
    }
}

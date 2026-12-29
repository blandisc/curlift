import Testing
import Foundation
import SwiftUI
import SwiftData
import CenitCore
@testable import Cenit

/// La ficha de cada programa: la misma del recorrido en Biblioteca, «Cambiar» y «Tu programa», y las notas de la rutina.
@MainActor
@Suite("Ficha de los programas y notas a la vista")
struct ProgramFichaTests {
    @Test("Los 35 programas tienen todo lo que enseña su ficha, en los dos idiomas")
    func everyProgramFillsItsCard() throws {
        #expect(ProgramCatalog.all.count == 35)
        for program in ProgramCatalog.all {
            let guide = try #require(ProgramGuide.guide(program.id), "\(program.id) no tiene ficha")
            let cover = try #require(RecorridoShowcase.of(program.id)?.cover, "\(program.id) no tiene figura")
            #expect(ManiquiLibrary.still(cover) != nil, "\(program.id): falta la figura \(cover)")
            for english in [false, true] {
                #expect(!guide.audience.resolved(english: english).isEmpty && !guide.equipment.resolved(english: english).isEmpty)
                #expect(guide.notFor?.resolved(english: english).isEmpty == false, "\(program.id) no dice para quién no es")
                let reasons = RecorridoReason.reasons(of: program.id, english: english)
                #expect(reasons.count == guide.explanation.count)
                #expect(reasons.allSatisfy { !$0.plain.isEmpty && !$0.here.isEmpty && !$0.exact.isEmpty && !$0.studies.isEmpty }, "\(program.id)")
            }
            for day in program.days { #expect(guide.about(day, in: program) != nil, "\(program.id): \(day.id) no dice de qué se trata") }
        }
    }

    /// Dos programas del mismo grupo van juntos en la lista: con la misma figura no se distinguen.
    @Test func neighborsLookDifferent() {
        for need in ProgramNeed.allCases {
            let covers = need.programIDs.compactMap { RecorridoShowcase.of($0)?.cover }
            #expect(Set(covers).count == need.programIDs.count, "\(need.rawValue): \(covers)")
        }
    }

    @Test("Fuera del recorrido se usa su misma ficha, no una copia: una sola pieza dibuja la tarjeta y otra los motivos")
    func oneCard() throws {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().appending(path: "Cenit/Features")
        func source(_ path: String) throws -> String { try String(contentsOf: root.appending(path: path), encoding: .utf8) }
        #expect(try source("Programa/ProgramFichaView.swift").contains("RecorridoSheetCard("))
        #expect(try source("Programa/ProgramDeckView.swift").contains("RecorridoProgramCard("))
        #expect(try source("Biblioteca/LibraryPrograms.swift").contains("RecorridoProgramRow("))
        #expect(try source("Entrenar/RoutineNotesCard.swift").contains("RecorridoReasons("))
    }

    @Test("Biblioteca encuentra un programa por su nombre, su grupo, sus días o su equipo")
    func librarySearch() {
        func ids(_ query: String, need: ProgramNeed? = nil) -> [String] {
            LibraryPrograms.groups(need: need, query: query, english: false).flatMap(\.programs).map(\.id)
        }
        #expect(ids("").count == 35 && Set(ids("")).count == 35)
        #expect(ids("", need: .strength) == ["fuerza-2", "fuerza-3", "fuerza-4"])
        #expect(ids("dominadas").contains("dominadas-lastre"))
        #expect(ids("cinturón de lastre") == ["dominadas-lastre"])
        #expect(ids("zzz").isEmpty)
    }

    @Test("Antes de empezar, la pregunta dice para quién no es; al cambiar, además qué programa dejas y en qué semana")
    func startSaysWhatHappens() throws {
        let context = try makeContext()
        let program = try #require(ProgramCatalog.program("fuerza-3")), other = try #require(ProgramCatalog.program("musculo-3"))
        for active in [nil, other] {
            let text = ProgramStartQuestion.message(program, leaving: active, week: active.map { _ in 6 }, now: canvasToday, context: context)
            for word in RecorridoPlain.seeProfessional { #expect(text.contains(String(localized: word))) }
            #expect(active == nil || (text.contains(other.recorridoName) && text.contains("6") && text.contains("\(other.weeksCount)")))
        }
    }

    @Test("Al cambiar de programa, el que dejas ya no sale en tu semana; tus rutinas siguen ahí, y las tuyas conservan su día")
    func switchingFreesTheDays() throws {
        let context = try makeContext()
        LibraryCatalog.ensure(in: context)
        let own = Routine(key: "mia", name: "Mía", nameEN: "Mine", type: .full, estimatedMinutes: 30)
        own.weekdays = [6]
        context.insert(own)
        let old = ProgramStore.start(try #require(ProgramCatalog.program("musculo-5")), context: context, now: canvasToday)
        let oldKeys = Set(old.sortedDays.map(\.routineKey))
        let new = ProgramStore.start(try #require(ProgramCatalog.program("fuerza-3")), context: context, now: canvasToday)
        let routines = try context.fetch(FetchDescriptor<Routine>())
        #expect(oldKeys.isSubset(of: Set(routines.map(\.key))))
        #expect(routines.filter { oldKeys.contains($0.key) }.allSatisfy { $0.weekdays.isEmpty })
        #expect(routines.filter { new.sortedDays.map(\.routineKey).contains($0.key) }.allSatisfy { !$0.weekdays.isEmpty })
        #expect(own.weekdays == [6])
        #expect(old.endedAt != nil && ProgramStore.active(in: context)?.programID == "fuerza-3")
    }

    @Test("Ir a otro programa y regresar: nada se borra, lo que editaste sigue igual y tu rutina no se toca")
    func switchingAndComingBack() throws {
        let context = try makeContext()
        LibraryCatalog.ensure(in: context)
        let own = Routine(key: "mia", name: "Mía", nameEN: "Mine", type: .full, estimatedMinutes: 30)
        own.weekdays = [7]
        context.insert(own)
        let first = try #require(ProgramCatalog.program("fuerza-3")), second = try #require(ProgramCatalog.program("musculo-5"))
        func names(_ enrolled: EnrolledProgram) -> [String] { enrolled.sortedDays.map(\.routineKey) }
        func routine(_ key: String) throws -> Routine { try #require(try context.fetch(FetchDescriptor<Routine>()).first { $0.key == key }) }
        func shape(_ routine: Routine) -> [String] {
            [routine.name, "\(routine.estimatedMinutes)"] + routine.sortedItems.map { item in
                "\(item.exercise?.key ?? "")|\(item.minReps ?? 0)-\(item.maxReps ?? 0)|\(item.progressionData?.count ?? 0)|" + item.sortedSets.map { "\($0.weight)x\($0.reps)" }.joined(separator: ",")
            }
        }

        let before = names(ProgramStore.start(first, context: context, now: canvasToday)), edited = try routine(before[0])
        edited.name = "La mía de fuerza"
        let item = try #require(edited.sortedItems.first), set = try #require(item.sortedSets.first)
        (item.minReps, item.maxReps) = (7, 9)
        item.progressionData = nil
        set.weight = 61
        set.reps = 9
        context.delete(try #require(edited.sortedItems.last))
        RoutineNotes.write("El rack del fondo", for: edited.key, in: context)
        try context.save()
        let kept = shape(edited), keys = Set(try context.fetch(FetchDescriptor<Routine>()).map(\.key))

        ProgramStore.start(second, context: context, now: canvasToday.addingTimeInterval(86_400))
        let away = try before.map { try routine($0) }, now = Set(try context.fetch(FetchDescriptor<Routine>()).map(\.key))
        #expect(shape(away[0]) == kept && keys.isSubset(of: now))
        #expect(away.allSatisfy { $0.weekdays.isEmpty })
        #expect(own.weekdays == [7])

        let total = try context.fetch(FetchDescriptor<Routine>()).count
        let back = ProgramStore.start(first, context: context, now: canvasToday.addingTimeInterval(2 * 86_400))
        #expect(names(back) == before, "Son las mismas rutinas, no copias")
        #expect(try context.fetch(FetchDescriptor<Routine>()).count == total)
        let home = try before.map { try routine($0) }
        #expect(shape(home[0]) == kept, "Lo que editaste sigue igual")
        #expect(RoutineNotes.note(for: before[0], in: context)?.note == "El rack del fondo")
        #expect(home.allSatisfy { !$0.weekdays.isEmpty })
        #expect(own.weekdays == [7])
    }

    @Test("Entre el nombre y la figura quedan 12 de aire en los 35 programas, en los dos idiomas y en cada pantalla")
    func titleKeepsItsAir() throws {
        // Ancho de la tarjeta, alto de la pantalla: 17 Pro (sola y entre tarjetas), Pro Max, SE, Duo cerrado y abierto.
        let screens: [(width: CGFloat, height: CGFloat)] = [(370, 874), (342, 874), (408, 956), (380, 956), (343, 667), (315, 667), (372, 678), (344, 678), (532, 669), (919, 669)]
        for program in ProgramCatalog.all {
            for name in [program.name.es, program.name.en] {
                var named = program
                named.name = ProgramText(name, en: name)
                for screen in screens {
                    for type in [1, 1.2] as [CGFloat] {
                        let frame = RecorridoFrame(size: CGSize(width: screen.width, height: screen.height), safe: EdgeInsets(), margins: EdgeInsets(), type: type)
                        let card = RecorridoTitleRoom.card(named, frame: frame, height: frame.slot(.program).height)
                        let sheet = RecorridoTitleRoom.sheet(named, frame: frame, header: RecorridoSheetCard.header(short: frame.isShort))
                        for (room, size, leading) in [(card, frame.isShort ? 22 : 28, 4), (sheet, frame.isShort ? 28 : 34, 0)] as [(RecorridoTitleRoom, CGFloat, CGFloat)] {
                            let word = name.split(separator: " ").map { RecorridoTitleRoom.width(of: String($0), size: size * type) }.max() ?? 0
                            // Con la letra normal la figura siempre cabe donde se ve de verdad: la ficha va sola, no entre tarjetas.
                            if type == 1, size == (frame.isShort ? 22 : 28) || ![342, 380, 315, 344].contains(screen.width) {
                                #expect(room.hasFigure, "«\(name)» se queda sin figura en \(screen)")
                            }
                            #expect(word <= room.text, "«\(name)» parte una palabra en \(screen)")
                            #expect(leading + room.text + RecorridoTitleRoom.air <= room.edge + 0.5, "«\(name)» toca la figura en \(screen)")
                        }
                    }
                }
            }
        }
    }

    @Test("Una ficha que todavía no sigues dice «En este programa»")
    func notYoursYet() throws {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().appending(path: "Cenit/Features/Programa/ProgramFichaView.swift")
        #expect(try String(contentsOf: root, encoding: .utf8).contains("isYours: isActive"))
    }

    // MARK: Notas

    @Test("La rutina enseña los mismos motivos que la ficha; si el programa cambió o ya no se ofrece, los que se guardaron")
    func noteShowsItsReasons() throws {
        let program = try #require(ProgramCatalog.program("fuerza-3"))
        var explanation = try #require(RoutineExplanation(program: program, day: program.days[0]))
        let names = Set(program.days[0].exercises.map(\.exerciseKey))
        #expect(RecorridoReason.reasons(of: explanation, exercises: names).map(\.id) == RecorridoReason.reasons(of: program.id).map(\.id))
        #expect(RoutineNotesCard.summary(explanation, exercises: names, edited: false).hasPrefix("Curlift · "))

        let stored = ProgramText("Lo de antes", en: "The old one")
        explanation.ideas[0].text = stored
        explanation.programID = "ya-no-existe"
        let kept = RecorridoReason.reasons(of: explanation, exercises: names, english: false)
        #expect(kept.count == explanation.ideas.count)
        #expect(kept[0].here == "Lo de antes" && kept.allSatisfy { !$0.studies.isEmpty && $0.studies.allSatisfy { $0.url != nil } })
        #expect(Set(kept.map(\.id)).count == kept.count)
    }

    /// Lo que un texto puede nombrar, en español y en inglés, y lo que debe decir el nombre del ejercicio en la biblioteca. Aparte de
    /// la lista con la que se arma el archivo: esta lo comprueba con lo que se lee en pantalla.
    private static let spoken: [(es: String, en: String, name: String)] = [
        ("sentadilla", "squat", "sentadilla|thruster"), ("press (de )?banca", "bench press", "press banca"), ("press militar", "overhead press", "press militar"),
        ("press en el piso", "floor press", "press en el piso"), ("prensa", "leg press", "prensa"), ("peso muerto rumano", "romanian deadlift", "peso muerto rumano"),
        ("peso muerto(?! rumano)", "(?<!romanian )deadlift", "peso muerto(?! rumano)"), ("hip thrust", "hip thrust", "hip thrust"), ("swing", "swing", "swing"),
        ("lagartija", "push-up", "lagartija"), ("dominada", "pull-up|chin-up", "dominada"), ("fondos", "\\bdips\\b", "fondos"), ("jalones", "pulldown", "jalon"),
        ("\\bremos?\\b", "\\brows?\\b", "remo"), ("nordico", "nordic", "nordico"), ("copenhague", "copenhagen", "copenhague"), ("zancada", "lunge", "zancada"),
        ("\\bcurl(?! nordico| femoral)", "(?<!nordic |leg )\\bcurl", "curl(?! nordico| femoral)"), ("sobre la cabeza", "overhead extension", "sobre la cabeza"),
        ("aperturas", "\\bfly", "apertura"), ("saltos", "\\bjumps", "salto"), ("triceps", "triceps", "triceps|press frances"),
    ]

    private static func absent(in text: ProgramText, from names: [String]) -> [String] {
        func plain(_ text: String) -> String { text.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "es")) }
        func says(_ text: String, _ pattern: String) -> Bool { plain(text).range(of: pattern, options: .regularExpression) != nil }
        return spoken.filter { word in (says(text.es, word.es) || says(text.en, word.en)) && !names.contains { says($0, word.name) } }.map(\.name)
    }

    @Test("La nota de cada rutina de los 35 programas solo nombra ejercicios que esa rutina trae, igual en los dos idiomas")
    func noteOnlyNamesItsExercises() throws {
        let names = Dictionary(uniqueKeysWithValues: try makeFreshContext().fetch(FetchDescriptor<Exercise>()).map { ($0.key, $0.name) })
        var count: [Int: Int] = [:]
        for program in ProgramCatalog.all {
            for day in (program.rotation.flatMap { $0.isEmpty ? nil : $0 } ?? program.days) {
                let place = "\(program.id), \(day.name.es)", keys = Set(day.exercises.map(\.exerciseKey)), own = day.exercises.compactMap { names[$0.exerciseKey] }
                #expect(own.count == day.exercises.count)
                let explanation = try #require(RoutineExplanation(program: program, day: day))
                let about = try #require(explanation.about(for: keys), "\(place): de qué se trata nombra algo que no trae")
                #expect(Self.absent(in: about, from: own).isEmpty, "\(place): \(about.es)")
                let spanish = RecorridoReason.reasons(of: explanation, exercises: keys, english: false)
                let english = RecorridoReason.reasons(of: explanation, exercises: keys, english: true)
                #expect(spanish.map(\.id) == english.map(\.id), "\(place)")
                for (es, en) in zip(spanish, english) {
                    // Nunca un título solo: cada motivo dice qué se encontró, qué hace el programa y sus estudios.
                    for reason in [es, en] { #expect(!reason.plain.isEmpty && !reason.here.isEmpty && !reason.exact.isEmpty && !reason.studies.isEmpty, "\(place)") }
                    for text in [ProgramText(es.plain, en: en.plain), ProgramText(es.exact, en: en.exact), ProgramText(es.here, en: en.here)] {
                        #expect(Self.absent(in: text, from: own).isEmpty, "\(place): \(text.es) \(text.en)")
                    }
                }
                count[spanish.count, default: 0] += 1
            }
        }
        // Las rutinas con 3, 2, 1 y ningún motivo. Sin ninguno, «Por qué está hecha así» no sale.
        #expect(count == [3: 84, 2: 22, 1: 3, 0: 1])
    }

    @Test("Si le cambias los ejercicios a la rutina, su nota deja de nombrar el que quitaste")
    func noteFollowsTheRoutine() throws {
        let program = try #require(ProgramCatalog.program("dominadas-lastre")), day = program.days[0]
        let explanation = try #require(RoutineExplanation(program: program, day: day))
        var keys = Set(day.exercises.map(\.exerciseKey))
        let whole = RecorridoReason.reasons(of: explanation, exercises: keys)
        keys.subtract(ProgramLibrary.shared.named["fondos"] ?? [])
        let left = RecorridoReason.reasons(of: explanation, exercises: keys)
        #expect(left.count < whole.count && explanation.about(for: keys) == nil)
        // Una explicación guardada antes de saber qué nombra no se puede comprobar: no sale.
        var old = explanation
        for index in old.ideas.indices { old.ideas[index].names = nil }
        #expect(RecorridoReason.reasons(of: old, exercises: keys).isEmpty)
    }

    @Test("Sin texto no se puede guardar; vaciar una nota que ya estaba sí, y la quita")
    func emptyNoteIsNotSaved() throws {
        #expect(!RoutineNoteSheet.canSave("  \n", over: "") && RoutineNoteSheet.canSave("Hola", over: "") && RoutineNoteSheet.canSave("", over: "Hola"))
        let context = try makeContext()
        RoutineNotes.write("Hola", for: Seed.pushKey, in: context)
        RoutineNotes.write("", for: Seed.pushKey, in: context)
        #expect(RoutineNotes.note(for: Seed.pushKey, in: context) == nil)
    }

    @Test("Escribir una nota no toca la rutina ni ningún entrenamiento")
    func writingLeavesTrainingAlone() throws {
        let context = try makeContext()
        func snapshot() throws -> [String] {
            try context.fetch(FetchDescriptor<Routine>(sortBy: [SortDescriptor(\.key)])).map { "\($0.key)|\($0.name)|\($0.sortedItems.count)|\($0.weekdays.sorted())" }
                + context.fetch(FetchDescriptor<Workout>(sortBy: [SortDescriptor(\.startedAt)])).map { "\($0.startedAt)|\($0.workingCounts.done)" }
        }
        try context.save()
        let before = try snapshot()
        RoutineNotes.write("El asiento en el 4", for: Seed.pushKey, in: context)
        #expect(context.changedModelsArray.isEmpty, "Solo se agrega la nota")
        try context.save()
        #expect(try snapshot() == before)
    }

    @Test("Ningún texto de la ficha ni de las notas dice que lo revisó un especialista")
    func neverClaimsAReview() throws {
        let catalog = try String(contentsOf: URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .appending(path: "Cenit/Resources/Localizable.xcstrings"), encoding: .utf8)
        for text in ["La escribió Curlift con estudios publicados. Ningún profesional la ha revisado. Los enlaces abren PubMed.",
                     "Lo armó Curlift con estudios publicados. Ningún profesional lo ha revisado."] {
            #expect(catalog.contains("\"\(text)\""), "Falta: \(text)")
        }
        for guide in ProgramGuide.all {
            let texts = [guide.audience, guide.how, guide.tradeoff, guide.progression, guide.gains, guide.notFor].compactMap { $0 } + guide.explanation.map(\.text)
            for text in texts {
                for word in ["especialista", "entrenador certificado", "aprobado por", "garantiza"] { #expect(!text.es.lowercased().contains(word), "\(guide.id): \(word)") }
                for word in ["specialist", "certified coach", "approved by", "guarantee"] { #expect(!text.en.lowercased().contains(word), "\(guide.id): \(word)") }
            }
        }
    }

    @Test("La ficha, las tarjetas y las notas se arman sin tropiezo", arguments: ["ficha", "tarjetas", "notas"])
    func renders(_ screen: String) throws {
        let context = try makeContext()
        let program = try #require(ProgramCatalog.program("fuerza-3"))
        let enrolled = ProgramStore.start(program, context: context, now: canvasToday)
        let key = try #require(enrolled.sortedDays.first?.routineKey)
        let app = AppModel(clock: FixedClock(now: canvasToday))
        let view = NavigationStack {
            switch screen {
            case "ficha": ProgramFichaView(program: program, onActive: {}, onStarted: {})
            case "tarjetas": ProgramDeckView(onActive: {}, onStarted: {}, onImport: {})
            default: RoutineDetailView(routineKey: key)
            }
        }
        .environment(app).modelContainer(context.container)
        let size = CGSize(width: 402, height: 1400)
        #expect(try RegularWidthTests().render(view, name: "programa-\(screen)", style: .dark, size: size, regular: false).size.width == 402)
    }

    @Test("Con la letra más grande, en medio de cada ficha se ve su texto", arguments: ProgramNeed.allCases.flatMap(\.programs).map(\.id))
    func largestTypeShowsItsText(_ id: String) throws {
        let context = try makeContext(), program = try #require(ProgramCatalog.program(id))
        let view = NavigationStack { ProgramFichaView(program: program, onActive: {}, onStarted: {}) }
            .environment(AppModel(clock: FixedClock(now: canvasToday))).modelContainer(context.container)
        let host = UIHostingController(rootView: view)
        host.traitOverrides.userInterfaceStyle = .dark
        host.traitOverrides.preferredContentSizeCategory = .accessibilityExtraExtraExtraLarge
        let scene = try #require(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first), window = UIWindow(windowScene: scene)
        window.frame = CGRect(x: 0, y: 0, width: 402, height: 874)
        window.rootViewController = host
        window.isHidden = false
        defer { window.isHidden = true; window.rootViewController = nil }
        // Se ve aunque la animación de entrada no avance; en una Mac ocupada tarda en dibujarse.
        var share = 0.0
        for _ in 0..<10 where share < Self.written {
            RunLoop.main.run(until: Date().addingTimeInterval(0.5))
            share = try light(in: host.view, from: 0.45, to: 0.68)
        }
        #expect(share >= Self.written, "\(id): en medio de la ficha solo hay \(share) de letra")
    }

    /// Lo que ocupan las letras de dos o tres renglones; una tarjeta vacía da cero.
    private static let written = 0.02

    /// Qué parte de una franja de la pantalla es clara, como la letra sobre la tarjeta oscura.
    private func light(in view: UIView, from top: CGFloat, to bottom: CGFloat) throws -> Double {
        let band = CGRect(x: 40, y: view.bounds.height * top, width: view.bounds.width - 80, height: view.bounds.height * (bottom - top))
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let whole = UIGraphicsImageRenderer(size: view.bounds.size, format: format).image { _ in
            view.drawHierarchy(in: view.bounds, afterScreenUpdates: true)
        }
        let image = try #require(whole.cgImage?.cropping(to: band.integral))
        var gray = [UInt8](repeating: 0, count: image.width * image.height)
        let drawn = try #require(CGContext(data: &gray, width: image.width, height: image.height, bitsPerComponent: 8, bytesPerRow: image.width,
                                           space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.none.rawValue))
        drawn.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
        return Double(gray.filter { $0 > 120 }.count) / Double(gray.count)
    }
}

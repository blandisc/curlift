import CenitDesign
import SwiftUI
import Testing
@testable import Cenit

/// La entrada del Inicio: el nombre tejido, la fecha con sus círculos y el hilo hasta la tarjeta.
@MainActor
@Suite("Entrada del Inicio")
struct HoyEncabezadoTests {
    /// Como en la app: el nombre a la izquierda, la fecha de lo que mide «Jue 24 de dic» y los círculos que quepan.
    private func route(room: CGFloat = 366, days: Int = 5) -> HoyThreadRoute {
        let brand = HoyBrand.current, place = HoyEntryPlace(top: 0), tail = brand.place(brand.tail, height: brand.height), card = HoyCardPose.card(in: room, count: days)
        let turn = HoyEntryPlace.turn(card: card, room: room), date: CGFloat = 120
        let step = HoyMarks<HoySlot>.steps.first { $0 * CGFloat(days) <= turn - HoyThreadRoute.bend - HoyEntryPlace.marksAir - date } ?? 14
        return HoyThreadRoute(start: CGPoint(x: tail.x, y: place.name(brand.height) + tail.y), gap: 2, turn: turn, row: place.date + HoyEntryPlace.half,
                              first: date + step / 2, step: step, ring: HoyMarks<HoySlot>.ring(step: step),
                              edge: place.date + 2 * HoyEntryPlace.half + HoyEntryPlace.drop, card: card, count: days)
    }

    /// El hilo sale de la última letra, pasa por el círculo que ves y se acuesta en la orilla de su tarjeta, en cualquier día
    /// y de dos a siete días.
    @Test(arguments: [343.0, 358, 366, 408])
    func threadGoesFromTheLastLetterToTheCard(room: Double) {
        for days in 2...7 {
            let route = route(room: room, days: days)
            for at in 0..<days {
                let at = CGFloat(at)
                for strand in HoyThreadRoute.strands {
                    let path = route.path(strand, at: at, line: 4), box = path.boundingRect, end = path.currentPoint ?? .zero
                    #expect(abs((path.firstPoint?.x ?? 0) - route.start.x) < 0.01, "Sale de la letra")
                    #expect(box.maxX <= route.turn + route.gap + 0.01, "Nunca pasa de la vuelta")
                    #expect(end.y > route.edge && end.y < route.edge + 4, "Se acuesta adentro de la orilla")
                    // Se acuesta parejo: llega acostado, sin escalón.
                    #expect(abs(path.trimmedPath(from: 0, to: 0.995).currentPoint!.y - end.y) < 0.6)
                }
                #expect(route.touches(at: at) == 1, "\(days) días, en el \(at): la bajada cae fuera de su tarjeta")
                #expect(route.hole(Int(at), at: at).contains(CGPoint(x: route.circle(at) + route.tuck * 0.3, y: route.row + route.tuck * 0.3)), "La vuelta se esconde en su círculo")
            }
            #expect(route.circle(CGFloat(days - 1)) + route.step / 2 <= route.turn - HoyThreadRoute.bend, "El último círculo se encima con la vuelta")
        }
    }

    /// Con letra grande los círculos van debajo de la fecha: también el primero, casi en la esquina, baja a su tarjeta.
    @Test func firstCircleReachesItsCardUnderTheDate() {
        for days in 2...7 {
            var route = route(days: days)
            route.step = HoyMarks<HoySlot>.steps[0]
            route.first = route.step / 2
            #expect(route.touches(at: 0) == 1)
        }
    }

    /// Las tres hebras van igual de separadas de principio a fin, también en las vueltas, hasta juntarse en la orilla.
    @Test func strandsStayEven() {
        let route = route()
        func points(_ strand: CGFloat) -> [CGPoint] { (1..<400).compactMap { route.path(strand, at: 3, line: 4).trimmedPath(from: 0, to: CGFloat($0) / 400).currentPoint } }
        let middle = points(0)
        for strand: CGFloat in [-1, 1] {
            let near = points(strand).filter { $0.y < route.edge - HoyThreadRoute.landing }.map { point in middle.map { hypot($0.x - point.x, $0.y - point.y) }.min() ?? 0 }
            #expect(near.allSatisfy { abs($0 - route.gap) < 0.35 }, "\(near.min() ?? 0) a \(near.max() ?? 0)")
        }
    }

    /// La vuelta libra tu foto y queda pareja: igual arriba que abajo, y abajo sigue la mitad de los círculos.
    @Test(arguments: [320.0, 366, 408], [1, 5])
    func turnClearsYourFace(room: Double, days: Int) {
        let route = route(room: room, days: days)
        #expect(route.turn + route.gap + route.strand <= room - CenitButtonHeight.minTapTarget - 10)
        let box = route.path(0, at: 0, line: 4).trimmedPath(from: 0, to: 0.7).boundingRect
        #expect(abs(box.minY - route.start.y) < 0.01 && route.row - route.start.y >= 2 * route.large)
    }

    /// Entre un círculo y otro siempre se ve hilo, y con el mismo aire a los dos lados.
    @Test func threadShowsBetweenCircles() {
        for days in 2...7 {
            let route = route(days: days)
            for index in 1..<days {
                let left = route.hole(index - 1, at: 0), right = route.hole(index, at: 0)
                #expect(right.minX - left.maxX >= (days < 6 ? 4 : 1.5), "\(days) días")
                #expect(abs(left.midX - route.circle(CGFloat(index - 1))) < 0.01 && abs(left.midY - route.row) < 0.01)
            }
        }
    }

    /// Al abrir la app sale de la letra; con la semana abierta se recoge a ella. Entre dos tarjetas la bajada se recoge a su
    /// círculo, y nunca brinca.
    @Test func threadGrowsAndGathers() {
        let route = route()
        #expect(route.shown(at: 3, arrived: 1, kept: 1) == 1)
        #expect(route.shown(at: 3, arrived: 0.4, kept: 1) == 0)
        #expect(route.shown(at: 3, arrived: 1, kept: 0) == 0)
        #expect(abs(route.shown(at: 3, arrived: 1, kept: 0.5) - 0.5) < 0.01)
        let steps = (0...400).map { route.shown(at: CGFloat($0) / 100, arrived: 1, kept: 1) }
        #expect((steps.min() ?? 0) > 0.8 && zip(steps, steps.dropFirst()).allSatisfy { abs($0 - $1) < 0.03 })
    }

    /// El dibujo del hilo se cambia en un solo lugar: nadie más conoce su trazo.
    @Test func onlyOneFileDrawsTheThread() throws {
        let hoy = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().appending(path: "Cenit/Features/Hoy")
        for file in try FileManager.default.contentsOfDirectory(at: hoy, includingPropertiesForKeys: nil) where file.pathExtension == "swift" && file.lastPathComponent != "InicioHilo.swift" {
            #expect(try !String(contentsOf: file, encoding: .utf8).contains("HoyThreadRoute.strands"), "\(file.lastPathComponent)")
        }
    }

    /// El nombre dibujado y el que se lee en voz alta es Curlift.
    @Test func nameIsCurlift() { #expect(HoyBrand.current.name == "Curlift") }

    /// Las letras y el hilo son la misma puntada: hebra y hueco miden un punto, en pixeles completos. Así no se ve dónde acaba la
    /// T ni parece de otro color.
    @Test func lettersAndThreadAreTheSameStitch() {
        let brand = HoyBrand.current, unit = brand.height / brand.box.height, passes = HoyBrandShape.woven.map { $0.width * unit }
        #expect(passes == [5, 3, 1] && HoyBrandShape.strandGap * unit == 2 && route().strand == 1)
        let tail = brand.place(brand.tail, height: brand.height), start = HoyEntryPlace(top: 0).name(brand.height) + tail.y
        #expect(tail.x == brand.width(brand.height) && tail.x == tail.x.rounded(), "La T acaba a medio pixel")
        #expect(start - 0.5 == (start - 0.5).rounded(), "Sus hebras caen a medio pixel")
        for scale: CGFloat in [2, 3] {
            let edge = (HoyThreadRoute.crisp(70, scale: scale) - 0.5 / scale) * scale
            #expect(abs(edge - edge.rounded()) < 0.001 && abs(HoyThreadRoute.crisp(70, scale: scale) - 70) <= 0.5)
        }
    }

    /// En cada cuadro la primera letra, la última, el arranque del hilo y su bajada son del mismo color.
    @Test func everythingChangesColorTogether() throws {
        let route = route(days: 3), inks = [Color.orange, .blue, .green].map { HoyThread.Ink(color: $0, line: 4) }, colors = inks.map(\.color)
        for step in 0...40 {
            let at = CGFloat(step) / 20, letters = HoyBrandInk(at: at, colors: colors).frame(width: route.start.x, height: 40)
            let thread = HoyThread(at: at, arrived: 1, kept: 1, route: route, inks: inks, reduceMotion: false).frame(width: 366, height: 200)
            let first = try #require(pixel(letters, x: 0.5, y: 20)), last = try #require(pixel(letters, x: route.start.x - 1, y: 20))
            let leaves = try #require(pixel(thread, x: route.start.x + 6, y: route.start.y)), turns = try #require(pixel(thread, x: route.turn, y: (route.start.y + route.row) / 2))
            for (name, other) in [("última letra", last), ("hilo", leaves), ("vuelta", turns)] {
                #expect(zip(first, other).allSatisfy { abs($0 - $1) <= 8 }, "En \(at), \(name): \(other), y la primera letra \(first)")
            }
        }
    }

    /// Una sola curva: quieta en las orillas, sin brincos y pareja de ida y de vuelta.
    @Test func toneIsOneCurve() {
        let steps = (0...200).map { HoyTone.share(CGFloat($0) / 200) }
        #expect(steps.first == 0 && steps.last == 1 && zip(steps, steps.dropFirst()).allSatisfy { $1 >= $0 && $1 - $0 < 0.012 })
        #expect(HoyTone.between(1.5, count: 3) == (1, 2, 0.5) && HoyTone.between(2, count: 3) == (2, 2, 0) && HoyTone.between(0.4, count: 1).to == 0)
        // El marco de la que llega se enciende con esa misma curva.
        for share: CGFloat in [0, 0.2, 0.5, 0.8, 1] {
            let pose = HoyCardPose(ahead: 1 - share, left: 3, place: .inner, card: 300)
            #expect(abs(pose.frameShade - (1 - HoyTone.share(share)) / 2) < 0.0001)
        }
    }

    /// La bajada llega del color y del grueso de la tarjeta que toca, no de la mezcla de las dos.
    @Test func dropLandsLikeItsCard() {
        let route = route()
        for step in 0...400 {
            let at = CGFloat(step) / 100, touched = route.touched(at: at)
            #expect(touched.share == 0 || abs(CGFloat(touched.index) - at) < 1)
            if at == at.rounded() { #expect(touched.index == Int(at)) }
        }
        for line: CGFloat in [CenitStroke.hairline, CenitStroke.today] {
            for strand in HoyThreadRoute.strands {
                let y = route.path(strand, at: 2, line: line).currentPoint?.y ?? 0, spread = max(line, route.strand) / 2
                #expect(abs(y - route.edge - line / 2) + route.strand / 2 <= spread + 0.01, "Se asoma de su orilla")
            }
        }
    }

    /// Ningún color del hilo es transparente: al encimarse las hebras la punta se veía más clara que la orilla.
    @Test func threadColorsAreSolid() {
        for color in [CenitColor.quietThread, CenitColor.Topic.record] + TrainingType.allCases.map(\.color) {
            for style: ColorScheme in [.light, .dark] {
                var environment = EnvironmentValues()
                environment.colorScheme = style
                #expect(color.resolve(in: environment).opacity == 1)
            }
        }
        // Y con «Aumentar contraste», que usa otros colores.
        #expect([ColorScheme.light, .dark].allSatisfy { CenitColor.Hex.quietThread.strongValue(for: $0).opacity == 1 })
    }

    /// Mientras crece o se recoge, las tres hebras terminan parejas.
    @Test func strandsEndTogether() {
        let route = route()
        for shown in stride(from: CGFloat(0.05), through: 0.95, by: 0.05) {
            let ends = HoyThreadRoute.strands.compactMap { route.path($0, at: 1, line: 4, shown: shown).currentPoint }
            #expect(hypot(ends[0].x - ends[2].x, ends[0].y - ends[2].y) < 2 * route.gap + 1.5, "Al \(shown)")
        }
    }

    private func pixel(_ view: some View, x: CGFloat, y: CGFloat) -> [Int]? {
        let renderer = ImageRenderer(content: view), scale: CGFloat = 3
        renderer.scale = scale
        guard let image = renderer.cgImage?.cropping(to: CGRect(x: (x * scale).rounded(.down), y: (y * scale).rounded(.down), width: 1, height: 1)),
              let space = CGColorSpace(name: CGColorSpace.sRGB) else { return nil }
        var out = [UInt8](repeating: 0, count: 4)
        CGContext(data: &out, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4, space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)?
            .draw(image, in: CGRect(x: 0, y: 0, width: 1, height: 1))
        return out.map(Int.init)
    }

    /// Todas las letras empiezan y terminan a la misma altura, y su aire es parejo.
    @Test func lettersAreEven() {
        let brand = HoyBrand.current, letters = [[0], [1], [2, 3], [4], [5], [6, 7], [8, 9]], half = HoyBrandShape.woven[0].width / 2
        let boxes = letters.map { letter in
            letter.map { index in
                brand.strokes[index].strokedPath(StrokeStyle(lineWidth: 2 * half)).cgPath
                    .intersection(CGPath(rect: CGRect(x: 0, y: HoyBrand.top - half, width: 2000, height: HoyBrand.bottom - HoyBrand.top + 2 * half), transform: nil)).boundingBoxOfPath
            }.reduce(CGRect.null) { $0.union($1) }
        }
        #expect(boxes.count == brand.name.count)
        for (letter, box) in zip(brand.name, boxes) {
            #expect(abs(box.minY - (HoyBrand.top - half)) < 0.6 && abs(box.maxY - (HoyBrand.bottom + half)) < 0.6, "La \(letter) no llega")
        }
        for (left, right) in zip(boxes, boxes.dropFirst()) { #expect((19...30.5).contains(right.minX - left.maxX), "\(right.minX - left.maxX)") }
    }

    /// El nombre cabe con su hilo también en la pantalla más angosta: entre la última letra y la vuelta queda raya que ver.
    @Test func nameLeavesRoomForItsThread() {
        let brand = HoyBrand.current, narrow: CGFloat = 320 - 2 * CenitSpacing.screenMargin
        #expect(brand.width(brand.height) + 24 <= narrow - HoyCardPose.peek - HoyCardPose.gap - 46)
        let tail = brand.place(brand.tail, height: brand.height)
        #expect(tail.x <= brand.width(brand.height) && tail.y > 0 && tail.y < brand.height)
    }

    /// Al bajar la página todo sube con ella hasta su lugar y ahí se queda: la fecha, tu foto y el nombre, en una sola línea.
    @Test(arguments: [12.0, 24.0])
    func pinnedPiecesShareALine(top: Double) {
        let place = HoyEntryPlace(top: top), far: CGFloat = 400
        #expect(HoyEntryPlace.pinned(0) == 0 && HoyEntryPlace.pinned(far) == 1)
        let stop = HoyEntryPlace.pinnedLine - HoyEntryPlace.half
        #expect(HoyEntryPlace.hold(place.date, scrolled: 0, stop: stop) == 0)
        #expect(place.date - far + HoyEntryPlace.hold(place.date, scrolled: far, stop: stop) + HoyEntryPlace.half == HoyEntryPlace.pinnedLine)
        // Jalar la página hacia abajo no despega nada de su lugar.
        #expect(HoyEntryPlace.hold(place.date, scrolled: -80, stop: stop) == 0)
        // La fecha se corre cuando los círculos y su hilo ya se apagaron.
        #expect(HoyEntryPlace.slid(HoyEntryPlace.fades) == 0 && HoyEntryPlace.slid(far) == 1)
    }

    /// La flecha sigue a la fecha sin brincar: entre una y otra mide lo de en medio.
    @Test func dateWidthFollowsTheFinger() {
        #expect(HoyRollLayout.width([(100, 0), (120, 1)]) == 100)
        #expect(HoyRollLayout.width([(100, -0.5), (120, 0.5)]) == 110)
        #expect(HoyRollLayout.width([(100, -1), (120, 0), (90, 1)]) == 120)
        #expect(HoyRollLayout.width([]) == 0)
    }

    /// Con letra, el círculo cabe en su paso; más apretado va chico y sin letra. Siempre hay uno que cabe con siete días.
    @Test func circlesFitTheirStep() {
        for step in HoyMarks<HoySlot>.steps { #expect(HoyMarks<HoySlot>.ring(step: step) < step) }
        #expect((HoyMarks<HoySlot>.steps.last ?? 99) * 7 <= 100)
    }
}

private extension Path {
    var firstPoint: CGPoint? {
        var first: CGPoint?
        forEach { if first == nil, case .move(let to) = $0 { first = to } }
        return first
    }
}

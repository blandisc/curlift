import SwiftUI
import Testing
import UIKit
@testable import Cenit

/// Las capas se abren: cuatro telas apretadas en la que se asoma; al traerla al frente se separan y queda la portada de
/// siempre, con su figura.
@Suite("Inicio: las capas se abren")
struct InicioCapasTests {
    /// Duo cerrado; más ancho; otro día, más alta; abierto; acostado; letra muy grande.
    static let cards = [CGSize(width: 274, height: 348), CGSize(width: 302, height: 348), CGSize(width: 403, height: 348), CGSize(width: 330, height: 420),
                        CGSize(width: 600, height: 348), CGSize(width: 430, height: 372), CGSize(width: 330, height: 720)]
    static let covers = HoyPhoto.crests.keys.sorted()
    static let steps = stride(from: 0, through: 1, by: 0.05).map { CGFloat($0) }

    private func cloths(_ cover: String) throws -> (theme: String, list: [HoyCloth]) {
        let theme = try #require(HoyCloth.theme(of: cover), "\(cover) no tiene telas")
        return (theme, try #require(HoyCloth.themes[theme]))
    }

    /// Los renglones de una foto, de arriba hacia abajo: qué tanto hay en cada columna.
    private func columns(_ name: String, width: Int = 80, alpha: Bool) throws -> [[UInt8]] {
        let photo = try #require(UIImage(named: name)?.cgImage, "Falta la foto \(name)")
        let height = width * photo.height / photo.width
        var pixels = [UInt8](repeating: 0, count: width * height * 4)
        let context = try #require(CGContext(data: &pixels, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4,
                                             space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        context.draw(photo, in: CGRect(x: 0, y: 0, width: width, height: height))
        return (0..<width).map { x in
            (0..<height).map { y in
                let i = (y * width + x) * 4
                return alpha ? pixels[i + 3] : UInt8((Int(pixels[i]) * 3 + Int(pixels[i + 1]) * 6 + Int(pixels[i + 2])) / 10)
            }
        }
    }

    /// La cresta de una tela, en puntos de su propia foto (de 0 a 1).
    private func crest(_ image: String) throws -> [CGPoint] {
        let columns = try columns(image, alpha: true)
        return try columns.enumerated().map { x, column in
            let y = try #require(column.firstIndex { $0 > 230 }, "\(image) no llega de orilla a orilla")
            return CGPoint(x: (CGFloat(x) + 0.5) / CGFloat(columns.count), y: CGFloat(y) / CGFloat(column.count))
        }
    }

    private func place(_ cover: String, _ cloth: HoyCloth, _ index: Int, _ open: CGFloat, _ card: CGSize, side: CGFloat = 1) -> CGAffineTransform {
        HoyClothMotion.place(cloth, index: index, open: open, side: side, middle: HoyClothMotion.middle(of: cover, in: card), in: card).transform
    }

    private func photo(in card: CGSize) -> CGSize {
        let wide = card.width / HoyClothMotion.card.width
        return CGSize(width: HoyClothMotion.photo.width * wide, height: HoyClothMotion.photo.height * wide)
    }

    @Test("Toda portada que puede salir en una tarjeta tiene sus tres telas y su lugar medido")
    func everyCoverHasItsCloths() throws {
        #expect(Set(HoyCloth.middles.keys) == Set(Self.covers))
        for cover in Self.covers {
            let found = try cloths(cover)
            #expect(found.list.count == 3, "Con la portada son cuatro: \(cover)")
            for sheet in HoyCloth.Sheet.allCases { _ = try #require(UIImage(named: HoyCloth.image(found.theme, sheet))) }
            let column = try columns(cover, alpha: false)[38...41]
            let height = column.first?.count ?? 1
            func light(_ y: Int) -> Int { column.map { Int($0[y]) }.reduce(0, +) / column.count }
            let first: Int = (0..<height).first { light($0) > 26 } ?? 0
            let drawn = CGFloat(first) / CGFloat(height)
            #expect(abs(drawn - (HoyCloth.middles[cover] ?? -1)) < 0.03, "\(cover): su tela empieza en \(drawn) al centro")
        }
        #expect(HoyCloth.theme(of: "hero-tiron-1") == "tiron")
        #expect(HoyCloth.theme(of: "descanso-2") == "descanso")
        #expect(HoyCloth.theme(of: "otra-cosa") == nil)
    }

    @Test("Al asentarse, ninguna tela tapa la portada: cada rutina conserva su figura", arguments: covers)
    func settledShowsTheCover(cover: String) throws {
        let found = try cloths(cover)
        for (index, cloth) in found.list.enumerated() {
            let crest = try crest(HoyCloth.image(found.theme, cloth.sheet))
            for card in Self.cards {
                let photo = photo(in: card), transform = place(cover, cloth, index, 1, card)
                var top = CGFloat.infinity
                for point in crest {
                    let spot = CGPoint(x: point.x * photo.width, y: point.y * photo.height).applying(transform)
                    if spot.x > -1, spot.x < card.width + 1 { top = min(top, spot.y) }
                }
                #expect(top >= card.height, "\(cover), tela \(index + 1) en \(card): asoma a \(top)")
            }
        }
    }

    @Test("Asomada, las cuatro telas se ven apretadas y en orden, y a medio camino siguen ahí, separadas", arguments: covers)
    func fourSheetsWhilePassing(cover: String) throws {
        let card = HoyClothMotion.card, middle = max(HoyClothMotion.ceiling, HoyClothMotion.middle(of: cover, in: card)), list = try cloths(cover).list
        func holds(_ open: CGFloat) -> [CGFloat] {
            list.enumerated().map { index, cloth in
                let photo = photo(in: card)
                return CGPoint(x: cloth.hold.x * photo.width, y: cloth.hold.y * photo.height).applying(place(cover, cloth, index, open, card)).y
            }
        }
        let closed = holds(0), half = holds(0.45)
        #expect(closed == closed.sorted() && closed[0] > middle && closed[2] - middle < 80, "\(closed)")
        #expect(half == half.sorted() && half[0] < card.height * 0.75, "A medio camino ya no hay telas: \(half)")
        #expect(half[2] - half[0] > (closed[2] - closed[0]) * 1.5, "No se separan: \(closed) → \(half)")
    }

    @Test("Ninguna tela enseña su orilla de lado, en ningún momento ni tamaño", arguments: covers)
    func noSideEdges(cover: String) throws {
        for card in Self.cards {
            let photo = photo(in: card)
            for open in Self.steps {
                let window = HoyCardPose.mix(HoyCardPose.peek, card.width, open), left = (card.width - window) / 2
                for (index, cloth) in try cloths(cover).list.enumerated() {
                    for side in [CGFloat(1), -1] {
                        let transform = place(cover, cloth, index, open, card, side: side), back = transform.inverted()
                        let hold = CGPoint(x: cloth.hold.x * photo.width, y: cloth.hold.y * photo.height).applying(transform)
                        guard hold.y < card.height else { continue }
                        for x in [left, left + window] {
                            let inside = CGPoint(x: x, y: hold.y).applying(back)
                            #expect(inside.x >= 0 && inside.x <= photo.width, "\(cover), tela \(index + 1) en \(card) a \(open): se ve su orilla")
                        }
                    }
                }
            }
        }
    }

    @Test("Va pegada al dedo: un paso chico la mueve poco, y de regreso pasa por lo mismo", arguments: covers)
    func continuous(cover: String) throws {
        let card = HoyClothMotion.card
        for (index, cloth) in try cloths(cover).list.enumerated() {
            var before = place(cover, cloth, index, 0, card)
            for tick in 1...500 {
                let now = place(cover, cloth, index, CGFloat(tick) / 500, card)
                #expect(abs(now.ty - before.ty) < 4 && abs(now.tx - before.tx) < 4, "\(cover), tela \(index + 1): brinca en \(tick)")
                before = now
            }
        }
    }

    @Test("Al cambiar de día nunca se leen dos fechas a la vez")
    func oneDateAtATime() {
        for step in 0...100 {
            let share = CGFloat(step) / 100
            #expect(min(HoyTakesPlace.words(share), HoyTakesPlace.words(1 - share)) == 0)
        }
        #expect(HoyTakesPlace.words(1) == 1)
    }

    @Test("Las palabras se desvanecen con el dedo, nunca de golpe, y el día sale cuando ya se fueron")
    func wordsFollowTheFinger() {
        func pose(_ open: CGFloat) -> HoyCardPose { HoyCardPose(ahead: 1 - open, left: 2, place: .inner, card: 302) }
        #expect(pose(1).words == 1 && pose(0.85).words > 0.8 && pose(0.55).words == 0)
        #expect(pose(0.4).label == 1 && pose(0.6).label == 0)
        for step in 1...100 {
            let now = pose(CGFloat(step) / 100), before = pose(CGFloat(step - 1) / 100)
            #expect(abs(now.words - before.words) < 0.05 && min(now.words, now.label) == 0)
        }
        #expect(HoyClothMotion.veil(0.5) == 0 && HoyClothMotion.veil(1) == 1)
        #expect(HoyClothMotion.coverLight(1) == 1)
        #expect(HoyCardPose.isNear(2) && HoyCardPose.isNear(-1) && !HoyCardPose.isNear(3))
    }

    @Test("La luz del fondo es la de la tarjeta que ves, y a medio camino las dos valen lo mismo")
    func lightCrosses() {
        #expect((0..<4).map { HoyDeckLight.share($0, at: 1, drag: 0) } == [0, 1, 0, 0])
        #expect((0..<4).map { HoyDeckLight.share($0, at: 1, drag: 0.5) } == [0, 0.5, 0.5, 0])
        #expect((0..<4).map { HoyDeckLight.share($0, at: 1, drag: 1) } == [0, 0, 1, 0])
    }

    @MainActor
    @Test("Las fotos de las telas llegan descomprimidas y se reutilizan")
    func photosAreReady() async throws {
        let first = try #require(await HoyClothPhotos.prepare("tiron"))
        #expect(HoyClothPhotos.ready("tiron") == first)
        #expect(await HoyClothPhotos.prepare("tiron") == first)
        #expect(await HoyClothPhotos.prepare("nada") == nil)
    }
}

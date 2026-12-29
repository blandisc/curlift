#if canImport(UIKit)
import Testing
import SwiftUI
import UIKit
import SnapshotTesting
@testable import CenitDesign
import CenitFigures

/// Las figuras del maniquí: que cada asset exista y cómo se ven en `ExerciseImage` a 40, 72 y 220 pt, en claro y
/// oscuro, teñidas con dos tipos distintos (el color sale del tipo de entrenamiento, no del músculo).
@MainActor
@Suite(.serialized)
struct FigureSnapshotTests {
    @Test func everyFigureHasItsAssets() throws {
        #expect(ExerciseArtwork.keysWithFigure.count >= 45)
        for key in ExerciseArtwork.keysWithFigure.sorted() {
            let artwork = try #require(ExerciseArtwork.figure(for: key))
            for phase in ExerciseFigure.Phase.allCases {
                for framing in [ExerciseArtwork.Framing.open, .closed] {
                    for mask in [false, true] {
                        let name = artwork.assetName(phase, framing, mask: mask)
                        #expect(UIImage(named: name, in: artwork.bundle, with: nil) != nil, "Falta \(name)")
                    }
                }
            }
        }
        #expect(ExerciseArtwork.figure(for: "no-existe") == nil)
        for key in ExerciseArtwork.keysWithoutFigure.keys {
            #expect(ExerciseArtwork.figure(for: key) == nil, "\(key) está en las excepciones y tiene figura")
        }
    }

    @Test func framingFollowsTheDiameter() {
        #expect(ExerciseArtwork.framing(for: 40) == .closed)
        #expect(ExerciseArtwork.framing(for: 48) == .closed)
        #expect(ExerciseArtwork.framing(for: 56) == .open)
        #expect(ExerciseArtwork.framing(for: 72) == .open)
    }

    /// Ninguna figura toca el borde de su círculo. En el anillo de afuera
    /// (del 86 % al 96 % del radio) la figura más ancha se ve igual que el círculo vacío.
    @Test func wideFigureKeepsAirToTheEdge() throws {
        let row = try #require(ExerciseArtwork.figure(for: "bent-over-db-row"))
        for size in [ExerciseImage.Size.current, .list, .top, .row] {
            let figure = try #require(Self.pixels(ExerciseImage(size: size, isElevated: false, artwork: row)))
            let empty = try #require(Self.pixels(ExerciseImage(Image(uiImage: UIImage()), size: size, isElevated: false)))
            #expect(figure.width == empty.width && figure.height == empty.height)
            let center = Double(figure.width) / 2, radius = center
            var touched = 0
            for y in 0..<figure.height {
                for x in 0..<figure.width {
                    let d = hypot(Double(x) + 0.5 - center, Double(y) + 0.5 - center) / radius
                    guard d > 0.86, d < 0.96 else { continue }
                    let i = (y * figure.width + x) * 4
                    let diff = (0..<3).map { abs(Int(figure.bytes[i + $0]) - Int(empty.bytes[i + $0])) }.max() ?? 0
                    if diff > 24 { touched += 1 }
                }
            }
            #expect(touched == 0, "La figura toca el borde a \(size.diameter) pt (\(touched) puntos)")
        }
    }

    private static func pixels<V: View>(_ view: V) -> (bytes: [UInt8], width: Int, height: Int)? {
        let renderer = ImageRenderer(content: view.trainingType(.tiron).environment(\.colorScheme, .light))
        renderer.scale = 2
        guard let image = renderer.cgImage else { return nil }
        let width = image.width, height = image.height
        var bytes = [UInt8](repeating: 0, count: width * height * 4)
        guard let context = CGContext(data: &bytes, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4,
                                      space: CGColorSpaceCreateDeviceRGB(),
                                      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
        return (bytes, width, height)
    }

    @Test func voiceOverLabel() {
        #expect(ExerciseImage.figureLabel("Press banca") == "Figura de Press banca")
    }

    @Test(arguments: Appearance.allCases)
    func exerciseImageWithFigure(_ a: Appearance) {
        let bench = ExerciseArtwork.figure(for: "bench-press")!
        let squat = ExerciseArtwork.figure(for: "squat")!
        snapshot(VStack(alignment: .leading, spacing: CenitSpacing.l) {
            ForEach([(TrainingType.empuje, bench), (.pierna, squat)], id: \.0) { type, art in
                HStack(alignment: .center, spacing: CenitSpacing.m) {
                    ExerciseImage(size: .row, artwork: art)
                    ExerciseImage(size: .top, isRecord: true, artwork: art)
                    ExerciseFigure(pose: .press, phase: .start, artwork: art)
                        .frame(width: 220, height: 220)
                }
                .trainingType(type)
            }
        }, a)
    }

    /// La placa de lo de ahora (la figura animada se queda en el inicio en el snapshot) y la cabecera de la Ficha a
    /// 240 pt, con el press inclinado (Empuje).
    @Test(arguments: Appearance.allCases)
    func plateAndFicha(_ a: Appearance) {
        let incline = ExerciseArtwork.figure(for: "incline-db-press")!
        snapshot(VStack(alignment: .leading, spacing: CenitSpacing.l) {
            Plate {
                HStack(spacing: CenitSpacing.s) {
                    ExerciseImage(size: .current, artwork: incline, exerciseName: "Press inclinado", animates: true)
                    Text(verbatim: "Press inclinado").cenitFont(.title)
                }
                SetNumber(weight: 34, reps: 10, underlineWeight: true)
            }
            ExerciseFigure(pose: .press, phase: .start, artwork: incline)
                .frame(width: 240, height: 240)
                .frame(maxWidth: .infinity)
            // En la placa oscura el equipo toma el valor oscuro del tipo.
            HStack(spacing: CenitSpacing.s) {
                ExerciseImage(size: .list, artwork: incline)
                Text(verbatim: "Placa oscura").cenitFont(.headline).foregroundStyle(.white)
            }
            .padding(CenitSpacing.m)
            .cenitSurface(.darkPlate)
            .environment(\.colorScheme, .dark)
        }
        .trainingType(.empuje), a)
    }

    /// Las dos fases y los dos encuadres de una figura, con el tipo Tirón.
    @Test(arguments: Appearance.allCases)
    func phasesAndFramings(_ a: Appearance) {
        let row = ExerciseArtwork.figure(for: "barbell-row")!
        snapshot(HStack(spacing: CenitSpacing.m) {
            ExerciseImage(size: .list, artwork: row)
            ExerciseFigure(pose: .row, phase: .end, artwork: row).frame(width: 72, height: 72)
            ExerciseImage(size: .library, artwork: row)
            ExerciseImage(size: .stack, artwork: row)
            ExerciseImage(size: .row, pose: .row)
        }
        .trainingType(.tiron), a)
    }
}
#endif

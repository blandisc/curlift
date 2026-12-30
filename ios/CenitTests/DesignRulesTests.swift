import Testing
import Foundation
import SwiftUI
import CenitDesign
@testable import Cenit

/// Las reglas del sistema base que salieron de la auditoría. Lo que se ve en el código lo cuida la guardia
/// (`DesignLintTests`: `boton-a-secas`, `nombre-cortado`, `icono-con-dueño`); aquí, lo que vive en los tokens.
@Suite("Reglas del sistema base")
struct DesignRulesTests {
    /// Nada se escribe por debajo de 12.
    @Test func noRoleIsSmallerThanTwelve() {
        for style in CenitTextStyle.allCases {
            #expect(style.size >= 12, "\(style) mide \(style.size)")
        }
        #expect(CenitTextStyle.legend.size == 12)
    }

    /// La negrita es del título más grande de la pantalla y de las cifras; los demás títulos, seminegrita.
    @Test func boldOnlyForTheLargestTitleAndNumbers() {
        let bold = CenitTextStyle.roles.filter { $0.weight == .bold }
        #expect(bold == [.screenTitle, .stageNumber, .heroNumber, .dataNumber])
        #expect(CenitTextStyle.sectionTitle.weight == .semibold)
        #expect(CenitTextStyle.displayTitle.weight == .semibold)
    }

    /// Los controles chicos crecen hasta 44 al tocarlos (lo que se ve no cambia).
    @Test func smallControlsAreTouchedAtFortyFour() {
        for height in [CenitButtonHeight.round, CenitButtonHeight.filter, CenitButtonHeight.roundInRow, 28] {
            #expect(height + CenitButtonHeight.touchInset(height) * 2 == CenitButtonHeight.minTapTarget,
                    "un control de \(height) no llega a 44")
        }
        #expect(CenitButtonHeight.sheetTapTarget * 386 / 402 >= CenitButtonHeight.minTapTarget)
        #expect(CenitButtonHeight.sheetTapTarget - CenitButtonHeight.minTapTarget < CenitSpacing.inline)
        #expect(CenitButtonHeight.touchInset(CenitButtonHeight.primary) == 0)
        // El reloj: «No fue una serie» (28) crece arriba lo que deja el aire con el botón y abajo el resto.
        #expect(WatchMetrics.linkHeight + WatchMetrics.linkTouchAbove + WatchMetrics.linkTouchBelow == WatchMetrics.buttonHeight)
        #expect(WatchMetrics.linkTouchAbove <= WatchMetrics.gapM)
        #expect(WatchMetrics.linkTouchBelow <= WatchMetrics.padding.bottom)
    }

    /// En el centro de cada columna, la primera franja opaca es la barra, antes del texto.
    @MainActor @Test func effortBarsShareBaseline() throws {
        let labels = ["Fácil", "Bien", "Duro", "Muy duro", "Al límite"].map { Text(verbatim: $0) }
        for compact in [false, true] {
            for size in [DynamicTypeSize.large, .xxxLarge] {
                let view = EffortBars(labels: labels, accessibilityLabels: labels, selection: 4, compact: compact) { _ in }
                    .frame(width: 326).environment(\.dynamicTypeSize, size)
                let image = try #require(ImageRenderer(content: view).cgImage)
                var mask = [UInt8](repeating: 0, count: 4 * image.width * image.height)
                try mask.withUnsafeMutableBytes { bytes in
                    let bitmap = try #require(CGContext(data: bytes.baseAddress, width: image.width, height: image.height,
                                                        bitsPerComponent: 8, bytesPerRow: 4 * image.width, space: CGColorSpaceCreateDeviceRGB(),
                                                        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue | CGBitmapInfo.byteOrder32Big.rawValue))
                    bitmap.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
                }
                var bases = [Int]()
                var heights = [Int]()
                for column in labels.indices {
                    let x = (2 * column + 1) * image.width / (2 * labels.count)
                    let pixels = (0..<image.height).map { mask[4 * ($0 * image.width + x) + 3] }
                    let top = try #require(pixels.firstIndex { $0 > 0 })
                    let end = try #require(pixels[top...].firstIndex(of: 0))
                    bases.append(end)
                    heights.append(end - top)
                }
                #expect(Set(bases).count == 1)
                #expect(heights == heights.sorted() && Set(heights).count == labels.count)
            }
        }
    }

    /// Con letra de accesibilidad, el control baja a su propio renglón: al lado, su nombre quedaba en dos letras por línea.
    @MainActor
    @Test func controlGoesBelowItsNameWithAccessibilityText() throws {
        func height(_ size: DynamicTypeSize) throws -> CGFloat {
            let row = CenitAdaptiveRow {
                Color.black.frame(width: 100, height: 50)
                Color.black.frame(width: 100, height: 50)
            }
            .environment(\.dynamicTypeSize, size)
            return try #require(ImageRenderer(content: row).uiImage).size.height
        }
        #expect(try height(.large) == 50)
        #expect(try height(.xxxLarge) == 50)
        #expect(try height(.accessibility1) == 100 + CenitSpacing.inline)
    }

    /// Un ícono, una idea. Ningún símbolo tiene dos dueños y la ✕ es solo cerrar.
    @Test func eachSymbolHasOneMeaning() {
        let symbols = CenitSymbol.all.map(\.symbol)
        #expect(Set(symbols).count == symbols.count, "un símbolo con dos ideas: \(symbols)")
        #expect(CenitSymbol.close == "xmark")
        #expect(CenitSymbol.superset != CenitSymbol.replace)
    }
}

/// Lo apagado se sigue leyendo: el texto gris de un día libre, del reloj en pausa y de lo ya hecho llega a 4.5:1 sobre su
/// fondo. Lo hecho se distingue por su palomita y sus puntos llenos, no por apagarse.
@MainActor
@Suite("Lo apagado se lee")
struct DimTextContrastTests {
    /// Contraste WCAG de un color (con su opacidad y la atenuación de la vista, mezclado sobre el fondo).
    private func contrast(_ ink: HexColor, dim: Double = 1, over back: HexColor) -> Double {
        let a = ink.opacity * dim
        func linear(_ c: Double) -> Double { c <= 0.04045 ? c / 12.92 : pow((c + 0.055) / 1.055, 2.4) }
        func luminance(_ r: Double, _ g: Double, _ b: Double) -> Double { 0.2126 * linear(r) + 0.7152 * linear(g) + 0.0722 * linear(b) }
        let mixed = luminance(ink.red * a + back.red * (1 - a), ink.green * a + back.green * (1 - a), ink.blue * a + back.blue * (1 - a))
        let under = luminance(back.red, back.green, back.blue)
        return (max(mixed, under) + 0.05) / (min(mixed, under) + 0.05)
    }

    private func check(_ ink: DynamicHex, dim: Double = 1, on surfaces: [DynamicHex], _ name: String) {
        for surface in surfaces {
            for scheme in [ColorScheme.light, .dark] {
                let ratio = contrast(ink.value(for: scheme), dim: dim, over: surface.value(for: scheme))
                #expect(ratio >= 4.5, "\(name): \(ratio) en \(scheme)")
            }
        }
    }

    @Test func dimTextStaysReadable() {
        let surfaces = [CenitColor.Hex.background, CenitColor.Hex.card]
        check(RoutineDetailView.restDayInk, on: surfaces, "día libre")
        check(SessionHeaderClock.pausedInk, on: surfaces, "reloj en pausa")
        check(CenitColor.Hex.secondaryOnFill, on: [CenitColor.Hex.fill], "Escribe o dicta")
        for state in [FoldedRow.State.done, .skipped] {
            check(FoldedRow.nameInk(state), dim: FoldedRow.textDim(state), on: surfaces, "nombre de lo hecho")
            check(CenitColor.Hex.secondaryLabel, dim: FoldedRow.textDim(state), on: surfaces, "segunda línea de lo hecho")
        }
    }
}

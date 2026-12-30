import Testing
import SwiftUI
@testable import CenitDesign

/// Los hex de los tokens y el contraste AA de las etiquetas.
@MainActor
struct PaletteTests {
    @Test("El descanso deja 52 puntos al texto completo y pasa a dos filas si los rebasa")
    func restStepWidth() {
        #expect(RestStepMetrics.fitsCircle(labelWidth: 52))
        #expect(!RestStepMetrics.fitsCircle(labelWidth: 52.1))
    }

    private func resolved(_ color: Color, _ scheme: ColorScheme) -> Color.Resolved {
        var env = EnvironmentValues()
        env.colorScheme = scheme
        return color.resolve(in: env)
    }

    private func componentsMatch(_ r: Color.Resolved, _ hex: HexColor) -> Bool {
        // `Color.Resolved` guarda sRGB lineal; se compara contra el hex convertido.
        let t: Float = 0.004
        return abs(r.linearRed - Float(srgbToLinear(hex.red))) < t
            && abs(r.linearGreen - Float(srgbToLinear(hex.green))) < t
            && abs(r.linearBlue - Float(srgbToLinear(hex.blue))) < t
    }

    @Test("El color de un tipo es el mismo cada vez que se lee, y distinto del de los demás")
    func typeColorsCompare() {
        for type in TrainingType.allCases {
            #expect(type.color == type.color)
            for other in TrainingType.allCases where other != type { #expect(type.color != other.color) }
        }
    }

    @Test(arguments: [
        (TrainingType.empuje, UInt32(0xB5573A), UInt32(0xD9805F)),
        (.tiron, 0x4A6696, 0x8BA5D1),
        (.pierna, 0x66794F, 0xA3B788),
        (.full, 0x7D5A86, 0xB993C2),
        (.rapido, 0xA9842F, 0xD9B566),
    ])
    func typeHexes(type: TrainingType, light: UInt32, dark: UInt32) {
        #expect(type.hex == DynamicHex(light: light, dark: dark))
        #expect(componentsMatch(resolved(type.color, .light), HexColor(light)))
        #expect(componentsMatch(resolved(type.color, .dark), HexColor(dark)))
    }

    @Test func neutralHexes() {
        #expect(CenitColor.Hex.background == DynamicHex(light: 0xF2F2F7, dark: 0x000000, elevatedDark: 0x1C1C1E))
        #expect(CenitColor.Hex.card == DynamicHex(light: 0xFFFFFF, dark: 0x141416, elevatedDark: 0x2C2C2E))
        #expect(CenitColor.Hex.fill == DynamicHex(light: 0xEDEDF2, dark: 0x26262A, elevatedDark: 0x3A3A3C))
        #expect(CenitColor.Hex.destructive == DynamicHex(light: 0xD70015, dark: 0xFF6961))
        #expect(CenitColor.Hex.sheet == DynamicHex(light: 0xFFFFFF, dark: 0x1C1C1E))
        for (_, token) in CenitColor.all {
            #expect(componentsMatch(resolved(token.color, .light), token.light))
            #expect(componentsMatch(resolved(token.color, .dark), token.dark))
        }
    }

    #if canImport(UIKit)
    /// En oscuro, dentro de una hoja (nivel elevado), el fondo es #1C1C1E y las tarjetas suben un tono. En claro y fuera
    /// de las hojas no cambia nada.
    @Test func sheetsLiftInDark() {
        func hex(_ token: DynamicHex, _ style: UIUserInterfaceStyle, _ level: UIUserInterfaceLevel) -> UInt32 {
            let traits = UITraitCollection { $0.userInterfaceStyle = style; $0.userInterfaceLevel = level }
            var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
            UIColor(token.color).resolvedColor(with: traits).getRed(&r, green: &g, blue: &b, alpha: &a)
            return UInt32((r * 255).rounded()) << 16 | UInt32((g * 255).rounded()) << 8 | UInt32((b * 255).rounded())
        }
        #expect(hex(CenitColor.Hex.background, .dark, .elevated) == 0x1C1C1E)
        #expect(hex(CenitColor.Hex.card, .dark, .elevated) == 0x2C2C2E)
        #expect(hex(CenitColor.Hex.sheet, .dark, .elevated) == 0x1C1C1E)
        #expect(hex(CenitColor.Hex.background, .dark, .base) == 0x000000)
        #expect(hex(CenitColor.Hex.background, .light, .elevated) == 0xF2F2F7)
        #expect(hex(CenitColor.Hex.card, .light, .elevated) == 0xFFFFFF)
    }
    #endif

    @Test func tintsStayBetween6And22Percent() {
        for (_, tint) in CenitTint.allLevels {
            #expect(CenitTint.range.contains(tint.light))
            #expect(CenitTint.range.contains(tint.dark))
        }
        // El inicializador recorta lo que se sale del rango.
        #expect(CenitTint(light: 0.5, dark: 0.01) == CenitTint(light: 0.22, dark: 0.06))
        let r = resolved(TrainingType.empuje.tint(.band), .light)
        #expect(abs(Double(r.opacity) - CenitTint.band.light) < 0.01)
    }

    @Test func radiiSpacingAndButtons() {
        // Ritmo: la fila es concéntrica (8) y la placa es la tarjeta (24).
        #expect(CenitRadius.all.map(\.value) == [8, 8, 24, 24, 38])
        // Una sola escala estricta: 2 · 4 · 8 · 12 · 16 · 24 · 32 · 40.
        #expect(CenitSpacing.all.map(\.value) == [2, 4, 8, 12, 16, 24, 32, 40])
        #expect(CenitSpacing.all.map(\.value) == CenitSpacing.scale)
        // Todo rol cae en la escala.
        for role in CenitSpacing.roles { #expect(CenitSpacing.scale.contains(role.value), "\(role.name) fuera de la escala") }
        #expect(CenitSpacing.screenMargin == 16 && CenitSpacing.group == 12 && CenitSpacing.rowPadding == 12)
        #expect(CenitSpacing.screenBottom == 32 && CenitSpacing.block == 40 && CenitSpacing.headerGap == 24)
        #expect(CenitScreenHeader<EmptyView>.gap == CenitSpacing.headerGap && CenitStage<EmptyView>.blockGap == CenitSpacing.block)
        #expect(CenitTextStyle.roles.map(\.size) == [34, 28, 22, 20, 17, 17, 15, 13, 12, 12, 17, 15, 48, 34, 28, 17, 64, 96])
        // Los roles de número van redondeados o de ancho fijo; los grises son los de apoyo.
        #expect(CenitTextStyle.roles.filter(\.isRounded) == [.stageNumber, .heroNumber, .dataNumber, .rowNumber])
        #expect(CenitTextStyle.roles.filter(\.isSecondary) == [.supporting, .meta, .chartLabel, .legend])
        #expect(Set(CenitTextStyle.roles).isDisjoint(with: CenitTextStyle.rawStyles))
        #expect(CenitColor.Hex.page == DynamicHex(light: 0xECECF1, dark: 0x000000, elevatedDark: 0x1C1C1E))
        #expect(CenitColor.Stage.page == CenitColor.Hex.page)
        #expect([CenitButtonHeight.session, CenitButtonHeight.primary, CenitButtonHeight.compact,
                 CenitButtonHeight.round, CenitButtonHeight.filter, CenitButtonHeight.roundInRow] == [60, 52, 44, 40, 36, 32])
        #expect(CenitTextStyle.rawStyles.map(\.size) == [64, 34, 28, 22, 20, 17, 17, 15, 13, 12])
        #expect(CenitTextStyle.allCases.count == CenitTextStyle.roles.count + CenitTextStyle.rawStyles.count)
    }

    /// Contraste AA (4.5:1) de la etiqueta principal, la secundaria y el rojo sobre el fondo y la tarjeta, en claro y oscuro.
    @Test(arguments: [ColorScheme.light, .dark])
    func labelsPassAA(scheme: ColorScheme) {
        for surface in [CenitColor.Hex.background, CenitColor.Hex.card] {
            let bg = surface.value(for: scheme)
            for label in [CenitColor.Hex.label, CenitColor.Hex.secondaryLabel, CenitColor.Hex.destructive] {
                let ratio = contrast(label.value(for: scheme), over: bg)
                #expect(ratio >= 4.5, "contraste \(ratio) en \(scheme)")
            }
        }
    }

    @Test func restTicksCountFiveSecondsEach() {
        #expect(RestTicks(elapsed: .seconds(72)).litCount == 14)
        #expect(RestTicks(elapsed: .seconds(120)).litCount == 24)
        #expect(RestTicks(elapsed: .zero).litCount == 0)
    }

    @Test func legacyHierroTonesAreGone() {
        // La paleta Hierro ya no existe: solo quedan los cinco tipos.
        #expect(TrainingType.allCases.count == 5)
    }
}

// MARK: - Contraste WCAG

private func srgbToLinear(_ c: Double) -> Double {
    c <= 0.04045 ? c / 12.92 : pow((c + 0.055) / 1.055, 2.4)
}

private func luminance(_ r: Double, _ g: Double, _ b: Double) -> Double {
    0.2126 * srgbToLinear(r) + 0.7152 * srgbToLinear(g) + 0.0722 * srgbToLinear(b)
}

/// Contraste de un color (con su opacidad, mezclado sobre el fondo) contra un fondo opaco.
func contrast(_ fg: HexColor, over bg: HexColor) -> Double {
    let a = fg.opacity
    let r = fg.red * a + bg.red * (1 - a), g = fg.green * a + bg.green * (1 - a), b = fg.blue * a + bg.blue * (1 - a)
    let l1 = luminance(r, g, b), l2 = luminance(bg.red, bg.green, bg.blue)
    return (max(l1, l2) + 0.05) / (min(l1, l2) + 0.05)
}

/// El texto de ayuda del buscador sobre el relleno gris de la página (`pageFill`, #E3E3E8) y el normal: 4.5:1.
@Suite struct FillContrastTests {
    @Test(arguments: [ColorScheme.light, .dark])
    func searchPromptPassesAA(scheme: ColorScheme) {
        for fill in [CenitColor.Hex.pageFill, CenitColor.Hex.fill] {
            let ratio = contrast(CenitColor.Hex.secondaryOnFill.value(for: scheme), over: fill.value(for: scheme))
            #expect(ratio >= 4.5, "contraste \(ratio) en \(scheme)")
        }
        // La secundaria de siempre se quedaba corta en claro sobre `pageFill` (4.4:1): por eso existe `secondaryOnFill`.
        if scheme == .light {
            #expect(contrast(CenitColor.Hex.secondaryLabel.value(for: .light), over: CenitColor.Hex.pageFill.value(for: .light)) < 4.5)
        }
    }
}

/// «Aumentar contraste» del iPhone: el texto gris llega a 7:1 y lo más tenue, que de costumbre es adorno, a 4.5:1.
@Suite struct IncreasedContrastTests {
    @Test(arguments: [ColorScheme.light, .dark])
    func grayTextIsReadable(scheme: ColorScheme) {
        let dark = scheme == .dark
        for token in [CenitColor.Hex.background, CenitColor.Hex.card, CenitColor.Hex.fill, CenitColor.Hex.page, CenitColor.Hex.pageFill] {
            for surface in [token.value(for: scheme), dark ? token.elevatedDark : nil].compactMap({ $0 }) {
                for text in [CenitColor.Hex.secondaryLabel, CenitColor.Hex.secondaryOnFill] {
                    let ratio = contrast(text.strongValue(for: scheme), over: surface)
                    #expect(ratio >= 7, "texto gris a \(ratio) en \(scheme)")
                }
                let faint = contrast(CenitColor.Hex.tertiaryLabel.strongValue(for: scheme), over: surface)
                #expect(faint >= 4.5, "lo más tenue a \(faint) en \(scheme)")
            }
        }
    }

    /// Sin el ajuste encendido nada cambia.
    @Test func theUsualColorsStay() {
        #expect(CenitColor.Hex.secondaryLabel.light == HexColor(0x3C3C43, opacity: 0.74))
        #expect(CenitColor.Hex.tertiaryLabel.dark == HexColor(0xEBEBF5, opacity: 0.32))
        #expect(CenitColor.Hex.label.strongValue(for: .light) == CenitColor.Hex.label.light)
    }
}

/// La escala de zonas no se confunde con el oro de los récords, va en
/// orden (azul → verde → limón → naranja → rojo) y el reloj usa la misma que el iPhone.
@Suite struct IntensityScaleTests {
    /// La distancia de color CIE76 (en Lab): ~2 apenas se nota, más de 20 es otro color.
    private func distance(_ a: HexColor, _ b: HexColor) -> Double {
        func lab(_ c: HexColor) -> (Double, Double, Double) {
            let r = srgbToLinear(c.red), g = srgbToLinear(c.green), b = srgbToLinear(c.blue)
            let x = (0.4124 * r + 0.3576 * g + 0.1805 * b) / 0.95047
            let y = 0.2126 * r + 0.7152 * g + 0.0722 * b
            let z = (0.0193 * r + 0.1192 * g + 0.9505 * b) / 1.08883
            func f(_ t: Double) -> Double { t > 0.008856 ? pow(t, 1.0 / 3) : 7.787 * t + 16.0 / 116 }
            return (116 * f(y) - 16, 500 * (f(x) - f(y)), 200 * (f(y) - f(z)))
        }
        let (l1, a1, b1) = lab(a), (l2, a2, b2) = lab(b)
        return ((l1 - l2) * (l1 - l2) + (a1 - a2) * (a1 - a2) + (b1 - b2) * (b1 - b2)).squareRoot()
    }

    private func hue(_ c: HexColor) -> Double {
        let r = c.red, g = c.green, b = c.blue
        let maxC = max(r, g, b), d = maxC - min(r, g, b)
        guard d > 0 else { return 0 }
        let h: Double = maxC == r ? (g - b) / d : maxC == g ? (b - r) / d + 2 : (r - g) / d + 4
        return (h * 60 + 360).truncatingRemainder(dividingBy: 360)
    }

    @Test func elRelojUsaLaEscalaDelIPhone() {
        #expect(WatchMetrics.intensity == CenitColor.Intensity.levels.map(\.dark))
        #expect(WatchMetrics.record == CenitColor.Topic.records.dark)
    }

    @Test(arguments: [ColorScheme.light, .dark])
    func ningunaZonaPareceElOroDelRecord(scheme: ColorScheme) {
        let gold = CenitColor.Topic.records.value(for: scheme)
        for (i, level) in CenitColor.Intensity.levels.enumerated() {
            let d = distance(level.value(for: scheme), gold)
            #expect(d >= 20, "La zona \(i + 1) está a \(d) del oro del récord en \(scheme)")
        }
    }

    @Test(arguments: [ColorScheme.light, .dark])
    func lasZonasVanEnOrden(scheme: ColorScheme) {
        let hues = CenitColor.Intensity.levels.map { hue($0.value(for: scheme)) }
        #expect(hues == hues.sorted(by: >), "Del azul al rojo: \(hues) en \(scheme)")
    }
}

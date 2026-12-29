import Foundation

// Los datos publicados de donde salen los atletas simulados. NADA de aquí usa las fórmulas del motor (Epley, RTS…): si
// los atletas salieran de las mismas cuentas, el motor se calificaría solo. Fuentes y límites en docs/motor/banco.md.

/// Reps máximas por % del 1RM y su desviación entre personas: Nuzzo et al. 2024, Sports Med 54:303–321, Figs. 2–4
/// (269 estudios, 7,289 personas). doi 10.1007/s40279-023-01937-7.
enum RepCurve: CaseIterable {
    case general, bench, legPress

    /// (% del 1RM, media, desviación entre personas), de pesado a ligero.
    var rows: [(percent: Double, mean: Double, sd: Double)] {
        switch self {
        case .general: [(95, 3.28, 1.66), (90, 4.94, 1.90), (85, 7.15, 2.19), (80, 9.75, 2.51), (75, 12.37, 2.88), (70, 14.80, 3.31),
                        (65, 17.11, 3.80), (60, 19.53, 4.37), (55, 22.43, 5.02), (50, 25.99, 5.76)]
        case .bench: [(95, 2.59, 1.25), (90, 4.11, 1.46), (85, 6.23, 1.71), (80, 8.82, 1.99), (75, 11.51, 2.33), (70, 14.08, 2.72),
                      (65, 16.59, 3.17), (60, 19.34, 3.70), (55, 22.79, 4.31), (50, 27.25, 5.03)]
        case .legPress: [(95, 7.04, 2.63), (90, 8.69, 3.08), (85, 10.69, 3.62), (80, 13.05, 4.24), (75, 15.79, 4.98), (70, 18.96, 5.84),
                         (65, 22.59, 6.85), (60, 26.74, 8.03), (55, 31.47, 9.42), (50, 36.86, 11.05)]
        }
    }

    /// Reps máximas (continuas) de una persona a una fracción de su 1RM. `z`: cuánto se aparta de la media (en
    /// desviaciones, sobre el logaritmo de las reps, para que nunca sean negativas).
    func reps(at fraction: Double, z: Double) -> Double {
        // Arriba del máximo no sale ni una: baja a 0 en 3 % (así el peso ideal se puede buscar sin saltos).
        if fraction >= 1 { return max(0, 1 - (fraction - 1) / 0.03) }
        let points = [(percent: 100.0, mean: 1.0, sd: 0.0)] + rows
        let percent = max(50, fraction * 100)
        let i = max(1, points.firstIndex { $0.percent <= percent } ?? points.count - 1)
        let a = points[i - 1], b = points[i]
        let t = (a.percent - percent) / (a.percent - b.percent)
        func value(_ p: (percent: Double, mean: Double, sd: Double)) -> Double {
            let ratio = p.sd / p.mean
            return log(p.mean) + z * (log(1 + ratio * ratio)).squareRoot()
        }
        return max(1, exp(value(a) + (value(b) - value(a)) * t))
    }
}

/// Cansancio entre series: dos depósitos (uno que se repone en minutos y otro que casi no se repone en la sesión).
/// Ajustado a Yoon y Kim 2023 (Appl Sci 13:7850, banca 65 %, 1 a 5 min), Miranda et al. 2009 (JSSM 8:388, banca 8RM, 1 y 3 min)
/// y Senna et al. 2009 (JSSM 8:197, banca y prensa 10RM, 2 y 5 min). Comprobado con los otros cuatro ejercicios de Senna,
/// que no se usaron para ajustar: error medio 0.77 reps (se cansa 0.65 de más).
enum Recovery {
    static let fast = 0.357, slow = 0.119, exponent = 0.632
    static let fastSeconds = 111.0, slowSeconds = 1438.0

    /// Cuánto cansa una serie según las reps que quedaron: Refalo et al. 2023 (Sports Med Open 9:10), velocidad perdida
    /// 25 % al fallo, 13 % a 1 rep y 8 % a 3. De 3 en adelante baja despacio (supuesto).
    static func effort(reserve: Double) -> Double {
        let points: [(Double, Double)] = [(0, 1), (1, 0.52), (3, 0.32), (6, 0.2), (12, 0.12)]
        if reserve <= 0 { return 1 }
        for (a, b) in zip(points, points.dropFirst()) where reserve <= b.0 {
            return a.1 + (b.1 - a.1) * (reserve - a.0) / (b.0 - a.0)
        }
        return 0.12
    }
}

enum Published {
    /// Variación de la fuerza de un día a otro. Grgic et al. 2020 (Sports Med Open 6:31): CV test–retest mediano 4.2 %
    /// (0.5 a 12.1). Se usa 3 % porque ese CV incluye aprender la prueba; la sensibilidad se mide con 1.5 y 4.2.
    static let dayVariation = 0.03
    /// Mal sueño: −2.85 % de fuerza (Craven et al. 2022, Sports Med 52:2669).
    static let poorSleep = 0.0285
    /// Sin entrenar: se conserva unas 3 semanas y a las ~7 va −14.5 % (McMaster et al. 2013, PubMed 23529287).
    static func detraining(days: Double) -> Double { min(0.2, max(0, days - 21) / 7 * 0.145 / 4.2) }
    /// La gente cree que le quedan menos reps de las que le quedan (0.95 en promedio: Halperin et al. 2022, Sports Med
    /// 52:377) y cerca del fallo se equivoca 0.65 ± 0.78 (Refalo et al. 2024, JSCR 38:e78).
    static func perceivedReserve(_ real: Double, bias: Double, noise: Double) -> Double {
        max(0, real - min(0.95, 0.3 * real) + bias + noise * (0.6 + 0.1 * min(real, 6)))
    }
    /// Pulso: baja de 142 a un piso de 89 con τ 66 s (ajustado a las tablas de pulso de Yoon y Kim 2023).
    static let heartPeak = 142.0, heartFloor = 89.0, heartSeconds = 66.0
}

/// Números al azar que se repiten igual en cada corrida (SplitMix64).
struct Dice {
    private var state: UInt64
    init(_ seed: UInt64) { state = seed &* 0x9E37_79B9_7F4A_7C15 }

    mutating func unit() -> Double {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return Double((z ^ (z >> 31)) >> 11) / Double(1 << 53)
    }

    mutating func normal() -> Double {
        let u = max(1e-12, unit()), v = unit()
        return (-2 * log(u)).squareRoot() * cos(2 * .pi * v)
    }
}

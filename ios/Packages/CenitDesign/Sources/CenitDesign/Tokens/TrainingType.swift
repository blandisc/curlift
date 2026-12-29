import SwiftUI

/// El tipo de entrenamiento. Es lo único que lleva color en Cénit.
public enum TrainingType: String, CaseIterable, Sendable, Identifiable, Codable, Hashable {
    case empuje, tiron, pierna, full, rapido

    public var id: String { rawValue }

    /// El hex del tipo en claro y en oscuro.
    public var hex: DynamicHex {
        switch self {
        case .empuje: DynamicHex(light: 0xB5573A, dark: 0xD9805F)
        case .tiron: DynamicHex(light: 0x4A6696, dark: 0x8BA5D1)
        case .pierna: DynamicHex(light: 0x66794F, dark: 0xA3B788)
        case .full: DynamicHex(light: 0x7D5A86, dark: 0xB993C2)
        case .rapido: DynamicHex(light: 0xA9842F, dark: 0xD9B566)
        }
    }

    /// El color del tipo, resuelto con la apariencia. Siempre el mismo: hecho de nuevo en cada lectura, dos lecturas nunca eran
    /// iguales y lo que compara colores para no volver a dibujarse se dibujaba otra vez.
    public var color: Color { Self.colors[self] ?? hex.color }
    private static let colors = Dictionary(uniqueKeysWithValues: allCases.map { ($0, $0.hex.color) })

    /// El color del tipo como tinte de fondo (6 a 22 %).
    public func tint(_ level: CenitTint) -> Color {
        Color(dynamic: DynamicHex(light: hex.light.opacity(level.light), dark: hex.dark.opacity(level.dark)))
    }

    /// El color del tipo a una opacidad que no es tinte de fondo (por ejemplo, el tramo "siguiente" al 45 %).
    public func color(opacity: CenitOpacity) -> Color {
        Color(dynamic: DynamicHex(light: hex.light.opacity(opacity.rawValue), dark: hex.dark.opacity(opacity.rawValue)))
    }

    /// Nombre completo: "Empuje", "Tirón", "Pierna", "Full body", "Rápido".
    public var name: String {
        switch self {
        case .empuje: String(localized: "Empuje", bundle: .module)
        case .tiron: String(localized: "Tirón", bundle: .module)
        case .pierna: String(localized: "Pierna", bundle: .module)
        case .full: String(localized: "Full body", bundle: .module)
        case .rapido: String(localized: "Rápido", bundle: .module)
        }
    }

    /// Nombre corto para el selector de tipo ("Full" en lugar de "Full body").
    public var shortName: String {
        self == .full ? String(localized: "Full", bundle: .module) : name
    }
}

/// Niveles de tinte de fondo: el color del tipo al 6–22 %, distinto en claro y en oscuro.
public struct CenitTint: Sendable, Hashable {
    public let light: Double
    public let dark: Double

    /// Crea un tinte; el valor se limita al rango del sistema (6 a 22 %).
    public init(light: Double, dark: Double) {
        self.light = min(max(light, Self.range.lowerBound), Self.range.upperBound)
        self.dark = min(max(dark, Self.range.lowerBound), Self.range.upperBound)
    }

    public static let range: ClosedRange<Double> = 0.06...0.22

    /// Lo mínimo: un velo apenas visible.
    public static let whisper = CenitTint(light: 0.06, dark: 0.10)
    /// La franja suave de lo elegido (el día en la semana, el tipo en el selector).
    public static let band = CenitTint(light: 0.10, dark: 0.14)
    /// Arriba de la placa de lo de ahora.
    public static let plate = CenitTint(light: 0.12, dark: 0.16)
    /// Una opción elegida en una hoja (tarjeta de tipo de descanso).
    public static let selected = CenitTint(light: 0.12, dark: 0.18)
    /// La pantalla de la sesión y el resumen, teñida arriba.
    public static let screen = CenitTint(light: 0.14, dark: 0.20)
    /// Lo más fuerte: miniatura de lo de ahora en una lista, avance en la mini barra, el resumen del Fin teñido arriba.
    public static let strong = CenitTint(light: 0.16, dark: 0.22)
    /// El segundo color del degradado de un programa (Programa y la placa recomendada de Explorar).
    public static let trail = CenitTint(light: 0.08, dark: 0.12)
    /// El avance del descanso dentro de la placa. El diseño usa 20 % y 26 % en oscuro; se acota al 22 % del sistema.
    public static let progress = CenitTint(light: 0.20, dark: 0.22)

    public static let allLevels: [(name: String, tint: CenitTint)] = [
        ("whisper", .whisper), ("band", .band), ("plate", .plate), ("selected", .selected), ("screen", .screen), ("strong", .strong),
    ]
}

/// Opacidades del color del tipo que no son tinte de fondo.
public enum CenitOpacity: Double, Sendable {
    /// El tramo o la serie que sigue, dentro de una barra.
    case next = 0.45
    /// La placa oscura: el tinte arriba a la izquierda.
    case darkPlate = 0.34
    /// La placa oscura de la Live Activity, en su esquina más intensa.
    case darkPlateGlow = 0.38
    /// La placa oscura de la Live Activity, donde el tinte se apaga (al 40 % del degradado).
    case darkPlateFade = 0.10
    /// La tarjeta de compartir, en su esquina más intensa.
    case shareGlow = 0.42
    /// El halo alrededor del punto del pulso.
    case halo = 0.25
    /// Lo planeado para otro día en la barra de la semana (contorno).
    case upcoming = 0.6
    /// El punto de contorno de lo que toca (series por músculo, ejercicios de una rutina).
    case toDo = 0.7
}

// MARK: - El tipo en el entorno

private struct TrainingTypeKey: EnvironmentKey {
    static let defaultValue: TrainingType = .empuje
}

extension EnvironmentValues {
    /// El tipo de entrenamiento de lo que se está mostrando. Los componentes toman su color de aquí.
    public var trainingType: TrainingType {
        get { self[TrainingTypeKey.self] }
        set { self[TrainingTypeKey.self] = newValue }
    }
}

extension View {
    /// Fija el tipo de entrenamiento para esta vista y sus hijas.
    public func trainingType(_ type: TrainingType) -> some View {
        environment(\.trainingType, type)
    }
}

/// El color del tipo de entrenamiento del entorno, como estilo de relleno o de texto.
///
/// ```swift
/// Circle().fill(TypeColor())
/// Text("ahora").foregroundStyle(TypeColor())
/// RoundedRectangle(cornerRadius: CenitRadius.row).fill(TypeColor(tint: .band))
/// ```
public struct TypeColor: ShapeStyle {
    public var tint: CenitTint?
    public var type: TrainingType?

    /// - Parameters:
    ///   - type: un tipo fijo; si es `nil`, se toma del entorno.
    ///   - tint: si se da, el color va como tinte de fondo.
    public init(_ type: TrainingType? = nil, tint: CenitTint? = nil) {
        self.type = type
        self.tint = tint
    }

    public func resolve(in environment: EnvironmentValues) -> Color.Resolved {
        let t = type ?? environment.trainingType
        let color = tint.map { t.tint($0) } ?? t.color
        return color.resolve(in: environment)
    }
}

extension ShapeStyle where Self == TypeColor {
    /// El color del tipo del entorno.
    public static var typeColor: TypeColor { TypeColor() }
}

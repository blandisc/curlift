import SwiftUI
#if canImport(UIKit)
import UIKit
#elseif canImport(AppKit)
import AppKit
#endif

/// Un color en sRGB de 24 bits con su opacidad. Es la forma en que se escriben todos los tokens de color.
public struct HexColor: Sendable, Hashable {
    public let hex: UInt32
    public let opacity: Double

    public init(_ hex: UInt32, opacity: Double = 1) {
        self.hex = hex
        self.opacity = opacity
    }

    public var red: Double { Double((hex >> 16) & 0xFF) / 255 }
    public var green: Double { Double((hex >> 8) & 0xFF) / 255 }
    public var blue: Double { Double(hex & 0xFF) / 255 }

    public func opacity(_ value: Double) -> HexColor { HexColor(hex, opacity: value) }
}

/// Un token con su valor en claro y en oscuro.
public struct DynamicHex: Sendable, Hashable {
    public let light: HexColor
    public let dark: HexColor
    /// En oscuro y dentro de una hoja (nivel elevado del sistema): un tono más claro, para que la hoja no sea negro puro
    /// y lo de adentro siga contrastando. nil: el mismo de `dark`.
    public let elevatedDark: HexColor?
    /// Con «Aumentar contraste» del iPhone, en claro y en oscuro. nil: el mismo de siempre.
    public let strongLight: HexColor?
    public let strongDark: HexColor?

    public init(light: HexColor, dark: HexColor, elevatedDark: HexColor? = nil, strongLight: HexColor? = nil, strongDark: HexColor? = nil) {
        self.light = light
        self.dark = dark
        self.elevatedDark = elevatedDark
        self.strongLight = strongLight
        self.strongDark = strongDark
    }

    public init(light: UInt32, dark: UInt32, elevatedDark: UInt32? = nil) {
        self.init(light: HexColor(light), dark: HexColor(dark), elevatedDark: elevatedDark.map { HexColor($0) })
    }

    public func value(for scheme: ColorScheme) -> HexColor { scheme == .dark ? dark : light }

    /// El color con «Aumentar contraste» encendido.
    public func strongValue(for scheme: ColorScheme) -> HexColor {
        scheme == .dark ? strongDark ?? dark : strongLight ?? light
    }

    /// El color de SwiftUI que se resuelve solo con la apariencia (claro u oscuro).
    public var color: Color { Color(dynamic: self) }
}

extension Color {
    /// Crea un color a partir de un valor hexadecimal de 24 bits, como `0xB5573A`.
    public init(hex: UInt32, opacity: Double = 1) {
        let c = HexColor(hex, opacity: opacity)
        self.init(.sRGB, red: c.red, green: c.green, blue: c.blue, opacity: c.opacity)
    }

    init(_ c: HexColor) {
        self.init(.sRGB, red: c.red, green: c.green, blue: c.blue, opacity: c.opacity)
    }

    /// Color dinámico: el sistema elige el valor claro u oscuro según la apariencia, sin `if` en las vistas.
    public init(dynamic token: DynamicHex) {
        #if os(watchOS)
        // El reloj siempre es oscuro.
        self.init(token.dark)
        #elseif canImport(UIKit)
        self.init(uiColor: UIColor { traits in
            let elevated = traits.userInterfaceLevel == .elevated
            let isDark = traits.userInterfaceStyle == .dark
            let strong = traits.accessibilityContrast == .high ? (isDark ? token.strongDark : token.strongLight) : nil
            let c = strong ?? (isDark ? (elevated ? token.elevatedDark ?? token.dark : token.dark) : token.light)
            return UIColor(red: c.red, green: c.green, blue: c.blue, alpha: c.opacity)
        })
        #elseif canImport(AppKit)
        self.init(nsColor: NSColor(name: nil) { appearance in
            let dark = appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            let c = dark ? token.dark : token.light
            return NSColor(srgbRed: c.red, green: c.green, blue: c.blue, alpha: c.opacity)
        })
        #else
        self.init(token.light)
        #endif
    }
}

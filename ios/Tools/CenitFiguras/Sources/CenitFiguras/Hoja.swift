import AppKit
import CoreGraphics

/// Hojas de revisión por grupo: cada ejercicio en una fila, en claro y en oscuro, con el encuadre abierto a 120 pt
/// (inicio y final) y el cerrado a 48 y a 40 pt, teñido con el tipo del grupo como lo hace la app. Todo a 2x.
@MainActor
enum Hoja {
    struct Fila {
        let ejercicio: Ejercicio
        /// "inicio-abierto", "final-cerrado"…
        let capas: [String: Capa]
    }

    static let fondoClaro: UInt32 = 0xF2F2F7
    static let fondoOscuro: UInt32 = 0x000000
    static let circuloClaro: UInt32 = 0xE9E9EE
    static let circuloOscuro: UInt32 = 0x232326

    static func color(_ hex: UInt32, _ a: CGFloat = 1) -> CGColor {
        CGColor(srgbRed: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255,
                blue: CGFloat(hex & 0xFF) / 255, alpha: a)
    }

    static func texto(_ ctx: CGContext, _ s: String, _ x: CGFloat, _ y: CGFloat, tam: CGFloat, color c: UInt32,
                      peso: NSFont.Weight = .medium) {
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(cgContext: ctx, flipped: false)
        let attr: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: tam, weight: peso),
            .foregroundColor: NSColor(cgColor: color(c))!,
        ]
        NSAttributedString(string: s, attributes: attr).draw(at: NSPoint(x: x, y: y))
        NSGraphicsContext.restoreGraphicsState()
    }

    static func circulo(_ ctx: CGContext, _ img: CGImage, x: CGFloat, y: CGFloat, lado: CGFloat, fondo: UInt32) {
        ctx.setFillColor(color(fondo))
        ctx.fillEllipse(in: CGRect(x: x, y: y, width: lado, height: lado))
        ctx.interpolationQuality = .high
        ctx.draw(img, in: CGRect(x: x, y: y, width: lado, height: lado))
    }

    static func catalogo(_ grupo: Grupo, _ filas: [Fila]) -> CGImage {
        let s: CGFloat = 2
        let margen = 24 * s, sep = 10 * s, hueco = 22 * s
        let tamanos: [(String, String, CGFloat)] = [
            ("inicio", "abierto", 120), ("final", "abierto", 120),
            ("inicio", "cerrado", 48), ("final", "cerrado", 48),
            ("inicio", "cerrado", 40), ("final", "cerrado", 40),
        ]
        let anchoPanel = tamanos.reduce(0) { $0 + $1.2 * s } + sep * CGFloat(tamanos.count - 1) + 2 * hueco
        let ancho = margen * 2 + anchoPanel * 2
        let altoFila = (120 + 36) * s
        let encabezado = 64 * s
        let alto = encabezado + CGFloat(filas.count) * altoFila + margen
        let ctx = Imagen.contexto(Int(ancho), Int(alto))
        ctx.setFillColor(color(fondoClaro)); ctx.fill(CGRect(x: 0, y: 0, width: ancho / 2, height: alto))
        ctx.setFillColor(color(fondoOscuro)); ctx.fill(CGRect(x: ancho / 2, y: 0, width: ancho / 2, height: alto))
        let t = grupo.tipo
        texto(ctx, "\(grupo.nombre) · \(filas.count) ejercicios · teñido \(t.nombre)", margen, alto - 40 * s, tam: 20 * s,
              color: 0x111214, peso: .semibold)
        texto(ctx, "inicio · final a 120 pt   ·   cerrado a 48 pt   ·   cerrado a 40 pt", ancho / 2 + margen, alto - 40 * s,
              tam: 14 * s, color: 0x8A8E93)
        for (i, fila) in filas.enumerated() {
            let yBase = alto - encabezado - CGFloat(i + 1) * altoFila
            for modo in Modo.allCases {
                let oscuro = modo == .oscuro
                var x = (oscuro ? ancho / 2 : 0) + margen
                texto(ctx, "\(fila.ejercicio.nombre)  ·  \(fila.ejercicio.id)", x, yBase + 124 * s, tam: 12.5 * s,
                      color: oscuro ? 0xF2F3F2 : 0x111214)
                for (j, (fase, encuadre, pt)) in tamanos.enumerated() {
                    guard let c = fila.capas["\(fase)-\(encuadre)"] else { continue }
                    let img = Imagen.componer(c.sombreado, mascara: c.mascara, cuerpo: Tinta.cuerpo(modo),
                                              tinte: oscuro ? t.oscuro : t.claro)
                    let l = pt * s
                    circulo(ctx, img, x: x, y: yBase + 8 * s + (120 * s - l) / 2, lado: l,
                            fondo: oscuro ? circuloOscuro : circuloClaro)
                    x += l + (j % 2 == 1 ? hueco : sep)
                }
            }
        }
        return ctx.makeImage()!
    }
}

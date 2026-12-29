import AppKit
import CoreGraphics
import ImageIO
import UniformTypeIdentifiers

/// Utilidades de píxeles: todo en RGBA de 8 bits, premultiplicado, espacio sRGB. Las salidas para la app
/// van en gris con alfa (un canal de luz más el alfa): pesan la mitad que en color.
enum Imagen {
    static let espacio = CGColorSpace(name: CGColorSpace.sRGB)!

    static func contexto(_ w: Int, _ h: Int) -> CGContext {
        CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4, space: espacio,
                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    }

    static func pixeles(_ img: CGImage) -> [UInt8] {
        let w = img.width, h = img.height
        let ctx = contexto(w, h)
        ctx.draw(img, in: CGRect(x: 0, y: 0, width: w, height: h))
        let p = ctx.data!.bindMemory(to: UInt8.self, capacity: w * h * 4)
        return Array(UnsafeBufferPointer(start: p, count: w * h * 4))
    }

    static func desde(_ px: [UInt8], _ w: Int, _ h: Int) -> CGImage {
        let proveedor = CGDataProvider(data: Data(px) as CFData)!
        return CGImage(width: w, height: h, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: w * 4, space: espacio,
                       bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue),
                       provider: proveedor, decode: nil, shouldInterpolate: true, intent: .defaultIntent)!
    }

    /// Gris con alfa (2 bytes por píxel, premultiplicado). `px`: pares (gris, alfa).
    static func desdeGris(_ px: [UInt8], _ w: Int, _ h: Int) -> CGImage {
        let proveedor = CGDataProvider(data: Data(px) as CFData)!
        return CGImage(width: w, height: h, bitsPerComponent: 8, bitsPerPixel: 16, bytesPerRow: w * 2,
                       space: CGColorSpace(name: CGColorSpace.genericGrayGamma2_2)!,
                       bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue),
                       provider: proveedor, decode: nil, shouldInterpolate: true, intent: .defaultIntent)!
    }

    /// Canal alfa, fila 0 = arriba.
    static func alfa(_ img: CGImage) -> [UInt8] {
        let px = pixeles(img)
        return stride(from: 3, to: px.count, by: 4).map { px[$0] }
    }

    static func reducir(_ img: CGImage, a lado: Int) -> CGImage {
        let ctx = contexto(lado, lado)
        ctx.interpolationQuality = .high
        ctx.draw(img, in: CGRect(x: 0, y: 0, width: lado, height: lado))
        return ctx.makeImage()!
    }

    /// Recorta al círculo inscrito con un borde suave de un píxel.
    static func circulo(_ img: CGImage) -> CGImage {
        let w = img.width
        var px = pixeles(img)
        let c = Float(w) / 2, r = Float(w) / 2 - 0.5
        for y in 0..<w { for x in 0..<w {
            let d = ((Float(x) + 0.5 - c) * (Float(x) + 0.5 - c) + (Float(y) + 0.5 - c) * (Float(y) + 0.5 - c)).squareRoot()
            let k = max(0, min(1, r - d + 0.5))
            if k < 1 { let i = (y * w + x) * 4; for j in 0..<4 { px[i + j] = UInt8(Float(px[i + j]) * k) } }
        } }
        return desde(px, w, w)
    }

    /// Convierte el pase de máscara (equipo blanco, cuerpo negro, fondo transparente) en una
    /// máscara blanca cuyo alfa es la cobertura del equipo visible.
    static func mascara(_ img: CGImage) -> CGImage {
        var px = pixeles(img)
        for i in stride(from: 0, to: px.count, by: 4) {
            let a = px[i] // rojo premultiplicado = cobertura del equipo
            px[i] = a; px[i + 1] = a; px[i + 2] = a; px[i + 3] = a
        }
        return desde(px, img.width, img.height)
    }

    /// Sube el contraste del sombreado dentro de la máscara del equipo: el teñido multiplica, así que un gris
    /// plano daría un color plano. Las caras en luz se quedan casi blancas y las de sombra bajan.
    static func contrastarEquipo(_ img: CGImage, mascara: CGImage, fuerza: Float = 1.45, centro: Float = 0.62) -> CGImage {
        var px = pixeles(img)
        let m = pixeles(mascara)
        for i in stride(from: 0, to: px.count, by: 4) {
            let k = Float(m[i + 3]) / 255
            let a = Float(px[i + 3]) / 255
            if k == 0 || a == 0 { continue }
            for j in 0..<3 {
                let v = Float(px[i + j]) / 255 / a
                let c = min(1, max(0, centro + (v - centro) * fuerza + 0.03))
                let mezcla = v * (1 - k) + c * k
                px[i + j] = UInt8(min(255, max(0, mezcla * a * 255)))
            }
        }
        return desde(px, img.width, img.height)
    }

    /// Pasa a gris con alfa (luma, premultiplicado), para guardar en el catálogo de la app.
    static func aGris(_ img: CGImage) -> CGImage {
        let px = pixeles(img)
        var g = [UInt8](repeating: 0, count: img.width * img.height * 2)
        for p in 0..<(img.width * img.height) {
            let i = p * 4
            let l = 0.2126 * Float(px[i]) + 0.7152 * Float(px[i + 1]) + 0.0722 * Float(px[i + 2])
            g[p * 2] = UInt8(min(255, l.rounded()))
            g[p * 2 + 1] = px[i + 3]
        }
        return desdeGris(g, img.width, img.height)
    }

    /// Lo que hace la app: el sombreado multiplicado por el color del cuerpo y, dentro de la máscara, por el del tipo.
    static func componer(_ sombreado: CGImage, mascara: CGImage, cuerpo: UInt32, tinte: UInt32) -> CGImage {
        var px = pixeles(sombreado)
        let m = pixeles(mascara)
        func rgb(_ h: UInt32) -> [Float] { [Float((h >> 16) & 0xFF) / 255, Float((h >> 8) & 0xFF) / 255, Float(h & 0xFF) / 255] }
        let c = rgb(cuerpo), t = rgb(tinte)
        for i in stride(from: 0, to: px.count, by: 4) {
            let k = Float(m[i + 3]) / 255
            for j in 0..<3 {
                let f = c[j] * (1 - k) + t[j] * k
                px[i + j] = UInt8(min(255, Float(px[i + j]) * f))
            }
        }
        return desde(px, sombreado.width, sombreado.height)
    }

    static func guardar(_ img: CGImage, _ url: URL) {
        try? FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        let d = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil)!
        CGImageDestinationAddImage(d, img, nil)
        CGImageDestinationFinalize(d)
    }
}

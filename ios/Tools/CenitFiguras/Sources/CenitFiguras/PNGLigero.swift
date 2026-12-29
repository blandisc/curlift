import CoreGraphics
import Foundation
import ImageIO

/// PNG ligero para el catálogo de la app: gris con alfa, ceros donde no hay figura, filtro elegido por fila y zlib al
/// máximo. ImageIO escribe PNG sin optimizar; esto pesa bastante menos con la misma imagen.
@_silgen_name("compress2")
private func zlibCompress2(_ dest: UnsafeMutablePointer<UInt8>, _ destLen: UnsafeMutablePointer<UInt>,
                           _ source: UnsafePointer<UInt8>, _ sourceLen: UInt, _ level: Int32) -> Int32
@_silgen_name("crc32")
private func zlibCRC32(_ crc: UInt, _ buf: UnsafePointer<UInt8>?, _ len: UInt32) -> UInt

enum PNGLigero {
    /// Gris + alfa (sin premultiplicar) de `img`, a `lado` px. Donde el alfa es 0, el gris es 0.
    /// `mascara`: el gris queda en 255 (la app solo usa el alfa de la máscara, con `clipToLayer`).
    static func bytes(_ img: CGImage, lado: Int, mascara: Bool) -> [UInt8] {
        let ctx = CGContext(data: nil, width: lado, height: lado, bitsPerComponent: 8, bytesPerRow: lado * 2,
                            space: CGColorSpace(name: CGColorSpace.genericGrayGamma2_2)!,
                            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        ctx.interpolationQuality = .high
        ctx.draw(img, in: CGRect(x: 0, y: 0, width: lado, height: lado))
        let p = ctx.data!.bindMemory(to: UInt8.self, capacity: lado * lado * 2)
        var out = [UInt8](repeating: 0, count: lado * lado * 2)
        for i in 0..<(lado * lado) {
            let g = Int(p[i * 2]), a = Int(p[i * 2 + 1])
            if a == 0 { continue }
            out[i * 2 + 1] = UInt8(a)
            out[i * 2] = mascara ? 255 : UInt8(min(255, (g * 255 + a / 2) / a))
        }
        return out
    }

    static func codificar(_ px: [UInt8], lado: Int) -> Data {
        let fila = lado * 2
        var crudo = [UInt8](); crudo.reserveCapacity((fila + 1) * lado)
        var previa = [UInt8](repeating: 0, count: fila)
        for y in 0..<lado {
            let actual = Array(px[(y * fila)..<((y + 1) * fila)])
            var mejor: (Int, [UInt8], Int) = (0, actual, Int.max)
            for f in 0...4 {
                var r = [UInt8](repeating: 0, count: fila)
                var costo = 0
                for x in 0..<fila {
                    let a = x >= 2 ? Int(actual[x - 2]) : 0, b = Int(previa[x]), c = x >= 2 ? Int(previa[x - 2]) : 0
                    let pred: Int
                    switch f {
                    case 0: pred = 0
                    case 1: pred = a
                    case 2: pred = b
                    case 3: pred = (a + b) / 2
                    default:
                        let p = a + b - c, pa = abs(p - a), pb = abs(p - b), pc = abs(p - c)
                        pred = (pa <= pb && pa <= pc) ? a : (pb <= pc ? b : c)
                    }
                    let v = UInt8(truncatingIfNeeded: Int(actual[x]) - pred)
                    r[x] = v
                    costo += Int(min(v, 255 - v))
                }
                if costo < mejor.2 { mejor = (f, r, costo) }
            }
            crudo.append(UInt8(mejor.0)); crudo.append(contentsOf: mejor.1)
            previa = actual
        }
        var cap = UInt(crudo.count + crudo.count / 100 + 64)
        var comp = [UInt8](repeating: 0, count: Int(cap))
        let rc = zlibCompress2(&comp, &cap, crudo, UInt(crudo.count), 9)
        precondition(rc == 0, "zlib falló")
        comp.removeLast(comp.count - Int(cap))

        var png = Data([0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A])
        func trozo(_ tipo: String, _ datos: [UInt8]) {
            var n = UInt32(datos.count).bigEndian
            png.append(Data(bytes: &n, count: 4))
            let cuerpo = Array(tipo.utf8) + datos
            png.append(contentsOf: cuerpo)
            var crc = UInt32(truncatingIfNeeded: zlibCRC32(0, cuerpo, UInt32(cuerpo.count))).bigEndian
            png.append(Data(bytes: &crc, count: 4))
        }
        var ihdr = [UInt8]()
        for v in [UInt32(lado), UInt32(lado)] { ihdr += withUnsafeBytes(of: v.bigEndian, Array.init) }
        ihdr += [8, 4, 0, 0, 0] // 8 bits, gris con alfa
        trozo("IHDR", ihdr)
        trozo("IDAT", comp)
        trozo("IEND", [])
        return png
    }

    static func guardar(_ img: CGImage, lado: Int, mascara: Bool, en url: URL) {
        try? FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? codificar(bytes(img, lado: lado, mascara: mascara), lado: lado).write(to: url)
    }

    /// Recomprime (y reduce los abiertos que sean mayores) todos los PNG de un catálogo, sin regenerar nada.
    static func aligerar(catalogo: URL, abierto: Int) {
        let fm = FileManager.default
        guard let sets = try? fm.contentsOfDirectory(atPath: catalogo.path).filter({ $0.hasSuffix(".imageset") }) else { return }
        var antes = 0, despues = 0
        for s in sets.sorted() {
            let nombre = String(s.dropLast(".imageset".count))
            let url = catalogo.appendingPathComponent(s).appendingPathComponent("\(nombre).png")
            guard let datos = try? Data(contentsOf: url), let fuente = CGImageSourceCreateWithData(datos as CFData, nil),
                  let img = CGImageSourceCreateImageAtIndex(fuente, 0, nil) else { continue }
            let lado = nombre.contains("-abierto") ? min(abierto, img.width) : img.width
            antes += datos.count
            let nuevo = codificar(bytes(img, lado: lado, mascara: nombre.hasSuffix("-equipo")), lado: lado)
            try? nuevo.write(to: url)
            despues += nuevo.count
        }
        print("Aligerado: \(antes / 1024) KB -> \(despues / 1024) KB")
    }
}

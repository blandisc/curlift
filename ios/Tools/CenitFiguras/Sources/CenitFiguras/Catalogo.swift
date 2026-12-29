import CoreGraphics
import Foundation

/// Escribe la salida para la app: un image set por imagen en el catálogo de assets y la lista de claves.
enum Catalogo {
    static func escribir(_ img: CGImage, nombre: String, lado: Int, mascara: Bool, en catalogo: URL) {
        let dir = catalogo.appendingPathComponent("\(nombre).imageset", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        PNGLigero.guardar(img, lado: lado, mascara: mascara, en: dir.appendingPathComponent("\(nombre).png"))
        let json = """
        {
          "images" : [
            {
              "filename" : "\(nombre).png",
              "idiom" : "universal"
            }
          ],
          "info" : {
            "author" : "xcode",
            "version" : 1
          }
        }

        """
        try? json.write(to: dir.appendingPathComponent("Contents.json"), atomically: true, encoding: .utf8)
    }

    static func raiz(_ catalogo: URL) {
        let json = """
        {
          "info" : {
            "author" : "xcode",
            "version" : 1
          }
        }

        """
        try? json.write(to: catalogo.appendingPathComponent("Contents.json"), atomically: true, encoding: .utf8)
    }

    /// La lista de claves con figura y las que se quedan con el pictograma (con su motivo), como Swift.
    static func lista(claves: [String], sinFigura: [(id: String, motivo: String)], en url: URL) {
        let filas = claves.sorted().map { "        \"\($0)\"," }.joined(separator: "\n")
        let excepciones = sinFigura.map { "        \"\($0.id)\": \"\($0.motivo)\"," }.joined(separator: "\n")
        let swift = """
        // Generado por ios/Tools/CenitFiguras (`--swift`). No se edita a mano: se vuelve a generar.

        /// Las claves de ejercicio (`Exercise.key`) que tienen figura en `Figuras.xcassets`.
        enum FigureCatalog {
            static let keys: Set<String> = [
        \(filas)
            ]

            /// Las que se quedan con el pictograma de respaldo a propósito, con el motivo.
            static let exceptions: [String: String] = [
        \(excepciones.isEmpty ? "        :" : excepciones)
            ]
        }

        """
        try? FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? swift.write(to: url, atomically: true, encoding: .utf8)
    }
}

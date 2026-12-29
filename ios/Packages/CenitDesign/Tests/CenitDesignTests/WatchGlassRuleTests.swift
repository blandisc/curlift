import Testing
import Foundation
@testable import CenitDesign

/// Regla «nada a menos de 6 pt del cristal»: toda pantalla del reloj (con su fondo) que tiene botones abajo los acomoda a la
/// curva del cristal con `watchActionsInsideGlass`, el mismo cálculo para todas. Vivía en las pruebas del iPhone
/// (`WatchV1Tests`) y ahí no corría: «Corregir» y «Terminando…» no lo cumplían. Aquí corre con `swift test`, y cuenta
/// también el botón principal (`WatchPrimaryButton`) y las teclas (`WatchTileStyle`); `WatchActionBar` ya los acomoda.
@Suite struct WatchGlassRuleTests {
    @Test func todaPantallaConBotonesLosAcomodaDentroDelCristal() throws {
        // Tests/CenitDesignTests/Este.swift → ios/
        let ios = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent()
        let folders = ["CenitWatch", "Packages/CenitDesign/Sources/CenitDesign/Watch"]
        let buttons = ["WatchButtonStyle(", "WatchPrimaryButton(", "WatchTileStyle("]
        var checked: [String] = []
        for folder in folders {
            let files = try FileManager.default.contentsOfDirectory(at: ios.appending(path: folder), includingPropertiesForKeys: nil)
            for file in files where file.pathExtension == "swift" {
                let text = try String(contentsOf: file, encoding: .utf8)
                // Cada vista (struct) por separado.
                for view in text.components(separatedBy: "\nstruct ").flatMap({ $0.components(separatedBy: "\npublic struct ") }) {
                    // El fondo va solo (`WatchBackground(`) o con el riel (`.watchRail(`, que lo dibuja).
                    // Las filas de una lista (`WatchListRow`) no son botones de abajo: se recorren con la corona.
                    let bottom = buttons.contains(where: view.contains)
                        && (view.contains("WatchButtonStyle(") || view.contains("WatchPrimaryButton(") || !view.contains("WatchListRow("))
                    guard view.contains("WatchBackground(") || view.contains(".watchRail("), bottom else { continue }
                    let name = String(view.prefix { $0 != ":" && $0 != "<" && $0 != " " })
                    checked.append(name)
                    // `WatchActionBar` ya los acomoda (lote 3): es la franja de abajo de toda pantalla.
                    #expect(view.contains(".watchActionsInsideGlass(") || view.contains("WatchActionBar("),
                            "\(file.lastPathComponent) › \(name): botones sin acomodar al cristal")
                }
            }
        }
        // La rutina (`WatchRoutineScreen`) no tiene botones abajo: solo filas que se recorren con la corona.
        for screen in ["WatchScreen", "WatchFinishScreen", "WatchStartScreen", "WatchControlsScreen",
                       "WatchFinishConfirmation", "WatchFinishingView", "WatchLoadEditorScreen", "WatchPickList"] {
            #expect(checked.contains(screen), "Revisa \(screen)")
        }
    }

    /// Las piezas del reloj: las reglas que la guardia de diseño no ve por línea.
    static var ios: URL {
        URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent()
    }

    static func watchSources() throws -> [(name: String, text: String)] {
        var out: [(String, String)] = []
        for folder in ["CenitWatch", "Packages/CenitDesign/Sources/CenitDesign/Watch", "Packages/CenitDesign/Sources/CenitDesign/Tokens"] {
            let files = try FileManager.default.contentsOfDirectory(at: ios.appending(path: folder), includingPropertiesForKeys: nil)
            for file in files where file.pathExtension == "swift" {
                out.append((file.lastPathComponent, try String(contentsOf: file, encoding: .utf8)))
            }
        }
        return out
    }

    /// El lugar de la hora del sistema lo conoce solo `WatchClockHeader`: un título nuevo junto a la hora no la vuelve a
    /// calcular a mano (había ocho formas).
    @Test func laHoraDelSistemaLaAcomodaSoloElEncabezado() throws {
        for (name, text) in try Self.watchSources() where !["WatchMetrics.swift", "WatchComponents.swift"].contains(name) {
            #expect(!text.contains("systemClockWidth"), "\(name): usa WatchClockHeader o WatchClockTitle")
        }
    }

    /// Los aires del reloj salen de una sola escala: 2, 4, 8, 16, 24.
    @Test func losAiresDelRelojSonDeLaEscala() throws {
        let text = try String(contentsOf: Self.ios.appending(path: "Packages/CenitDesign/Sources/CenitDesign/Tokens/WatchMetrics.swift"),
                              encoding: .utf8)
        let regex = try NSRegularExpression(pattern: #"static let (gap\w*|\w*Spacing|\w*Gap|\w*Air): CGFloat = ([0-9.]+)\b"#)
        let matches = regex.matches(in: text, range: NSRange(text.startIndex..., in: text))
        #expect(matches.count >= 5)
        for match in matches {
            let name = (text as NSString).substring(with: match.range(at: 1))
            let value = Double((text as NSString).substring(with: match.range(at: 2))) ?? -1
            // `circleAir` (1) y `actionsGlassAir` (2) son medidas del círculo y del cristal, no aires entre piezas.
            guard !["circleAir", "actionsGlassAir", "railEndAir"].contains(name) else { continue }
            #expect([2, 4, 8, 16, 24].contains(value), "WatchMetrics.\(name) = \(value): fuera de la escala 2 · 4 · 8 · 16 · 24")
        }
    }

    /// Ningún token del reloj sin uso (lote 3 quitó 30): uno que nadie usa ya no dice cómo se ve el reloj.
    @Test func todoTokenDelRelojSeUsa() throws {
        let metrics = try String(contentsOf: Self.ios.appending(path: "Packages/CenitDesign/Sources/CenitDesign/Tokens/WatchMetrics.swift"),
                                 encoding: .utf8)
        let regex = try NSRegularExpression(pattern: #"public static (?:let|var|func) (\w+)"#)
        let names = Set(regex.matches(in: metrics, range: NSRange(metrics.startIndex..., in: metrics))
            .map { (metrics as NSString).substring(with: $0.range(at: 1)) })
        var corpus: [String] = []
        for folder in ["CenitWatch", "Cenit", "CenitWatchWidgets", "Packages/CenitDesign/Sources", "Packages/CenitDesign/Tests",
                       "CenitTests", "CenitWatchTests"] {
            guard let walker = FileManager.default.enumerator(at: Self.ios.appending(path: folder), includingPropertiesForKeys: nil)
            else { continue }
            for case let file as URL in walker where file.pathExtension == "swift" && file.lastPathComponent != "WatchMetrics.swift" {
                corpus.append((try? String(contentsOf: file, encoding: .utf8)) ?? "")
            }
        }
        for name in names.sorted() {
            // Dentro de WatchMetrics cuenta si otro token lo usa (más de una vez en el archivo: su definición y su uso).
            let inside = metrics.components(separatedBy: name).count - 1
            #expect(corpus.contains { $0.contains(name) } || inside > 1, "WatchMetrics.\(name) no lo usa nadie: bórralo")
        }
    }

    /// Un enlace es gris; rojo solo si se marca que deshace.
    @Test func elEnlaceEsGrisSalvoQueDeshaga() {
        #expect(WatchLinkStyle().color == WatchMetrics.secondary)
        #expect(WatchLinkStyle(destructive: true).color == WatchMetrics.destructive)
    }

    /// Todo texto del reloj con «·» (los del
    /// catálogo y los que junta la app) pasa por `WatchText.glued`, que pega el punto a lo de antes.
    @Test func elPuntoMedioNuncaEmpiezaRenglon() throws {
        // Los textos que se ven en una pantalla del reloj: los del catálogo y los que arma la app. Fuera: lo de
        // diagnóstico (el sensor, la vista de movimiento), los datos de ejemplo y el vistazo de la esfera (`WatchGlance`, un renglón).
        let outside: Set = ["WorkoutManager.swift", "MotionDebugView.swift", "WatchGlance.swift", "WatchDemo.swift"]
        for (name, text) in try Self.watchSources() where !outside.contains(name) {
            for line in text.split(separator: "\n") where line.contains("\"") && line.contains(" · ")
                && !line.trimmingCharacters(in: .whitespaces).hasPrefix("//") && !line.contains("replacingOccurrences(") && !line.contains("range(of:") && !line.contains("#Preview(") {
                #expect(line.contains("glued("), "\(name): sin pegar el «·»: \(line.trimmingCharacters(in: .whitespaces))")
            }
        }
        #expect(WatchText.recordPossible(before: "34 × 10").contains("\u{00A0}· "))
    }

}

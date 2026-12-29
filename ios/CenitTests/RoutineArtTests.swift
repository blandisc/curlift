import Testing
import UIKit
import CenitDesign
@testable import Cenit

/// Cada rutina tiene su imagen; el tema sale del nombre o del tipo y la variante no cambia.
@MainActor @Suite("Imágenes de las rutinas")
struct RoutineArtTests {
    @Test func themeFromNameOrType() {
        #expect(RoutineArt.theme(name: "Pecho y tríceps", type: .empuje) == "pecho")
        #expect(RoutineArt.theme(name: "Back day", type: .tiron) == "espalda")
        #expect(RoutineArt.theme(name: "Hipertrofia A", type: .pierna) == "pierna")
        #expect(RoutineArt.theme(name: "Empuje B", type: .empuje) == "empuje")
    }

    @Test func variantIsStable() {
        #expect(RoutineArt.variant(key: "empuje-b") == RoutineArt.variant(key: "empuje-b"))
        #expect((1...RoutineArt.variants).contains(RoutineArt.variant(key: "cualquiera")))
    }

    /// La colección se entrega completa. Los fondos de inicio y descanso también forman parte de la colección.
    @Test func everyImageExists() throws {
        let themes = TrainingType.allCases.map(\.rawValue) + RoutineArt.muscleThemes.map(\.theme)
        var covers = HoyRest.images + [FirstWorkoutInvite.photo]
        var cards: [String] = []
        for theme in themes {
            for variant in 1...RoutineArt.variants {
                covers.append("hero-\(theme)-\(variant)")
                cards.append("tarjeta-\(theme)-\(variant)")
            }
        }
        #expect(Set(covers + cards).count == 52)
        for name in covers {
            let image = try #require(UIImage(named: name), "falta \(name)")
            #expect(image.size.height > image.size.width, "portada vertical: \(name)")
            #expect((image.cgImage?.width ?? 0) >= 1440, "resolución de la portada: \(name)")
        }
        for name in cards {
            let image = try #require(UIImage(named: name), "falta \(name)")
            #expect(image.size.width > image.size.height, "tarjeta horizontal: \(name)")
            #expect((image.cgImage?.width ?? 0) >= 1200, "resolución de la tarjeta: \(name)")
        }
    }
}

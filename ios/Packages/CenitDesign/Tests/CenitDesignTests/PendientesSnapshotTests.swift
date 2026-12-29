#if canImport(UIKit)
import Testing
import SwiftUI
@testable import CenitDesign

/// Las piezas de Pendientes v1: la tarjeta de compartir (siempre sobre la placa oscura, igual en claro y oscuro) y la curva
/// alta del peso corporal.
@MainActor
@Suite(.serialized)
struct PendientesSnapshotTests {
    @Test(arguments: Appearance.allCases)
    func shareCard(_ a: Appearance) {
        snapshot(WorkoutShareCard(WorkoutShareCardSample.content).trainingType(.empuje), a)
    }

    @Test func shareCardTypes() {
        snapshot(VStack(spacing: CenitSpacing.m) {
            ForEach([TrainingType.tiron, .pierna], id: \.self) { type in
                WorkoutShareCard(WorkoutShareCardSample.content).trainingType(type)
            }
        }, .claro)
    }

    /// La tarjeta no cambia con Dynamic Type: es una imagen de medida fija.
    @Test func shareCardAX3() {
        snapshot(WorkoutShareCard(WorkoutShareCardSample.content), .claro, size: .accessibility3, name: "claro-AX3")
    }

    @Test(arguments: Appearance.allCases)
    func bodyWeightCurve(_ a: Appearance) {
        snapshot(StrengthCurve(values: [79.6, 79.4, 79.7, 79.3, 79.1, 79.2, 78.9, 79.0, 78.8, 78.7, 78.9, 78.6, 78.5, 78.4],
                               labels: ["ago", "sep", "oct", "Hoy"].map { Text(verbatim: $0) },
                               accessibilityLabel: Text(verbatim: "Peso corporal"), height: StrengthCurve.tallHeight), a, natural: true)
    }

    @Test func shareImageIs1080By1350() throws {
        let image = try #require(WorkoutShareCard.renderImage(WorkoutShareCardSample.content, type: .empuje))
        #expect(image.size.width * image.scale == 1080)
        #expect(image.size.height * image.scale == 1350)
        #expect(CenitOpacity.shareGlow.rawValue == 0.42)
    }
}
#endif

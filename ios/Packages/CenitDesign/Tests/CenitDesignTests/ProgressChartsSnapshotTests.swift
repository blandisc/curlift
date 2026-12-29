#if canImport(UIKit)
import Testing
import SwiftUI
@testable import CenitDesign

/// Las gráficas de Tu progreso y Cómo vas (opción B), en claro y oscuro, y las que cambian con letra de accesibilidad.
@MainActor
@Suite(.serialized)
struct ProgressChartsSnapshotTests {
    @Test(arguments: Appearance.allCases)
    func goalMeter(_ a: Appearance) {
        snapshot(VStack(spacing: CenitSpacing.l) {
            GoalMeter.sample
            // Sin nada planeado y la meta rebasada.
            GoalMeter(done: 280, pending: 0, goal: 250, accessibilityLabel: Text(verbatim: ""))
        }, a)
    }

    @Test(arguments: Appearance.allCases)
    func strengthLine(_ a: Appearance) {
        snapshot(VStack(alignment: .leading, spacing: CenitSpacing.l) {
            StrengthLine.sampleCompact.padding(CenitSpacing.m).cenitSurface(.card)
            StrengthLine.sampleFull
        }, a)
    }

    @Test(arguments: Appearance.allCases)
    func dayColumns(_ a: Appearance) {
        snapshot(VStack(alignment: .leading, spacing: CenitSpacing.group) {
            DayColumns(days: DayColumns.sampleDays, scale: 64, selection: .constant(1))
            ChartLegend([(.filled, Text(verbatim: "Hecho")), (.dashed, Text(verbatim: "Planeado"))])
        }, a)
    }

    @Test(arguments: Appearance.allCases)
    func weekColumns(_ a: Appearance) {
        snapshot(WeekColumns.sample(selection: .constant(nil)), a)
    }

    @Test(arguments: Appearance.allCases)
    func changeAndTargetBars(_ a: Appearance) {
        snapshot(VStack(alignment: .leading, spacing: CenitSpacing.l) {
            ChangeBars.sample.padding(CenitSpacing.m).cenitSurface(.card)
            TargetBars.sample
        }, a)
    }

    @Test(arguments: Appearance.allCases)
    func monthStreakGrid(_ a: Appearance) {
        snapshot(MonthStreakGrid.sample.padding(CenitSpacing.group).cenitSurface(.card), a)
    }

    @Test(arguments: Appearance.allCases)
    func streakHeatmap(_ a: Appearance) {
        snapshot(StreakHeatmap.sample.padding(CenitSpacing.group).cenitSurface(.card), a)
    }

    @Test func monthStreakGridAX3() {
        snapshot(MonthStreakGrid.sample.padding(CenitSpacing.group).cenitSurface(.card), .claro, size: .accessibility3,
                 name: "claro-AX3")
    }

    @Test(arguments: Appearance.allCases)
    func balanceBars(_ a: Appearance) {
        snapshot(VStack(alignment: .leading, spacing: CenitSpacing.l) {
            BalanceBars.sample(compact: true).frame(width: 150).padding(CenitSpacing.m).cenitSurface(.card)
            BalanceBars.sample()
        }, a)
    }

    @Test func targetBarsAX3() {
        snapshot(TargetBars.sample, .claro, size: .accessibility3, name: "claro-AX3")
    }

    @Test(arguments: Appearance.allCases)
    func streakAndHeatmap(_ a: Appearance) {
        snapshot(VStack(alignment: .leading, spacing: CenitSpacing.l) {
            StreakBars.sample.frame(width: 220)
            ActivityHeatmap.sample
            ChartLegend([(.filled, Text(verbatim: "Entrenaste")), (.track, Text(verbatim: "Descanso"))])
        }, a)
    }

    @Test(arguments: Appearance.allCases)
    func rowGroupAndPushedHeader(_ a: Appearance) {
        snapshot(VStack(alignment: .leading, spacing: CenitSpacing.l) {
            CenitPushedHeader(Text(verbatim: "Tu progreso"), subtitle: Text(verbatim: "Desde marzo de 2024 · 214 sesiones"),
                              backLabel: Text(verbatim: "Volver a Entrenar")) {}
            CenitRowGroupSample()
        }
        .cenitTabPage(), a)
    }
}
#endif

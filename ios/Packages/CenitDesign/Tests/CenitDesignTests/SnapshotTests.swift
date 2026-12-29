#if canImport(UIKit)
import Testing
import SwiftUI
import UIKit
import SnapshotTesting
@testable import CenitDesign

/// Apariencia de cada snapshot.
enum Appearance: String, CaseIterable, Sendable {
    case claro, oscuro

    var scheme: ColorScheme { self == .oscuro ? .dark : .light }
    var style: UIUserInterfaceStyle { self == .oscuro ? .dark : .light }
}

/// Ancho fijo de 390 pt, escala 2x y Dynamic Type por defecto (Large).
enum SnapshotConfig {
    static let width: CGFloat = 390
    static let scale: CGFloat = 2
}

@MainActor
func snapshot<V: View>(_ view: V, _ appearance: Appearance, size: DynamicTypeSize = .large,
                       padded: Bool = true, natural: Bool = false, name: String? = nil,
                       fileID: StaticString = #fileID, file: StaticString = #filePath,
                       testName: String = #function, line: UInt = #line, column: UInt = #column) {
    let category: UIContentSizeCategory = size == .accessibility3 ? .accessibilityExtraLarge : .large
    let traits = UITraitCollection(traitsFrom: [
        UITraitCollection(userInterfaceStyle: appearance.style),
        UITraitCollection(displayScale: SnapshotConfig.scale),
        UITraitCollection(preferredContentSizeCategory: category),
    ])
    let root = view
        .padding(padded ? CenitSpacing.screenMargin : 0)
        .frame(width: SnapshotConfig.width, alignment: .leading)
        // `natural`: con su alto completo, como en una página que se desliza. Sin eso la medida propone menos alto y encoge textos
        // que sí caben; las fotos que no lo piden se grabaron así.
        .fixedSize(horizontal: false, vertical: natural)
        .background(CenitColor.background)
        .environment(\.colorScheme, appearance.scheme)
        .dynamicTypeSize(size)
        .transaction { $0.animation = nil }
    // Graba lo que falte; con TEST_RUNNER_SNAPSHOT_TESTING_RECORD=all vuelve a grabar todo.
    let record: SnapshotTestingConfiguration.Record =
        ProcessInfo.processInfo.environment["SNAPSHOT_TESTING_RECORD"] == "all" ? .all : .missing
    withSnapshotTesting(record: record) {
        assertSnapshot(of: root, as: .image(precision: 0.995, perceptualPrecision: 0.98, layout: .sizeThatFits, traits: traits),
                       named: name ?? appearance.rawValue,
                       fileID: fileID, file: file, testName: testName, line: line, column: column)
    }
}

/// Un snapshot por componente, en claro y oscuro.
@MainActor
@Suite(.serialized)
struct ComponentSnapshotTests {
    @Test(arguments: Appearance.allCases)
    func typeColor(_ a: Appearance) {
        snapshot(VStack(alignment: .leading, spacing: CenitSpacing.xs) {
            ForEach(TrainingType.allCases) { type in
                HStack(spacing: CenitSpacing.xs) {
                    Circle().fill(TypeColor(type)).frame(width: CenitButtonHeight.round, height: CenitButtonHeight.round)
                    ForEach(Array(CenitTint.allLevels.enumerated()), id: \.offset) { _, level in
                        RoundedRectangle(cornerRadius: CenitRadius.tight).fill(TypeColor(type, tint: level.tint))
                            .frame(width: CenitButtonHeight.round, height: CenitButtonHeight.round)
                    }
                }
            }
        }, a)
    }

    @Test(arguments: Appearance.allCases)
    func setDot(_ a: Appearance) {
        snapshot(VStack(alignment: .leading, spacing: CenitSpacing.m) {
            SetDotLegend()
            HStack(spacing: CenitSpacing.m) {
                ForEach(SetDotSample.allCases) { sample in
                    SetDot(sample.dot.status, kind: sample.dot.kind, isRecord: sample.dot.isRecord, size: .small)
                }
            }
        }, a)
    }

    @Test(arguments: Appearance.allCases)
    func segmentBar(_ a: Appearance) {
        snapshot(VStack(spacing: CenitSpacing.l) {
            SegmentBar.sample
            SegmentBar.sessionProgress(done: 6, total: 21, type: .empuje)
            SegmentBar.sampleWeek
        }, a)
    }

    @Test(arguments: Appearance.allCases)
    func muscleDotChart(_ a: Appearance) {
        snapshot(VStack(alignment: .leading, spacing: CenitSpacing.l) {
            MuscleDotChart.sample
            MuscleDotChart(rows: [
                .init(id: "pecho", title: "Pecho", dots: Array(repeating: DotRow.Dot(.empuje, filled: true), count: 7)),
                .init(id: "hombros", title: "Hombros", dots: Array(repeating: DotRow.Dot(.empuje, filled: true), count: 6)),
            ], titleWidth: 82, accessibilityLabel: Text(verbatim: "Pecho 7, Hombros 6"))
        }, a)
    }

    @Test(arguments: Appearance.allCases)
    func consistencyGrid(_ a: Appearance) {
        snapshot(ConsistencyGrid.sample(selection: .constant(16)), a)
    }

    @Test(arguments: Appearance.allCases)
    func programBars(_ a: Appearance) {
        snapshot(ProgramBars(values: [0.6, 0.75, 0.9, 0.4, 0.64, 0.79, 0.94, 0.42], deloads: [3, 7]).frame(width: 220), a)
    }

    @Test(arguments: Appearance.allCases)
    func programPieces(_ a: Appearance) {
        snapshot(ProgramPiecesPreview(), a)
    }

    @Test(arguments: Appearance.allCases)
    func progressPieces(_ a: Appearance) {
        snapshot(VStack(alignment: .leading, spacing: CenitSpacing.block) {
            StrengthCurve.sample
            GoalBars.sample
        }, a, natural: true)
    }

    @Test func goalBarsAX3() {
        snapshot(GoalBars.sample, .claro, size: .accessibility3, name: "claro-AX3")
    }

    @Test(arguments: Appearance.allCases)
    func plannedSetDot(_ a: Appearance) {
        snapshot(VStack(alignment: .leading, spacing: CenitSpacing.s) {
            ForEach([PlannedSetDot.Size.row, .editor], id: \.self) { size in
                HStack(spacing: CenitSpacing.xs) {
                    ForEach(Array([SetDot.Kind.warmup, .normal, .normal, .failure, .drop].enumerated()), id: \.offset) { PlannedSetDot($0.element, size: size) }
                }
            }
        }
        .trainingType(.empuje), a)
    }

    @Test func muscleDotChartAX3() {
        snapshot(MuscleDotChart.sample, .claro, size: .accessibility3, name: "claro-AX3")
    }

    @Test(arguments: Appearance.allCases)
    func dotRow(_ a: Appearance) {
        snapshot(VStack(alignment: .leading, spacing: CenitSpacing.s) {
            ForEach(Array(DotRow.samples().enumerated()), id: \.offset) { $0.element }
        }, a)
    }

    @Test(arguments: Appearance.allCases)
    func restTicks(_ a: Appearance) {
        snapshot(VStack(spacing: CenitSpacing.l) {
            RestTicks(elapsed: .seconds(72), style: .compact)
            RestTicks(elapsed: .seconds(72))
        }, a)
    }

    @Test(arguments: Appearance.allCases)
    func pulseCurve(_ a: Appearance) {
        snapshot(VStack(spacing: CenitSpacing.l) {
            PulseCurve(values: PulseCurve.sampleValues, goal: 112)
            PulseCurve(values: PulseCurve.sampleValues, goal: 112, style: .regular)
        }, a)
    }

    @Test(arguments: Appearance.allCases)
    func strengthRuler(_ a: Appearance) {
        snapshot(VStack(spacing: CenitSpacing.l) {
            StrengthRuler(maxWeight: 34, oneRepMax: 42)
            WeightRuler(values: stride(from: 22.0, through: 46, by: 2).map { $0 }, selected: 34)
        }, a)
    }

    @Test(arguments: Appearance.allCases)
    func plate(_ a: Appearance) {
        snapshot(Plate {
            HStack(spacing: CenitSpacing.s) {
                ExerciseImage(size: .current)
                Text(verbatim: "Press inclinado").cenitFont(.title)
            }
            SetNumber(weight: 34, reps: 10, underlineWeight: true)
        }, a)
    }

    @Test(arguments: Appearance.allCases)
    func setNumber(_ a: Appearance) {
        snapshot(VStack(alignment: .leading, spacing: CenitSpacing.l) {
            SetNumber(weight: 34, reps: 10, underlineWeight: true)
            SetNumber(weightText: "34", repsText: "10", underline: .reps, accessibilityLabel: Text(verbatim: "34 × 10"))
            SetNumber(weightText: "25→15", repsText: "12", accessibilityLabel: Text(verbatim: "25→15 × 12"))
            SetNumber(weightText: "60", unitText: "s", repsText: nil, accessibilityLabel: Text(verbatim: "60 s"))
        }, a)
    }

    @Test(arguments: Appearance.allCases)
    func sessionPieces(_ a: Appearance) {
        snapshot(SessionControlsPreview(), a)
    }

    @Test(arguments: Appearance.allCases)
    func band(_ a: Appearance) {
        snapshot(HStack {
            Band { Text(verbatim: "22").cenitFont(.title3, weight: .bold).padding(CenitSpacing.m) }
            Band(isOn: false) { Text(verbatim: "23").cenitFont(.title3).padding(CenitSpacing.m) }
        }, a)
    }

    @Test(arguments: Appearance.allCases)
    func capsuleButton(_ a: Appearance) {
        snapshot(VStack(alignment: .leading, spacing: CenitSpacing.s) {
            CapsuleButton(verbatim: "Hecha · 34 × 10", size: .session) {}
            CapsuleButton(verbatim: "Empezar", fullWidth: true) {}
            CapsuleButton(verbatim: "Ver rutina", role: .secondary, size: .compact) {}
            CapsuleButton(verbatim: "Minutos", role: .secondary, size: .filter) {}
            CapsuleButton(verbatim: "Borrar sesión", role: .destructive, size: .compact) {}
        }, a)
    }

    @Test(arguments: Appearance.allCases)
    func roundIconButton(_ a: Appearance) {
        snapshot(HStack(spacing: CenitSpacing.s) {
            RoundIconButton(Text(verbatim: "Agregar"), systemImage: "plus") {}
            RoundIconButton(Text(verbatim: "Más"), systemImage: "ellipsis", size: .inRow) {}
            RoundIconButton(Text(verbatim: "Más"), systemImage: "ellipsis", size: .large) {}
        }, a)
    }

    @Test(arguments: Appearance.allCases)
    func segmentedCapsule(_ a: Appearance) {
        snapshot(SegmentedCapsule(selection: .constant(1), options: [
            .init(0, title: Text(verbatim: "Esta serie")), .init(1, title: Text(verbatim: "Este ejercicio")), .init(2, title: Text(verbatim: "Siempre")),
        ]), a)
    }

    @Test(arguments: Appearance.allCases)
    func stepper(_ a: Appearance) {
        snapshot(CenitStepper(Text(verbatim: "Sesiones"), value: .constant(4), in: 1...7, step: 1) { $0.formatted() }, a)
    }

    @Test(arguments: Appearance.allCases)
    func monoToggle(_ a: Appearance) {
        snapshot(VStack(spacing: CenitSpacing.s) {
            MonoToggle(Text(verbatim: "Modo banca"), subtitle: Text(verbatim: "Números enormes"), isOn: .constant(true))
            MonoToggle(Text(verbatim: "Calentamiento sugerido"), isOn: .constant(false))
        }, a)
    }

    @Test(arguments: Appearance.allCases)
    func exerciseImage(_ a: Appearance) {
        snapshot(HStack(spacing: CenitSpacing.l) {
            ExerciseImage(size: .row)
            ExerciseImage(size: .list, isRecord: true)
            ExerciseImage(size: .current)
        }.padding(CenitSpacing.xs), a)
    }

    @Test(arguments: Appearance.allCases)
    func typeSelector(_ a: Appearance) {
        snapshot(TypeSelector(selection: .constant(.tiron)), a)
    }

    @Test(arguments: Appearance.allCases)
    func sheet(_ a: Appearance) {
        snapshot(Sheet {
            Text(verbatim: "Descanso").cenitFont(.title2)
            Text(verbatim: "Press inclinado").cenitFont(.subheadline).foregroundStyle(CenitColor.secondaryLabel)
        }, a, padded: false)
    }

    @Test(arguments: Appearance.allCases)
    func screenHeader(_ a: Appearance) {
        snapshot(CenitScreenHeader(Text(verbatim: "Entrenar"), subtitle: Text(verbatim: "Semana del 26 de octubre al 1 de noviembre")) {
            RoundIconButton(Text(verbatim: "Nueva rutina"), systemImage: "plus") {}
            CenitAvatarButton(initial: "F") {}
        }, a)
    }

    @Test(arguments: Appearance.allCases)
    func weekStrip(_ a: Appearance) {
        snapshot(CenitWeekStrip.sample(selected: 5), a)
    }

    @Test(arguments: Appearance.allCases)
    func miniBar(_ a: Appearance) {
        snapshot(MiniBar.sample, a)
    }

    @Test(arguments: Appearance.allCases)
    func activityPlate(_ a: Appearance) {
        snapshot(VStack(spacing: CenitSpacing.l) {
            ActivityPlate(.sampleWorking)
            ActivityPlate(.sampleTicks)
            ActivityPlate(.samplePulse)
            ActivityIslandPlate(.sampleWorking)
        }, a)
    }
}

/// Las piezas de las hojas de la sesión (descanso, menú, plan, agregar) y el número del modo banca.
@MainActor
@Suite(.serialized)
struct SheetPieceSnapshotTests {
    @Test(arguments: Appearance.allCases)
    func sheetPieces(_ a: Appearance) {
        snapshot(SheetPiecesPreview(), a)
    }
}

/// La galería completa: claro, oscuro y claro con Dynamic Type AX3.
@MainActor
@Suite(.serialized)
struct GallerySnapshotTests {
    @Test(arguments: Appearance.allCases)
    func gallery(_ a: Appearance) {
        snapshot(CenitDesignGallery(scrollable: false), a, padded: false)
    }

    @Test func galleryAX3() {
        snapshot(CenitDesignGallery(scrollable: false), .claro, size: .accessibility3, padded: false, name: "claro-AX3")
    }
}
#endif

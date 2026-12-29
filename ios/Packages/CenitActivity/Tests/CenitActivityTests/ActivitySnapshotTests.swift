#if canImport(UIKit)
import Testing
import SwiftUI
import UIKit
import SnapshotTesting
import CenitActivity
@testable import CenitActivityUI
import CenitDesign
import CenitFigures

/// Apariencia de cada snapshot.
enum Appearance: String, CaseIterable, Sendable {
    case claro, oscuro
    var scheme: ColorScheme { self == .oscuro ? .dark : .light }
    var style: UIUserInterfaceStyle { self == .oscuro ? .dark : .light }
}

/// Los tres estados del diseño (`tipo`: activo, tiempo, pulso).
enum Phase: String, CaseIterable, Sendable {
    case activo, tiempo, pulso
}

/// Hora fija: los tiempos se dibujan congelados (`frozenAt`) para que el snapshot no cambie.
let snapshotNow = Date(timeIntervalSinceReferenceDate: 800_000_000)

func presentation(_ phase: Phase) -> ActivityPresentation {
    let state: CenitActivityAttributes.ContentState = switch phase {
    case .activo: .sampleWorking
    case .tiempo: .sampleTimeRest(now: snapshotNow)
    case .pulso: .samplePulseRest(now: snapshotNow)
    }
    return ActivityPresentation(attributes: .sample(now: snapshotNow), state: state, frozenAt: snapshotNow)
}

/// Los mismos estados en libras: 75 × 10, la vez pasada 70 × 10 (los pesos van en kilos en el estado).
func poundsPresentation(_ phase: Phase) -> ActivityPresentation {
    let lb = 0.45359237
    var state = presentation(phase).state
    state.weightUnit = .pounds
    state.load = .init(weight: 75 * lb, reps: 10)
    state.lastTime = .init(weight: 70 * lb, reps: 10)
    if case .set(let number, let exercise, _) = state.next { state.next = .set(number: number, exercise: exercise, load: state.load) }
    return ActivityPresentation(attributes: .sample(now: snapshotNow), state: state, frozenAt: snapshotNow)
}

extension DynamicTypeSize {
    var category: UIContentSizeCategory {
        switch self {
        case .xLarge: .extraLarge
        case .xxLarge: .extraExtraLarge
        case .xxxLarge: .extraExtraExtraLarge
        case .accessibility3: .accessibilityExtraLarge
        default: .large
        }
    }
}

@MainActor
func snapshot<V: View>(_ view: V, _ appearance: Appearance, size: CGSize, dynamicType: DynamicTypeSize = .large,
                       locale: Locale = Locale(identifier: "es"), name: String,
                       fileID: StaticString = #fileID, file: StaticString = #filePath,
                       testName: String = #function, line: UInt = #line, column: UInt = #column) {
    let traits = UITraitCollection(traitsFrom: [
        UITraitCollection(userInterfaceStyle: appearance.style),
        UITraitCollection(displayScale: 2),
        UITraitCollection(preferredContentSizeCategory: dynamicType.category),
    ])
    let root = view
        .frame(width: size.width, height: size.height)
        .environment(\.colorScheme, appearance.scheme)
        .environment(\.locale, locale)
        .dynamicTypeSize(dynamicType)
        .transaction { $0.animation = nil }
    let record: SnapshotTestingConfiguration.Record =
        ProcessInfo.processInfo.environment["SNAPSHOT_TESTING_RECORD"] == "all" ? .all : .missing
    withSnapshotTesting(record: record) {
        assertSnapshot(of: root, as: .image(precision: 0.995, perceptualPrecision: 0.98, layout: .fixed(width: size.width, height: size.height), traits: traits),
                       named: name, fileID: fileID, file: file, testName: testName, line: line, column: column)
    }
}

// MARK: - Escenas como las del diseño (390 × 232), para compararlas lado a lado

/// El fondo del diseño: un degradado gris claro u oscuro, con la placa de 160 a 24 de arriba y 12 de los lados.
struct CanvasScene<Content: View>: View {
    @ViewBuilder var content: Content
    @Environment(\.colorScheme) private var scheme

    static var size: CGSize { CGSize(width: 390, height: 232) }

    var body: some View {
        let claro = scheme == .light
        content
            .frame(height: ActivityPlateMetrics.systemMaxHeight)
            .padding(EdgeInsets(top: 24, leading: 12, bottom: 0, trailing: 12))
            .frame(maxHeight: .infinity, alignment: .top)
            .background {
                LinearGradient(colors: claro
                               ? [Color(red: 0xD5 / 255, green: 0xD5 / 255, blue: 0xDB / 255), Color(red: 0xEA / 255, green: 0xEA / 255, blue: 0xEE / 255)]
                               : [Color(red: 0x20 / 255, green: 0x20 / 255, blue: 0x26 / 255), Color(red: 0x0B / 255, green: 0x0B / 255, blue: 0x0D / 255)],
                               startPoint: .top, endPoint: .bottom)
            }
    }
}

@MainActor
@Suite(.serialized)
struct ActivitySnapshotTests {
    /// Pantalla bloqueada, como el diseño (`vista: bloqueo`).
    @Test(arguments: Phase.allCases, Appearance.allCases)
    func lockScreen(_ phase: Phase, _ a: Appearance) {
        snapshot(CanvasScene { CenitLockScreenView(presentation(phase), style: .lockScreen) }, a,
                 size: CanvasScene<EmptyView>.size, name: "\(phase.rawValue)-\(a.rawValue)")
    }

    /// Isla expandida, como el diseño (`vista: isla`).
    @Test(arguments: Phase.allCases, Appearance.allCases)
    func island(_ phase: Phase, _ a: Appearance) {
        snapshot(CanvasScene { CenitIslandExpandedView(presentation(phase)) }, a,
                 size: CanvasScene<EmptyView>.size, name: "\(phase.rawValue)-\(a.rawValue)")
    }

    /// En libras: "75 lb × 10" y "Antes 70 × 10 · sube 5 lb", en claro y oscuro.
    @Test(arguments: [Phase.activo, .tiempo], Appearance.allCases)
    func pounds(_ phase: Phase, _ a: Appearance) {
        let p = poundsPresentation(phase)
        snapshot(VStack(spacing: 0) {
            CanvasScene { CenitLockScreenView(p, style: .lockScreen) }
            CanvasScene { CenitIslandExpandedView(p) }
        }, a, size: CGSize(width: 390, height: 464), name: "\(phase.rawValue)-lb-\(a.rawValue)")
    }

    /// En inglés: textos del catálogo y formatos.
    @Test(arguments: Phase.allCases)
    func english(_ phase: Phase) {
        let p = presentation(phase)
        snapshot(VStack(spacing: 0) {
            CanvasScene { CenitLockScreenView(p, style: .lockScreen) }
            CanvasScene { CenitIslandExpandedView(p) }
        }, .oscuro, size: CGSize(width: 390, height: 464), locale: Locale(identifier: "en"), name: "\(phase.rawValue)-en")
    }

    /// Con la letra más grande que se permite (`ActivityPlateMetrics.maxDynamicType`): nada se corta.
    @Test(arguments: Phase.allCases)
    func largestType(_ phase: Phase) {
        let p = presentation(phase)
        snapshot(VStack(spacing: 0) {
            CanvasScene { CenitLockScreenView(p, style: .lockScreen) }
            CanvasScene { CenitIslandExpandedView(p) }
        }, .claro, size: CGSize(width: 390, height: 464), dynamicType: ActivityPlateMetrics.maxDynamicType,
                 name: "\(phase.rawValue)-\(ActivityPlateMetrics.maxDynamicType)")
    }

    /// Lo que de verdad dibuja el sistema en la pantalla bloqueada (sin forma propia, sobre la base) y la isla compacta y mínima.
    @Test(arguments: Phase.allCases)
    func systemPresentations(_ phase: Phase) {
        let p = presentation(phase)
        snapshot(VStack(spacing: 24) {
            CenitLockScreenView(p, style: .liveActivity)
                .frame(width: 366, height: ActivityPlateMetrics.systemMaxHeight)
                .background(Color(darkPlate: CenitColor.DarkPlate.base))
                .clipShape(RoundedRectangle(cornerRadius: CenitRadius.card, style: .continuous))
            HStack(spacing: 8) {
                HStack {
                    CenitIslandCompactLeading(p)
                    Spacer()
                    CenitIslandCompactTrailing(p)
                }
                .padding(EdgeInsets(top: 0, leading: 6, bottom: 0, trailing: 10))
                .frame(width: 250, height: 37)
                .background(.black, in: Capsule())
                CenitIslandMinimal(p).frame(width: 37, height: 37).background(.black, in: Circle())
            }
            .environment(\.colorScheme, .dark)
        }.frame(maxHeight: .infinity, alignment: .top).padding(.top, 12),
                 .claro, size: CGSize(width: 390, height: 260), name: phase.rawValue)
    }

    @Test func pulseWaitingNearGoal() {
        var p = presentation(.pulso)
        p.frozenAt = snapshotNow.addingTimeInterval(70)
        if let goal = p.state.rest?.heartRateGoal { p.state.rest?.heartRate = goal + 1 }
        snapshot(CanvasScene { CenitLockScreenView(p, style: .lockScreen) }, .oscuro,
                 size: CanvasScene<EmptyView>.size, dynamicType: ActivityPlateMetrics.maxDynamicType,
                 name: "esperando-pulso")
    }

    /// El mínimo, la recuperación y el final deben caber en las dos presentaciones de un vistazo.
    @Test func pulseIslandStages() {
        let minimum = presentation(.pulso)
        var pulse = minimum
        pulse.frozenAt = snapshotNow.addingTimeInterval(70)
        var ready = presentation(.activo)
        ready.state.restEnded = true
        snapshot(VStack(spacing: 10) {
            ForEach(Array([minimum, pulse, ready].enumerated()), id: \.offset) { _, p in
                HStack(spacing: 12) {
                    HStack {
                        CenitIslandCompactLeading(p)
                        Spacer()
                        CenitIslandCompactTrailing(p)
                    }
                    .padding(.horizontal, 8)
                    .frame(width: 130, height: 40)
                    .background(.black, in: Capsule())
                    CenitIslandMinimal(p)
                        .frame(width: 40, height: 40)
                        .background(.black, in: Circle())
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(darkPlate: CenitColor.DarkPlate.base)), .oscuro,
                 size: CGSize(width: 230, height: 170), name: "pulso-minimo-meta-listo")
    }

    /// «En el círculo chiquito no aparece el símbolo del ejercicio»: la isla compacta y la mínima llevan la figura dentro
    /// del aro. Se dibujan a 4× para que la imagen de referencia note si la figura falta.
    @Test func islandRingCarriesFigure() {
        let p = presentation(.activo)
        snapshot(HStack(spacing: 32) {
            CenitIslandCompactLeading(p).scaleEffect(4).frame(width: 112, height: 112)
            CenitIslandMinimal(p).scaleEffect(4).frame(width: 120, height: 120)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity).background(.black).environment(\.colorScheme, .dark),
                 .claro, size: CGSize(width: 300, height: 160), name: "figura")
    }
}

// MARK: - Cabe en 160

/// El sistema da como mucho 160 de alto a la pantalla bloqueada y a la isla expandida. Se mide con la letra normal y con la
/// mayor permitida, en español e inglés, en el ancho más angosto (iPhone SE y 16e: ≈ 359) y en el del diseño.
@MainActor
@Suite struct FitsSystemTests {
    nonisolated static let sizes: [DynamicTypeSize] = [.large, .xLarge]
    static let widths: [CGFloat] = [359, 366]
    static let locales = [Locale(identifier: "es"), Locale(identifier: "en")]

    func measure<V: View>(_ view: V, size: DynamicTypeSize, locale: Locale, width: CGFloat = .greatestFiniteMagnitude) -> CGSize {
        let host = UIHostingController(rootView: view.environment(\.dynamicTypeSize, size).environment(\.locale, locale))
        return host.sizeThatFits(in: CGSize(width: width, height: .greatestFiniteMagnitude))
    }

    /// Se prueba hasta la letra mayor que permite la placa.
    @Test func testsTheLargestAllowedType() {
        #expect(Self.sizes.last == ActivityPlateMetrics.maxDynamicType)
    }

    /// La placa de la pantalla bloqueada mide 160 justos: no crece con la letra mayor permitida.
    @Test(arguments: Phase.allCases, sizes)
    func lockScreenFits(_ phase: Phase, _ size: DynamicTypeSize) {
        for width in Self.widths {
            for locale in Self.locales {
                let fitting = measure(CenitLockScreenView(presentation(phase)).fixedSize(horizontal: false, vertical: true),
                                      size: size, locale: locale, width: width)
                #expect(fitting.height <= ActivityPlateMetrics.systemMaxHeight, "mide \(fitting.height) a \(width) en \(locale.identifier)")
            }
        }
    }

    /// En la fila del ejercicio caben la figura, el número (sin recortarse) y el nombre (que se encoge hasta el 75 %
    /// antes de cortarse), en la pantalla bloqueada (figura de 52) y en la isla (48).
    @Test(arguments: Phase.allCases, sizes)
    func headerFits(_ phase: Phase, _ size: DynamicTypeSize) {
        let lockRow = 359 - 2 * ActivityPlateMetrics.padding
        let islandRow = 359 - ActivityPlateMetrics.islandPadding.leading - ActivityPlateMetrics.islandPadding.trailing
        let plate = presentation(phase).plate
        for locale in Self.locales {
            let number = measure(ActivityPlateNumber(plate), size: size, locale: locale).width
            let name = measure(Text(verbatim: plate.exercise).cenitFont(.rowTitle, weight: .semibold).fixedSize(),
                               size: size, locale: locale).width * CenitNameFit.minimumScale
            for (row, figure) in [(lockRow, ActivityPlateMetrics.lockFigure), (islandRow, ActivityPlateMetrics.islandFigure)] {
                let free = row - figure.diameter - 2 * ActivityPlateMetrics.headerSpacing - number
                #expect(name <= free, "el nombre mide \(name) y caben \(free) en \(locale.identifier) (figura \(figure.diameter))")
            }
        }
    }

    /// Abajo de la isla expandida caben la fila del ejercicio y los botones de 44.
    @Test(arguments: Phase.allCases, sizes)
    func islandBottomFits(_ phase: Phase, _ size: DynamicTypeSize) {
        let available = ActivityPlateMetrics.systemMaxHeight - ActivityPlateMetrics.islandPadding.top
            - ActivityPlateMetrics.islandPadding.bottom - ActivityPlateMetrics.islandTopRow - ActivityPlateMetrics.islandRowSpacing
        for locale in Self.locales {
            let fitting = measure(CenitIslandExpandedBottom(presentation(phase)).fixedSize(horizontal: false, vertical: true),
                                  size: size, locale: locale, width: 330)
            #expect(fitting.height <= available, "mide \(fitting.height) en \(locale.identifier)")
        }
    }

    /// El texto de cada botón cabe entero en su lugar, sin encogerse, en la isla más angosta (≈ 290 de ancho útil en un
    /// iPhone de 375 con los márgenes del sistema) y en la pantalla bloqueada del iPhone más angosto. Antes, con tres
    /// botones en la isla, «Saltar descanso» se cortaba.
    @Test(arguments: Phase.allCases, sizes)
    func buttonLabelsFitWithoutShrinking(_ phase: Phase, _ size: DynamicTypeSize) {
        let p = presentation(phase)
        let rows: [(width: CGFloat, actions: [CenitActivityAction], island: Bool)] = [
            (290, p.islandActions, true),
            (359 - 2 * ActivityPlateMetrics.padding, p.actions, false),
        ]
        for locale in Self.locales {
            for row in rows {
                let weights = row.actions.map { row.island ? 1 : Self.weight($0) }
                let free = row.width - ActivityPlateMetrics.actionsSpacing * CGFloat(row.actions.count - 1)
                for (action, weight) in zip(row.actions, weights) {
                    let room = free * weight / weights.reduce(0, +) - 2 * CenitSpacing.xs
                    let label = measure(p.label(action).fontWeight(.semibold).cenitFont(.supporting, weight: .semibold, numeric: true)
                        .fixedSize(), size: size, locale: locale).width
                    #expect(label <= room, "\(action) mide \(label) y caben \(room) (\(row.island ? "isla" : "bloqueo"), \(locale.identifier))")
                }
            }
        }
    }

    static func weight(_ action: CenitActivityAction) -> CGFloat {
        switch action {
        case .completeSet: ActivityPlateMetrics.primaryWeight
        case .skipRest: ActivityPlateMetrics.restSkipWeight
        case .skipSet, .extendRest, .shortenRest: 1
        }
    }
}

// MARK: - Botones

/// Lo que dicen los botones (nunca solo "Saltar") y en qué orden van.
@Suite struct ButtonTests {
    @Test func restHasThreeButtons() {
        #expect(presentation(.tiempo).actions == [.shortenRest, .skipRest, .extendRest])
        #expect(presentation(.pulso).actions == [.shortenRest, .skipRest, .extendRest])
        #expect(presentation(.activo).actions == [.skipSet, .completeSet])
    }

    /// Siempre hay un botón principal y es el del ejercicio de ahora; en la isla va solo.
    @Test func primaryIsTheExerciseButton() {
        #expect(presentation(.activo).primaryAction == .completeSet)
        #expect(presentation(.tiempo).primaryAction == .skipRest)
        #expect(presentation(.pulso).primaryAction == .skipRest)
        for phase in Phase.allCases {
            let p = presentation(phase)
            #expect(p.actions.contains(p.primaryAction))
            #expect(p.islandActions == [p.primaryAction])
        }
    }

    @Test func labelsSayWhatTheyDo() {
        let es = Locale(identifier: "es_MX")
        #expect(String(localized: "Saltar serie", bundle: ActivityPresentation.catalog, locale: es) == "Saltar serie")
        #expect(String(localized: "Quitar 30 segundos al descanso", bundle: ActivityPresentation.catalog, locale: es)
                == "Quitar 30 segundos al descanso")
        #expect(String(localized: "Agregar 30 segundos al descanso", bundle: ActivityPresentation.catalog, locale: es)
                == "Agregar 30 segundos al descanso")
    }
}

// MARK: - Figuras

/// El juego chico de figuras de la extensión sigue al catálogo completo de `CenitFigures`: si se agrega una figura y no
/// se corre `ios/scripts/figuras-widget.py`, esto falla.
@Suite struct ActivityFigureTests {
    @Test func followsTheFullCatalog() {
        #expect(ExerciseArtwork.activityFigureKeys == ExerciseArtwork.keysWithFigure)
    }

    @Test func everyFigureHasItsTwoImages() throws {
        for key in ExerciseArtwork.activityFigureKeys.sorted() {
            let artwork = try #require(ExerciseArtwork.activityFigure(for: key))
            for mask in [false, true] {
                let name = artwork.assetName(.start, .closed, mask: mask)
                #expect(UIImage(named: name, in: artwork.bundle, with: nil) != nil, "falta \(name)")
            }
        }
    }

    @Test func unknownKeysFallBackToThePictogram() {
        #expect(ExerciseArtwork.activityFigure(for: nil) == nil)
        #expect(ExerciseArtwork.activityFigure(for: "mi-ejercicio-propio") == nil)
        #expect(presentation(.activo).artwork != nil)
    }
}

// MARK: - Textos

/// El catálogo del módulo (`Localizable.xcstrings`): español base, inglés y plurales.
@Suite struct CatalogTests {
    let es = Locale(identifier: "es_MX")
    let en = Locale(identifier: "en_US")
    /// `String(localized:locale:)` solo formatea con el locale: el idioma sale del bundle, así que se usa el de inglés.
    let english = Bundle(path: ActivityPresentation.catalog.path(forResource: "en", ofType: "lproj")!)!

    @Test func buttonLabelsAreComplete() {
        #expect(String(localized: "Marcar la serie \(2) hecha: \("34") kilos por \(10)", bundle: ActivityPresentation.catalog, locale: es)
                == "Marcar la serie 2 hecha: 34 kilos por 10")
        #expect(String(localized: "Marcar la serie \(2) hecha: \("34") kilos por \(10)", bundle: english, locale: en)
                == "Mark set 2 done: 34 kilos, 10 reps")
        #expect(String(localized: "Marcar la serie \(2) hecha: \("34") kilos por \(1)", bundle: english, locale: en)
                == "Mark set 2 done: 34 kilos, 1 rep")
        #expect(String(localized: "Saltar descanso", bundle: english, locale: en) == "Skip rest")
    }

    /// En libras: el número y la subida salen en libras, sin "kg" ni decimales raros (61.2 lb).
    @Test func poundsNumbers() {
        let p = poundsPresentation(.activo)
        #expect(p.number(p.state.load.weight) == "75")
        let up = p.mass(p.state.load.weight - (p.state.lastTime?.weight ?? 0))
        #expect(up == "5 lb")
        #expect(p.mass(61.23496995) == "135 lb")
        #expect(p.unit == .pounds)
        #expect(presentation(.activo).number(34) == "34")
    }

    @Test func lines() {
        #expect(String(localized: "Descanso · \("sigue la serie 3")", bundle: ActivityPresentation.catalog, locale: es)
                == "Descanso · sigue la serie 3")
        #expect(String(localized: "sigue la serie \(3)", bundle: english, locale: en) == "set 3 next")
        #expect(String(localized: "\("Serie 2 de 3") · antes \("32 × 10") · \("sube 2 kg")", bundle: english, locale: en)
                == "Serie 2 de 3 · before 32 × 10 · sube 2 kg")
        #expect(String(localized: "Hecha · \("34 × 10")", bundle: english, locale: en) == "Done · 34 × 10")
    }

    @Test func plurals() {
        #expect(String(localized: "sube \(1) reps", bundle: ActivityPresentation.catalog, locale: es) == "sube 1 rep")
        #expect(String(localized: "sube \(2) reps", bundle: ActivityPresentation.catalog, locale: es) == "sube 2 reps")
        #expect(String(localized: "\("34") kilos, \(1) repeticiones", bundle: ActivityPresentation.catalog, locale: es) == "34 kilos, 1 repetición")
        #expect(String(localized: "\("34") kilos, \(10) repeticiones", bundle: english, locale: en) == "34 kilos, 10 reps")
    }
}
#endif

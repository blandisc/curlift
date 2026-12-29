#if canImport(UIKit)
import Testing
import Foundation
import SwiftUI
import UIKit
import SnapshotTesting
@testable import CenitDesign

/// Una pantalla del reloj a su tamaño (sin marco), oscura, a 2x. En el simulador de iPhone la letra es SF Pro, como el
/// diseño; en el reloj es SF Compact (un poco más angosta).
@MainActor
func watchSnapshot<V: View>(_ view: V, size: CGSize, dynamicType: DynamicTypeSize = .large, name: String,
                            fileID: StaticString = #fileID, file: StaticString = #filePath, testName: String = #function,
                            line: UInt = #line, column: UInt = #column) {
    let category: UIContentSizeCategory = dynamicType == .xxLarge ? .extraExtraLarge : .large
    let traits = UITraitCollection(traitsFrom: [
        UITraitCollection(userInterfaceStyle: .dark),
        UITraitCollection(displayScale: 2),
        UITraitCollection(preferredContentSizeCategory: category),
    ])
    // «Nada se corta con "…"»: la toma falla si un texto del reloj no cabe (`watchUncut`).
    let log = WatchTruncationLog()
    let root = WatchFrame(size: size) { view }
        .dynamicTypeSize(dynamicType)
        .environment(\.watchTruncationLog, log)
        .transaction { $0.animation = nil }
    let record: SnapshotTestingConfiguration.Record =
        ProcessInfo.processInfo.environment["SNAPSHOT_TESTING_RECORD"] == "all" ? .all : .missing
    withSnapshotTesting(record: record) {
        assertSnapshot(of: root, as: .image(precision: 0.995, perceptualPrecision: 0.98,
                                            layout: .fixed(width: size.width, height: size.height), traits: traits),
                       named: name, fileID: fileID, file: file, testName: testName, line: line, column: column)
    }
    #expect(log.cut.isEmpty, "\(name): \(log.cut.joined(separator: " | "))",
            sourceLocation: SourceLocation(fileID: "\(fileID)", filePath: "\(file)", line: Int(line), column: Int(column)))
}

/// Las cuatro pantallas del Apple Watch v1, a 46 mm (208 × 248) y a 42 mm (184 × 224).
@MainActor
@Suite(.serialized)
struct WatchSnapshotTests {
    enum Screen: String, CaseIterable, Sendable {
        case enSerie, contoLaSerie, descanso, sinIPhone

        var content: WatchScreenContent {
            switch self {
            case .enSerie: WatchSamples.working
            case .contoLaSerie: WatchSamples.counted
            case .descanso: WatchSamples.resting
            case .sinIPhone: WatchSamples.offline
            }
        }

        var type: TrainingType { self == .sinIPhone ? .pierna : .empuje }
    }

    @Test(arguments: Screen.allCases)
    func reloj46(_ screen: Screen) {
        watchSnapshot(WatchScreen(screen.content).trainingType(screen.type), size: WatchMetrics.screen46, name: screen.rawValue)
    }

    @Test(arguments: Screen.allCases)
    func reloj42(_ screen: Screen) {
        watchSnapshot(WatchScreen(screen.content).trainingType(screen.type), size: WatchMetrics.screen42, name: screen.rawValue)
    }

    /// Con la letra más grande que se pide (XXL), todo cabe en el de 42 mm: ahí la letra topa un paso antes (XL).
    @Test(arguments: Screen.allCases)
    func reloj42LetraGrande(_ screen: Screen) {
        watchSnapshot(WatchScreen(screen.content).trainingType(screen.type), size: WatchMetrics.screen42,
                      dynamicType: .xxLarge, name: screen.rawValue)
    }

    enum NewState: String, CaseIterable, Sendable {
        case zona, duda, sinContar, recordPosible, calentamiento, marcada

        var content: WatchScreenContent {
            switch self {
            case .zona: WatchSamples.restingZone
            case .duda: WatchSamples.unsure
            case .sinContar: WatchSamples.notCounted
            case .recordPosible: WatchSamples.recordPossible
            case .calentamiento: WatchSamples.warmup
            case .marcada: WatchSamples.marked
            }
        }
    }

    /// Lo del 6 nov (análisis del reloj).
    @Test(arguments: NewState.allCases)
    func estados46(_ state: NewState) {
        watchSnapshot(WatchScreen(state.content).trainingType(.empuje), size: WatchMetrics.screen46, name: state.rawValue)
    }

    /// el cambio de ejercicio (lo grande es el que sigue).
    @Test func cambioDeEjercicio() {
        watchSnapshot(WatchScreen(WatchSamples.nextExercise).trainingType(.empuje), size: WatchMetrics.screen46, name: "cambio")
    }

    /// Con la muñeca abajo: todo en voz baja, el riel al 50 % y los botones en contorno.
    @Test(arguments: [Screen.enSerie, Screen.descanso])
    func munecaAbajo(_ screen: Screen) {
        watchSnapshot(WatchScreen(screen.content).trainingType(.empuje).environment(\.isLuminanceReduced, true),
                      size: WatchMetrics.screen46, name: screen.rawValue)
    }

    @Test func contadorALaMitad() {
        var content = WatchSamples.counted
        // El tiempo que queda lo dice el riel; el botón ya no lleva velo.
        content.rail = .remaining(0.5)
        watchSnapshot(WatchScreen(content).trainingType(.empuje), size: WatchMetrics.screen46, name: "mitad")
    }
}

/// El catálogo del reloj (`Watch.xcstrings`): español base e inglés.
@Suite struct WatchCatalogTests {
    let english = Bundle(path: WatchText.bundle.path(forResource: "en", ofType: "lproj")!)!
    let en = Locale(identifier: "en_US")

    /// Ninguna clave sin inglés traducido (en texto, en plural o en sustitución).
    @Test func everyKeyHasEnglish() throws {
        let url = URL(filePath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .appending(path: "Sources/CenitDesign/Resources/Watch.xcstrings")
        let catalog = try #require(try JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? [String: Any])
        let strings = try #require(catalog["strings"] as? [String: [String: Any]])
        #expect(strings.count > 40)
        for (key, value) in strings {
            let localizations = value["localizations"] as? [String: Any]
            let english = localizations?["en"] as? [String: Any]
            let unit = (english?["stringUnit"] as? [String: Any])?["state"] as? String
            let plural = (english?["variations"] as? [String: Any])?["plural"] as? [String: Any]
            #expect(unit == "translated" || plural?["other"] != nil, "Sin inglés: \(key)")
        }
    }

    /// Los textos fijos del reloj caben en el reloj chico con letra grande. Arriba, 14 caracteres con números de dos cifras;
    /// abajo del número, 25. Más largo se corta ("Sin iPhone · 2 de…", "Gira la corona si contó…").
    @Test func textsFit() {
        let tops = [WatchText.set(12, of: 12), WatchText.setDone(12), WatchText.next(12, of: 12), WatchText.noPhone(9, of: 9),
                    WatchText.setNumber(12) + " " + WatchText.ofCount(12), WatchText.notSureShort, WatchText.rest]
        for top in tops { #expect(top.count <= 14, "Arriba no cabe: \(top)") }
        // «Ejercicio 9 de 9» (un solo sentido para «Siguiente»): 16, y la etiqueta baja hasta 12 pt si no cabe.
        #expect(WatchText.exercise(9, of: 9).count <= 16)
        let captions = [WatchText.turnCrown, WatchText.notCountedHere, WatchText.couldNotCount, WatchText.notSure,
                        WatchText.toSend(12), WatchText.allSent, WatchText.turnCrownIfOther,
                        WatchText.phoneUnreachable, WatchText.savedOnWatch, WatchText.nextSet(12, of: 12),
                        WatchText.howManyDid, WatchText.sessionsWaiting(12)]
        for caption in captions { #expect(caption.count <= 25, "Abajo del número no cabe: \(caption)") }
        // La explicación va en tres renglones de la pantalla de inicio (hasta 25 cada uno).
        #expect(WatchText.openPhoneForHistory.count <= 3 * 25 - 10, "No cabe en tres renglones")
        #expect(WatchText.sessionsWaiting(1) == "1 sesión esperando")
        #expect(String(localized: "\(2) sesiones esperando", table: WatchText.table, bundle: english, locale: en) == "2 sessions waiting")
    }

    @Test func spanishAndEnglish() {
        #expect(WatchText.set(3, of: 3) == "Serie 3 de 3")
        #expect(WatchText.wereThereReps(10) == "¿Fueron 10 reps?")
        #expect(WatchText.toSend(3) == "3 series por mandar")
        #expect(WatchText.toSend(1) == "1 serie por mandar")
        #expect(WatchText.times("kg", 10) == "kg × 10")
        #expect(String(localized: "Serie \(3) de \(3)", table: WatchText.table, bundle: english, locale: en) == "Set 3 of 3")
        #expect(String(localized: "¿Fueron \(1) reps?", table: WatchText.table, bundle: english, locale: en) == "Was it 1 rep?")
        #expect(String(localized: "\(3) series por mandar", table: WatchText.table, bundle: english, locale: en) == "3 sets to send")
        #expect(String(localized: "\("34") kilos, \(1) repeticiones", table: WatchText.table, bundle: english, locale: en)
                == "34 kilos, 1 rep")
        #expect(String(localized: "Hecha", table: WatchText.table, bundle: english, locale: en) == "Done")
    }
}

#endif

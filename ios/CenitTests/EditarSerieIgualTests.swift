import Foundation
import SwiftUI
import Testing
import CenitCore
import CenitDesign
@testable import Cenit

/// La serie de ahora y «Editar serie» usan los mismos controles de peso y reps; si una arma los suyos, esto falla.
struct EditarSerieIgualTests {
    private func source(_ path: String) throws -> String {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
        return try String(contentsOf: root.appending(path: path), encoding: .utf8)
    }

    @Test(arguments: ["SessionPlate.swift", "EditDoneSetSheet.swift"])
    func mismosControles(_ file: String) throws {
        let screen = try source("Cenit/Features/Sesion/\(file)")
        for piece in ["SetLoadNumber(", "SetLoadEditBar(", "SetWeightRuler(", "SetRepsRow(", "SetKeypad(", "SetSideRow(", "SetBodyLoadRow("] {
            #expect(screen.contains(piece), "\(file) no usa \(piece)…)")
        }
        // Los controles sueltos solo se arman en `SetLoadControls`.
        for loose in [#"(?<![A-Za-z])SetNumber\("#, #"(?<![A-Za-z])WeightRuler\("#, #"(?<![A-Za-z])RepsPicker\("#, #"(?<![A-Za-z])NumberPad\b[ (]"#] {
            #expect(screen.range(of: loose, options: .regularExpression) == nil, "\(file) arma el suyo: \(loose)")
        }
    }

    /// Lo que corriges en una serie del reloj no se pierde: «Eran 10» se quita en cuanto cambias algo.
    @Test func laCorreccionDelRelojNoSePierde() {
        #expect(DoneSetEditor.reviewsWatch(weight: 34, reps: 9, initialWeight: 34, initialReps: 9))
        #expect(!DoneSetEditor.reviewsWatch(weight: 34, reps: 10, initialWeight: 34, initialReps: 9))
        #expect(!DoneSetEditor.reviewsWatch(weight: 36, reps: 9, initialWeight: 34, initialReps: 9))
    }

    /// Desde el Historial se edita con la misma hoja.
    @Test func elHistorialUsaLaMismaHoja() throws {
        let past = try source("Cenit/Features/Historial/PastSessionView.swift")
        let sheet = try source("Cenit/Features/Sesion/EditDoneSetSheet.swift")
        let editor = try #require(sheet.components(separatedBy: "struct DoneSetEditor: View").last)
        #expect(editor.contains("pinned: true") && editor.contains("SessionEditClose(changed: changed)"))
        #expect(editor.contains("onDelete()") && !editor.contains("dismiss()"))
        let active = try #require(sheet.components(separatedBy: "model.deleteDoneSet(ref)").last)
        #expect(active.trimmingCharacters(in: .whitespacesAndNewlines).hasPrefix("dismiss()"))
        #expect(past.contains("DoneSetEditor("))
        #expect(past.contains("PastSession.deleteSet("))
        let deletion = try #require(past.components(separatedBy: "PastSession.deleteSet(").last)
        #expect(deletion.contains("editing = nil"))
        #expect(deletion.contains("if last { onEmptied() }"))
        #expect(!deletion.contains("dismiss()"))
    }

    /// − y + dan el mismo paso que en la serie de ahora.
    @Test func mismosPasos() {
        #expect(DoneSetEditor.nudged(34, 1, isBodyweight: false, kind: .dumbbells) == 34 + LoadKind.dumbbells.step)
        #expect(DoneSetEditor.nudged(1, -1, isBodyweight: false, kind: .barbell) == 0)
        // Con ayuda, + quita ayuda y − la agrega; nunca se vuelve lastre.
        let machine = LoadKind.machine.step
        #expect(DoneSetEditor.nudged(-4 * machine, 1, isBodyweight: true, kind: .machine) == -3 * machine)
        #expect(DoneSetEditor.nudged(-4 * machine, -1, isBodyweight: true, kind: .machine) == -5 * machine)
        #expect(DoneSetEditor.nudged(-machine, 1, isBodyweight: true, kind: .machine) <= 0)
    }
}

/// Las variantes de «Editar serie» en el iPhone y en el Duo cerrado. Con `TEST_RUNNER_CENIT_CAPTURE_DIR` guarda las imágenes.
@MainActor
@Suite("Editar serie · variantes", .serialized)
struct EditarSerieVariantesTests {
    private static let empty: [SetPerformance] = []

    @Test(arguments: ["par", "tiempo", "drop", "lado", "ayuda", "reloj"], [false, true])
    func seVe(_ variant: String, duo: Bool) throws {
        let size = duo ? CGSize(width: 466, height: 620) : CGSize(width: 402, height: 760)
        let drop = [SetPerformance(weight: 25, reps: 8), SetPerformance(weight: 20, reps: 6)]
        let editor = DoneSetEditor(
            title: Text(verbatim: "Editar serie 1 ya registrada"),
            subtitle: Text(verbatim: "Press inclinado · hecha"),
            weight: variant == "ayuda" ? -20 : variant == "tiempo" ? 0 : 32.5, reps: 10, effort: .hard,
            kind: variant == "tiempo" ? .timed : variant == "drop" ? .drop : variant == "lado" ? .unilateral : .normal,
            seconds: variant == "tiempo" ? 45 : nil, dropSegments: variant == "drop" ? drop : Self.empty,
            isBodyweight: variant == "ayuda", isPair: variant == "par" || variant == "reloj",
            loadKind: variant == "ayuda" ? .bodyweight : .dumbbells, repRange: 8...12,
            watchAlternative: variant == "reloj" ? 11 : nil,
            kindChoices: variant == "par" ? [.normal, .warmup] : [], large: true, onSave: { _ in }, onDelete: {})
            .trainingType(.empuje).environment(\.cenitShort, duo)
        let image = try LibraryLayoutTests().render(editor, name: "editar-\(variant)-\(duo ? "duo" : "iphone")", size: size, regular: false)
        #expect(image.size == size)
    }

    @Test("Las reps caben en lo que mide la hoja: abrirlas no la ensancha", arguments: [300.0, 330, 402])
    func repsFitTheSheet(width: Double) {
        let picker = RepsPicker(values: RepsPicker.values(around: 10), selected: 10) { _ in }
        // Menos de un punto de más es el redondeo a pixeles de las nueve columnas (402.33 en 402); el defecto medía 306 en 300.
        #expect(UIHostingController(rootView: picker).sizeThatFits(in: CGSize(width: width, height: 200)).width < width + 1)
    }
}

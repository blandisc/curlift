import Testing
import Foundation
import CenitCore
@testable import Cenit

/// El Detalle de rutina y el Fin pulidos (Duo cerrado: «Récord posible» partido, Días tapados por Empezar, los récords del
/// Fin en párrafo corrido).
@MainActor
@Suite("Pulido · Detalle de rutina y Fin")
struct RutinaYFinPulidoTests {
    private func source(_ path: String) throws -> String {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
        return try String(contentsOf: root.appending(path: path), encoding: .utf8)
    }

    @Test("La foto deja ver la lista al abrir y editar tiene un solo botón")
    func stageLeavesRoomForTheList() throws {
        #expect(RoutineDetailView.stageHeight <= 220)
        let detail = try source("Cenit/Features/Entrenar/RoutineDetailView.swift")
        #expect(detail.components(separatedBy: "editor = .edit(").count == 2)
    }

    @Test("Una hoja se cierra jalando: la ✕ es solo de lo que ocupa toda la pantalla")
    func sheetsHaveNoCloseButton() throws {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().appending(path: "Cenit")
        let files = try #require(FileManager.default.enumerator(at: root, includingPropertiesForKeys: nil))
        var withClose: Set<String> = []
        for case let url as URL in files where url.pathExtension == "swift" {
            let text = try String(contentsOf: url, encoding: .utf8)
            // «Cerrar la búsqueda» quita el buscador, no una hoja.
            if text.range(of: #"RoundIconButton\((?:isPushed \? Text\("Atrás"\) : )?Text\("Cerrar(?! la búsqueda)[^)]*\), systemImage: (?:isPushed \? "chevron\.left" : )?CenitSymbol\.close"#, options: .regularExpression) != nil {
                withClose.insert(url.lastPathComponent)
            }
        }
        // La ficha abierta desde la rutina, la importación y el programa abierto en el recorrido son de pantalla completa: no hay
        // de dónde jalar.
        #expect(withClose == ["FichaView.swift", "ImportFlowView.swift", "RecorridoPrograma.swift"])
        #expect(try source("Cenit/Features/Ficha/FichaView.swift").contains("if session == nil {\n                        topBar("))
    }

    @Test("El récord posible va en un renglón que corta el nombre y nunca el peso")
    func recordLineKeepsTheWeight() {
        let record = HoyReachableRecord(exerciseID: "x", line: "Press militar con mancuernas 18 kg × 10",
                                        exerciseName: "Press militar con mancuernas")
        let parts = RoutineRecordLine.figures(of: record)
        #expect(parts.name == "Press militar con mancuernas")
        #expect(parts.figures == "18 kg × 10")
        let detail = (try? source("Cenit/Features/Entrenar/RoutineDetailView.swift")) ?? ""
        #expect(detail.contains("Text(verbatim: parts.name).lineLimit(1).truncationMode(.tail)"))
        #expect(detail.contains("Text(verbatim: parts.figures).fixedSize()"))
    }

    @Test("En el Fin los récords van en lista, sin contarlos en el titular, y «Seguir entrenando» no es otra cápsula")
    func finListsRecords() throws {
        let fin = try source("Cenit/Features/Fin/FinView.swift")
        #expect(fin.contains("FinRecordRow(record: record"))
        #expect(!fin.contains("Text(\"Hecho · \\("))
        #expect(!fin.contains(".buttonStyle(.cenitCapsule(.secondary, size: .compact, fullWidth: true))"))
        #expect(fin.contains("LazyVGrid(columns: columns"))
    }

    @Test("Fin, segunda pasada: los renglones de la tarjeta no llevan punto final y Guardar y Compartir miden lo mismo")
    func finSecondPass() throws {
        #expect(FinText.trimmedSentence("Levantaste 6 % más que la vez pasada.") == "Levantaste 6 % más que la vez pasada")
        #expect(FinText.trimmedSentence("  ") == nil)
        let fin = try source("Cenit/Features/Fin/FinView.swift")
        // Una sola tarjeta para lo que se lee; la foto es solo la franja del titular.
        #expect(fin.contains("summaryCard"))
        #expect(fin.components(separatedBy: "FinRecordRow(record:").count == 2)
        // Las cifras empiezan en la misma orilla que su nombre y se leen grandes.
        #expect(fin.contains("Text(verbatim: cell.value).cenitFont(.dataNumber)"))
        // Guardar (52) y Compartir (52) del mismo alto.
        #expect(fin.contains("CapsuleButton(\"Guardar\", size: .primary"))
        #expect(fin.contains(".buttonStyle(.cenitRound(.large))"))
    }
}

extension RutinaYFinPulidoTests {
    @Test("El resumen comparte su fondo con Guardar y permite que el nombre del ejercicio baje de línea")
    func finKeepsThePageBehindItsFooterAndLetsNamesWrap() throws {
        let fin = try source("Cenit/Features/Fin/FinView.swift")
        #expect(!fin.contains(".cenitBottomBarBackground("))
        #expect(fin.contains("Text(exercise.name).cenitFont(.bodyText).cenitExerciseName()"))
    }

    @Test("El Fin menciona únicamente las métricas disponibles")
    func healthSubtitleReflectsAvailableData() {
        #expect(FinHealthRow.subtitle(nil) == String(localized: "Sin datos de calorías ni pulso."))
        #expect(FinHealthRow.subtitle(WorkoutHealth()) == FinHealthRow.subtitle(nil))
        #expect(FinHealthRow.subtitle(WorkoutHealth(activeKilocalories: 0)) == String(localized: "Con calorías, sin datos de pulso."))
        #expect(FinHealthRow.subtitle(WorkoutHealth(averageHeartRate: 115)) == String(localized: "Con pulso, sin datos de calorías."))
        #expect(FinHealthRow.subtitle(WorkoutHealth(activeKilocalories: 125, peakHeartRate: 135)) == String(localized: "Con sus calorías y tu pulso."))
    }
}

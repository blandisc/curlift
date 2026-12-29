import Testing
import Foundation
import SwiftData
import CenitCore
@testable import Cenit

/// Desde la lista, un toque en «Hacer ahora» de un pendiente lo pone en la placa, en la serie o en el descanso (el descanso
/// sigue), y el aviso lo deshace. Regla 16.
@MainActor
@Suite("Cambiar de ejercicio con un toque")
struct CambiarEjercicioTests {
    @Test func unToqueCambiaYSeDeshace() throws {
        let context = try makeContext()
        let clock = TestClock(canvasToday)
        let model = SessionModel(routine: try pushRoutine(context), context: context, clock: clock)
        let first = try #require(model.current?.slot)
        let other = try #require(model.session.exercises.map(\.id).last { $0 != first })
        #expect(FoldedRow.showsDoNow(state: .later, canDoNow: model.canDoNow(other), reordering: false, paused: false))
        model.doNow(other, undoable: true)
        #expect(model.current?.slot == other)
        guard case .switched = model.undo?.kind else { Issue.record("sin aviso de deshacer"); return }
        model.performUndo()
        #expect(model.current?.slot == first)
    }

    @Test func enElDescansoElDescansoSigue() throws {
        let context = try makeContext()
        let clock = TestClock(canvasToday)
        let model = SessionModel(routine: try pushRoutine(context), context: context, clock: clock)
        let first = try #require(model.current?.slot)
        model.primaryAction() // serie 1 hecha: descanso
        #expect(model.isResting)
        let other = try #require(model.session.exercises.map(\.id).last { $0 != first })
        model.doNow(other, undoable: true)
        #expect(model.isResting)
        #expect(model.current?.slot == other)
        // Lo que quedó del primero sigue pendiente para después.
        #expect(model.canDoNow(first))
    }

    @Test func seHaceEnElOrdenQueQuieras() throws {
        let context = try makeContext()
        let model = SessionModel(routine: try pushRoutine(context), context: context, clock: TestClock(canvasToday))
        let blocks = model.session.blocks
        try #require(blocks.count >= 4)
        let last = blocks.count - 1
        var done: [Int] = []
        for wanted in [0, 2, 1, last, last - 1] where !done.contains(wanted) {
            if let slot = blocks[wanted].first, model.currentBlock != blocks[wanted] { model.doNow(slot, undoable: true) }
            #expect(model.currentBlock == blocks[wanted])
            var taps = 0
            while model.currentBlock == blocks[wanted], !model.isFinished, taps < 60 {
                if model.isResting { model.skipRest() } else { model.primaryAction() }
                taps += 1
            }
            #expect(model.isBlockDone(blocks[wanted]), "bloque \(wanted)")
            done.append(wanted)
            if model.isResting { model.skipRest() }
        }
        #expect(done.allSatisfy { model.isBlockDone(blocks[$0]) })
    }

    @Test func noSaleEnLoHechoNiAlOrdenar() {
        #expect(!FoldedRow.showsDoNow(state: .done, canDoNow: false, reordering: false, paused: false))
        #expect(!FoldedRow.showsDoNow(state: .later, canDoNow: true, reordering: true, paused: false))
        #expect(!FoldedRow.showsDoNow(state: .later, canDoNow: true, reordering: false, paused: true))
        #expect(FoldedRow.showsDoNow(state: .next, canDoNow: true, reordering: false, paused: false))
    }

    /// HN: sin botón; la fila de un pendiente se toca entera y lo pasa a la tarjeta.
    @Test func laFilaPendienteSeTocaSinBoton() throws {
        let text = try String(contentsOf: URL(fileURLWithPath: #filePath).deletingLastPathComponent()
            .deletingLastPathComponent().appending(path: "Cenit/Features/Sesion/SessionList.swift"), encoding: .utf8)
        #expect(text.filter { !$0.isWhitespace }.contains(".onTapGesture{ifshowsDoNow{doNow()}"))
        #expect(!text.contains("Text(\"Hacer ahora\")"))
    }
}

/// La pista compara exacto con lo que hay en la placa y el número conserva el .5. Regla 16.
@MainActor
@Suite("Pista exacta de la vez pasada")
struct PistaExactaTests {
    @Test func comparaConLaPlacaSinRedondear() throws {
        let context = try makeContext()
        let plan = Planner.plan(for: try pushRoutine(context), history: TrainingHistory(context: context, before: canvasToday), now: canvasToday)
        let incline = try #require(plan.info["incline-db-press"]) // la vez pasada 32 × 10, propone 34
        let lower = String(SessionText.hint(incline, draft: (31.5, 10)).characters)
        #expect(lower.contains("baja") && lower.contains("0.5"), "\(lower)")
        let same = String(SessionText.hint(incline, draft: (32, 10)).characters)
        #expect(same.hasSuffix("igual"), "\(same)")
        let proposed = String(SessionText.hint(incline, draft: (34, 10)).characters)
        #expect(proposed.contains("sube 2"), "\(proposed)")
        #expect(MassText.number(22.5, unit: .kilograms, locale: Locale(identifier: "es_MX")) == "22.5")
    }
}

/// El que sigue bajo la tarjeta se ve entero o nada; solo se baja si caben los dos.
@Suite("El que sigue, entero o nada")
struct SigueEnteroTests {
    @Test func bajaSoloSiCabenLosDos() {
        #expect(SessionView.fitsWithNext(plate: 400, next: 70, viewport: 700))
        #expect(!SessionView.fitsWithNext(plate: 600, next: 70, viewport: 650))
        #expect(!SessionView.fitsWithNext(plate: 0, next: 70, viewport: 700))
    }
}

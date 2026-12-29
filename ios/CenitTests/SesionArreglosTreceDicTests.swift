import Testing
import Foundation
import CenitCore
import SwiftUI
@testable import Cenit

// Arreglos de la sesión activa: el tiempo en la barra de arriba, el esfuerzo elegido en palabras y el anillo
// del descanso que se quedaba atorado al bajar un poco la tarjeta.

@Suite("Sesión 13 dic: barra, esfuerzo y anillo del descanso")
struct SesionArreglosTreceDicTests {
    @Test("RG-1: el anillo corre entre un segundo y otro sin depender de una animación")
    func ringRunsBetweenTicks() {
        // 60 s de descanso, quedan 30: a medio segundo ya bajó medio segundo.
        let half = RestBreath.ringFraction(remaining: 0.5, total: 60, running: true, since: 0.5)
        #expect(abs(half - (0.5 - 0.5 / 60)) < 1e-9)
        // Nunca se adelanta más de un segundo aunque el modelo no avance.
        let late = RestBreath.ringFraction(remaining: 0.5, total: 60, running: true, since: 30)
        #expect(abs(late - (0.5 - 1.0 / 60)) < 1e-9)
    }

    @Test("RG-1: en pausa o sin límite el anillo se queda en lo que dice el modelo")
    func ringStillWhenPaused() {
        #expect(RestBreath.ringFraction(remaining: 0.4, total: 60, running: false, since: 0.8) == 0.4)
        #expect(RestBreath.ringFraction(remaining: 0.4, total: nil, running: true, since: 0.8) == 0.4)
        #expect(RestBreath.ringFraction(remaining: 0.001, total: 10, running: true, since: 1) == 0)
    }

    /// Las tres piezas viven en el código de la sesión: si alguien las quita, esta prueba lo dice.
    private func source(_ name: String) throws -> String {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
        return try String(contentsOf: root.appendingPathComponent("Cenit/Features/Sesion/\(name)"), encoding: .utf8)
    }

    @Test("RG-1: el arco del descanso no vuelve a la animación implícita de 1 s dentro del TimelineView")
    func noImplicitRingAnimation() throws {
        let rest = try source("SessionRestPanel.swift")
        #expect(!rest.contains(".animation(.linear(duration: 1), value: remaining)"))
        #expect(rest.contains("ringFraction("))
    }

    @Test("BT-1: la barra de arriba lleva el tiempo de la sesión")
    func headerHasClock() throws {
        let view = try source("SessionView.swift")
        #expect(view.contains("SessionHeaderClock(model: model)"))
        #expect(view.contains("SessionText.clock(model.elapsed)"))
    }

    @Test("RIR-1: la pregunta del esfuerzo dice en palabras lo elegido")
    func effortShowsChosen() throws {
        let plate = try source("SessionPlate.swift")
        #expect(plate.contains("session.effort.chosen"))
    }

    // Tarjeta de la sesión: lo que sigue se dice una sola vez y del mismo modo; «34 × 10» igual en toda la sesión.

    @Test("Tarjeta: con la fila «Sigue» a la vista no sale también «Después: …», tampoco en el descanso por pulso")
    func nextSaidOnce() throws {
        let plate = try source("SessionPlate.swift")
        #expect(!plate.contains("if case .heartRate = rest.plan { return false }"))
        #expect(plate.contains("nextRowSaysIt"))
    }

    @Test("Tarjeta: entre ejercicios dice «Sigue: …», como entre series")
    func nextSameWording() throws {
        let skip = try source("SessionSkipAhead.swift")
        #expect(!skip.contains("[String(localized: \"Sigue\"), "))
        #expect(skip.contains("String(localized: \"Sigue\") + \": \""))
    }

    @Test("Tarjeta: la serie compacta se escribe «34 × 10», con espacios finos, no «34×10»")
    func compactSpaced() {
        let spec = SetSpec(kind: .normal, weight: 34, reps: 10)
        let text = SessionText.compact(spec, bodyweight: false)
        #expect(text.contains("\u{202F}×\u{202F}"))
        #expect(!text.contains("4×1"))
    }

    @Test("Duo cerrado: con «Hacer ahora» el reloj va más chico y el nombre del ejercicio queda a la vista")
    func restCardFitsWithDoNow() throws {
        let rest = try source("SessionRestPanel.swift")
        #expect(rest.contains("model.isBetweenExercises && !model.otherPending("))
        #expect(rest.contains("static let tightSize"))
    }
}

import Testing
import Foundation
@testable import Cenit

/// Auditoría de Hoy. Regla 16: fallan si se rompen.
@MainActor
@Suite("Auditoría de Hoy")
struct HoyAuditoriaTests {
    private func source(_ path: String) throws -> String {
        let url = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().appending(path: path)
        return try String(contentsOf: url, encoding: .utf8)
    }

    @Test("HA2: el récord posible se marca una sola vez (la línea dorada); ninguna figura lleva aro ni insignia")
    func recordMarkedOnce() throws {
        let hero = try source("Cenit/Features/Hoy/InicioArriba.swift")
        #expect(hero.components(separatedBy: "HoyReachableRecord.phrase(").count == 2, "El récord posible se dice una sola vez")
        #expect(!hero.contains("HoyRecordBadge"), "La insignia sobre la figura es una segunda señal de récord")
        #expect(!hero.contains("CenitColor.Topic.record : "), "Un aro dorado en la figura es una segunda señal de récord")
    }

    @Test("HA6: con una sesión abierta no aparecen las teclas de Empezar ya")
    func noQuickStartWhileTraining() throws {
        #expect(HoyView.showsQuickStart(firstDay: false, inSession: false))
        #expect(!HoyView.showsQuickStart(firstDay: false, inSession: true))
        #expect(!HoyView.showsQuickStart(firstDay: true, inSession: false))
        let view = try source("Cenit/Features/Hoy/HoyView.swift")
        #expect(view.contains("let quick = Self.showsQuickStart(firstDay: isFirstDay, inSession: app.session != nil)"))
    }
}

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

    @Test("La hoja común desvanece la lista con y sin botones al pie")
    func sheetsFadeUntilEnd() throws {
        let code = try source("Cenit/Features/Hoy/InicioCrece.swift")
        let sheet = try #require(code.components(separatedBy: "struct HoySheet<").dropFirst().first)
        let scroll = try #require(sheet.components(separatedBy: ".onScrollGeometryChange").dropFirst().first)
        let edge = try #require(scroll.components(separatedBy: ".modifier(waits())").first)
        #expect(edge.contains("HoyListFade.share(remaining:"))
        #expect(edge.contains("fades = share"))
        #expect(edge.contains(".modifier(HoyListFade(share: fades))"))
        #expect(!edge.contains("hasFoot"))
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

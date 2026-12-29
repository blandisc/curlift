import Foundation
import Testing

/// La tarjeta activa usa el mismo diseño en todas las pantallas. El menú conserva los controles
/// secundarios y el acceso a cada serie al dejar de mostrar la tira completa en la tarjeta.
@Suite struct PlacaRenglonesTests {
    @Test func tarjetaUnicaConAccionesEnElMenu() throws {
        var url = URL(fileURLWithPath: #filePath)
        for _ in 0..<5 { url.deleteLastPathComponent() }
        let plate = try String(contentsOf: url.appending(path: "Cenit/Features/Sesion/SessionPlate.swift"), encoding: .utf8)
        let menu = try String(contentsOf: url.appending(path: "Cenit/Features/Sesion/SessionSheets.swift"), encoding: .utf8)
        #expect(!plate.contains("restLink") && !plate.contains("noteLink"))
        #expect(menu.contains(".note(slot: slot)") && menu.contains(".rest(ref)"))
        #expect(menu.contains("SessionSetStrip(") && plate.contains(".editDoneSet(ref)"))
        #expect(!plate.contains("sessionCompact") && !plate.contains("horizontalSizeClass"))
        let waiting = try String(contentsOf: url.appending(path: "Cenit/Features/Sesion/SessionSkipAhead.swift"), encoding: .utf8)
        #expect(waiting.contains("PlateRowLabelStyle("), "«Pendiente» con la misma columna de ícono")
        // El compañero de la superserie es un renglón chico como los demás, sin figura (la tarjeta cabe en el Duo cerrado).
        let partner = plate.components(separatedBy: "struct SupersetPartnerLine").last ?? ""
        #expect(partner.contains("PlateRowLabelStyle(") && !partner.prefix(2500).contains("ExerciseImage("),
                "«Luego: …» en un renglón chico, sin figura")
    }
}

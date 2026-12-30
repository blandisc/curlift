import SwiftUI
import CenitDesign

/// Qué pieza enseña cada tema y qué se toca en ella. El `step` es el renglón que se enciende.
extension GuideScript {
    private init(_ type: TrainingType, _ piece: some GuidePiece, _ beats: [GuideBeat]) {
        self.init(tone: .type(type), piece: piece, beats: beats)
    }

    /// Falla la prueba si un tema de `guia.json` no tiene el suyo.
    @MainActor
    static func of(_ topic: String) -> GuideScript? {
        if let script = training(topic) ?? planning(topic) ?? progress(topic) ?? device(topic) { return script }
        return tricks(topic)
    }

    @MainActor
    private static func training(_ topic: String) -> GuideScript? {
        switch topic {
        case "empezar": .init(.empuje, GuideToday(), [.init(900, step: 0), .init(1100, "empezar", step: 1)])
        case "anotar": .init(.empuje, GuideSession(), [.init(900, step: 0), .init(900, "hecha", step: 1), .init(2600, "saltar")])
        case "peso": .init(.empuje, GuideSession(), [.init(800, "kg:1", step: 0), .init(300, "rp:-1"), .init(700, "peso", step: 1),
                                                     .init(500, .drag("regla", -56, 0)), .init(500, "cierra")])
        case "descansar": .init(.empuje, GuideSession(), [.init(600, "hecha", step: 0), .init(900, "t:30", step: 1), .init(500, "t:-30"), .init(900, "saltar")])
        case "cuanto": .init(.empuje, GuideSession(), [.init(900, step: 0), .init(1200, "hoja:why", step: 1), .init(1200)])
        case "terminar": .init(.empuje, GuideFinish(), [.init(900, step: 0), .init(900, "e:2", step: 1), .init(800, "g")])
        case "inicio": .init(.empuje, GuideHome(), [.init(1100, "ab", step: 0), .init(1900, "ab", step: 1)])
        case "ocupada": .init(.empuje, GuideSession(), [.init(800, "hoja:menu", step: 0), .init(900, "hoja:swap", step: 1),
                                                        .init(900, "pone:\(GuideExercise.machinePress.rawValue)")])
        case "corregir": .init(.empuje, GuideSession(), [.init(600, "hecha", step: 0), .init(500, "deshacer"), .init(800, "hecha"), .init(700, "pto:0", step: 1),
                                                         .init(500, "er:-1"), .init(500, "guarda")])
        case "tipos": .init(.empuje, GuideSession(), [.init(900, "pto:0", step: 0), .init(1000, "tipo:warmup", step: 1), .init(900, "pto:2"), .init(700, "tipo:failure")])
        case "dura": .init(.empuje, GuideSession(asksEffort: true), [.init(600, "hecha", step: 0), .init(900, "esf:3", step: 1)])
        case "tecnica": .init(.empuje, GuideLibrary(face: .exercise), [.init(1600, step: 0), .init(900, "cara:1", step: 1)])
        case "nota": .init(.empuje, GuideSession(), [.init(600, "hoja:menu", step: 0), .init(600, "hoja:note"), .init(500, "fija:1", step: 1),
                                                     .init(400, "escribe"), .init(700, "nota")])
        case "orden":
            .init(.empuje, GuideRoutineEditor(), [.init(800, .drag("ord:\(GuideExercise.row.rawValue)", 0, -2 * GuideRoutineEditor.rowHeight), step: 0),
                                                  .init(700, "mas", step: 1)])
        case "cronometro":
            .init(.empuje, GuideSession(exercise: .superman, weight: 0, kinds: [.timed, .timed, .timed], phase: .stopwatch),
                  [.init(700, "crono", step: 0), .init(3200, "crono", step: 1), .init(500, "hecha")])
        case "pausar": .init(.empuje, GuideSession(), [.init(900, step: 0), .init(600, "hoja:leave", step: 1), .init(800, "pausa")])
        case "libre": .init(.empuje, GuideToday(), [.init(800, "libre", step: 0), .init(800, "agrega:\(GuideExercise.bench.rawValue)", step: 1),
                                                    .init(600, "agrega:\(GuideExercise.pulldown.rawValue)")])
        case "cuantodescanso": .init(.tiron, GuideSession(sheet: .rest), [.init(1200, step: 0), .init(1100, "para:1", step: 1), .init(700, "para:2")])
        case "pulso": .init(.tiron, GuideSession(usesPulse: true), [.init(600, "hecha", step: 0), .init(2600, step: 1)])
        case "sinlimite": .init(.tiron, GuideSession(sheet: .rest), [.init(900, "modo:manual", step: 0), .init(900, "para:2", step: 1)])
        case "aviso": .init(.tiron, GuideOutside(left: 24, rest: 24), [.init(700, "hecha", step: 0), .init(2600, step: 1)])
        default: nil
        }
    }

    @MainActor
    private static func planning(_ topic: String) -> GuideScript? {
        switch topic {
        case "nopuedo": .init(.empuje, GuideToday(), [.init(800, "hoja:change", step: 0), .init(900, "mover", step: 1), .init(900, "dia:3")])
        case "pocotiempo": .init(.empuje, GuideToday(), [.init(700, "hoja:change", step: 0), .init(700, "hoja:short"), .init(600, .drag("min", -190, 0), step: 1),
                                                         .init(900, "cierra")])
        case "crear": .init(.pierna, GuideRoutineEditor(exercises: [], name: false, isNew: true),
                            [.init(600, "nombre", step: 0), .init(500, "mas", step: 1), .init(300, "mas"), .init(300, "mas")])
        case "cambiar":
            .init(.pierna, GuideRoutineEditor(), [.init(800, step: 0),
                                                  .init(400, .drag("ord:\(GuideExercise.shoulder.rawValue)", 0, -2 * GuideRoutineEditor.rowHeight), step: 1),
                                                  .init(700, "abre:\(GuideExercise.bench.rawValue)"), .init(600, "ser:1"), .init(600, "cierra")])
        case "dias": .init(.empuje, GuideRoutineEditor(face: .days), [.init(800, "dia:4", step: 0), .init(900, "dia:1", step: 1)])
        case "notarutina": .init(.empuje, GuideRoutineNote(), [.init(900, "abre", step: 0), .init(500, "escribe"), .init(1900, "guarda", step: 1)])
        case "comosube": .init(.pierna, GuideRoutineEditor(face: .rule), [.init(900, "regla:linear", step: 0), .init(1100, "regla:you", step: 1), .init(1000, "regla:double")])
        case "programas": .init(.pierna, GuidePrograms(), [.init(800, "f:tiempo", step: 0), .init(900, "abre:veinte-minutos", step: 1), .init(1600, "empieza")])
        case "cambiarprog": .init(.pierna, GuidePrograms(face: .deck, hasOther: true), [.init(900, .drag("tarjeta", -220, 0), step: 0), .init(700, .drag("tarjeta", -220, 0)),
                                                                                             .init(900, "frente", step: 1), .init(1400, "empieza")])
        case "pausarprog": .init(.tiron, GuidePrograms(opened: "fuerza-3", isStarted: true, hasPast: true), [.init(900, "pausa", step: 0), .init(1500, "pausa", step: 1)])
        case "pasar": .init(.empuje, GuideRoutineEditor(face: .send), [.init(900, "pasa", step: 0), .init(1500, step: 1)])
        case "buscar": .init(.pierna, GuideLibrary(), [.init(700, "est:exercises", step: 0), .init(600, "esc", step: 1), .init(1800)])
        case "nuevoej": .init(.pierna, GuideLibrary(face: .new), [.init(800, "nom", step: 0), .init(800, "mus", step: 1), .init(700, "cre")])
        default: nil
        }
    }

    @MainActor
    private static func progress(_ topic: String) -> GuideScript? {
        switch topic {
        case "subiendo": .init(.tiron, GuideProgress(), [.init(900, step: 0), .init(500, .drag("dedo", -240, 0), step: 1), .init(500, .drag("dedo", 240, 0))])
        case "records": .init(tone: .record, piece: GuideProgress(face: .records), beats: [.init(1100, step: 0), .init(900, "ab:0", step: 1)])
        case "historial": .init(.empuje, GuideHistory(), [.init(1100, step: 0), .init(800, "abre:session:22", step: 1)])
        case "corregirpasado": .init(.empuje, GuideHistory(sheet: .session), [.init(700, "abre:menu", step: 0), .init(600, "edita"), .init(600, "kg:1", step: 1),
                                                                              .init(700, "cierra")])
        case "olvide": .init(.pierna, GuideHistory(), [.init(800, "abre:log", step: 0), .init(1200, "registra", step: 1)])
        case "metas": .init(.empuje, GuideProgress(face: .week), [.init(900, "cumple", step: 0), .init(1000, "metas", step: 1), .init(500, "meta:1")])
        case "estancado": .init(.tiron, GuideProgress(face: .light), [.init(1200, step: 0), .init(900, "ligera", step: 1)])
        case "mipeso": .init(.full, GuideProgress(face: .body), [.init(900, "anota", step: 0), .init(500, "pb:-1"), .init(500, "guarda"), .init(900, step: 1)])
        case "compartir": .init(.empuje, GuideHistory(sheet: .menu), [.init(1000, "abre:share", step: 0), .init(1100, "forma:1", step: 1), .init(900, "forma:0")])
        default: nil
        }
    }

    @MainActor
    private static func device(_ topic: String) -> GuideScript? {
        switch topic {
        case "reloj": .init(.empuje, GuideWatch(phase: .start), [.init(900, "empieza", step: 0), .init(1100, "hecha", step: 1), .init(1500, "sigue")])
        case "corona": .init(.empuje, GuideWatch(), [.init(800, .drag("corona", 0, -44), step: 0), .init(900, "hecha", step: 1)])
        case "contar": .init(.empuje, GuideWatch(countsReps: true), [.init(900, step: 0), .init(600, "hecha", step: 1), .init(1200, "si")])
        case "siniphone": .init(.empuje, GuideWatch(side: .phone), [.init(800, "lejos", step: 0), .init(800, "hecha"), .init(1100, "sigue"), .init(600, "lejos", step: 1)])
        case "salud": .init(.full, GuideSettings(face: .health), [.init(1000, "con", step: 0), .init(2200, step: 1)])
        case "traer": .init(.full, GuideImport(face: .file), [.init(900, "p:1", step: 0), .init(1500, "p:2", step: 1)])
        case "respaldo": .init(.full, GuideSettings(face: .backup), [.init(900, "crea", step: 0), .init(1500, "rest", step: 1)])
        case "exportar": .init(.full, GuideSettings(face: .export), [.init(900, "x", step: 0), .init(1400, step: 1)])
        case "gimnasio": .init(.full, GuideSettings(face: .gym), [.init(1000, "placa:1.25", step: 0), .init(1400, "placa:2.5", step: 1)])
        case "libras": .init(.full, GuideSettings(face: .unit), [.init(1000, step: 0), .init(600, "lb:1", step: 1), .init(1600, "lb:0")])
        case "avisos": .init(.full, GuideSettings(face: .alerts), [.init(900, "tg:pan", step: 0), .init(900, "tg:rec", step: 1)])
        case "borrar": .init(.full, GuideSettings(face: .erase), [.init(1100, step: 0), .init(900, "bor", step: 1)])
        case "planai": .init(.tiron, GuideImport(face: .assistant), [.init(600, "p:1", step: 0), .init(600, "p:2"), .init(900, "p:3", step: 1), .init(1000, "dud"),
                                                                     .init(800, "g")])
        case "preguntale": .init(.tiron, GuideChat(), [.init(800, "pide", step: 0), .init(2000, "n:3", step: 1)])
        case "claude": .init(.tiron, GuideChat(face: .connect), [.init(900, "per:1", step: 0), .init(600, "per:1"), .init(700, "con"), .init(600, "pide", step: 1)])
        default: nil
        }
    }

    @MainActor
    private static func tricks(_ topic: String) -> GuideScript? {
        switch topic {
        case "teclado": .init(.empuje, GuideSession(), [.init(800, .hold("teclado"), step: 0), .init(500, GuideText.pounds ? "tec:8" : "tec:3", step: 1), .init(200, GuideText.pounds ? "tec:0" : "tec:6"), .init(500, "tecok")])
        case "deslizar": .init(.empuje, GuideSession(), [.init(800, .drag("reps", 0, -74), step: 0), .init(500, .drag("reps", 0, 98))])
        case "dobletoque": .init(.empuje, GuideWatch(side: .doubleTap), [.init(900, "pellizco", step: 0), .init(2200, "pellizco", step: 1)])
        case "siri": .init(.tiron, GuideOutside(face: .siri), [.init(800, "di:1", step: 0), .init(1500, "di:2", step: 1)])
        case "widget": .init(.empuje, GuideOutside(face: .widget), [.init(900, "w:1", step: 0), .init(1200, "w:2", step: 1)])
        case "arrastradia": .init(.empuje, GuideToday(), [.init(800, .hold("alza:2"), step: 0), .init(700, "dia:4", step: 1)])
        case "superserie": .init(.empuje, GuideSession(), [.init(700, "hoja:menu", step: 0), .init(800, "super"), .init(800, "hecha", step: 1), .init(900, "hecha")])
        case "banca": .init(.empuje, GuideSession(isBench: true), [.init(1100, "hecha", step: 0), .init(2000, "saltar")])
        case "discos": .init(.empuje, GuideSession(exercise: .bench, weight: GuideText.load(80), reps: 8, hasBarbell: true),
                             [.init(1000, step: 0), .init(600, "kg:1", step: 1), .init(500, "kg:1"), .init(500, "kg:1")])
        case "calentar": .init(.empuje, GuideSettings(face: .warmup), [.init(900, "on", step: 0), .init(1500, step: 1)])
        case "repetir": .init(.empuje, GuideHistory(sheet: .session), [.init(900, "abre:menu", step: 0), .init(900, "repite", step: 1)])
        case "guardarlibre": .init(.empuje, GuideFinish(isFree: true), [.init(1000, "rut", step: 0), .init(900, "g")])
        case "movilidad": .init(.rapido, GuideToday(week: [.legs, .pull, nil, .push, .full, nil, nil]), [.init(900, "mov", step: 0), .init(2200, step: 1)])
        default: nil
        }
    }
}

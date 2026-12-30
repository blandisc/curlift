import Foundation
import SwiftUI
import CenitCore
import CenitDesign

/// Todo el texto de la sesión, localizado desde el catálogo (`Localizable.xcstrings`). Los números, pesos y tiempos
/// salen con `FormatStyle`; las frases se arman con un solo formato por idioma, nunca pegando pedazos.
enum SessionText {
    // MARK: Números

    /// "34", "97.5" o "+10" (lastre sobre el peso corporal), en la unidad que se muestra (`WeightDisplay`). `value` es lo
    /// guardado, en kilos: con libras, 61.23496995 sale "135". Con tu peso, 0 es «Tu peso» y la ayuda de la máquina sale
    /// «−25».
    static func weight(_ value: Double, bodyweight: Bool) -> String {
        if bodyweight && value == 0 { return ownWeight }
        return MassText.number(value, sign: bodyweight && value != 0)
    }

    /// «Tu peso»: un ejercicio con tu peso sin lastre ni ayuda (antes salía «0», que parecía cero kilos).
    static var ownWeight: String { String(localized: "Tu peso", comment: "Peso de un ejercicio con el peso corporal, sin lastre ni ayuda") }

    /// Lo que va chico antes del número grande de la serie con dos mancuernas. «Superserie · Press banca ↔ Remo» (con tres o
    /// más, separados por la misma flecha).
    static func supersetLine(_ names: [String]) -> String {
        String(localized: "Superserie · \(names.joined(separator: " ↔ "))", comment: "Arriba de la tarjeta de una superserie")
    }

    static var pairPrefix: String { String(localized: "2 ×", comment: "Antes del peso de cada mancuerna en el número grande: 2 × 20 kg") }

    /// Con dos mancuernas escribes lo que pesa una y se ve «2 × 20».
    static func pairWeight(_ value: Double) -> String {
        String(localized: "2× \(MassText.number(value))", comment: "Peso de cada una de dos mancuernas: 2 × 20")
    }

    /// Lo mismo con su unidad: «2× 20 kg».
    static func pairMass(_ value: Double) -> String { paired(MassText.string(value)) }
    /// «2× » delante de lo que ya está escrito: "2× 34" o "2× 34 kg".
    static func paired(_ mass: String) -> String {
        String(localized: "2× \(mass)", comment: "Dos mancuernas con su unidad: 2 × 15 kg")
    }

    /// Peso y reps de una serie, siempre con sus unidades: "15 kg · 10 reps", "2 × 15 kg · 10 reps" con dos mancuernas, "10
    /// reps" con tu peso y "+10 kg · 8 reps" con lastre.
    static func load(weight: Double, reps: Int, pair: Bool, bodyweight: Bool) -> String {
        let repsText = String(localized: "\(reps) reps", comment: "Reps de una serie: 10 reps")
        if bodyweight && weight == 0 { return repsText }
        let mass = pair && weight > 0
            ? pairMass(weight)
            : Self.mass(weight, bodyweight: bodyweight)
        return String(localized: "\(mass) · \(repsText)", comment: "Peso y reps de una serie: 15 kg · 10 reps")
    }

    /// Lo que sigue y todavía no tiene peso: «8 reps · elige el peso», nunca «0 kg».
    static func upcomingLoad(weight: Double, reps: Int, pair: Bool, bodyweight: Bool, missing: Bool) -> String {
        guard missing else { return load(weight: weight, reps: reps, pair: pair, bodyweight: bodyweight) }
        return "\(String(localized: "\(reps) reps", comment: "Reps de una serie: 10 reps")) · \(chooseWeight)"
    }
    static var chooseWeight: String { String(localized: "elige el peso", comment: "Después de las reps de lo que sigue, si aún no tiene peso: 8 reps · elige el peso") }

    /// "34 kg", "75 lb", "+10 kg" o, con ayuda de la máquina, «ayuda 25 kg» (`BodyLoadFormat`).
    static func mass(_ value: Double, bodyweight: Bool) -> String {
        if bodyweight && value == 0 { return ownWeight }
        return MassText.load(value, bodyweight: bodyweight) ?? MassText.string(value)
    }

    /// "2:00".
    static func clock(_ seconds: TimeInterval) -> String {
        CenitFormat.minutesSeconds(.seconds(max(0, seconds.rounded())))
    }

    /// "60 s".
    static func seconds(_ value: Int) -> String {
        String(localized: "\(value) s", comment: "Segundos de una serie por tiempo")
    }

    /// Una serie por tiempo con peso ("peso y tiempo"): "45 s con 32 kg"; sin peso, "45 s".
    static func timed(_ value: Int, weight: Double) -> String {
        guard weight > 0 else { return seconds(value) }
        return String(localized: "\(seconds(value)) con \(mass(weight, bodyweight: false))", comment: "Serie por tiempo con peso: 45 s con 32 kg")
    }

    /// El peso de la serie como va en el número grande: "34", "+10", "25→15" o "60" (segundos).
    static func bigWeight(_ spec: SetSpec, weight: Double, bodyweight: Bool) -> String {
        if spec.kind.isTimed { return (spec.seconds ?? Int(weight)).formatted() }
        if spec.kind == .drop, !spec.dropWeights.isEmpty {
            let steps = ([weight] + spec.dropWeights).map { Self.weight($0, bodyweight: bodyweight) }
            return steps.joined(separator: "→")
        }
        return Self.weight(weight, bodyweight: bodyweight)
    }

    /// Unilateral (T4-B): "20 × 10 por lado" si fue de los dos lados, o el lado que se hizo.
    static func perSide(_ text: String, side: SetSide = .both) -> String {
        switch side {
        case .both: String(localized: "\(text) por lado", comment: "Peso por reps de cada lado: 20 × 10 por lado")
        case .left: String(localized: "\(text) · solo izquierdo", comment: "Una unilateral de un solo lado")
        case .right: String(localized: "\(text) · solo derecho", comment: "Una unilateral de un solo lado")
        }
    }

    /// Etiqueta compacta de una serie bajo su punto: "34×10", "+5×6", "60 s", "20×10 ×2" (por lado), "25→15×12".
    static func compact(_ spec: SetSpec, performance: SetPerformance? = nil, seconds: Int? = nil, side: SetSide? = nil,
                        bodyweight: Bool, pendingWeight: Bool = false) -> String {
        // «34 × 10» con espacios finos (U+202F): se lee como «34 × 10» del número grande y del historial, y cabe en la columna
        // del punto (antes «34×10»).
        if spec.kind.isTimed { return Self.seconds(seconds ?? spec.seconds ?? 0) }
        let missing = pendingWeight && performance == nil && !bodyweight && spec.kind.isWorking && spec.weight == 0
        let w = missing ? "–" : bigWeight(spec, weight: performance?.weight ?? spec.weight, bodyweight: bodyweight)
        let reps = performance?.reps ?? spec.reps ?? 0
        if spec.kind == .unilateral {
            // Hecha de un solo lado, dice cuál.
            switch side ?? spec.side {
            case .left: return String(localized: "\(w)\u{202F}×\u{202F}\(reps) izq.", comment: "Serie por lado, compacta: solo el izquierdo")
            case .right: return String(localized: "\(w)\u{202F}×\u{202F}\(reps) der.", comment: "Serie por lado, compacta: solo el derecho")
            case .both: return String(localized: "\(w)\u{202F}×\u{202F}\(reps) ×2", comment: "Serie por lado, compacta: de los dos lados")
            }
        }
        if spec.kind == .failure || spec.kind == .amrap { return String(localized: "\(w)\u{202F}×\u{202F}\(reps)+", comment: "Serie al fallo, compacta") }
        return String(localized: "\(w)\u{202F}×\u{202F}\(reps)", comment: "Peso por reps, compacto")
    }

    // MARK: Discos por lado

    /// En la unidad de los discos del gimnasio.
    static func plates(_ loading: PlateLoading, unit: MassUnit) -> String {
        let list = loading.perSide.map { MassText.nativeNumber($0) }.joined(separator: " + ")
        if loading.perSide.isEmpty {
            return String(localized: "Solo la barra", comment: "Discos por lado: sin discos, la barra sola")
        }
        if loading.isExact {
            let side = MassText.native(loading.perSide.reduce(0, +), unit: unit)
            return String(localized: "\(list) = \(side) · la barra no cuenta",
                          comment: "Discos de un lado de la barra y su suma: 25 + 25 + 1.25 = 51.25 kg; el peso no cuenta la barra")
        }
        return String(localized: "No sale exacto · lo más cercano es \(MassText.native(loading.total, unit: unit)): \(list) por lado",
                      comment: "Discos por lado cuando el peso no se arma con los discos del gimnasio")
    }

    // MARK: Cabecera

    /// "+5 s" / "−5 s": los botones del teclado en una serie por tiempo (T1-B).
    static func secondsStep(_ value: Int) -> String {
        String(localized: "\(value >= 0 ? "+" : "−")\(abs(value)) s", comment: "Botón del teclado: cinco segundos más o menos")
    }

    /// "Última serie del entrenamiento" y, si hubo series saltadas, "· quedan 2 sin hacer".
    @MainActor static func lastSet(_ model: SessionModel) -> String? {
        guard model.isLastSet else { return nil }
        let skipped = model.skippedCount
        return skipped > 0
            ? String(localized: "Última serie del entrenamiento · quedan \(skipped) sin hacer", comment: "Bajo el nombre, en la última serie, con series saltadas")
            : String(localized: "Última serie del entrenamiento", comment: "Bajo el nombre, en la última serie")
    }

    /// La marca anterior se lee debajo de «Récord posible».
    static func recordBefore(_ previous: SetPerformance, bodyweight: Bool, pair: Bool = false) -> String {
        let performance = FinText.performance(previous, bodyweight: bodyweight, pair: pair)
        let grouped = performance.replacingOccurrences(of: " ", with: "\u{00A0}")
        return String(localized: "Marca anterior · \(grouped)", comment: "Bajo el aviso de un récord posible durante la serie")
    }

    /// "Drop: tramo 2 de 3" (T3-B), solo en un drop con tramos.
    @MainActor static func dropSegment(_ model: SessionModel) -> String? {
        guard let spec = model.currentSpec, spec.kind == .drop, spec.segmentCount > 1 else { return nil }
        return String(localized: "drop: tramo \(model.session.currentSegment + 1) de \(spec.segmentCount)",
                      comment: "Bajo el nombre del ejercicio, en un drop")
    }


    /// "Ejercicio 2 de 5 · serie 1 de 3". En una superserie es la misma frase: la placa ya dice "Superserie · alterna sin
    /// descanso" arriba (se marca una vez) y así la línea cabe en un renglón. "Serie 2 de 3": la línea de contexto bajo el
    /// nombre. Cuenta solo las series de trabajo (corrida de entrenar: con dos calentamientos, la primera de trabajo decía
    /// "Serie 3 de 6"). En un calentamiento no va: la pista de la placa ya dice "Calentamiento 1 de 2".
    static func setPosition(_ p: SessionPosition) -> String? {
        guard let working = p.workingSet else { return nil }
        return String(localized: "Serie \(working) de \(p.workingSetCount)")
    }

    static func position(_ p: SessionPosition) -> String {
        String(localized: "Ejercicio \(p.block) de \(p.blockCount) · serie \(p.workingSet ?? p.set) de \(p.workingSetCount)")
    }

    // MARK: Descanso

    /// La cápsula del descanso: "Auto", "2:00", "Manual", "Pulso −30 % · mín. 2:00".
    static func restChip(_ setting: RestSetting, minimum: Int) -> String {
        let min = clock(TimeInterval(minimum))
        switch setting {
        case .automatic: return String(localized: "Auto", comment: "Descanso automático")
        case .fixed(let seconds): return clock(TimeInterval(seconds))
        case .manual: return String(localized: "Manual", comment: "Descanso manual")
        case .heartRateBelow(let bpm): return String(localized: "Pulso \(bpm) · mín. \(min)")
        case .heartRateRecovery(let drop): return String(localized: "Pulso −\(CenitFormat.percent(drop)) · mín. \(min)")
        case .heartRateZone(let zone): return String(localized: "Pulso zona \(zone) · mín. \(min)")
        }
    }

    // MARK: Qué sigue

    /// "Después descansas 2:00 y haces la serie 2", "… y pasas a elevaciones laterales", "Con esta terminas".
    static func next(_ step: NextStep) -> String {
        switch step {
        case .finish:
            return String(localized: "Con esta terminas")
        case .dropNoRest(let weight):
            return String(localized: "Sigue el drop a \(MassText.string(weight)), sin descanso")
        case .supersetNoRest(let next):
            return String(localized: "Sigue \(upcomingName(next)), sin descanso")
        case .rest(let plan, let then):
            if let seconds = plan.displaySeconds {
                let time = clock(TimeInterval(seconds))
                switch then {
                case .set(_, let number, _, .warmup): return String(localized: "Después descansas \(time) y haces el calentamiento \(number)")
                case .set(_, let number, _, _): return String(localized: "Después descansas \(time) y haces la serie \(number)")
                case .exercise: return String(localized: "Después descansas \(time) y pasas a \(upcomingName(then))")
                }
            }
            switch then {
            case .set(_, let number, _, .warmup): return String(localized: "Después descansas lo que quieras y haces el calentamiento \(number)")
            case .set(_, let number, _, _): return String(localized: "Después descansas lo que quieras y haces la serie \(number)")
            case .exercise: return String(localized: "Después descansas lo que quieras y pasas a \(upcomingName(then))")
            }
        }
    }

    /// Mientras se descansa: "Lista la serie 3 en cuanto baje tu pulso" o "Al terminar haces la serie 3".
    static func whileResting(_ rest: RestRun) -> String {
        let heartRate: Bool = if case .heartRate = rest.plan { true } else { false }
        switch rest.then {
        case .set(_, let number, _, .warmup):
            return heartRate ? String(localized: "Después: calentamiento \(number), cuando baje tu pulso")
                : String(localized: "Después: calentamiento \(number)")
        case .set(_, let number, _, _):
            return heartRate ? String(localized: "Después: serie \(number), cuando baje tu pulso")
                : String(localized: "Después: serie \(number)")
        case .exercise:
            return heartRate ? String(localized: "Después: \(upcomingName(rest.then)), cuando baje tu pulso")
                : String(localized: "Después: \(upcomingName(rest.then))")
        }
    }

    /// Mientras se pregunta el esfuerzo: "Quedan 1:48 · al terminar haces la serie 2" o "Llevas 0:40 de descanso".
    static func restLeft(_ rest: RestRun, status: RestStatus?, elapsed: TimeInterval) -> String {
        guard let remaining = status?.remaining else {
            return String(localized: "Llevas \(clock(elapsed)) de descanso")
        }
        let then: String = switch rest.then {
        case .set(_, let number, _, .warmup): String(localized: "luego el calentamiento \(number)")
        case .set(_, let number, _, _): String(localized: "luego la serie \(number)")
        case .exercise: String(localized: "luego \(upcomingName(rest.then))")
        }
        return String(localized: "Quedan \(clock(remaining)) · \(then)", comment: "Descanso: tiempo que falta y lo que sigue")
    }

    /// Nombre del ejercicio que sigue, en minúsculas dentro de la frase ("pasas a fondos").
    static func upcomingName(_ upcoming: Upcoming) -> String {
        switch upcoming {
        case .set: return ""
        case .exercise(_, _, let name): return name.inSentence
        }
    }

    // MARK: Pista de la placa

    /// "La vez pasada 32 × 10 · **sube 2 kg**". Lo marcado en negritas va en el color del tipo. `timed`: la serie es por
    /// tiempo (la plancha): la primera vez no se elige peso. `carried`: ya hay una serie de hoy y su peso sigue en esta.
    /// `draft`: lo que hay en la placa ahora (peso y reps). Si no es lo propuesto, la pista compara con lo que de verdad vas
    /// a hacer, exacto, sin redondear.
    static func hint(_ info: ExerciseInfo?, timed: Bool = false, previous: SetPerformance? = nil,
                     draft: (weight: Double, reps: Int)? = nil, pair: Bool? = nil) -> AttributedString {
        // Con dos mancuernas, igual que la placa: "2× 32 kg · 10 reps".
        let pair = pair ?? info?.isPair ?? false
        // Por tiempo (T1-B): "La vez pasada 45 s · igual", con el mayor tiempo de la última vez.
        if timed, let seconds = info?.lastSeconds {
            return AttributedString(localized: "La vez pasada \(Self.seconds(seconds)) · **igual**")
        }
        guard let info, let last = info.lastTime else {
            // Desde la serie 2, lo que hiciste en la anterior, con sus números.
            if let previous, !timed {
                let done = FinText.performance(previous, bodyweight: false, pair: pair)
                return AttributedString(localized: "Primera vez · tu serie anterior: **\(done)**")
            }
            if timed { return AttributedString(localized: "Primera vez: **aguanta con buena forma**") }
            if info?.isBodyweight == true { return AttributedString(localized: "Primera vez: **a tu ritmo, con buena forma**") }
            return AttributedString(localized: "Primera vez: **elige un peso cómodo**")
        }
        let lastText = FinText.performance(last, bodyweight: info.isBodyweight, pair: pair)
        if let draft, draft.weight != (info.proposal?.weight ?? last.weight) || draft.reps != (info.proposal?.reps ?? last.reps) {
            let delta = Weight.clean(draft.weight - last.weight)
            if delta > 0 {
                return AttributedString(localized: "La vez pasada \(lastText) · **sube \(mass(delta, bodyweight: false))**")
            }
            if delta < 0 {
                return AttributedString(localized: "La vez pasada \(lastText) · **baja \(mass(-delta, bodyweight: false))**")
            }
            if draft.reps > last.reps {
                return AttributedString(localized: "La vez pasada \(lastText) · **+\(draft.reps - last.reps) reps**")
            }
            if draft.reps < last.reps {
                return AttributedString(localized: "La vez pasada \(lastText) · **−\(last.reps - draft.reps) reps**")
            }
            return AttributedString(localized: "La vez pasada \(lastText) · **igual**")
        }
        guard let proposal = info.proposal else {
            return AttributedString(localized: "La vez pasada \(lastText) · **igual**")
        }
        switch proposal.change {
        case .increase:
            return AttributedString(localized: "La vez pasada \(lastText) · **sube \(mass(abs(proposal.delta), bodyweight: false))**")
        case .decrease:
            return AttributedString(localized: "La vez pasada \(lastText) · **baja \(mass(abs(proposal.delta), bodyweight: false))**")
        case .hold:
            return AttributedString(localized: "La vez pasada \(lastText) · **igual**")
        case .addReps:
            let more = max(1, proposal.reps - last.reps)
            return AttributedString(localized: "La vez pasada \(lastText) · **+\(more) reps**")
        }
    }

    /// Hacia dónde va hoy contra la vez pasada.
    enum Trend { case up, same, down }

    static func trend(_ info: ExerciseInfo?, timed: Bool = false, draft: (weight: Double, reps: Int)? = nil) -> Trend {
        guard !timed, let last = info?.lastTime else { return .same }
        let weight = Weight.clean((draft?.weight ?? info?.proposal?.weight ?? last.weight) - last.weight)
        let reps = (draft?.reps ?? info?.proposal?.reps ?? last.reps) - last.reps
        let change = weight != 0 ? weight : Double(reps)
        return change > 0 ? .up : change < 0 ? .down : .same
    }

    /// Lo que hiciste la vez pasada, solo: «2× 32 kg · 10 reps». Nil: la primera vez.
    static func lastDone(_ info: ExerciseInfo?, timed: Bool = false, pair: Bool? = nil) -> String? {
        if timed { return info?.lastSeconds.map(seconds) }
        guard let info, let last = info.lastTime else { return nil }
        return load(weight: last.weight, reps: last.reps, pair: pair ?? info.isPair, bodyweight: info.isBodyweight)
    }

    /// Lo que cambia, sacado de la pista (lo marcado en negritas) y con mayúscula: «Sube 2 kg», «Igual», «+1 reps».
    static func change(in hint: AttributedString) -> String {
        let marked = hint.runs.filter { $0.inlinePresentationIntent?.contains(.stronglyEmphasized) == true }
            .map { String(hint[$0.range].characters) }.joined()
        return marked.prefix(1).uppercased() + marked.dropFirst()
    }

    /// Pinta lo marcado en negritas con un color (por ejemplo, el del tipo).
    static func tinted(_ text: AttributedString, _ color: Color) -> AttributedString {
        var result = text
        for run in result.runs where run.inlinePresentationIntent?.contains(.stronglyEmphasized) == true {
            result[run.range].foregroundColor = color
        }
        return result
    }

    // MARK: Botón principal

    /// El ícono del botón principal: una flama al calentar, adelantar al saltar el descanso; los demás, sin ícono.
    @MainActor static func primaryIcon(model: SessionModel) -> String? {
        if model.isPaused { return nil }
        if model.isResting, model.current == nil { return "forward.end.fill" }
        if model.isResting { return "forward.end.fill" }
        if model.currentSpec?.kind == .warmup, !model.primaryOpensKeypad { return "flame.fill" }
        return nil
    }

    /// En el descanso, "Saltar descanso" va abajo del principal (que marca la serie que sigue).
    @MainActor static func showsSkipRest(model: SessionModel) -> Bool {
        model.isResting && !model.isPaused && model.current != nil
    }

    /// Lo mismo que `primary` cuando no cabe: en el descanso, «Saltar descanso» sin la serie.
    @MainActor static func primaryShort(model: SessionModel) -> String {
        if model.isResting, !model.isPaused, model.current != nil { return String(localized: "Saltar descanso") }
        if !model.isPaused, !model.isResting, !model.primaryOpensKeypad,
           let spec = model.currentSpec, spec.kind != .warmup {
            return model.finishesNow ? String(localized: "Hecha y terminar") : String(localized: "Hecha")
        }
        return primary(model: model)
    }

    @MainActor static func primary(model: SessionModel) -> String {
        if model.isPaused { return String(localized: "Reanudar") }
        if model.isResting, model.current == nil { return String(localized: "Saltar descanso") }
        // En el descanso no hay serie que marcar; el principal empieza la que sigue. Dice lo que hace, saltar el descanso, y
        // a qué serie lleva.
        if model.isResting, let ref = model.current { return String(localized: "Saltar descanso · serie \(model.setNumber(ref))") }
        guard let spec = model.currentSpec, let ex = model.currentExercise else { return String(localized: "Terminar sesión") }
        if model.primaryOpensKeypad { return String(localized: "Elige el peso") }
        let bodyweight = model.info(for: ex)?.isBodyweight ?? false
        if spec.kind == .warmup { return String(localized: "Hecho el calentamiento") }
        // El último toque del entrenamiento dice que termina ("Hecha y terminar · 25 × 12").
        let last = model.finishesNow
        // Por tiempo, los segundos de la placa (se tocan para cambiarlos, T1-B); en un drop, el tramo que toca (T3-B).
        if spec.kind.isTimed {
            let shown = model.stopwatchSeconds ?? Int(model.draftWeight.rounded())
            let time = timed(shown, weight: model.weighsTimed ? model.draftLoad : 0)
            return last ? String(localized: "Hecha y terminar · \(time)") : String(localized: "Hecha · \(time)")
        }
        // Como la placa y «La vez pasada», siempre con su unidad: «100 kg · 6 reps», «2× 34 kg · 10 reps» (el peso de cada
        // mancuerna; el registro sigue siendo individual). Por lado, el lado.
        let pair = PairedDumbbells.shows(in: spec.kind, key: ex.exerciseID) && model.info(for: ex)?.isPair == true
        let load = load(weight: model.draftWeight, reps: model.draftReps, pair: pair, bodyweight: bodyweight)
        let line = spec.kind == .unilateral ? perSide(load, side: model.draftSide) : load
        return last ? String(localized: "Hecha y terminar · \(line)") : String(localized: "Hecha · \(line)")
    }

    /// Solo en pantalla. Los datos guardados, compartidos y leídos por VoiceOver no cambian.
    static func keepingUnits(_ text: String) -> String {
        text.replacingOccurrences(of: #"(?<=[0-9]) (?=(?:kg|lb|lbs|reps?|s|min|lpm|bpm|kcal|t)\b)"#,
                                  with: "\u{a0}", options: .regularExpression)
            .replacingOccurrences(of: "2× ", with: "2×\u{a0}")
    }

    // MARK: Filas plegadas

    /// La línea de una fila plegada: "4 × 100 kg · **récord**", "3 × 15 · 12 kg", "Saltado hoy". Lo marcado en negritas
    /// (el récord) lo pinta la fila de dorado (`CenitColor.Topic.record`), como en el Fin y en Historial.
    static func foldedSubtitle(exercise: SessionExercise, info: ExerciseInfo?, done: Bool, skipped: Bool, record: Bool) -> AttributedString {
        if skipped { return AttributedString(localized: "Saltado hoy") }
        let working = exercise.sets.filter(\.kind.isWorking)
        guard let first = working.first else { return AttributedString() }
        let count = working.count
        let bodyweight = info?.isBodyweight ?? false
        if first.kind.isTimed {
            return AttributedString(localized: "\(count) × \(keepingUnits(seconds(first.seconds ?? 0)))")
        }
        if info?.isFirstTime == true {
            return done ? AttributedString(localized: "\(count) series · primera vez")
                : AttributedString(String(localized: "Primera vez · \(count) × \(first.reps ?? 0)").replacingOccurrences(of: " × ", with: " × "))
        }
        let showPair = info?.isPair == true && first.weight > 0 && PairedDumbbells.shows(in: first.kind, key: exercise.exerciseID)
        let shownMass = keepingUnits(showPair ? pairMass(first.weight) : mass(first.weight, bodyweight: bodyweight))
        if done {
            if showPair {
                return record ? AttributedString(localized: "\(count) series · \(shownMass) · **récord**")
                    : AttributedString(localized: "\(count) series · \(shownMass)")
            }
            if record { return AttributedString(localized: "\(count) × \(shownMass) · **récord**") }
            let line = String(localized: "\(count) × \(shownMass)")
            return AttributedString(first.kind == .unilateral ? perSide(line) : line)
        }
        let line = String(localized: "\(count) × \(first.reps ?? 0) · \(!bodyweight && first.weight <= 0 ? chooseWeight : shownMass)")
        return AttributedString((first.kind == .unilateral ? perSide(line) : line).replacingOccurrences(of: " × ", with: " × "))
    }

    // MARK: Esfuerzo

    static func effortName(_ level: EffortLevel) -> String {
        switch level {
        case .easy: String(localized: "Fácil")
        case .good: String(localized: "Bien")
        case .hard: String(localized: "Duro")
        case .veryHard: String(localized: "Muy duro")
        case .maxEffort: String(localized: "Al límite")
        }
    }

    static func reserve(_ level: EffortLevel) -> String {
        level == .easy ? "4+" : level.repsInReserve.formatted()
    }

    static func effortAccessibility(_ level: EffortLevel) -> String {
        String(localized: "\(effortName(level)), esfuerzo \(Int(level.rpe)) de 10, \(reserve(level)) en reserva")
    }

    static func effortCaption(_ level: EffortLevel?) -> String {
        guard let level else { return String(localized: "Opcional. Toca la barra que se parezca a cómo te sentiste.") }
        return String(localized: "Esfuerzo \(Int(level.rpe)) de 10 · \(reserve(level)) en reserva. La próxima vez lo uso para tu peso.")
    }

    // MARK: Quién contó la serie (Agregados v1)

    /// "34 × 9" con espacios que no se parten: el aviso nunca deja "× 9" solo en otro renglón.
    static func unbreakablePerformance(_ p: SetPerformance, bodyweight: Bool) -> String {
        String(localized: "\(weight(p.weight, bodyweight: bodyweight)) × \(p.reps)", comment: "Peso por reps")
            .replacingOccurrences(of: " ", with: "\u{00A0}")
    }

    /// "Tu reloj contó la serie 2 · 34 × 9": el aviso de la sesión cuando la serie la marcó el reloj.
    static func watchCounted(set number: Int, performance: SetPerformance, bodyweight: Bool) -> String {
        String(localized: "Tu reloj contó la serie \(number) · \(unbreakablePerformance(performance, bodyweight: bodyweight))",
               comment: "Aviso de la sesión: el Apple Watch marcó la serie; el botón dice Corregir")
    }

    /// "34 kilos" o "75 libras", para VoiceOver.
    static func spokenMass(_ kilograms: Double, bodyweight: Bool) -> String {
        let number = weight(kilograms, bodyweight: bodyweight)
        return WeightDisplay.unit == .pounds
            ? String(localized: "\(number) libras", comment: "Peso dicho por VoiceOver")
            : String(localized: "\(number) kilos", comment: "Peso dicho por VoiceOver")
    }

    /// "Serie 2, 34 kilos por 9, la contó tu reloj, sin revisar".
    static func watchDotAccessibility(set number: Int, performance: SetPerformance, bodyweight: Bool) -> String {
        String(localized: "Serie \(number), \(spokenMass(performance.weight, bodyweight: bodyweight)) por \(performance.reps), la contó tu reloj, sin revisar",
               comment: "VoiceOver del punto de una serie que contó el reloj")
    }

    /// "La contó tu reloj: 9 reps · revísala": el subtítulo de "Editar una serie hecha".
    static func watchReview(reps: Int) -> String {
        String(localized: "La contó tu reloj: \(reps) reps · revísala", comment: "Editar una serie que contó el reloj")
    }

    /// "Eran 10": el atajo de una rep más o menos (`WatchRepAlternative`).
    static func watchAlternative(_ reps: Int) -> String {
        String(localized: "Eran \(reps)", comment: "Atajo: la serie del reloj tenía estas reps")
    }

    // MARK: Regla de peso

    static func rulerCaption(_ kind: LoadKind, assisted: Bool = false) -> String {
        let step = MassText.number(kind.step)
        if assisted { return String(localized: "Ayuda de la máquina · paso de \(MassText.string(kind.step))") }
        return switch kind {
        case .dumbbells: String(localized: "Desliza o toca · mancuernas de \(step) en \(step)")
        case .barbell: String(localized: "Desliza o toca · barra de \(step) en \(step)")
        case .cable: String(localized: "Desliza o toca · polea de \(step) en \(step)")
        case .machine: String(localized: "Desliza o toca · máquina de \(step) en \(step)")
        case .bodyweight: String(localized: "Desliza o toca · lastre de \(step) en \(step)")
        }
    }
}

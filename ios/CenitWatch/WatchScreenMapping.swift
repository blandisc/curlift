import Foundation
import CenitCore
import CenitDesign
import CenitMotion

/// De los datos de la sesión (`WatchSetDisplay`, `RepsPrompt`) a lo que dibuja cada pantalla (`WatchScreenContent`),
/// con los textos del catálogo del reloj (`WatchText`).
enum WatchScreens {
    /// Debug (`-cenitRelojDemo descanso-record`): el récord se queda en el descanso para capturarlo.
    nonisolated(unsafe) static var holdsRecord = false

    // MARK: Las cuatro pantallas

    /// En serie. Sin iPhone, arriba "Sin iPhone 2/5" y abajo del número lo que falta por mandar.
    /// - `marked`: "Hecha" recién tocada: el punto lleno y "✓ Serie 3".
    /// - `editingWeight`: la corona moviendo el peso, en kilos.
    /// - `countsOff`: el reloj ya no cuenta reps en este ejercicio.
    /// - `reduced`: la muñeca abajo: el tiempo en minutos.
    /// - `notice`: lo que importa del iPhone: "Se guarda en tu reloj" una vez al perderlo, o "Sin conexión" si se cayó la
    /// conexión con él. Sin aviso, la pantalla es igual con y sin iPhone.
    /// - `heartRate`: el pulso chico junto a la etiqueta.
    /// - `timedStart`: serie por tiempo: el 3-2-1 empezó aquí; después la cuenta y los últimos 3 s en grande.
    /// - `records`: las series récord de la sesión (su tramo del riel queda en oro).
    static func working(_ d: WatchSetDisplay, now: Date, notice: Notice? = nil, marked: WorkoutManager.Marked? = nil,
                        editingWeight: Double? = nil, countsOff: Bool = false, reduced: Bool = false,
                        heartRate: Double? = nil, timedStart: Date? = nil, records: Set<SetRef> = []) -> WatchScreenContent {
        let d = marked?.display ?? d
        let elapsed = reduced ? minutes(d.elapsed(at: now)) : clock(d.elapsed(at: now))
        var load = d
        if let editingWeight { load.load.weight = editingWeight }
        var content = WatchScreenContent(
            top: top(d),
            corner: .time(elapsed), line: d.exercise, big: big(load, editing: editingWeight != nil), unit: unit(load),
            caption: lastTime(load), primary: WatchText.done, bigAccessibility: loadAccessibility(load),
            cornerAccessibility: WatchText.sessionTime(elapsed),
            accessoryAccessibility: progress(d))
        content.topDetail = topDetail(d)
        shoulder(&content, load, editing: editingWeight != nil)
        content.tag = tag(load)
        content.rail = rail(d, records: records)
        // El riel dice «serie 3 de 4»; en pantalla ya no se escribe, VoiceOver lo lee con el ejercicio.
        content.railAccessibility = WatchText.set(d.setNumber, of: d.setCount)
        // «· 2 de 3» en gris junto al título (lo primero que se quita si no cabe).
        content.titleDetail = WatchText.countOf(d.setNumber, d.setCount)
        content.focus = .set
        if d.kind == .warmup {
            content.tone = .muted
            content.topTone = .secondary
            content.railTone = .muted
            content.tag = nil
        }
        if d.clockPausedAt != nil { content.railTone = .muted }
        // Un aviso toma el lugar del ejercicio, en blanco (sin ámbar), con su símbolo; a los 3 s vuelve el ejercicio y
        // el aviso queda como ese símbolo junto a «2 de 3» (`settled`, en `WatchWorkingScreen`).
        if let notice {
            content.caption = notice.text
            content.notice = notice.text
            content.noticeIcon = notice.symbol
            content.noticeBadge = notice.symbol
            content.captionTone = .review
            content.tag = nil
        } else if d.recordPossible == true, d.seconds == nil {
            // El oro de los récords, como en la placa del iPhone: el peso y el aviso en oro.
            content.caption = d.lastTime.map { WatchText.recordPossible(before: Self.load($0, d.unit)) }
                ?? WatchText.recordPossible
            // Lo que hay que superar va en el título (en la serie no hay renglón de abajo): «Récord posible · antes 34 kg × 10».
            content.notice = content.caption
            content.noticeIcon = WatchMetrics.recordSymbol
            content.noticeBadge = WatchMetrics.recordSymbol
            content.captionTone = .record
            content.tag = nil
        } else if countsOff, d.seconds == nil {
            content.caption = WatchText.onlyEnd
            content.notice = WatchText.onlyEnd
            content.noticeIcon = WatchMetrics.onlyEndSymbol
            content.noticeBadge = WatchMetrics.onlyEndSymbol
            content.captionTone = .review
            content.tag = nil
        }
        if d.needsWeight == true, editingWeight == nil {
            // Sin carga previa no se dice «0 kg» como si fuera un dato: falta elegir el peso.
            content.big = WatchText.noReading
            content.caption = WatchText.chooseWeight
            content.notice = WatchText.chooseWeight
            content.noticeIcon = nil
            content.noticeBadge = nil
            content.captionTone = .review
            content.crownActive = true
            content.tag = nil
        }
        if editingWeight != nil {
            content.tone = .accent
            content.crownActive = true
            content.caption = WatchText.crownWeight
            content.notice = WatchText.crownWeight
            content.noticeIcon = nil
            content.noticeBadge = nil
            content.captionTone = .secondary
            content.tag = nil
        }
        // El tipo de serie toma el título, como «Lado izquierdo» («Calentamiento · 1 de 2», «Al fallo», «AMRAP»…).
        if content.notice == nil, let kind = kindTitle(d) {
            content.notice = kind
            content.noticeIcon = nil
            content.captionTone = d.kind == .warmup ? .secondary : .accent
            if d.kind == .warmup { content.titleDetail = nil }
        }
        // Con la muñeca abajo también (la pantalla se redibuja menos, pero el pulso no se esconde).
        content.headerPulse = heartRate.map { Int($0.rounded()) }
        content.showsPulse = true
        // el botón dice lo que hace en un drop, en un lado y en una superserie.
        if let weights = d.dropWeights, let step = d.dropStep, weights.indices.contains(step + 1) {
            content.primary = WatchText.dropTo("\(weight(weights[step + 1], d.unit)) \(massUnit(d.unit).symbol)")
            content.caption = weights.map { weight($0, d.unit) }.joined(separator: " → ")
            content.notice = content.caption
            // El tramo de ahora en el color del tipo.
            content.noticeParts = weights.map { weight($0, d.unit) }
            content.noticeCurrent = step
            content.noticeIcon = nil
            content.noticeBadge = nil
            content.captionTone = .secondary
            content.tag = nil
        } else if let side = d.side.flatMap(SetSide.init(rawValue:)), side != .both {
            content.primary = side == .left ? WatchText.leftDone : WatchText.rightDone
            content.caption = side == .left ? WatchText.leftSide : WatchText.rightSide
            content.notice = content.caption
            content.noticeIcon = nil
            content.noticeBadge = nil
            content.captionTone = .accent
            content.tag = nil
        }
        if let superset = d.superset {
            content.top = WatchText.glued("\(superset.label) · ") + content.top
            // «A1 · Press banca» en el título.
            content.line = WatchText.glued("\(superset.label) · \(d.exercise)")
            if let next = superset.next { content.primary = WatchText.doneTo(next) }
        }
        if let seconds = d.seconds {
            // La serie por tiempo (3-2-1 y su cuenta) se queda con su letra de siempre.
            content.focus = nil
            if let timedStart {
                let lead = WorkoutManager.timedLeadIn - now.timeIntervalSince(timedStart)
                // En la preparación se cancela. Iniciada la serie, tocar registra el tiempo real.
                content.primary = lead >= 0 ? WatchText.cancelTimer : WatchText.logTimer
                content.primaryAccessibility = content.primary
                if lead > 0 {
                    // El 3-2-1.
                    content.top = WatchText.getReady
                    content.topDetail = nil
                    content.big = "\(Int(lead.rounded(.up)))"
                    content.unit = WatchText.of(clock(TimeInterval(seconds)))
                    content.layout = .centered
                    content.tone = .accent
                    content.rail = .remaining(lead / WorkoutManager.timedLeadIn)
                    content.caption = nil
                    content.ticks = true
                } else {
                    let left = max(0, Double(seconds) + lead)
                    content.big = left <= 3 ? "\(Int(left.rounded(.up)))" : clock(left.rounded(.up))
                    let total = clock(TimeInterval(seconds))
                    content.unit = reduced ? WatchText.of(total) : "\(clock(min(Double(seconds), -lead))) / \(total)"
                    content.layout = .centered
                    // Los últimos 3 s, en grande y en el color del tipo.
                    content.tone = left <= 3 ? .accent : .label
                    content.rail = .remaining(left / Double(max(seconds, 1)))
                    content.caption = nil
                    // Con la muñeca abajo la cuenta la lleva el sistema (la pantalla se redibuja cada minuto).
                    let runs = timedStart.addingTimeInterval(WorkoutManager.timedLeadIn)
                    if reduced { content.countdown = runs...runs.addingTimeInterval(TimeInterval(seconds)) }
                }
                content.bigAccessibility = lead > 0 ? content.big
                    : WatchText.glued("\(content.big) \(WatchText.of(clock(TimeInterval(seconds))))")
            } else {
                content.primary = WatchText.start
            }
        }
        if let marked {
            content.primary = WatchText.marked(marked.setNumber)
            content.primaryMarked = true
        }
        return content
    }

    /// Una sesión muy corta: «¿Guardar en Salud?» sobre «0:40», con «Descartar» · «Guardar» (el mismo verbo que el enlace
    /// del final y su pregunta). Sin permiso de Salud, «¿Guardar en Cénit?».
    static func shortSession(seconds: TimeInterval, healthDenied: Bool = false) -> WatchScreenContent {
        var content = WatchScreenContent(top: WatchText.finished,
                                         line: healthDenied ? WatchText.saveShortCenitQuestion : WatchText.saveShortQuestion,
                                         big: clock(seconds), unit: "", primary: WatchText.save,
                                         secondary: WatchText.discard)
        content.evenButtons = true
        content.secondaryIsDestructive = true
        content.topTone = .accent
        return content
    }

    /// La pausa: el tiempo quieto, lo hecho y «Seguir entrenando» (doble toque); «Terminar» abajo.
    static func paused(_ d: WatchSetDisplay, now: Date, records: Set<SetRef> = [], heartRate: Double? = nil) -> WatchScreenContent {
        let elapsed = clock(d.elapsed(at: now))
        var content = WatchScreenContent(top: WatchText.paused, line: d.exercise, big: elapsed,
                                         unit: WatchText.setsSoFar(d.setsProgress?.done ?? 0, of: d.setsProgress?.total ?? 0),
                                         primary: WatchText.keepTraining, bigAccessibility: WatchText.sessionTime(elapsed))
        content.layout = .centered
        content.topTone = .secondary
        content.tone = .muted
        content.rail = rail(d, records: records)
        content.railTone = .muted
        content.destructive = WatchText.finish
        content.focus = .pause
        // El pulso también en la pausa.
        content.headerPulse = heartRate.map { Int($0.rounded()) }
        content.showsPulse = true
        return content
    }

    /// Lo que importa del iPhone a media serie.
    enum Notice: Hashable {
        case savedOnWatch, unreachable
        /// Sin permiso de Salud (los primeros segundos).
        case healthDenied
        /// Otra app tomó Salud; sigue la sesión del iPhone; «Otra serie».
        case healthStopped, followsPhone, setAdded
        var text: String {
            switch self {
            case .savedOnWatch: WatchText.savedOnWatch
            case .unreachable: WatchText.phoneUnreachable
            case .healthDenied: WatchText.noHealthPermission
            case .healthStopped: WatchText.healthStopped
            case .followsPhone: WatchText.followsPhone
            case .setAdded: WatchText.setAdded
            }
        }
        /// Cada aviso con su símbolo, los del iPhone con `iphone.slash`; es lo que queda junto a «2 de 3» cuando
        /// vuelve el ejercicio.
        var symbol: String {
            switch self {
            case .savedOnWatch, .unreachable, .followsPhone: WatchMetrics.phoneNoticeSymbol
            case .healthDenied, .healthStopped: WatchMetrics.healthOffSymbol
            case .setAdded: WatchMetrics.setAddedSymbol
            }
        }
    }

    /// Después de "Hecha", "¿Cuántas reps?". La corona corrige (con su escala al lado), "Listo" (o 3 s sin tocar) la deja y
    /// "Deshacer" la quita. El riel se vacía en esos segundos; el descanso corre detrás.
    static func adjusting(_ p: RepsPrompt, now: Date, unit: WeightUnit, heartRate: Double? = nil) -> WatchScreenContent {
        let ago = clock(max(0, now.timeIntervalSince(p.setEnd)))
        let left = max(0, Int(p.deadline.timeIntervalSince(now).rounded(.up)))
        // Con ayuda de la máquina, «a ayuda 25 kg»; con solo tu peso, nada.
        let load = BodyLoadFormat.mass(p.weight, unit: massUnit(unit), bodyweight: false)
        var content = WatchScreenContent(
            top: WatchText.setDone(p.setNumber), corner: .time(ago), line: WatchText.howManyReps, big: "\(p.reps)",
            unit: WatchText.reps, caption: load.map(WatchText.at),
            primary: WatchText.ready, secondary: WatchText.undo,
            bigAccessibility: WatchText.repsAccessibility(p.reps), cornerAccessibility: WatchText.ago(ago),
            bigHint: WatchText.crownHint, primaryHint: WatchText.staysIn(left))
        content.rail = drain(p)
        content.crownActive = true
        content.dial = dial(around: p.reps)
        // Lo que contó el reloj, en la misma pantalla. Igual al plan, un renglón; distinto, dos teclas.
        if p.showsCount, let counted = p.counted {
            if let alternative = p.alternative {
                content.line = WatchText.howManyDid
                content.choices = ["\(p.reps)", "\(alternative)"]
                content.choiceHint = p.reps == p.logged ? WatchText.planHint : nil
                content.secondChoiceHint = WatchText.countedHint
                content.caption = WatchText.turnCrownIfOther
                content.rail = .whole(.accent)
                content.crownActive = false
                content.dial = nil
                content.primaryHint = nil
            } else if p.reps == counted {
                content.caption = WatchText.countedSame
            }
        }
        // «¿Cuántas hiciste?» también lleva el pulso.
        content.headerPulse = heartRate.map { Int($0.rounded()) }
        content.showsPulse = true
        return content
    }

    /// "Tu reloj contó la serie": "¿Fueron 10 reps?". Con duda, dos opciones grandes; sin contar, el ejercicio con "12
    /// planeadas"; donde ya no cuenta, "Aquí solo marco el final".
    static func counted(_ p: RepsPrompt, now: Date, countsOff: Bool = false, unit: WeightUnit = .kilograms, heartRate: Double? = nil) -> WatchScreenContent {
        let ago = clock(max(0, now.timeIntervalSince(p.setEnd)))
        let left = max(0, Int(p.deadline.timeIntervalSince(now).rounded(.up)))
        var content = WatchScreenContent(
            top: WatchText.setDone(p.setNumber), corner: .time(ago), line: WatchText.wereThereReps(p.reps), big: "\(p.reps)",
            unit: WatchText.reps, caption: WatchText.turnCrown, primary: WatchText.yesReps(p.reps), secondary: WatchText.change,
            bigAccessibility: WatchText.repsAccessibility(p.reps),
            cornerAccessibility: WatchText.ago(ago), bigHint: WatchText.crownHint,
            primaryHint: p.confirmsAlone ? WatchText.confirmsIn(left) : nil)
        content.rail = p.confirmsAlone ? drain(p) : .whole(.accent)
        content.crownActive = true
        content.dial = dial(around: p.reps)
        switch p.quality {
        case .sure:
            // La cuenta para confirmarse sola vuelve a empezar con cada giro.
            content.line = WatchText.howManyDid
            content.caption = BodyLoadFormat.mass(p.weight, unit: massUnit(unit), bodyweight: false).map(WatchText.repsWith) ?? WatchText.reps
            content.primary = WatchText.ready
            content.bigEditable = true
            content.dial = nil
            // «Listo» es corto: a partes iguales con «Corregir», para que el principal no quede más angosto.
            content.evenButtons = true
        case .unsure:
            // La duda va en el color del tipo: el oro es solo de los récords.
            content.tone = .accent
            content.top = WatchText.notSureShort
            content.topTone = .accent
            if let alternative = p.alternative {
                // Las dos opciones como dos teclas grandes; la corona, para cualquier otro número.
                content.line = WatchText.howManyDid
                content.choices = ["\(p.reps)", "\(alternative)"]
                content.choiceHint = WatchText.likely
                content.caption = WatchText.turnCrownIfOther
                content.crownActive = false
                content.dial = nil
            } else {
                content.caption = WatchText.notSure
                content.captionTone = .accent
            }
        case .notCounted:
            content.line = p.exercise ?? WatchText.setDone(p.setNumber)
            if p.reps == p.logged { content.unit = WatchText.planned }
            let fixed = p.exerciseKey.map { WristMobility.guess(exerciseKey: $0) == .fixed } ?? false
            content.caption = countsOff ? WatchText.onlyEnd : fixed ? WatchText.notCountedHere : WatchText.couldNotCount
            content.captionTone = countsOff ? .review : .secondary
            content.primary = WatchText.logReps(p.reps)
        }
        // «¿Cuántas hiciste?» también lleva el pulso.
        content.headerPulse = heartRate.map { Int($0.rounded()) }
        content.showsPulse = true
        return content
    }

    /// Descanso: centrado, la cuenta en grande y lo que sigue bajo una línea, con la carga que la corona prepara. Al cambiar
    /// de ejercicio lo grande es el que sigue. Si la serie que acabas de hacer rompió un récord, el título dice «Récord · 36
    /// kg × 8» los primeros segundos, con el brillo de oro, y su tramo del riel queda en oro. El riel no se vuelve una
    /// barra: las hechas se quedan y el tramo de la que sigue se carga de abajo arriba con el tiempo (o con el pulso, en el
    /// color de su zona).
    /// - `recordLoad`: lo que se levantó en la serie récord («36 kg × 8»), si se sabe.
    /// - `notice`: sin conexión con el iPhone se dice también en el descanso.
    /// DISCOS-A: «25 + 20 kg», los discos de un lado para el peso que toca (en Cénit el peso son los discos, sin la barra). Si no se
    /// arma exacto, lo más cerca que sí y, en `note`, «Suman 90 kg, no 91». Nil: sin barra, o falta elegir el peso.
    static func discs(_ d: WatchSetDisplay, detail: WatchExerciseDetail?) -> (plates: String, note: String?)? {
        guard let plates = detail?.plates, d.needsWeight != true, d.seconds == nil, d.load.weight >= 0,
              let loading = PlateMath.loading(total: d.load.weight, bar: 0, plates: plates, unit: detail?.plateUnit ?? .kilograms)
        else { return nil }
        let unit = massUnit(detail?.plateUnit ?? .kilograms)
        let sides = loading.perSide.isEmpty ? WatchText.barOnly
            : loading.perSide.map { $0.formatted(.number.precision(.fractionLength(0...2))) }.joined(separator: " + ") + " \(unit.symbol)"
        guard !loading.isExact else { return (sides, nil) }
        func number(_ value: Double) -> String { value.formatted(.number.precision(.fractionLength(0...2))) }
        // Lo que tocaba, en la unidad de los discos (el peso se guarda en kilos).
        let wanted = (detail?.plateUnit ?? .kilograms).value(d.load.weight)
        return (sides, WatchText.platesOff("\(number(loading.total)) \(unit.symbol)", number(wanted)))
    }

    /// CAMBIAR-A: con qué peso entraría («30 kg × 10»); sin saberlo, solo las reps.
    static func swapLoad(_ swap: WatchSwap, _ unit: WeightUnit) -> String {
        load(swap.weight ?? 0, swap.reps, unit)
    }

    static func resting(_ d: WatchSetDisplay, now: Date, heartRate: Double?, reduced: Bool = false,
                        editingWeight: Double? = nil, records: Set<SetRef> = [], recordLoad: String? = nil,
                        notice: Notice? = nil) -> WatchScreenContent {
        let rest = d.rest ?? WatchSetDisplay.Rest(startedAt: now, endsAt: nil)
        var next = d
        if let editingWeight { next.load.weight = editingWeight }
        let big: String
        let unit: String
        let accessibility: String
        let open = rest.endsAt == nil
        if let remaining = rest.remaining(at: now), let total = rest.total {
            big = clock(remaining.rounded(.up))
            let target = clock(total)
            let spent = clock(min(total, max(0, now.timeIntervalSince(rest.startedAt))))
            unit = reduced ? WatchText.of(target) : "\(spent) / \(target)"
            accessibility = WatchText.restLeft(big, of: target)
        } else {
            // El descanso libre dice que sube: «+1:12».
            big = "+" + clock(max(0, now.timeIntervalSince(rest.startedAt)))
            unit = WatchText.openRest
            accessibility = WatchText.restSoFar(big)
        }
        let zone = heartRate.flatMap { d.zone(of: $0) }
        let elapsed = reduced ? minutes(d.elapsed(at: now)) : clock(d.elapsed(at: now))
        let corner: WatchScreenContent.Corner = heartRate.map { .heartRate(Int($0.rounded())) } ?? .time(elapsed)
        var content = WatchScreenContent(
            top: WatchText.rest, corner: corner, line: d.exercise, big: big, unit: unit,
            accessory: zone.map { .zone($0) } ?? .none, primary: WatchText.endRest,
            bigAccessibility: accessibility, accessoryAccessibility: accessibility)
        content.layout = .centered
        content.topTone = .secondary
        content.heartZone = zone
        content.primaryAccessibility = WatchText.endRestHint
        if !open {
            // «−30» · «Empezar» · «+30». «−30» se apaga cuando ya no quita nada.
            content.secondary = WatchText.minus30
            content.tertiary = WatchText.plus30Short
            content.secondaryAccessibility = WatchText.minus30Accessibility
            content.tertiaryAccessibility = WatchText.plus30Accessibility
            content.secondaryDisabled = d.canShortenRest == false
        }
        // Abierto, nada se carga: la que sigue espera vacía.
        content.rail = rail(d, records: records, next: rest.endsAt == nil ? nil : rest.fraction(at: now))
        if let endsAt = rest.endsAt, endsAt > rest.startedAt { content.countdown = rest.startedAt...endsAt }
        if open, reduced {
            // El descanso abierto sube con la cuenta del sistema (con la muñeca abajo se redibuja cada minuto).
            content.countdown = rest.startedAt...rest.startedAt.addingTimeInterval(WatchMetrics.openRestCountLimit)
            content.countsUp = true
        }
        // ALINEA-A: el cambio de ejercicio se acomoda como el descanso entre series; el que sigue va en el título y la
        // lectura dice toda su tarea («Sigue 8 kg × 15 · 3 series»). «Ejercicio 3 de 5» cede.
        let changes = d.setNumber == 1 && d.exerciseCount > 1 && (d.kind != .warmup || d.dots.count == 1)
        if changes {
            content.nextValue = nextSummary(next)
            content.focus = .rest
        } else {
            content.nextLabel = WatchText.nextSet(d.setNumber, of: d.setCount)
            content.nextValue = nextLoad(next)
            // «Descanso · 4 de 4», la que sigue.
            content.titleDetail = WatchText.countOf(d.setNumber, d.setCount)
            content.focus = .rest
        }
        if editingWeight != nil { content.crownActive = true }
        if let pulse = d.pulseRest, !changes {
            let pulseNow = heartRate.map { Int($0.rounded()) }
            let zone = heartRate.flatMap { d.zone(of: $0) } ?? 1
            let elapsed = max(0, now.timeIntervalSince(rest.startedAt))
            let minimumLeft = max(0, Double(pulse.minimumSeconds) - elapsed)
            let goal = WatchText.pulseGoal(pulse.target)
            let pulseLabel = pulseNow.map { WatchText.heartRate($0) } ?? WatchText.noPulse
            content.big = pulseNow.map { String($0) } ?? WatchText.noReading
            content.shoulder = pulseNow == nil ? nil : WatchText.beatsPerMinute
            content.unit = goal
            content.tone = pulseNow == nil ? .muted : .label
            content.heartZone = pulseNow == nil ? nil : zone
            content.bigAccessibility = WatchText.glued("\(pulseLabel), \(goal)")
            // Cuatro cosas. Lo que falta del mínimo (luego, el pulso), el ejercicio, el pulso y su
            // meta, y lo que sigue. Cuánto llevas y el máximo ya no se dicen.
            if minimumLeft > 0, !reduced {
                let left = clock(minimumLeft.rounded(.up))
                content.top = WatchText.minimumTitle
                content.showsPulseMinimumClock = true
                content.big = left
                content.shoulder = nil
                content.tone = .label
                content.bigAccessibility = WatchText.minimumLeft(left)
                content.detail = WatchText.pulseToGoal(pulseNow.map(String.init) ?? "—", pulse.target)
                content.detailAccessibility = WatchText.glued("\(pulseLabel), \(goal)")
            } else {
                content.top = WatchText.rest
                content.detail = pulseNow == nil ? WatchText.noPulse : goal
            }
            content.corner = .time(clock(elapsed))
            content.titleDetail = nil
            content.accessory = .none
            content.rail = rail(d, records: records, next: 0)
            content.countdown = nil
            content.focus = .pulseRest
        }
        // Sin iPhone el descanso por pulso va por su tiempo de respaldo, y se dice.
        if d.pulseFallback == true {
            content.caption = WatchText.pulseFallback
            content.captionTone = .review
        }
        // Sin conexión con el iPhone (lo que toques no llega) se dice también aquí.
        if let notice {
            content.caption = notice.text
            content.captionTone = .review
            // Como en la serie: toma el título unos segundos y queda su símbolo.
            if content.focus == .rest {
                content.notice = notice.text
                content.noticeIcon = notice.symbol
                content.noticeBadge = notice.symbol
            }
        }
        // El descanso ya acabó y la serie aún no empieza. Lo grande es lo que toca levantar («7.5 kg × 12»), con el nombre
        // del ejercicio arriba; en una serie por tiempo, sus segundos. Sin «−30» ni «+30»: ya no hay cuenta que mover.
        if !open, d.pulseRest == nil || changes, rest.remaining(at: now) == 0 {
            content = restOver(content, next: next)
        }
        // Otro peso para la serie que sigue. Moviendo la corona ya estás eligiendo el tuyo: no se propone.
        if let offer = d.offer, offer.weight != 0, editingWeight == nil, !reduced, !changes,
           content.focus == .rest || content.focus == .pulseRest {
            content.offerReason = offer.harder ? WatchText.tooHeavy : WatchText.repsToSpare
            content.offer = WatchText.useWeight(BodyLoadFormat.label(offer.weight, unit: massUnit(d.unit), bodyweight: false))
        }
        // El récord se celebra los primeros segundos del descanso; luego vuelve la cuenta.
        if now.timeIntervalSince(rest.startedAt) < WatchMetrics.recordSeconds || holdsRecord, let record = d.recordSet,
           let name = d.exercises?.first(where: { $0.slot == record.slot })?.name {
            // En oro, como el riel y el brillo: el oro es solo de los récords (en el color del tipo competía con el oro de
            // la carga).
            content.top = WatchText.recordNew
            content.topTone = .record
            content.line = name
            content.recordLoad = recordLoad.map { load in
                d.recordBefore.map { WatchText.recordVersus(load, before: Self.load($0.weight, $0.reps, d.unit, symbol: false)) } ?? load
            }
            content.isRecordNotice = true
            content.caption = WatchText.newRecord(name)
            content.captionTone = .record
            content.glow = .record
        }
        return content
    }

    /// El descanso que ya acabó: la pantalla de la serie que sigue. Continuar no inicia el cronómetro.
    static func restOver(_ rest: WatchScreenContent, next d: WatchSetDisplay) -> WatchScreenContent {
        var content = rest
        content.focus = .set
        content.layout = .set
        content.top = top(d)
        content.topTone = .secondary
        content.line = d.superset.map { WatchText.glued("\($0.label) · \(d.exercise)") } ?? d.exercise
        content.big = big(d)
        content.unit = unit(d)
        content.tone = d.kind == .warmup ? .muted : .label
        content.heartZone = nil
        content.accessory = .none
        shoulder(&content, d)
        content.bigAccessibility = loadAccessibility(d)
        content.accessoryAccessibility = nil
        content.secondary = nil
        content.tertiary = nil
        content.secondaryAccessibility = nil
        content.tertiaryAccessibility = nil
        content.secondaryDisabled = false
        content.countdown = nil
        content.countsUp = false
        content.nextLabel = nil
        content.nextValue = nil
        content.detail = nil
        content.titleDetail = WatchText.countOf(d.setNumber, d.setCount)
        return content
    }

    /// Los 8 s de «¿Fueron 10 reps?»: el riel se vacía solo, fluido (`WatchRailMode.draining`); la pantalla no se
    /// redibuja 20 veces por segundo para moverlo.
    static func drain(_ p: RepsPrompt) -> WatchRailMode {
        .draining(p.deadline.addingTimeInterval(-p.confirmAfter)...p.deadline)
    }

    /// «ayuda 25 kg» si la máquina te ayuda (peso negativo); `nil` con cualquier otro peso.
    static func assisted(_ kilograms: Double, _ unit: WeightUnit) -> String? {
        kilograms < 0 ? BodyLoadFormat.mass(kilograms, unit: massUnit(unit), bodyweight: true) : nil
    }

    /// "34 kg × 10" o "45 s": lo que sigue.
    static func nextLoad(_ d: WatchSetDisplay) -> String {
        if let seconds = d.seconds { return "\(seconds) \(WatchText.seconds)" }
        return load(d.load, d.unit)
    }

    /// Una serie hecha o por hacer, igual en todo el reloj: «34 kg × 10», «10 reps» sin peso (nunca «0 kg × 10») y «ayuda 25 kg ×
    /// 10». `symbol: false`: «34 × 10», donde la unidad ya se vio.
    static func load(_ kilograms: Double, _ reps: Int, _ unit: WeightUnit, symbol: Bool = true) -> String {
        guard kilograms != 0 else { return "\(reps) \(WatchText.reps)" }
        if let assist = assisted(kilograms, unit) { return WatchText.times(assist, reps) }
        return WatchText.times(symbol ? "\(weight(kilograms, unit)) \(massUnit(unit).symbol)" : weight(kilograms, unit), reps)
    }

    static func load(_ load: WatchLoad, _ unit: WeightUnit, symbol: Bool = true) -> String {
        self.load(load.weight, load.reps, unit, symbol: symbol)
    }

    /// Los récords del final, con su unidad: ahí no hay otro número que la diga.
    static func records(_ summary: WatchSetDisplay.Summary, _ unit: WeightUnit) -> [(name: String, load: String)] {
        (summary.recordLines ?? []).map { (name: $0.name, load: load($0.load, unit)) }
    }

    /// "8 kg × 15 · 3 series": el ejercicio que sigue (la carga como en todos lados, «34 kg × 10»).
    static func nextSummary(_ d: WatchSetDisplay) -> String {
        guard d.load.weight != 0, d.seconds == nil else { return WatchText.setsByReps(d.setCount, d.load.reps) }
        return WatchText.glued("\(load(d.load, d.unit)) · \(WatchText.setsCount(d.setCount))")
    }

    /// El riel de la serie: un tramo por serie del ejercicio; hechas (en oro las récord), la de ahora y las que faltan. En
    /// el descanso (`next`), la de ahora es la que sigue y se carga hasta esa fracción.
    static func rail(_ d: WatchSetDisplay, records: Set<SetRef> = [], next: Double? = nil) -> WatchRailMode {
        guard !d.dots.isEmpty else { return .none }
        let gold = records.union(d.recordSet.map { [$0] } ?? [])
        let slot = d.ref?.slot
        return .sets(d.dots.enumerated().map { index, dot in
            switch dot {
            case .done: slot.map { gold.contains(SetRef(slot: $0, index: index)) } == true ? .record : .done
            case .current: next.map { .filling($0) } ?? (d.phase == .resting ? .pending : .current)
            case .pending: .pending
            }
        })
    }

    /// "5 de 16 series hechas" (VoiceOver del avance).
    static func progress(_ d: WatchSetDisplay) -> String {
        if let p = d.setsProgress { return WatchText.setsDone(p.done, of: p.total) }
        return WatchText.setsDone(d.dots.filter { $0 == .done }.count, of: d.dots.count)
    }

    /// La escala de la corona: dos arriba y dos abajo.
    static func dial(around reps: Int) -> [Int] {
        (reps - 2...reps + 2).reversed().filter { RepsPrompt.repRange.contains($0) }
    }

    /// "+2 kg" o "+1 reps": lo que sube respecto a la vez pasada.
    static func tag(_ d: WatchSetDisplay) -> String? {
        switch d.delta {
        case .weight(let kilograms): "+" + CenitFormat.mass(kilograms, unit: massUnit(d.unit))
        case .reps(let reps): "+\(reps) \(WatchText.reps)"
        case nil: nil
        }
    }

    /// "de 4" junto a "Serie 3".
    static func topDetail(_ d: WatchSetDisplay) -> String? {
        guard d.kind == .normal || d.kind == .timed, !(d.setNumber == 1 && d.exerciseCount > 1) else { return nil }
        return WatchText.ofCount(d.setCount)
    }

    /// El título de una serie de otro tipo: «Calentamiento · 1 de 2» (con su cuenta, que no es la de las de trabajo) o solo
    /// el tipo («Al fallo», «AMRAP», «Rest-pause», «Myo-reps», «Cluster», «EMOM», «Un lado»). El drop dice sus pesos y un
    /// lado, cuál (más arriba). Nil: una serie normal o por tiempo.
    static func kindTitle(_ d: WatchSetDisplay) -> String? {
        switch d.kind {
        case .warmup: WatchText.kindSet(WatchText.warmup, d.setNumber, of: d.setCount)
        case .failure: WatchText.failure
        case .drop: WatchText.drop
        case .amrap: WatchText.amrap
        case .restPause: WatchText.restPause
        case .myoReps: WatchText.myoReps
        case .cluster: WatchText.cluster
        case .emom: WatchText.emom
        case .unilateral: WatchText.oneSide
        case .normal, .timed: nil
        }
    }

    /// "Calentamiento · 1 de 2", "Drop · 2 de 3" o "Serie 3 de 3".
    static func top(_ d: WatchSetDisplay) -> String {
        let label: String? = switch d.kind {
        case .warmup: WatchText.warmup
        case .failure: WatchText.failure
        case .drop: WatchText.drop
        case .amrap: WatchText.amrap
        case .restPause: WatchText.restPause
        case .myoReps: WatchText.myoReps
        case .cluster: WatchText.cluster
        case .emom: WatchText.emom
        case .unilateral: WatchText.oneSide
        case .normal, .timed: nil
        }
        if let label { return WatchText.kindSet(label, d.setNumber, of: d.setCount) }
        // Al empezar un ejercicio, dónde vas en la rutina; después, la serie.
        if d.setNumber == 1, d.exerciseCount > 1 { return WatchText.exercise(d.exerciseNumber, of: d.exerciseCount) }
        return WatchText.setNumber(d.setNumber)
    }

    /// "31 min" (con la muñeca abajo).
    static func minutes(_ seconds: TimeInterval) -> String { "\(Int(seconds / 60)) \(WatchText.minutes)" }

    // MARK: Piezas

    static func massUnit(_ unit: WeightUnit) -> UnitMass { unit == .pounds ? .pounds : .kilograms }

    /// "34" (o "75" en libras).
    static func weight(_ kilograms: Double, _ unit: WeightUnit) -> String {
        CenitFormat.weight(kilograms, unit: massUnit(unit))
    }

    /// El número: el peso, los segundos de una serie por tiempo, o las reps si no hay peso («10 reps», no «0 kg × 10»). La ayuda
    /// de la máquina va sin signo (lo dice «kg ayuda»). Con la corona girando siempre es el peso.
    static func big(_ d: WatchSetDisplay, editing: Bool = false) -> String {
        if let seconds = d.seconds { return "\(seconds)" }
        if d.load.weight == 0, !editing { return "\(d.load.reps)" }
        return weight(abs(d.load.weight), d.unit)
    }

    /// Lo que va al hombro del número («kg», «kg ayuda», «reps») y las reps debajo.
    private static func shoulder(_ content: inout WatchScreenContent, _ d: WatchSetDisplay, editing: Bool = false) {
        guard d.seconds == nil else { return }
        if d.load.weight == 0, !editing, d.needsWeight != true {
            content.shoulder = WatchText.reps
            return
        }
        let symbol = massUnit(d.unit).symbol
        content.shoulder = d.load.weight < 0 ? WatchText.assistUnit(symbol) : symbol
        content.reps = "\(d.load.reps)"
    }

    /// "kg × 10" o "s".
    static func unit(_ d: WatchSetDisplay) -> String {
        guard d.seconds == nil else { return WatchText.seconds }
        if d.load.weight == 0 { return WatchText.reps }
        return WatchText.times(massUnit(d.unit).symbol, d.load.reps)
    }

    /// "Antes 32 × 10" o "Primera vez" (lo que sube va aparte, en etiqueta).
    static func lastTime(_ d: WatchSetDisplay) -> String? {
        guard d.seconds == nil else { return nil }
        guard let last = d.lastTime else { return WatchText.firstTime }
        return WatchText.lastTime(load(last, d.unit, symbol: false))
    }

    static func loadAccessibility(_ d: WatchSetDisplay) -> String {
        if let seconds = d.seconds { return WatchText.secondsAccessibility(seconds) }
        if d.load.weight == 0 { return WatchText.repsAccessibility(d.load.reps) }
        if let assist = assisted(d.load.weight, d.unit) { return "\(assist), \(WatchText.repsAccessibility(d.load.reps))" }
        return WatchText.loadAccessibility(weight(d.load.weight, d.unit), reps: d.load.reps, pounds: d.unit == .pounds)
    }

    /// "0:48", "31:05" o "1:02:05".
    static func clock(_ seconds: TimeInterval) -> String {
        let total = max(0, Int(seconds.rounded(.down)))
        let h = total / 3600
        let m = (total % 3600) / 60
        let s = total % 60
        return h > 0 ? String(format: "%d:%02d:%02d", h, m, s) : String(format: "%d:%02d", m, s)
    }
}

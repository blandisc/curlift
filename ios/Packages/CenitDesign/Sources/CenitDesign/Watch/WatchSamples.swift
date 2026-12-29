import SwiftUI

// MARK: - Galería y snapshots

/// La pantalla dentro del marco del reloj (galería y snapshots): la pantalla de su tamaño con el radio del reloj.
public struct WatchFrame<Content: View>: View {
    public var size: CGSize
    public var content: Content

    public init(size: CGSize = WatchMetrics.screen46, @ViewBuilder content: () -> Content) {
        self.size = size
        self.content = content()
    }

    public var body: some View {
        content
            .watchTextCap()
            .frame(width: size.width, height: size.height)
            .clipShape(RoundedRectangle(cornerRadius: WatchMetrics.screenRadius(for: size), style: .continuous))
            .environment(\.watchScreenSize, size)
            .environment(\.colorScheme, .dark)
    }
}

/// Las pantallas con sus textos (galería, vistas previas y snapshots).
public enum WatchSamples {
    /// Lote 4: las que la app no pone en una página del TabView (esas llevan `ignoresSafeArea` en la app): las hojas
    /// («¿Terminar?», «¿Descartar?», «Corregir») y «Terminando…». La prueba del riel también las dibuja con los márgenes que
    /// watchOS les pone.
    static let presentedAlone: Set<String> = ["terminar", "terminando", "terminando-espera", "corregir", "descartar",
                                              "final-no-guardar", "terminar-sin-iphone", "quitar-serie"]

    /// Todas las pantallas del reloj, con su tipo: la prueba del riel las mide en cada modelo.
    @MainActor
    static var screens: [(name: String, view: AnyView)] {
        let screens: [(String, WatchScreenContent, TrainingType)] = [
            ("serie", working, .empuje), ("conto", counted, .empuje), ("descanso", resting, .empuje),
            ("zona", restingZone, .empuje), ("duda", unsure, .empuje), ("sin-contar", notCounted, .pierna),
            ("record-posible", recordPossible, .empuje), ("calentamiento", warmup, .empuje), ("marcada", marked, .empuje),
            ("cambio", nextExercise, .empuje), ("sin-iphone", offline, .pierna),
            ("serie-pulso", workingPulse, .empuje), ("descanso-pulso", pulseRest, .empuje),
            ("descanso-minimo", pulseMinimum, .empuje), ("descanso-largo", longTitleRest, .empuje),
            ("descanso-corona", restingCrown, .empuje),
            ("descanso-otro-peso", offer(resting, "75 kg"), .empuje),
            ("descanso-pulso-otro-peso", offer(pulseRest, "132.5 lb"), .empuje),
            ("descanso-piso", restingFloor, .empuje), ("descanso-abierto", openRest, .empuje),
            ("cuenta-321", timedCountdown, .full), ("ultimos-3", timedLast, .full), ("pausa", paused, .empuje),
            ("drop", drop, .empuje), ("un-lado", oneSide, .tiron), ("superserie", superset, .empuje),
            ("muy-corta", shortSession, .empuje), ("serie-larga", longTitle, .empuje),
        ]
        // Como en la app: watchOS pone la hora arriba a la derecha y la fila de arriba le deja su lugar.
        return screens.map { name, content, type in
            (name, AnyView(WatchScreen(content, header: .systemClock).trainingType(type)))
        } + [
            ("final", AnyView(WatchFinishScreen(finish, crown: .constant(2)).trainingType(.empuje))),
            // FINAL-A: antes de girar la corona.
            ("final-sin-elegir", AnyView(WatchFinishScreen(finish, crown: .constant(Double(WatchFinishScreen.noEffort)))
                .trainingType(.empuje))),
            ("rutinas", AnyView(WatchPickList(title: WatchText.yourRoutines, rows: routineRows))),
            ("rutinas-vacio", AnyView(WatchPickList(title: WatchText.yourRoutines, rows: [], empty: emptyRoutines))),
            ("libre-elegir", AnyView(WatchPickList(title: WatchText.chooseExercise, rows: freeRows))),
            ("rutina-sesion", AnyView(WatchRoutineScreen(rows: routineSession).trainingType(.empuje))),
            ("inicio", AnyView(WatchStartScreen(start).trainingType(.empuje))),
            ("inicio-largo", AnyView(WatchStartScreen(startLong).trainingType(.pierna))),
            ("controles", AnyView(controls.trainingType(.empuje))),
            ("terminar", AnyView(WatchFinishConfirmation(progress: (5, 16), since: Date.now.addingTimeInterval(-31 * 60),
                                                         finish: {}, keepTraining: {}).trainingType(.empuje))),
            ("terminando", AnyView(WatchFinishingView(since: Date.now.addingTimeInterval(-WatchFinishingView.patience - 1),
                                                      finishOnWatch: {}).trainingType(.empuje))),
            // Los primeros 8 s: avisando al iPhone, con los puntos y sin botón.
            ("terminando-espera", AnyView(WatchFinishingView(since: Date.now.addingTimeInterval(-2), finishOnWatch: {})
                .trainingType(.empuje))),
            ("corregir", AnyView(WatchLoadEditorScreen(weight: "34", reps: "10", field: .reps).trainingType(.empuje))),
            // Lote 1, parte B: cada estado nuevo entra a la prueba del riel.
            ("serie-sin-permiso", AnyView(WatchScreen(noHealth, header: .systemClock).trainingType(.empuje))),
            ("final-reloj", AnyView(WatchFinishScreen(finishOffline, crown: .constant(1)).trainingType(.empuje))),
            // Como en la app: los minutos y las series que se pierden.
            ("descartar", AnyView(WatchFinishConfirmation(title: WatchText.discardQuestion, action: WatchText.discard,
                                                          progress: (1, 6), since: Date.now.addingTimeInterval(-5 * 60),
                                                          finish: {}, keepTraining: {}).trainingType(.empuje))),
            ("final-no-guardar", AnyView(WatchFinishConfirmation(title: WatchText.discardQuestion,
                                                                 detail: "6 \(WatchText.setsTitle.lowercased())",
                                                                 action: WatchText.discard, progress: nil,
                                                                 since: Date.now.addingTimeInterval(-42 * 60),
                                                                 keep: WatchText.backToSummary, finish: {},
                                                                 keepTraining: {}).trainingType(.empuje))),
            ("inicio-sin-rutina", AnyView(WatchStartScreen(startEmpty).trainingType(.empuje))),
            ("inicio-libre", AnyView(WatchStartScreen(startFree).trainingType(.full))),
            ("conectando", AnyView(WatchStartScreen(connecting).trainingType(.empuje))),
            ("sin-conexion-inicio", AnyView(WatchStartScreen(phoneSilent).trainingType(.empuje))),
            ("sesiones-esperando", AnyView(WatchStartScreen(waiting).trainingType(.empuje))),
        ] + lote2 + WatchOutcome.allCases.map { outcome in
            (outcomeNames[outcome] ?? outcome.rawValue, AnyView(WatchStartScreen(.outcome(outcome, stats: WatchText.glued("42 \(WatchText.minutes) · 16 \(WatchText.setsTitle.lowercased())")))
                .trainingType(.empuje)))
        }
    }

    /// El nombre de cada «cómo terminó» en la prueba del riel (y su demo en la app, `-cenitRelojDemo`).
    static let outcomeNames: [WatchOutcome: String] = [.savedToHealth: "guardado", .discarded: "descartado",
                                                       .savedOnWatch: "guardado-reloj", .healthFailed: "no-se-pudo-guardar",
                                                       .healthDenied: "sin-permiso", .discardPending: "por-descartar",
                                                       .discardedOnPhone: "descartado-iphone", .noSets: "sin-series",
                                                       .leftOnPhone: "salir-sin-guardar", .healthIncomplete: "salud-incompleta"]

    /// Lote 2: cada estado nuevo entra a la prueba del riel.
    @MainActor
    static var lote2: [(name: String, view: AnyView)] {
        [("inicio-otro-dia", AnyView(WatchStartScreen(staleDay).trainingType(.empuje))),
         ("inicio-a-medias", AnyView(WatchStartScreen(.leftHalfway(routine: "Empuje B", done: 8, total: 16, minutesAgo: 12))
             .trainingType(.empuje))),
         // LIBRE-A: con series hechas, «Terminar» cierra la lista.
         ("libre-terminar", AnyView(WatchPickList(title: WatchText.chooseExercise, rows: freeRows, footer: (WatchText.finish, {})))),
         // QUITAR-A: «No fue una serie» pregunta antes.
         ("quitar-serie", AnyView(WatchFinishConfirmation.removingSet(3, load: "34 kg × 10", remove: {}, keep: {})
             .trainingType(.empuje))),
         ("final-pendiente", AnyView(WatchFinishScreen(finishPending, crown: .constant(1)).trainingType(.empuje))),
         ("muy-corta-cenit", AnyView(WatchScreen(shortCenit, header: .systemClock).trainingType(.empuje))),
         ("serie-elegir-peso", AnyView(WatchScreen(chooseWeight, header: .systemClock).trainingType(.full))),
         ("descanso-sin-pulso", AnyView(WatchScreen(pulseFallback, header: .systemClock).trainingType(.empuje))),
         ("serie-salud-detenida", AnyView(WatchScreen(healthStopped, header: .systemClock).trainingType(.empuje))),
         // Pasados 3 s vuelve el ejercicio y el aviso queda como su símbolo junto a «2 de 3».
         ("sin-iphone-despues", AnyView(WatchScreen(offline.settled(), header: .systemClock).trainingType(.pierna))),
         ("record-posible-despues", AnyView(WatchScreen(recordPossible.settled(), header: .systemClock).trainingType(.empuje))),
         ("serie-sin-permiso-despues", AnyView(WatchScreen(noHealth.settled(), header: .systemClock).trainingType(.empuje))),
         // Lote 5: con el pulso, el símbolo del aviso y «2 de 3» no tumban el título a la letra chica.
         ("sin-iphone-pulso-despues", AnyView(WatchScreen(offlineWithPulse.settled(), header: .systemClock).trainingType(.empuje))),
         // El aviso también se dice en el descanso; después queda su símbolo.
         ("descanso-sin-iphone", AnyView(WatchScreen(restingOffline, header: .systemClock).trainingType(.empuje))),
         ("descanso-sin-iphone-despues", AnyView(WatchScreen(restingOffline.settled(), header: .systemClock).trainingType(.empuje))),
         // Sin iPhone, «Descartar» va en «¿Terminar?», debajo de «Seguir entrenando».
         ("terminar-sin-iphone", AnyView(WatchFinishConfirmation(progress: (1, 6), since: Date.now.addingTimeInterval(-5 * 60),
                                                                 finish: {}, keepTraining: {}, discard: {})
             .trainingType(.empuje)))]
    }

    /// La rutina que bajó es del martes y ya la hiciste.
    static var staleDay: WatchStartContent {
        WatchStartContent(top: WatchText.fromDay("martes"), topIsAccent: false, line: "Empuje B", lineIsTitle: true,
                          caption: WatchText.alreadyDone + WatchText.glued(" · ") + WatchText.exercises(5),
                          exercises: [("Press inclinado", WatchText.times("34 kg", 10))], action: WatchText.start)
    }

    /// Sin iPhone, la última serie lleva a «Terminaste» sin cerrar Salud: «Guardar en Salud» y «Otra serie».
    static var finishPending: WatchFinishContent {
        var content = finish
        content.link = WatchText.anotherSet
        content.linkIsDestructive = false
        content.records = []
        return content
    }

    /// La muy corta sin permiso de Salud.
    static var shortCenit: WatchScreenContent {
        var content = shortSession
        content.line = WatchText.saveShortCenitQuestion
        return content
    }

    /// Un básico sin carga previa: «—» y «Elige el peso con la corona».
    static var chooseWeight: WatchScreenContent {
        var content = working
        content.line = "Press banca"
        content.big = WatchText.noReading
        content.caption = WatchText.chooseWeight
        content.notice = WatchText.chooseWeight
        content.captionTone = .review
        content.tag = nil
        return content
    }

    /// Sin iPhone el descanso por pulso va por tiempo, y lo dice.
    static var pulseFallback: WatchScreenContent {
        var content = resting
        content.caption = WatchText.pulseFallback
        content.captionTone = .review
        return content
    }

    /// Otra app tomó Salud a media serie.
    static var healthStopped: WatchScreenContent {
        var content = working
        content.notice = WatchText.healthStopped
        content.caption = WatchText.healthStopped
        content.noticeIcon = WatchMetrics.healthOffSymbol
        content.noticeBadge = WatchMetrics.healthOffSymbol
        content.captionTone = .review
        content.tag = nil
        return content
    }

    /// Sin permiso de Salud, los primeros segundos de la serie.
    static var noHealth: WatchScreenContent {
        var content = working
        content.notice = WatchText.noHealthPermission
        content.caption = WatchText.noHealthPermission
        content.noticeIcon = WatchMetrics.healthOffSymbol
        content.noticeBadge = WatchMetrics.healthOffSymbol
        content.captionTone = .review
        content.tag = nil
        return content
    }

    /// El final sin iPhone (ya se guardó en Salud: el botón solo le liga el esfuerzo).
    static var finishOffline: WatchFinishContent {
        var content = finish
        content.primary = WatchText.saveEffort
        content.link = nil
        content.records = []
        return content
    }

    /// Sin rutina: pide abrir el iPhone y no hay «Empezar».
    static var startEmpty: WatchStartContent {
        WatchStartContent(top: "Curlift", topIsAccent: false, line: WatchText.openPhone, lineIsTitle: false,
                          caption: WatchText.toDownload, action: nil, link: WatchText.trainFree, linkIsDestructive: false)
    }

    /// «Elegida · Libre · Eliges cada ejercicio».
    static var startFree: WatchStartContent {
        WatchStartContent(top: WatchText.chosen, topIsAccent: false, line: WatchText.free, lineIsTitle: true,
                          caption: WatchText.freeDetail, action: WatchText.start)
    }

    /// Empezó en el iPhone y el reloj espera su estado.
    static var connecting: WatchStartContent {
        .connectingToPhone()
    }

    /// El iPhone no contesta: seguir en el reloj o salir sin guardar.
    static var phoneSilent: WatchStartContent {
        WatchStartContent(top: WatchText.today, topIsAccent: true, line: WatchText.phoneUnreachable, lineIsTitle: false,
                          caption: WatchText.exercises(5), action: WatchText.continueOnWatch, link: WatchText.exitWithoutSaving)
    }

    /// Lo hecho sin iPhone lleva más de un día sin llegar.
    static var waiting: WatchStartContent {
        WatchStartContent(top: WatchText.today, topIsAccent: true, line: "Empuje B", lineIsTitle: true,
                          caption: WatchText.exercises(5),
                          waiting: (WatchText.sessionsWaiting(2), WatchText.openPhoneForHistory), action: WatchText.start)
    }

    /// El inicio con la rutina de hoy y sus ejercicios.
    static var start: WatchStartContent {
        WatchStartContent(top: WatchText.today, topIsAccent: true, line: "Empuje B", lineIsTitle: true,
                          caption: WatchText.exercises(5),
                          exercises: [("Press inclinado", WatchText.times("34 kg", 10)), ("Fondos", WatchText.times("10 kg", 8)),
                                      ("Elevaciones laterales", WatchText.times("8 kg", 12))],
                          action: WatchText.start, link: WatchText.anotherRoutine, linkIsDestructive: false)
    }

    /// El inicio con nombres largos: la rutina en dos renglones y un ejercicio que baja de renglón.
    static var startLong: WatchStartContent {
        WatchStartContent(top: WatchText.today, topIsAccent: true, line: "Pierna y glúteo pesado", lineIsTitle: true,
                          caption: WatchText.exercises(6),
                          exercises: [("Sentadilla búlgara con mancuernas", WatchText.times("20 kg", 10)),
                                      ("Peso muerto rumano", WatchText.times("80 kg", 8)), ("Prensa", WatchText.times("160 kg", 10))],
                          action: WatchText.start, link: WatchText.anotherRoutine, linkIsDestructive: false)
    }

    /// Controles: cuatro teclas, y «Pausar» junto a «Terminar».
    static var controls: WatchControlsScreen {
        WatchControlsScreen(title: "Empuje B", tiles: [
            WatchControlTile(symbol: "pencil", title: WatchText.correctLastSet) {},
            WatchControlTile(symbol: "plus", title: WatchText.anotherSet) {},
            WatchControlTile(symbol: "forward.end", title: WatchText.skipExercise) {},
            WatchControlTile(symbol: "list.bullet", title: WatchText.anotherExercise) {},
        ], pause: WatchControlTile(symbol: "pause", title: WatchText.pause) {}, finish: WatchText.finish, onFinish: {})
    }

    /// La serie con un ejercicio de nombre largo (el título va en dos renglones).
    public static var longTitle: WatchScreenContent {
        var content = working
        content.line = "Elevaciones laterales"
        content.big = "8"
        content.tag = nil
        content.caption = WatchText.lastTime(WatchText.times("8", 12))
        content.reps = "12"
        return content
    }

    /// La serie 3 de 4: dos hechas, la de ahora y la que falta (de abajo hacia arriba en el riel).
    static let day: [WatchRailStep] = [.done, .done, .current, .pending]
    /// En el descanso antes de la 4 de 4: tres hechas y la que sigue se carga con el tiempo.
    static let resting4: [WatchRailStep] = [.done, .done, .done, .filling(0.3)]

    public static var working: WatchScreenContent {
        var content = WatchScreenContent(top: WatchText.setNumber(3), corner: .time("31:05"), line: "Press inclinado", big: "34",
                                         unit: WatchText.times("kg", 10), caption: WatchText.lastTime(WatchText.times("32", 10)),
                                         primary: WatchText.done,
                                         bigAccessibility: WatchText.loadAccessibility("34", reps: 10, pounds: false),
                                         accessoryAccessibility: WatchText.setsDone(5, of: 16))
        content.topDetail = WatchText.ofCount(4)
        content.shoulder = "kg"
        content.reps = "10"
        content.tag = "+2 kg"
        content.rail = .sets(day)
        content.railAccessibility = WatchText.set(3, of: 4)
        content.titleDetail = WatchText.countOf(3, 4)
        content.focus = .set
        return content
    }

    /// Después de «Hecha».
    public static var counted: WatchScreenContent {
        var content = WatchScreenContent(top: WatchText.setDone(3), corner: .time("0:01"), line: WatchText.howManyReps, big: "10",
                                         unit: WatchText.reps, caption: WatchText.at("34 kg"), primary: WatchText.ready,
                                         secondary: WatchText.undo,
                                         bigAccessibility: WatchText.repsAccessibility(10), bigHint: WatchText.crownHint)
        content.rail = .remaining(0.6)
        content.crownActive = true
        content.dial = [12, 11, 10, 9, 8]
        return content
    }

    /// «−30» · «Empezar» · «+30».
    public static var resting: WatchScreenContent {
        var content = WatchScreenContent(top: WatchText.rest, corner: .heartRate(118), line: "Press inclinado", big: "1:24",
                                         unit: WatchText.of("2:00"), primary: WatchText.endRest, secondary: WatchText.minus30,
                                         bigAccessibility: WatchText.restLeft("1:24", of: "2:00"))
        content.tertiary = WatchText.plus30Short
        content.primaryAccessibility = WatchText.startSetAccessibility(4)
        content.secondaryAccessibility = WatchText.minus30Accessibility
        content.tertiaryAccessibility = WatchText.plus30Accessibility
        content.topTone = .secondary
        content.layout = .centered
        content.rail = .sets(resting4)
        content.nextLabel = WatchText.nextSet(4, of: 4)
        content.nextValue = "34 kg × 10"
        content.titleDetail = WatchText.countOf(4, 4)
        content.focus = .rest
        return content
    }

    /// El pulso con su zona; el récord que acabas de romper.
    static var restingOffline: WatchScreenContent {
        var content = resting
        content.notice = WatchText.savedOnWatch
        content.caption = WatchText.savedOnWatch
        content.captionTone = .review
        content.noticeIcon = WatchMetrics.phoneNoticeSymbol
        content.noticeBadge = WatchMetrics.phoneNoticeSymbol
        return content
    }

    public static var restingZone: WatchScreenContent {
        var content = resting
        content.accessory = .zone(3)
        content.heartZone = 3
        content.top = WatchText.record
        content.topTone = .record
        content.recordLoad = "36 kg × 8"
        content.isRecordNotice = true
        // La serie récord queda en oro en el riel toda la sesión; el brillo de oro, solo ahora.
        content.rail = .sets([.done, .done, .record, .filling(0.08)])
        content.glow = .record
        return content
    }

    /// El reloj duda.
    public static var unsure: WatchScreenContent {
        var content = counted
        content.top = WatchText.notSureShort
        content.topTone = .accent
        content.line = WatchText.howManyDid
        content.choices = ["10", "9"]
        content.choiceHint = WatchText.likely
        content.caption = WatchText.turnCrownIfOther
        content.rail = .whole(.accent)
        content.crownActive = false
        content.dial = nil
        return content
    }

    /// En pierna no cuenta.
    public static var notCounted: WatchScreenContent {
        var content = counted
        content.line = "Prensa"
        content.big = "12"
        content.unit = WatchText.planned
        content.caption = WatchText.notCountedHere
        content.primary = WatchText.logReps(12)
        content.dial = [14, 13, 12, 11, 10]
        return content
    }

    /// Récord posible, en oro.
    public static var recordPossible: WatchScreenContent {
        var content = working
        content.big = "36"
        content.caption = WatchText.recordPossible(before: WatchText.times("34 kg", 10))
        content.captionTone = .record
        content.tag = nil
        content.notice = content.caption
        content.noticeIcon = WatchMetrics.recordSymbol
        content.noticeBadge = WatchMetrics.recordSymbol
        return content
    }

    /// Calentamiento.
    public static var warmup: WatchScreenContent {
        var content = working
        content.top = WatchText.kindSet(WatchText.warmup, 1, of: 4)
        content.topDetail = nil
        content.topTone = .secondary
        content.line = "Press banca"
        content.big = "40"
        content.caption = WatchText.lastTime(WatchText.times("40", 10))
        content.tag = nil
        content.tone = .muted
        content.railTone = .muted
        // El tipo de serie toma el título.
        content.notice = WatchText.kindSet(WatchText.warmup, 1, of: 4)
        content.titleDetail = nil
        return content
    }

    /// "Hecha" recién tocada.
    public static var marked: WatchScreenContent {
        var content = working
        content.primary = WatchText.marked(3)
        content.primaryMarked = true
        return content
    }

    /// Cambio de ejercicio (ALINEA-A): como el descanso entre series, con el ejercicio que sigue en el título.
    public static var nextExercise: WatchScreenContent {
        var content = resting
        content.line = "Elevaciones laterales"
        content.titleDetail = nil
        content.nextLabel = nil
        content.nextValue = WatchText.glued("8 kg × 15 · \(WatchText.setsCount(3))")
        content.big = "1:52"
        content.rail = .sets([.filling(0.07), .pending, .pending])
        return content
    }

    /// «Sin conexión al iPhone» con el pulso junto a «2 de 3» y un ejercicio de dos palabras (lote 5).
    public static var offlineWithPulse: WatchScreenContent {
        var content = offline
        content.line = "Press inclinado"
        content.headerPulse = 118
        return content
    }

    public static var offline: WatchScreenContent {
        var content = WatchScreenContent(top: WatchText.setNumber(2), corner: .time("12:40"), line: "Sentadilla", big: "110",
                                         unit: WatchText.times("kg", 5), primary: WatchText.done,
                                         bigAccessibility: WatchText.loadAccessibility("110", reps: 5, pounds: false))
        content.notice = WatchText.savedOnWatch
        content.caption = WatchText.savedOnWatch
        content.noticeIcon = WatchMetrics.phoneNoticeSymbol
        content.noticeBadge = WatchMetrics.phoneNoticeSymbol
        content.captionTone = .review
        content.topDetail = WatchText.ofCount(3)
        content.shoulder = "kg"
        content.reps = "5"
        content.rail = .sets([.done, .current, .pending])
        content.railAccessibility = WatchText.set(2, of: 3)
        content.titleDetail = WatchText.countOf(2, 3)
        content.focus = .set
        return content
    }
}

extension WatchSamples {
    /// El pulso chico junto a la etiqueta.
    public static var workingPulse: WatchScreenContent {
        var content = working
        content.headerPulse = 128
        return content
    }

    /// El iPhone propone otro peso para la serie que sigue.
    static func offer(_ rest: WatchScreenContent, _ mass: String) -> WatchScreenContent {
        var content = rest
        content.offerReason = WatchText.repsToSpare
        content.offer = WatchText.useWeight(mass)
        return content
    }

    /// Descanso por pulso: el pulso grande en su zona, «baja a 110», «1:34 / 2:00»; el aro se llena hacia la meta.
    public static var pulseRest: WatchScreenContent {
        var content = resting
        content.corner = .time("1:34")
        content.big = "128"
        // El número en blanco; la zona pinta solo el riel y el corazón.
        content.tone = .label
        content.heartZone = 4
        content.unit = WatchText.pulseGoal(110)
        content.shoulder = WatchText.beatsPerMinute
        content.detail = WatchText.pulseGoal(110)
        content.bigAccessibility = WatchText.pulseRestAccessibility(128, target: 110)
        content.rail = .sets([.done, .done, .done, .filling(0.45)])
        content.railTone = .intensity(4)
        content.titleDetail = nil
        content.focus = .pulseRest
        return content
    }

    /// PULSO-A: mientras corre el mínimo, lo grande es lo que falta.
    public static var pulseMinimum: WatchScreenContent {
        var content = pulseRest
        content.top = WatchText.minimumTitle
        content.showsPulseMinimumClock = true
        content.big = "0:26"
        content.shoulder = nil
        content.detail = WatchText.pulseToGoal("128", 110)
        content.bigAccessibility = WatchText.minimumLeft("0:26")
        return content
    }

    /// SIGUE-A: la corona cambia el peso que sigue, y se ve.
    public static var restingCrown: WatchScreenContent {
        var content = longTitleRest
        content.nextValue = "36 kg × 10"
        content.crownActive = true
        return content
    }

    /// SIGUE-A: un nombre largo en el título del descanso, con pulso.
    public static var longTitleRest: WatchScreenContent {
        var content = resting
        content.line = longTitle.line
        return content
    }

    /// «−30» ya no quita nada (una pesada no baja de 2:00).
    public static var restingFloor: WatchScreenContent {
        var content = resting
        content.secondaryDisabled = true
        return content
    }

    /// Descanso abierto: cuenta hacia arriba; lo dice el botón.
    public static var openRest: WatchScreenContent {
        var content = WatchScreenContent(top: WatchText.rest, corner: .time("31:05"), line: "Press inclinado", big: "+1:12",
                                         unit: WatchText.openRest, primary: WatchText.endRest,
                                         bigAccessibility: WatchText.restSoFar("1:12"))
        content.primaryAccessibility = WatchText.startSetAccessibility(4)
        content.topTone = .secondary
        content.layout = .centered
        content.rail = .sets([.done, .done, .done, .pending])
        content.nextLabel = WatchText.nextSet(4, of: 4)
        content.nextValue = "34 kg × 10"
        content.focus = .rest
        return content
    }

    /// Serie por tiempo: la cuenta de 3-2-1 antes de empezar.
    public static var timedCountdown: WatchScreenContent {
        var content = WatchScreenContent(top: WatchText.getReady, corner: .time("31:05"), line: "Plancha", big: "3",
                                         unit: WatchText.of("0:45"), primary: WatchText.stop)
        content.topTone = .accent
        content.layout = .centered
        content.tone = .accent
        content.rail = .remaining(1)
        return content
    }

    /// Serie por tiempo: los últimos 3 s, en grande.
    public static var timedLast: WatchScreenContent {
        var content = timedCountdown
        content.top = WatchText.setNumber(2)
        content.topDetail = WatchText.ofCount(3)
        content.big = "3"
        content.unit = WatchText.seconds
        content.primary = WatchText.stop
        content.rail = .remaining(0.07)
        return content
    }

    /// La pausa: «Seguir entrenando» es lo principal; «Terminar» abajo.
    public static var paused: WatchScreenContent {
        var content = WatchScreenContent(top: WatchText.paused, line: "Empuje A", big: "31:05",
                                         unit: WatchText.setsSoFar(5, of: 16), primary: WatchText.keepTraining)
        content.topTone = .secondary
        content.layout = .centered
        content.tone = .muted
        content.rail = .sets(day)
        content.railTone = .muted
        content.destructive = WatchText.finish
        content.focus = .pause
        return content
    }

    /// Drop: «Bajar a 18».
    public static var drop: WatchScreenContent {
        var content = working
        content.top = WatchText.kindSet(WatchText.drop, 3, of: 4)
        content.topDetail = nil
        content.big = "26"
        content.tag = nil
        content.notice = "34 → 26 → 18"
        content.noticeParts = ["34", "26", "18"]
        content.noticeCurrent = 1
        content.titleDetail = nil
        content.primary = WatchText.dropTo("18 kg")
        return content
    }

    /// Un lado: «Izquierdo hecho».
    public static var oneSide: WatchScreenContent {
        var content = working
        content.line = "Remo con mancuerna"
        content.big = "22"
        content.tag = nil
        content.notice = WatchText.leftSide
        content.captionTone = .accent
        content.primary = WatchText.leftDone
        return content
    }

    /// Superserie: «Hecha · a A2».
    public static var superset: WatchScreenContent {
        var content = working
        content.top = WatchText.glued("A1 · ") + WatchText.setNumber(2)
        content.topDetail = WatchText.ofCount(3)
        content.line = WatchText.glued("A1 · Press inclinado")
        content.titleDetail = WatchText.countOf(2, 3)
        content.tag = nil
        content.primary = WatchText.doneTo("A2")
        return content
    }
}

#Preview("Reloj") {
    ScrollView(.horizontal) {
        HStack(spacing: CenitSpacing.l) {
            WatchFrame { WatchScreen(WatchSamples.working) }
            WatchFrame { WatchScreen(WatchSamples.counted) }
            WatchFrame { WatchScreen(WatchSamples.unsure) }
            WatchFrame { WatchScreen(WatchSamples.resting) }
            WatchFrame { WatchScreen(WatchSamples.nextExercise) }
            WatchFrame { WatchScreen(WatchSamples.offline) }.trainingType(.pierna)
        }
        .padding()
    }
}

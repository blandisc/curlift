import SwiftUI
import ImageIO
import CenitCore
import CenitDesign
import CenitMotion

/// La app del reloj (Apple Watch v1): elige la pantalla según lo que pasa.
///
/// - "Tu reloj contó la serie" manda mientras haya una serie por confirmar.
/// - Si no, la sesión (la del iPhone o la del reloj sin iPhone): en serie o descanso.
/// - Fuera del entrenamiento: la rutina de hoy con "Empezar", o "Terminaste".
/// Deslizando a la izquierda (solo sin iPhone) está "Terminar entrenamiento"; en Debug, también la vista de depuración.
struct WatchRootView: View {
    let manager: WorkoutManager
    let connector: WatchConnector
    @State private var page = WatchRootView.launchPage

    /// Debug, para capturas: `-cenitRelojPagina controles | terminar` abre la página de controles (y la confirmación).
    static var launchArgument: String? {
        #if DEBUG
        let arguments = ProcessInfo.processInfo.arguments
        guard let i = arguments.firstIndex(of: "-cenitRelojPagina"), arguments.indices.contains(i + 1) else { return nil }
        return arguments[i + 1]
        #else
        return nil
        #endif
    }

    private static var launchPage: Page {
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("-cenitRelojRutinas") { return .routines }
        // Las demos de una página (`WatchDemo`): Controles y sus preguntas, la rutina en sesión y «Tus rutinas».
        switch WatchDemo.name {
        case "controles", "corregir-serie", "quitar-serie", "terminar", "descartar", "controles-libre", "controles-pausa", "controles-sin-iphone",
             "controles-conectando", "pausa-terminar", "terminar-sin-iphone": return .controls
        case "rutina-sesion": return .routine
        case "rutinas", "rutinas-vacio": return .routines
        default: break
        }
        #endif
        return launchArgument == nil ? .session : .controls
    }
    enum Page: Hashable { case controls, session, routine, routines }

    /// Debug: la demo que abre una pregunta de Controles (`terminar`, `descartar`).
    static var demoPage: String? {
        #if DEBUG
        return WatchDemo.name
        #else
        return nil
        #endif
    }

    var body: some View {
        if manager.isFinishing {
            // Confirmaste «Terminar»: fuera de la sesión ya, mientras el iPhone contesta (con su Fin llega la final).
            WatchFinishingView(since: manager.finishRequestedAt ?? .now, now: WatchSessionScreen.frozenNow) {
                Task { await manager.finishOnWatch() }
            }
            .trainingType(trainingType)
        } else {
            pages
        }
    }

    private var pages: some View {
        // La pantalla ocupa todo el reloj (208 × 248, como el diseño). watchOS siempre muestra la hora arriba a la derecha:
        // la fila de arriba le deja su lugar (`WatchScreen.HeaderPlacement.systemClock`). Deslizando: a la izquierda los
        // controles y grabar; a la derecha, la rutina.
        TabView(selection: $page) {
            // Controles solo entrenando: fuera del entrenamiento no hay nada que controlar (lo que aprende el reloj se elige
            // en el iPhone). Después de «Otra serie», «Saltar ejercicio» o «Deshacer», vuelve sola a la serie.
            if manager.phase == .running && manager.prompt == nil { WatchControlsPage(manager: manager, back: { page = .session }, choose: { page = .routine }).tag(Page.controls) }
            WatchSessionScreen(manager: manager, connector: connector)
                .ignoresSafeArea()
                // El pulso que se pierde se dice («♥ –»), no desaparece.
                .environment(\.watchPulseLost, manager.pulseStatus == .stalled || manager.pulseStatus == .unavailable)
                // En el descanso entre ejercicios, tocar la pantalla abre la elección del ejercicio.
                .environment(\.watchChooseExercise, showsRoutine ? { page = .routine } : nil)
                .environment(\.watchChooseRoutine, showsRoutines ? { page = .routines } : nil)
                .tag(Page.session)
            // Las listas llegan hasta arriba, con su título junto a la hora (como la sesión).
            if showsRoutine {
                WatchRoutinePage(manager: manager) { page = .session }
                    .ignoresSafeArea()
                    .tag(Page.routine)
            } else if showsRoutines {
                // Fuera del entrenamiento, a la derecha, todas tus rutinas.
                WatchRoutinesPage(manager: manager, connector: connector) { page = .session }
                    .ignoresSafeArea()
                    .tag(Page.routines)
            }
        }
        .onChange(of: manager.prompt?.id, initial: true) { _, id in
            if id != nil { page = .session }
        }
        .tabViewStyle(.page(indexDisplayMode: .never))
        // Sin puntitos de página; chocaban con el aro en el borde de abajo.
        .trainingType(trainingType)
        .task { connector.activate() }
    }

    /// La lista de la rutina solo existe entrenando.
    private var showsRoutine: Bool {
        manager.phase == .running && manager.prompt == nil && manager.currentState?.display?.exercises?.isEmpty == false
    }

    /// «Tus rutinas», fuera del entrenamiento: siempre, porque «Libre» también se elige ahí.
    private var showsRoutines: Bool {
        manager.phase == .idle && manager.finishedSummary == nil && !manager.finishedOffline && manager.outcome == nil
            && manager.leftover == nil
    }

    private var trainingType: TrainingType {
        let raw = manager.currentState?.display?.trainingType ?? manager.leftover.flatMap { $0.offline ?? $0.replica }?.trainingType
            ?? connector.routine(chosen: manager.chosenRoutineKey)?.trainingType
        return raw.flatMap(TrainingType.init(rawValue:)) ?? .empuje
    }
}

extension EnvironmentValues {
    /// Abre la elección del ejercicio («Sigue» · «o hacer ahora»).
    @Entry var watchChooseExercise: (() -> Void)?
    /// RUTINA-A: abre «Tus rutinas» desde el inicio.
    @Entry var watchChooseRoutine: (() -> Void)?
}

/// La pantalla de ahora, redibujada cada segundo (el tiempo, la cuenta atrás y las marcas avanzan solos).
struct WatchSessionScreen: View {
    let manager: WorkoutManager
    let connector: WatchConnector
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.isLuminanceReduced) private var reduced
    @State private var editing: RepsPrompt?
    @State private var exercise: WatchExercisePage?
    /// Las series récord de esta sesión (su tramo del riel queda en oro hasta el final).
    @State private var records: Set<SetRef> = []
    /// Lo último que se apuntó (peso y reps de «¿Cuántas reps?»): el título del descanso tras un récord lo dice.
    @State private var lastLogged: WatchLoad?

    /// `descanso-record`: la carga de la serie récord (en la demo no hubo serie que la diera).
    private var demoRecordLoad: String? {
        #if DEBUG
        WatchDemo.recordLoad
        #else
        nil
        #endif
    }
    /// «Terminar» en la pausa pregunta antes, como en Controles.
    @State private var confirmingFinish = false

    var body: some View {
        // Una vez por segundo (el reloj del descanso). El contador de 8 s de «¿Fueron N reps?» avanza fluido por su cuenta,
        // en el riel (`WatchRailMode.draining`): antes la pantalla entera se redibujaba 20 veces por segundo para moverlo.
        TimelineView(schedule) { context in
            screen(at: Self.now(context.date))
        }
        .sheet(item: $exercise) { page in
            WatchExerciseSheet(page: page, connector: connector, manager: manager)
        }
        .sheet(isPresented: $confirmingFinish) {
            WatchFinishQuestion(manager: manager) { confirmingFinish = false }
        }
        #if DEBUG
        .task {
            if WatchDemo.name?.hasPrefix("ficha") == true, let display = manager.currentState?.display {
                exercise = WatchExercisePage(display)
            }
            // `corregir` y `corregir-peso`: la hoja de «Corregir» abierta sobre la serie que contó el reloj.
            guard WatchDemo.name == "corregir" || WatchDemo.name == "corregir-peso" else { return }
            try? await Task.sleep(for: .milliseconds(600))
            editing = manager.prompt
        }
        #endif
        .onChange(of: manager.currentState?.display?.recordSet) { _, record in
            if let record { records.insert(record) }
        }
        .onChange(of: manager.currentState?.display?.exerciseID) { _, _ in exercise = nil }
        .onChange(of: manager.currentState?.display?.clockStart) { _, _ in records = [] }
        // La pregunta de la pausa no se queda abierta encima del final (ni de otra fase).
        .onChange(of: manager.phase) { _, _ in confirmingFinish = false; exercise = nil }
        .onChange(of: manager.isPaused) { _, paused in if !paused { confirmingFinish = false } }
        // Cambió la pantalla: su botón principal nuevo espera un momento antes de aceptar toques.
        .onChange(of: screenKey(at: .now)) { _, _ in manager.primaryChanged() }
        .onChange(of: manager.prompt) { _, prompt in
            if let editing, prompt?.id != editing.id { self.editing = nil }
            if let prompt { exercise = nil; lastLogged = WatchLoad(weight: prompt.weight, reps: prompt.reps) }
        }
        .sheet(item: $editing) { prompt in
            WatchLoadEditor(prompt: prompt, unit: manager.currentState?.display?.unit ?? connector.plan?.unit ?? .kilograms,
                            stepKilograms: manager.currentState?.display?.weightStep) { weight, reps in
                guard manager.prompt?.id == prompt.id else { editing = nil; return }
                manager.resolve(prompt.review(weight: weight, reps: reps), closing: .button)
                editing = nil
            } discard: {
                guard manager.prompt?.id == prompt.id else { editing = nil; return }
                manager.resolve(prompt.notASet)
                editing = nil
            }
            // Sin la X del sistema; se sale con «Guardar» o «No fue una serie».
            .toolbar(.hidden, for: .navigationBar)
        }
    }

    /// La hora quieta de una demo (nil fuera de ellas): `terminando-espera` se queda en los primeros 8 s.
    static var frozenNow: Date? {
        #if DEBUG
        return WatchDemo.frozenAt
        #else
        return nil
        #endif
    }

    /// La hora de la pantalla; en las demos, quieta (cada captura sale igual).
    static func now(_ date: Date) -> Date {
        #if DEBUG
        return WatchDemo.frozenAt ?? date
        #else
        return date
        #endif
    }

    private var schedule: AnimationTimelineSchedule {
        // Con la muñeca abajo, una vez por minuto.
        AnimationTimelineSchedule(minimumInterval: reduced ? 60 : 1, paused: false)
    }

    /// Qué pantalla es (para la transición de 0.25 s entre serie, descanso, el inicio y el final).
    private func screenKey(at now: Date) -> String {
        if manager.askShort != nil || manager.finishedSummary != nil { return "final" }
        if manager.outcome != nil { return "outcome" }
        if manager.leftover != nil { return "a-medias" }
        if manager.prompt != nil { return "prompt" }
        guard let display = manager.currentState?.display, manager.phase == .running || manager.phase == .starting else { return "idle" }
        if display.clockPausedAt != nil { return "pausa" }
        return "\(display.phase)"
    }

    @ViewBuilder private func screen(at now: Date) -> some View {
        ZStack {
            content(at: now)
                .id(screenKey(at: now))
                .transition(reduceMotion ? .identity : WatchMetrics.screenSwap)
        }
        // 0.25 s con porqué (cambia lo que toca hacer); sin movimiento con Reducir movimiento.
        .animation(reduceMotion ? nil : WatchMetrics.screenChange, value: screenKey(at: now))
    }

    @ViewBuilder private func content(at now: Date) -> some View {
        if let lasted = manager.askShort {
            // Sin iPhone, una sesión muy corta pregunta antes de guardarse.
            WatchScreen(WatchScreens.shortSession(seconds: lasted, healthDenied: manager.healthDenied), header: .systemClock,
                        primaryAction: { manager.guarded { Task { await manager.saveShort() } } },
                        secondaryAction: { Task { await manager.dontSaveShort() } })
        } else if let done = manager.finishedSummary {
            // También la muy corta va al final, que se guarda solo; «No guardar» pregunta.
            WatchFinishView(manager: manager, done: done)
        } else if let prompt = manager.prompt {
            WatchCountedScreen(manager: manager, prompt: prompt, now: now,
                               unit: manager.currentState?.display?.unit ?? connector.plan?.unit ?? .kilograms) {
                if let open = manager.promptSecondary(prompt) { editing = open }
            }
        } else if let display = manager.currentState?.display, display.phase == .choosing,
                  manager.phase == .running || manager.phase == .starting {
            // Libre: se elige el ejercicio; al acabarlo, se vuelve aquí. Primero los tuyos (los que manda el iPhone o los de
            // tus rutinas), luego los básicos.
            WatchPickList(title: manager.waitsForPhone ? WatchText.connecting : WatchText.chooseExercise, rows: WatchConnector.withBasics(display.freeChoices ?? []).map { choice in
                WatchPickRow(id: choice.key, title: choice.name,
                             // La carga siempre igual, «60 kg × 8».
                             detail: choice.target?.seconds.map { WatchText.secondsAccessibility($0) } ?? choice.last.map {
                                 WatchScreens.load($0, display.unit)
                             })
            }, empty: (WatchText.chooseExercise, WatchText.toDownload, WatchText.finishFree),
               onSelect: { manager.addExercise($0.id) }, onEmptyAction: { Task { await manager.finishWorkout() } },
               // LIBRE-A: con algo hecho, se termina desde aquí, sin buscar Controles.
               footer: (display.setsProgress?.done ?? 0) > 0 ? (WatchText.finish, { confirmingFinish = true }) : nil)
        } else if let display = manager.currentState?.display, display.clockPausedAt != nil, display.phase != .finished,
                  manager.phase == .running {
            WatchScreen(WatchScreens.paused(display, now: now, records: records, heartRate: manager.heartRate), header: .systemClock,
                        primaryAction: { manager.guarded(manager.togglePause) }, destructiveAction: { confirmingFinish = true })
        } else if let display = manager.currentState?.display, display.phase != .finished,
                  manager.phase == .running || manager.phase == .starting {
            WatchWorkingScreen(manager: manager, display: display, now: now, notice: manager.notice(at: now), records: records,
                               recordLoad: demoRecordLoad ?? lastLogged.map {
                                   WatchScreens.load($0, display.unit)
                               }, openExercise: { exercise = WatchExercisePage($0) }, readingExercise: exercise != nil)
        } else {
            WatchIdleScreen(manager: manager, connector: connector)
        }
    }
}

/// "¿Fueron 10 reps?": la Digital Crown corrige el número.
struct WatchCountedScreen: View {
    let manager: WorkoutManager
    let prompt: RepsPrompt
    let now: Date
    let unit: WeightUnit
    let change: () -> Void
    @FocusState private var focused: Bool

    private var repsSelection: Binding<Double> {
        Binding(get: { Double(manager.prompt?.reps ?? prompt.reps) }, set: { value in
            guard let current = manager.prompt, current.id == prompt.id else { return }
            let count = Int(value.rounded())
            if count != current.reps { manager.turnCrown(to: count) }
        })
    }

    private var content: WatchScreenContent {
        prompt.isManual ? WatchScreens.adjusting(prompt, now: now, unit: unit, heartRate: manager.heartRate)
            : WatchScreens.counted(prompt, now: now, countsOff: manager.countsOff(prompt.exerciseKey), unit: unit,
                                   heartRate: manager.heartRate)
    }

    var body: some View {
        WatchScreen(content, header: .systemClock,
                    primaryAction: {
                        guard let open = manager.prompt, open.id == prompt.id else { return }
                        manager.guarded { manager.resolve(open.review, byTouch: true) }
                    }, secondaryAction: change)
            .focusable()
            .focusEffectDisabled()
            .focused($focused)
            .digitalCrownRotation(repsSelection, from: Double(RepsPrompt.repRange.lowerBound),
                                  through: Double(RepsPrompt.repRange.upperBound), by: 1, sensitivity: .medium,
                                  isContinuous: false, isHapticFeedbackEnabled: true)
            .scrollIndicators(.hidden)
            .digitalCrownAccessory(.hidden)
            .defaultFocus($focused, true)
            .task(id: prompt.id) {
                do { try await Task.sleep(for: .milliseconds(150)) } catch { return }
                focused = true
            }
            .accessibilityAdjustableAction { direction in
                guard manager.prompt?.id == prompt.id else { return }
                switch direction {
                case .increment: manager.turnCrown(to: prompt.reps + 1)
                case .decrement: manager.turnCrown(to: prompt.reps - 1)
                @unknown default: break
                }
            }
    }
}

/// En serie y en el descanso, con la corona sobre el peso: girar mueve el peso de la serie que toca (en el descanso, la que
/// sigue) en el color del tipo; al soltar un momento, el peso va al iPhone (o a la sesión del reloj). "Hecha" recién tocada
/// se queda un instante con "✓ Serie N".
struct WatchWorkingScreen: View {
    let manager: WorkoutManager
    let display: WatchSetDisplay
    let now: Date
    let notice: WatchScreens.Notice?
    var records: Set<SetRef> = []
    var recordLoad: String?
    let openExercise: (WatchSetDisplay) -> Void
    let readingExercise: Bool

    @State private var previousExercise: WatchSetDisplay?

    private func showExercise() {
        focused = false
        openExercise(manager.marked?.display ?? display)
    }

    private func showRestExercise(_ content: WatchScreenContent) {
        // Un récord entre ejercicios pertenece al anterior, no al que sigue.
        guard content.isRecordNotice, let record = display.recordSet, record.slot != display.ref?.slot else {
            showExercise()
            return
        }
        focused = false
        if let previousExercise, previousExercise.ref?.slot == record.slot {
            openExercise(previousExercise)
        } else {
            var previous = display
            previous.exercise = content.line
            previous.exerciseID = nil
            previous.exerciseDetail = nil
            previous.lastTime = nil
            openExercise(previous)
        }
    }
    @Environment(\.isLuminanceReduced) private var reduced
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.watchChooseExercise) private var chooseExercise
    @State private var crown: Double = 0
    @State private var editing: Double?
    /// La serie cuyo peso propuesto ya se aceptó.
    @State private var acceptedOffer: SetRef?
    @State private var send: Task<Void, Never>?
    /// Desde cuándo se ve el aviso de ahora (cambia con el aviso o con la serie).
    @State private var noticeAt: Date?
    @FocusState private var focused: Bool

    /// El paso de la corona: el del iPhone en este ejercicio; sin él, 2.5 kg o 5 lb.
    private var pounds: Bool { display.unit == .pounds }
    private var step: Double { CrownWeight.step(kilograms: display.weightStep, pounds: pounds) }
    /// El peso (en la unidad que se ve) desde el que la corona cuenta pasos: `crown` son pasos, no kilos.
    @State private var crownStart: Double = 0
    private var crownRange: ClosedRange<Double> { CrownWeight.notches(start: crownStart, step: step) }

    private var resting: Bool { display.phase == .resting && manager.marked == nil }
    /// El descanso que cambia de ejercicio (lo grande es el que sigue).
    private var betweenExercises: Bool { display.setNumber == 1 && display.exerciseCount > 1 }

    var body: some View {
        Group {
            if resting {
                WatchScreen(noticeRead ? restingContent.settled() : restingContent, header: .systemClock, primaryAction: { manager.guarded(manager.skipRest) },
                            secondaryAction: { manager.guarded(manager.shortenRest) },
                            tertiaryAction: { manager.guarded { manager.extendRest() } },
                            offerAction: { manager.guarded(acceptOffer) }, exerciseAction: { showRestExercise(restingContent) })
                    // El tramo lleno vibra. El de tiempo ya vibra al acabar; el del pulso, al llegar a la meta.
                    .sensoryFeedback(.success, trigger: pulseGoalReached) { _, reached in reached }
                    // Entre ejercicios, tocar fuera de los botones abre «Sigue» · «o hacer ahora».
                    .contentShape(Rectangle())
                    .onTapGesture { if betweenExercises { chooseExercise?() } }
            } else {
                WatchScreen(noticeRead ? working.settled() : working, header: .systemClock, primaryAction: manager.primaryAction,
                            exerciseAction: showExercise)
                    // Con la muñeca abajo (o Reducir movimiento) el ejercicio vuelve sin animar.
                    .animation(reduced || reduceMotion ? nil : WatchMetrics.screenChange, value: noticeRead)
            }
        }
            .onChange(of: noticeKey, initial: true) { old, new in
                // El mismo aviso que ya se leyó en la serie no vuelve a tapar el ejercicio en el descanso.
                if resting, let old, let new, old.split(separator: "|").last == new.split(separator: "|").last { return }
                noticeAt = now
            }
            .background {
                Color.clear
                    .focusable(!readingExercise && display.seconds == nil && display.phase != .finished)
                    .focusEffectDisabled()
                    .focused($focused)
                    .digitalCrownRotation($crown, from: crownRange.lowerBound, through: crownRange.upperBound, by: 1, sensitivity: .medium,
                                          isContinuous: false, isHapticFeedbackEnabled: true)
            }
            .onAppear { reset() }
            .onChange(of: display) { old, new in
                if old.ref?.slot != new.ref?.slot { previousExercise = old }
                if old.ref != new.ref { reset() }
            }
            .onChange(of: display.phase) { _, _ in reset() }
            // El peso cambió en el iPhone: la corona sigue desde ahí, no desde el de antes.
            .onChange(of: display.load.weight) { _, _ in if editing == nil { reset() } }
            .onChange(of: readingExercise) { _, reading in focused = !reading }
            .onChange(of: crown) { _, value in if !readingExercise { turned(to: value) } }
            // Con VoiceOver, deslizar arriba o abajo cambia el peso (lo que hace la corona).
            .accessibilityAdjustableAction { direction in
                guard display.seconds == nil else { return }
                switch direction {
                case .increment: crown += 1
                case .decrement: crown -= 1
                @unknown default: break
                }
            }
            .accessibilityHint(display.seconds == nil ? Text(verbatim: WatchText.crownWeightHint) : Text(verbatim: ""))
    }

    /// «Usar 75 kg». Se quita al instante, sin esperar a que el iPhone conteste.
    private func acceptOffer() {
        guard let offer = display.offer else { return }
        acceptedOffer = display.ref
        manager.setWeight(offer.weight)
        Haptics.play(.click)
    }

    private var restingContent: WatchScreenContent {
        var display = display
        if acceptedOffer != nil, acceptedOffer == display.ref { display.offer = nil }
        return WatchScreens.resting(display, now: now, heartRate: manager.heartRate, reduced: reduced,
                             editingWeight: editing, records: records, recordLoad: recordLoad,
                             notice: notice == .unreachable ? notice : nil)
    }

    private var working: WatchScreenContent {
        WatchScreens.working(display, now: now, notice: notice, marked: manager.marked, editingWeight: editing,
                             countsOff: manager.countsOff(display.exerciseID), reduced: reduced,
                             heartRate: manager.heartRate, timedStart: manager.timedStart, records: records)
    }

    /// El aviso de la serie y de qué serie es: si cambia, vuelve a leerse completo.
    private var noticeKey: String? {
        let content = resting ? restingContent : working
        guard content.noticeBadge != nil, let text = content.notice else { return nil }
        return "\(display.ref.map { "\($0)" } ?? "")|\(text)"
    }

    /// El aviso ya se leyó completo `noticeFullSeconds`; vuelve el ejercicio y queda su símbolo.
    private var noticeRead: Bool {
        #if DEBUG
        if WatchDemo.noticeSettled { return true }
        #endif
        guard let noticeAt else { return false }
        return now.timeIntervalSince(noticeAt) >= WatchMetrics.noticeFullSeconds
    }

    /// El descanso por pulso llegó a su meta (el tramo de la que sigue, lleno).
    private var pulseGoalReached: Bool {
        guard let pulse = display.pulseRest, let bpm = manager.heartRate else { return false }
        return pulse.fraction(bpm: bpm, peak: nil) >= 1
    }

    private func reset() {
        send?.cancel()
        editing = nil
        crownStart = pounds ? (display.load.weight / CenitFormat.kilogramsPerPound).rounded() : display.load.weight
        crown = 0
        focused = true
        #if DEBUG
        // `serie-corona`, `descanso-corona`: la corona moviendo el peso.
        if let weight = WatchDemo.crownWeight { editing = weight }
        #endif
    }

    /// Lo que espera la corona quieta antes de mandar el peso (y, después, antes de dejar de pintarlo en el color del tipo).
    static let crownSettle: Duration = .milliseconds(500)

    private func turned(to notches: Double) {
        #if DEBUG
        // `serie-corona`, `descanso-corona`: el peso de la demo se queda (al acomodar la corona no se pisa).
        if WatchDemo.crownWeight != nil { return }
        #endif
        let value = CrownWeight.value(start: crownStart, notches: notches, step: step)
        let kilograms = pounds ? value * CenitFormat.kilogramsPerPound : value
        // Se compara en la unidad que se ve (34 kg son 74.96 lb: redondeado a 75 no es un cambio).
        let shown = pounds ? (display.load.weight / CenitFormat.kilogramsPerPound).rounded() : display.load.weight
        guard abs(value - shown) > 0.01 || editing != nil else { return }
        editing = kilograms
        manager.turnWeight(to: kilograms)
        send?.cancel()
        send = Task {
            // Al soltar la corona un momento, el peso va al iPhone (antes esperaba 1 s entero y se sentía lento).
            try? await Task.sleep(for: Self.crownSettle)
            guard !Task.isCancelled else { return }
            manager.commitWeight()
            try? await Task.sleep(for: Self.crownSettle)
            guard !Task.isCancelled else { return }
            editing = nil
        }
    }
}

// MARK: Ficha de solo lectura

/// Congela el ejercicio que se tocó aunque el descanso termine mientras se lee.
struct WatchExercisePage: Identifiable {
    let id = UUID()
    let name: String
    let key: String?
    let detail: WatchExerciseDetail?
    let last: String?

    @MainActor
    init(_ display: WatchSetDisplay) {
        name = display.exercise
        key = display.exerciseID
        var info = display.exerciseDetail
        #if DEBUG
        if WatchDemo.name != nil, display.exerciseID == "incline-press", display.exercise == WatchDemo.localized("incline-press") {
            info = WatchDemo.inclineDetail
        }
        #endif
        detail = info
        last = info?.last ?? (display.seconds == nil ? display.lastTime : nil).map {
            WatchScreens.load($0, display.unit)
        }
    }

    var combinedMark: Bool {
        detail?.lastIsRecord == true && detail?.last != nil && detail?.last == detail?.best
    }

    func videoRequest(currentKey: String?) -> WatchMessage? {
        guard detail?.hasVideo == true, let key, !key.isEmpty, currentKey == key else { return nil }
        return .action(.openExerciseVideo(key: key))
    }
}

private struct WatchExerciseSheet: View {
    let page: WatchExercisePage
    let connector: WatchConnector
    let manager: WorkoutManager

    private var videoRequest: WatchMessage? {
        guard connector.isPhoneReachable, manager.offline == nil, manager.phase == .running,
              manager.currentState?.display?.exerciseID == page.key else { return nil }
        return page.videoRequest(currentKey: manager.phoneState?.display?.exerciseID)
    }

    @Environment(\.dismiss) private var dismiss
    @Environment(\.trainingType) private var trainingType
    @State private var accepted: Bool?
    @State private var requesting = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: WatchMetrics.gapL) {
                Text(verbatim: page.name).watchFont(.title).accessibilityAddTraits(.isHeader)
                if let discs {
                    panel {
                        metric(WatchText.perSide, discs.plates, note: discs.note)
                        if let last = page.last, !page.combinedMark { metric(WatchText.exerciseLast, last) }
                    }
                    .accessibilityIdentifier("watch.exercise.plates")
                }
                if let detail = page.detail {
                    steps(detail.technique)
                    if detail.hasVideo {
                        if videoRequest != nil {
                            videoButton
                        }
                        if videoRequest == nil || accepted == false {
                            Text(verbatim: WatchText.exerciseConnect).watchFont(.note)
                        } else if accepted == true {
                            Text(verbatim: WatchText.exerciseSent).watchFont(.note)
                        }
                    }
                    if let note = detail.note { section(WatchText.exerciseNote, [note]) }
                    if !detail.muscle.isEmpty || !detail.equipment.isEmpty || detail.figurePNG != nil {
                        panel {
                            if let data = detail.figurePNG, let source = CGImageSourceCreateWithData(data as CFData, nil),
                               let figure = CGImageSourceCreateImageAtIndex(source, 0, nil) {
                                Image(decorative: figure, scale: 1).resizable().scaledToFit()
                            }
                            if !detail.muscle.isEmpty { metric(WatchText.exerciseMuscles, detail.muscle) }
                            if !detail.equipment.isEmpty { metric(WatchText.exerciseEquipment, detail.equipment) }
                        }
                    }
                } else {
                    Text(verbatim: WatchText.exerciseUnavailable).watchFont(.reading)
                }
                if (page.last != nil && !lastIsAbove) || page.detail?.best != nil || page.detail?.oneRepMax != nil || page.detail?.change30Days != nil {
                    heading(WatchText.exerciseProgress)
                    panel {
                        if let last = page.last, !lastIsAbove {
                            let label = page.combinedMark
                                ? WatchText.glued("\(WatchText.exerciseLast) · \(WatchText.exerciseBest)")
                                : WatchText.exerciseLast
                            metric(label, last)
                        }
                        if let best = page.detail?.best, !page.combinedMark { metric(WatchText.exerciseBest, best) }
                        if let maximum = page.detail?.oneRepMax { metric(WatchText.exerciseMax, maximum) }
                        if let change = page.detail?.change30Days { metric(WatchText.exerciseChange, change) }
                    }
                }
                if let history = page.detail?.history {
                    if history.isEmpty && page.last == nil {
                        section(WatchText.exerciseHistory, [WatchText.exerciseEmpty])
                    } else if !history.isEmpty {
                        VStack(alignment: .leading, spacing: WatchMetrics.gapM) {
                            heading(WatchText.exerciseHistory)
                            ForEach(history.indices, id: \.self) { index in
                                if index > 0 { Divider() }
                                if let split = history[index].range(of: " · ") {
                                    metric(String(history[index][..<split.lowerBound]), String(history[index][split.upperBound...]))
                                } else {
                                    Text(verbatim: history[index]).watchFont(.reading).fixedSize(horizontal: false, vertical: true)
                                }
                            }
                        }
                    }
                }
                if let detail = page.detail {
                    if let swaps = detail.swaps, !swaps.isEmpty, let key = page.key, manager.canReplace(key) {
                        swapList(swaps, key: key)
                    } else {
                        section(WatchText.exerciseAlternatives, detail.alternatives)
                    }
                }
                Button { dismiss() } label: { Text(verbatim: WatchText.exerciseBack) }
                    .buttonStyle(WatchButtonStyle())
                    .accessibilityIdentifier("watch.exercise.back")
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, WatchMetrics.gapM)
            .padding(.bottom, WatchMetrics.gapL)
        }
        .presentationBackground(Color(watch: WatchMetrics.background))
        .accessibilityIdentifier("watch.exercise.sheet")
    }

    /// DISCOS-A: los de la serie que toca, con el peso de ahora (el que movió la corona también).
    private var discs: (plates: String, note: String?)? {
        guard let display = manager.currentState?.display, display.exerciseID == page.key else { return nil }
        return WatchScreens.discs(display, detail: page.detail)
    }

    private var lastIsAbove: Bool { discs != nil && page.last != nil && !page.combinedMark }

    /// CAMBIAR-A: tocar uno cambia lo que falta de este ejercicio, solo hoy, y vuelve a la serie.
    private func swapList(_ swaps: [WatchSwap], key: String) -> some View {
        VStack(alignment: .leading, spacing: WatchMetrics.gapS) {
            heading(WatchText.switchTo)
            ForEach(swaps) { swap in
                Button {
                    if manager.replaceExercise(key, with: swap) { dismiss() }
                } label: {
                    WatchListRow(swap.name, detail: WatchScreens.swapLoad(swap, manager.currentState?.display?.unit ?? .kilograms))
                }
                .buttonStyle(WatchTileStyle(minHeight: WatchMetrics.buttonHeight + WatchMetrics.gapL, radius: WatchMetrics.rowRadius))
                .accessibilityIdentifier("watch.exercise.swap.\(swap.key)")
            }
        }
    }

    private var videoButton: some View {
        Button {
            guard let videoRequest, let data = try? videoRequest.encoded() else { return }
            guard !requesting else { return }
            requesting = true
            accepted = nil
            Task {
                accepted = await connector.requestVideo(data)
                requesting = false
            }
        } label: {
            Text(verbatim: WatchText.exerciseVideo)
        }
        .buttonStyle(WatchButtonStyle())
        .disabled(videoRequest == nil || requesting)
    }

    private func heading(_ title: String) -> some View {
        HStack(spacing: WatchMetrics.gapM) {
            Text(verbatim: title).watchFont(.reading)
                .foregroundStyle(trainingType.plateColor)
                .fixedSize(horizontal: false, vertical: true)
                .layoutPriority(1)
                .accessibilityAddTraits(.isHeader)
            VStack { Divider() }.frame(maxWidth: .infinity)
        }
    }

    private func panel<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: WatchMetrics.gapM, content: content)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(WatchMetrics.rowPadding)
            .background(Color(watch: WatchMetrics.buttonFill), in: RoundedRectangle(cornerRadius: WatchMetrics.rowRadius))
    }

    @ViewBuilder private func steps(_ lines: [String]) -> some View {
        let values = lines.filter { !$0.isEmpty }
        if !values.isEmpty {
            VStack(alignment: .leading, spacing: WatchMetrics.gapM) {
                heading(WatchText.exerciseTechnique)
                ForEach(values.indices, id: \.self) { index in
                    HStack(alignment: .firstTextBaseline, spacing: WatchMetrics.gapM) {
                        Text(verbatim: (index + 1).formatted()).watchFont(.reading)
                            .foregroundStyle(trainingType.plateColor).fixedSize()
                        Text(verbatim: values[index]).watchFont(.reading).fontWeight(.regular)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .accessibilityElement(children: .combine)
                }
            }
        }
    }

    private func metric(_ label: String, _ value: String, note: String? = nil) -> some View {
        VStack(alignment: .leading, spacing: WatchMetrics.gapXS) {
            Text(verbatim: label).watchFont(.note).foregroundStyle(Color(watch: WatchMetrics.readingColor))
                .fixedSize(horizontal: false, vertical: true)
            Text(verbatim: value).watchFont(.reading).fixedSize(horizontal: false, vertical: true)
            if let note {
                Text(verbatim: note).watchFont(.note).foregroundStyle(Color(watch: WatchMetrics.readingColor))
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder
    private func section(_ title: String, _ lines: [String]) -> some View {
        let values = lines.filter { !$0.isEmpty }
        if !values.isEmpty {
            VStack(alignment: .leading, spacing: WatchMetrics.gapS) {
                heading(title)
                ForEach(values.indices, id: \.self) { index in
                    if index > 0 { Divider().padding(.vertical, WatchMetrics.gapS) }
                    Text(verbatim: values[index]).watchFont(.reading).fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }
}

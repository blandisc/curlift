import SwiftUI
import SwiftData
import CenitCore
import CenitDesign
import CenitMotion
import CenitInsights

/// La sesión a pantalla completa (Sesión v10) y, al terminar, el Fin (v3) en la misma cubierta.
struct SessionScreen: View {
    @Bindable var model: SessionModel
    /// Cerrar la cubierta sin terminar: la sesión sigue abierta y aparece la mini barra sobre las pestañas.
    var onMinimize: () -> Void
    /// Guardar (Fin) o descartar: la sesión se cierra.
    var onClose: () -> Void

    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.modelContext) private var context
    /// La primera sesión en Cénit: se decide al empezar (antes no había ningún entrenamiento guardado).
    @State private var isFirst: Bool?

    var body: some View {
        Group {
            if let summary = model.summary {
                FinView(summary: summary, routineKey: model.routineKey, mode: .justFinished, effort: model.effort,
                        trace: model.healthReport?.trace ?? [], zones: model.healthReport?.zones,
                        bodyweightIDs: model.bodyweightIDs, pairIDs: model.pairIDs, insight: model.summaryInsight?.text,
                        comparison: model.summaryComparison, previousVolume: model.previousVolume,
                        trainingMax: FinTrainingMax.rows(model.trainingMaxUpdates) { key in
                            model.session.exercises.first { $0.exerciseID == key }?.name
                        },
                        note: model.note,
                        exerciseNotes: model.todayNotes,
                        onEffort: { model.setSessionEffort($0) },
                        onNote: { model.setNote($0) },
                        onSave: { model.save(); onClose() },
                        onContinue: model.canContinueTraining ? { model.continueTraining() } : nil,
                        extraSetExercise: model.extraSetExercise,
                        onUndoFinalSet: { model.continueTraining(undoFinalSet: true) },
                        onSaveAsRoutine: model.isFree && !model.session.logs.isEmpty ? { model.saveAsRoutine(named: $0) } : nil,
                        savedRoutineName: model.savedRoutineName,
                        suggestedRoutineName: FreeSessionRoutine.suggestedName(for: model.session.startedAt),
                        firstSession: isFirst == true,
                        offersHealth: isFirst == true && OnboardingState.existing(in: context)?.healthRequestedAt == nil)
                    // De la última serie al Fin con un zoom (la placa crece hasta ser la portada), no un fundido. Con
                    // Reducir movimiento, solo el fundido.
                    .transition(CenitMotion.transition(.scale(scale: Self.finZoom, anchor: .top).combined(with: .opacity),
                                                       reduceMotion: reduceMotion))
            } else {
                SessionView(model: model, onMinimize: onMinimize, onClose: onClose)
                    .transition(CenitMotion.transition(.scale(scale: Self.sessionZoom, anchor: .top).combined(with: .opacity),
                                                       reduceMotion: reduceMotion))
            }
        }
        .animation(CenitMotion.animation(CenitMotion.travel, reduceMotion: reduceMotion), value: model.summary != nil)
        .onAppear {
            guard isFirst == nil else { return }
            // La sesión abierta ya tiene su entrenamiento guardado (sin terminar): cuentan solo los terminados.
            isFirst = ((try? context.fetchCount(FetchDescriptor<Workout>(predicate: #Predicate { $0.endedAt != nil }))) ?? 0) == 0
        }
        .cenitBalancedEdges()
        .trainingType(model.type)
        .saveProblemNotice()
        // En el Fin, si la app pasa a segundo plano sin "Guardar", lo elegido se guarda y Salud termina de escribir.
        .onChange(of: scenePhase) { _, phase in
            guard phase == .background, model.summary != nil else { return }
            let task = model.persistForBackground()
            BackgroundWork.finish("Curlift: guardar en Salud") { await task?.value }
        }
    }
}

extension SessionScreen {
    /// De dónde llega el Fin: un poco más chico, como la placa que crece.
    static let finZoom: CGFloat = 0.9
    /// A dónde se va la sesión: un poco más grande, detrás de la portada.
    static let sessionZoom: CGFloat = 1.06
}

/// Pide tiempo de segundo plano mientras termina una tarea (guardar en Salud al salir de la app en el Fin).
@MainActor
enum BackgroundWork {
    static func finish(_ name: String, _ work: @escaping @MainActor () async -> Void) {
        var id = UIBackgroundTaskIdentifier.invalid
        id = UIApplication.shared.beginBackgroundTask(withName: name) {
            UIApplication.shared.endBackgroundTask(id)
            id = .invalid
        }
        Task { @MainActor in
            await work()
            if id != .invalid { UIApplication.shared.endBackgroundTask(id) }
        }
    }
}

struct SessionView: View {
    @Bindable var model: SessionModel
    var onMinimize: () -> Void
    var onClose: () -> Void

    @Environment(\.horizontalSizeClass) private var sizeClass
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var plateVisible = true
    @State private var lastPrimaryTap: ContinuousClock.Instant?
    /// Lo que mide la tarjeta, el renglón que sigue bajo ella y lo que se ve de la lista.
    @State private var plateHeight: CGFloat = 0
    @State private var afterPlate: (slot: String, height: CGFloat)?
    @State private var listViewport: CGFloat = 0
    /// La sombra bajo la barra de arriba solo sale cuando algo pasa por debajo; con la lista arriba la barra se funde con la
    /// pantalla.
    @State private var scrolledUnder = false
    /// Más ancha que alta: el título y la barra se acomodan distinto; la columna sigue siendo una.
    @State private var landscape = false
    @State private var topInset: CGFloat = 0
    /// Si el título grande ("Empuje B") se ve: mientras se ve, la cabecera fija no repite el nombre (se marca una vez).
    @State private var titleVisible = true
    /// Los aros de pulso, tiempo y series se ven en la lista: arriba no se repiten.
    @State private var statsVisible = true
    /// La lista ya se acomodó una vez desde que se abrió la sesión.
    @State private var hasSettledBlock = false
    /// «Avísame al acabar» en el primer descanso; se queda hasta que el descanso termina.
    @State private var asksRestAlert = false
    @State private var restAlertAnswer: Bool?
    @State private var requestingRestAlert = false
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver
    /// Ajustes: sonido y vibración al terminar el descanso y la pantalla encendida (`AppSettings`).
    @Query private var settingsList: [AppSettings]
    /// El golpe de éxito del récord, 150 ms después del de la serie: separados se sienten como dos cosas.
    @State private var recordHaptic = 0
    /// Lo que se separa el golpe del récord del de la serie.
    static let recordHapticDelay: Duration = .milliseconds(150)
    /// Lo que la placa deja ver el anillo cerrado en menta antes de volver al número.
    static let readyHold: Duration = .milliseconds(600)

    var body: some View {
        let settings = settingsList.first
        VStack(spacing: 0) {
            content
                // La tarjeta se funde con el fondo al llegar al pie, sin una orilla cortada.
                .mask {
                    VStack(spacing: 0) {
                        Color.black // diseño: libre — máscara
                        // diseño: libre — negro de máscara, no un color de la pantalla
                        LinearGradient(colors: [.black, .clear], startPoint: .top, endPoint: .bottom)
                            .frame(height: CenitSpacing.stack)
                    }
                    .ignoresSafeArea(edges: [.top, .horizontal])
                }
            // La lista termina arriba del pie fijo y ambos se apoyan sobre el mismo fondo de la sesión.
            footer
        }
            // La forma de la pantalla entera, no lo que dejan libre los botones de abajo: con dos avisos abajo, el Duo
            // abierto y parado quedaba "más ancho que alto" y saltaba a dos columnas.
            .onGeometryChange(for: Bool.self) { Self.isLandscape($0.size, safeArea: $0.safeAreaInsets) } action: { landscape = $0 }
            .onGeometryChange(for: CGFloat.self) { $0.safeAreaInsets.top } action: { topInset = $0 }
            .overlay(alignment: .top) {
                if usesPortraitHeader {
                    header
                        .padding(.trailing, Self.portraitStatusCluster)
                        .padding(.top, Self.portraitStatusLift)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                        .ignoresSafeArea(edges: .top)
                }
            }
            .cenitSessionBackground()
            .foregroundStyle(CenitColor.label)
            .sensoryFeedback(.impact(weight: .medium), trigger: model.tickCount)
            .sensoryFeedback(trigger: model.readyCount) { _, _ in settings?.restEndVibration ?? true ? .success : nil }
            .onChange(of: model.readyCount) { if settings?.restEndSound ?? true { RestEndSound.play() } }
            .sensoryFeedback(.impact(weight: .light), trigger: model.noRestCount)
            // El cronómetro llegó al objetivo de la serie.
            .sensoryFeedback(.success, trigger: model.stopwatchReachedCount)
            // Primero el golpe medio de la serie y, 150 ms después, el de éxito del récord (antes sonaban juntos).
            .sensoryFeedback(.success, trigger: recordHaptic)
            .onChange(of: model.recordCount) {
                Task {
                    try? await Task.sleep(for: Self.recordHapticDelay)
                    recordHaptic += 1
                }
            }
            // Un toque ligero en 3, 2 y 1 antes de que termine el descanso (con "Vibrar al terminar" de Ajustes).
            .sensoryFeedback(trigger: model.countdownCount) { _, _ in
                settings?.restEndVibration ?? true ? .impact(weight: .light) : nil
            }
            // Deshacer se siente en la mano.
            .sensoryFeedback(.impact(weight: .light), trigger: model.undoCount)
            // El anillo se queda un momento en menta y luego vuelve el número de la serie.
            .task(id: model.readyRest) {
                guard model.readyRest != nil else { return }
                try? await Task.sleep(for: Self.readyHold)
                withAnimation(CenitMotion.animation(CenitMotion.settle, reduceMotion: reduceMotion)) { model.settleReadyRest() }
            }
            .sheet(item: $model.destination) { destination in
                SessionDestinationView(destination: destination, model: model,
                                       onFinish: { withAnimation(motion) { model.finish() } },
                                       onDiscard: { model.discard(); onClose() })
            }
            .animation(motion, value: model.isReordering)
            .animation(motion, value: model.isPaused)
            // El modelo del teléfono, listo para "por qué sube", las notas rápidas y la frase del Fin (no espera).
            .task { model.insights.prewarm([.progression, .quickNotes, .workoutSummary]) }
            // El primer descanso es el momento de ofrecer el aviso (una sola vez): «Avísame al acabar», en la fila de abajo.
            .task(id: model.isResting) {
                guard model.isResting else {
                    if asksRestAlert { withAnimation(motion) { asksRestAlert = false } }
                    return
                }
                guard model.restAlert != nil, !asksRestAlert, await RestAlertPermission.shouldAsk(),
                      !Task.isCancelled, model.isResting else { return }
                withAnimation(motion) { asksRestAlert = true }
            }
    }

    // Una sola columna en todos los teléfonos y posturas. Antes, con el Duo acostado, la lista y la placa iban en dos.

    /// La tarjeta (con su aire de arriba y abajo) y el renglón que sigue caben enteros en lo que se ve.
    nonisolated static func fitsWithNext(plate: CGFloat, next: CGFloat, viewport: CGFloat) -> Bool {
        plate > 0 && next > 0 && plate + 2 * CenitSpacing.group + next <= viewport // diseño: libre — suma la placa y su aire de arriba y abajo
    }

    private var motion: Animation? {
        CenitMotion.animation(CenitMotion.tick, reduceMotion: reduceMotion)
    }

    /// El encabezado original del Duo pasa a una capa con área táctil propia, en lugar de
    /// desplazar los botones fuera de los límites de la barra segura con relleno negativo.
    private var usesPortraitHeader: Bool {
        sizeClass == .regular && !landscape && topInset > Self.tallStatusBand
    }
    private static let tallStatusBand: CGFloat = 60
    private static let portraitStatusLift: CGFloat = 10
    private static let portraitStatusCluster: CGFloat = 130

    /// Más ancha que alta, contando lo que ocupan los botones de abajo (el área segura que dejan) como pantalla.
    nonisolated static func isLandscape(_ size: CGSize, safeArea: EdgeInsets) -> Bool {
        size.width + safeArea.leading + safeArea.trailing > size.height + safeArea.top + safeArea.bottom
    }

    /// La invitación y Deshacer comparten el pie: no salen juntas, salvo que VoiceOver mantenga Deshacer sin límite de tiempo.
    nonisolated static func allowsRestAlert(voiceOver: Bool, undoVisible: Bool, effortVisible: Bool) -> Bool {
        voiceOver || (!undoVisible && !effortVisible)
    }
    /// Al empezar una sesión se ven pulso, tiempo y series: la lista no baja sola. Si ya hay series hechas (vuelves a ella) o
    /// el peso y las reps quedarían fuera de la pantalla (acostado o con letra muy grande), sí va a la tarjeta.
    nonisolated static func staysOnTop(opening: Bool, setsDone: Int, landscape: Bool, largeText: Bool) -> Bool {
        opening && setsDone == 0 && !landscape && !largeText
    }
    /// El ancho de la columna: el de lectura con el Duo abierto y parado; acostado y en los demás, toda la pantalla.
    private var singleWidth: CGFloat { sizeClass == .regular && !landscape ? CenitWidth.reading : .infinity }

    /// La sesión libre sin una serie que toque: la placa vacía para agregar el siguiente ejercicio.
    private var showsFreePlate: Bool {
        model.isFree && model.current == nil && !model.isReordering
    }

    // MARK: Contenido

    /// Una sola lista para los dos anchos. Al abrir o cerrar el Duo no se reconstruye: no vuelve arriba y la cabecera (pausa
    /// y plan) se queda fija en los dos.
    private var content: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: landscape ? CenitSpacing.item : CenitSpacing.group) {
                    SessionTitle(model: model, inline: sizeClass == .regular, nameVisible: titleVisible, statsVisible: statsVisible,
                                 onStatsVisibility: { visible in withAnimation(motion) { statsVisible = visible } },
                                 onNameVisibility: { visible in withAnimation(motion) { titleVisible = visible } })
                    SessionList(model: model, motion: motion, onPlateVisibility: { plateVisible = $0 },
                                onPlateHeight: { plateHeight = $0 }, onAfterPlate: { afterPlate = ($0, $1) },
                                scrolled: scrolledUnder)
                    // Sesión libre sin nada pendiente: la placa vacía con "Agregar ejercicio" y "Los que más haces".
                    if showsFreePlate { FreeSessionPlate(model: model).padding(.top, CenitSpacing.item) }
                    if model.showsLegend { SetDotLegend().padding(.top, CenitSpacing.group) }
                }
                .padding(.horizontal, CenitSpacing.screenMargin)
                .padding(.bottom, CenitSpacing.stack)
            }
            .scrollIndicators(.hidden)
            .onScrollGeometryChange(for: CGFloat.self) { $0.containerSize.height - $0.contentInsets.top - $0.contentInsets.bottom } action: { _, h in listViewport = h }
            .onScrollGeometryChange(for: Bool.self) { $0.contentOffset.y + $0.contentInsets.top > 1 } action: { _, under in scrolledUnder = under }
            .scrollEdgeEffectStyle(.soft, for: .top)
            .scrollEdgeEffectHidden(!scrolledUnder, for: .top)
            // La cabecera queda fija bajo la hora y la isla: al desplazar, la lista pasa por debajo con el borde suave
            // del sistema (nunca se mete bajo el reloj).
            .safeAreaBar(edge: .top, spacing: 0) { if !usesPortraitHeader { header } }
            // Un solo protagonista: si la placa no se ve completa (al abrir o al pasar de ejercicio), la lista va hacia
            // ella. Al empezar no se mueve: con calentamiento, la tarjeta no cabía y la lista escondía pulso, tiempo y
            // series antes de que se vieran.
            .task(id: model.currentBlock) {
                let opening = !hasSettledBlock
                hasSettledBlock = true
                if Self.staysOnTop(opening: opening, setsDone: model.progress.done, landscape: landscape,
                                   largeText: typeSize.isAccessibilitySize) { return }
                try? await Task.sleep(for: .milliseconds(350))
                // Si la tarjeta y el que sigue caben juntos, la lista baja lo justo para verlo entero; si no, manda la
                // tarjeta.
                if !typeSize.isAccessibilitySize, let next = afterPlate,
                   Self.fitsWithNext(plate: plateHeight, next: next.height, viewport: listViewport) {
                    withAnimation(motion) { proxy.scrollTo(next.slot, anchor: .bottom) }
                    return
                }
                guard !plateVisible else { return }
                // Con letra de accesibilidad la placa no cabe entera: se alinea arriba para que el nombre del ejercicio no
                // quede bajo la cabecera (lo de abajo se ve al desplazar).
                withAnimation(motion) { proxy.scrollTo(SessionList.plateID, anchor: typeSize.isAccessibilitySize ? .top : .bottom) }
            }
            // Al salir el aviso "Serie 1 hecha · Deshacer", el botón de abajo crece y tapaba el final de la placa: la línea
            // del descanso ("Quedan 1:57 · luego la serie 2"), justo lo que se quiere ver. La placa sube hasta que su final
            // queda encima del aviso. Espera a que dejen de cambiar la placa y el pie (el teclado se recoge, sale la
            // pregunta de esfuerzo): con un solo intento a los 350 ms, a veces la pregunta se quedaba bajo el aviso.
            .task(id: UndoSettle(shown: model.undo?.shownAt, plate: plateHeight, viewport: listViewport)) {
                guard let shown = model.undo?.shownAt, model.editor == nil || model.isResting else { return }
                try? await Task.sleep(for: .milliseconds(250))
                guard !Task.isCancelled, model.undo?.shownAt == shown, settledUndo != shown,
                      model.editor == nil, !model.isPaused else { return }
                withAnimation(motion) { proxy.scrollTo(SessionList.plateID, anchor: .bottom) }
                // Un momento para acomodarse; después la lista es de quien la desliza.
                try? await Task.sleep(for: .seconds(1))
                if !Task.isCancelled { settledUndo = shown }
            }
            // Al abrir el teclado, la regla o las reps, la placa sube hasta verse entera: la última fila del teclado
            // no queda debajo del botón principal (un toque ahí marcaba la serie con el peso a medias).
            .onChange(of: model.editor) { _, editor in
                guard editor != nil else { return }
                Task {
                    try? await Task.sleep(for: .milliseconds(120))
                    // Hasta el final del editor, no de la placa: el nombre del ejercicio se queda a la vista.
                    withAnimation(motion) { proxy.scrollTo(SessionList.editorEndID, anchor: .bottom) }
                }
            }
            // Al girar o cerrar el Duo cambia lo que cabe: si la placa no se ve, la lista va hacia ella.
            .onChange(of: landscape) {
                Task {
                    try? await Task.sleep(for: .milliseconds(350))
                    guard !plateVisible else { return }
                    withAnimation(motion) { proxy.scrollTo(SessionList.plateID, anchor: typeSize.isAccessibilitySize ? .top : .bottom) }
                }
            }
        }
        .frame(maxWidth: singleWidth)
        .frame(maxWidth: .infinity)
    }

    /// Pausa, bajar, nombre y plan, fija bajo la hora: al desplazar, lo de abajo pasa por debajo con fondo limpio.
    private var header: some View {
        SessionHeader(model: model, showsName: !titleVisible, showsStats: !statsVisible, onExit: { model.destination = .exit },
                      onMinimize: onMinimize)
            .padding(.horizontal, CenitSpacing.screenMargin)
            // Barra fija de arriba con el aire de la orilla también arriba (en horizontal, sin hora encima, los botones
            // quedaban pegados al borde y chocaban).
            .padding(.top, CenitSpacing.screenMargin)
            // Acostado, más pegado: los aros, la tarjeta y el que sigue caben a la vez.
            .padding(.bottom, landscape ? CenitSpacing.inline : CenitSpacing.group)
            // Un fondo que tapa limpio lo que pasa por debajo (el título grande ya no se encima borroso). Solo cuando algo
            // pasa por debajo; con la lista arriba, su degradado cortaba distinto al de la pantalla y dejaba una franja
            // oscura (Duo abierto y parado, con la franja de la cámara alta).
            .background { if scrolledUnder { Color.clear.cenitSessionBarBackground().transition(.opacity) } }
            .animation(motion, value: scrolledUnder)
    }

    // MARK: Botón principal y aviso de deshacer

    /// Lo que mueve la lista tras marcar una serie: el aviso, el alto de la placa y lo que se ve de la lista.
    private struct UndoSettle: Equatable {
        var shown: Date?
        var plate: CGFloat
        var viewport: CGFloat
    }
    /// El aviso cuya placa ya quedó en su lugar.
    @State private var settledUndo: Date?

    private var footer: some View {
        footerContent
        .frame(maxWidth: singleWidth)
        .padding(.horizontal, CenitSpacing.screenMargin)
        .padding(.top, landscape ? CenitSpacing.item : CenitSpacing.stack)
        .padding(.bottom, CenitSpacing.item)
        .frame(maxWidth: .infinity)
    }

    /// El botón principal y lo que lo acompaña (avisos, «Salir», descanso ±30 s): fijo abajo.
    @ViewBuilder private var footerContent: some View {
        if model.isReordering {
            Button {
                withAnimation(motion) { model.isReordering = false; model.liftedBlock = nil }
            } label: { Text("Listo") }
            .buttonStyle(.cenitCapsule(.primary, size: .session, fullWidth: true))
        } else {
            trainingFooter
        }
    }

    private var trainingFooter: some View {
        VStack(spacing: CenitSpacing.group) {
            // Al volver a la app, "Seguimos · Press inclinado, serie 3".
            if let resume = model.resumeLine, model.undo == nil {
                Text(resume)
                    .cenitText(.supporting)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, CenitSpacing.inline)
                    .transition(CenitMotion.transition(.opacity.combined(with: .offset(y: CenitSpacing.inline)), reduceMotion: reduceMotion))
            }
            if asksRestAlert, model.isResting, !model.isPaused,
               Self.allowsRestAlert(voiceOver: voiceOver, undoVisible: model.undo != nil,
                                    effortVisible: model.effortPrompt != nil) {
                RestAlertCard(answer: $restAlertAnswer, isRequesting: $requestingRestAlert) { granted in
                    guard granted else { return }
                    model.restAlertRequest = nil
                    model.syncRestAlert()
                }
                // Si se deshace la serie antes de verla, sigue pendiente para el siguiente descanso.
                .onAppear { RestAlertPermission.markAsked() }
                .transition(CenitMotion.transition(.move(edge: .bottom).combined(with: .opacity), reduceMotion: reduceMotion))
            }
            if model.isPaused {
                Button { onMinimize() } label: { Text("Salir de la sesión") }
                    .buttonStyle(.cenitCapsule(.outline, size: .compact, fullWidth: true))
            }
            // Sin tarjeta donde ponerlo, «Deshacer» va aquí.
            if !model.undoLivesInPlate, let notice = model.undoNotice(motion: motion) {
                SessionNoticeRow(notice).transition(.opacity)
            }
            // La sesión libre vacía no tiene botón abajo: lo principal es "Agregar ejercicio" (la X termina o descarta).
            if !(model.isFree && model.session.exercises.isEmpty) || model.isPaused {
                // En el descanso, «−30 · Saltar descanso · +30» en un renglón del mismo alto. −30 nunca baja de «ya»; por
                // pulso mueve el mínimo y se apaga cuando ya pasó. El manual no tiene fin: solo saltar.
                RestStepRow(canAdd: SessionText.showsSkipRest(model: model) && model.canExtendRest, canRemove: model.canShortenRest,
                            onAdd: { withAnimation(motion) { model.extendRest(by: SessionModel.restStep) } },
                            onRemove: { withAnimation(motion) { model.extendRest(by: -SessionModel.restStep) } }) { primaryButton }
            }
        }
    }

    private var primaryButton: some View {
        Button {
            let instant = ContinuousClock().now
            guard Self.acceptsPrimaryTap(at: instant, after: lastPrimaryTap) else { return }
            lastPrimaryTap = instant
            withAnimation(motion) { model.primaryAction() }
        } label: {
            // Con letra grande, "Hecha · 34 × 10" se encoge un poco antes que partirse en dos renglones.
            HStack(spacing: CenitSpacing.item) {
                // Con letra de accesibilidad el ícono cede su lugar: «Saltar descanso» se cortaba.
                if !typeSize.isAccessibilitySize, let icon = SessionText.primaryIcon(model: model) { Image(systemName: icon).cenitIcon(.inRow) }
                // Entre −30 y +30 no cabe «· serie 3» (ya lo dice la tarjeta): queda «Saltar descanso» entero.
                ViewThatFits(in: .horizontal) {
                    Text(SessionText.primary(model: model)).contentTransition(.numericText()).lineLimit(1)
                    Text(SessionText.primaryShort(model: model)).contentTransition(.numericText())
                        .lineLimit(1).minimumScaleFactor(CenitShrink.tight)
                }
            }
        }
        .buttonStyle(.cenitCapsule(model.isResting && !model.isPaused ? .secondary : .primary, size: .session, fullWidth: true))
        .accessibilityLabel(Text(SessionText.primary(model: model)))
        .accessibilityHint(primaryHint)
    }

    /// Dos toques sobre el mismo sitio no deben saltar el descanso y anotar la siguiente serie.
    static func acceptsPrimaryTap(at instant: ContinuousClock.Instant, after previous: ContinuousClock.Instant?) -> Bool {
        guard let previous else { return true }
        return previous.duration(to: instant) >= .milliseconds(300)
    }

    private var primaryHint: Text {
        if model.isPaused { return Text("El tiempo y el descanso vuelven a correr") }
        if model.isResting, model.current == nil { return Text("Termina el descanso ahora") }
        if model.primaryOpensKeypad { return Text("Abre el teclado para escribir el peso") }
        if model.isResting { return Text("Termina el descanso; la serie la marcas al acabarla") }
        return Text("Registra la serie con estos valores")
    }


}

// MARK: - Cabecera

/// Pausa, bajar, nombre (al desplazar), barra de tramos y botón del plan.
struct SessionHeader: View {
    let model: SessionModel
    /// El nombre de la rutina sale aquí solo cuando el título grande de abajo ya no se ve (al desplazar): así no se lee
    /// "Empuje B" dos veces. Deja su lugar para que el pulso y el tiempo no se muevan.
    var showsName = true
    /// El pulso, el tiempo y el avance salen aquí solo cuando sus aros ya no se ven (al cerrar el Duo a media lista, el
    /// nombre ya se había ido pero los aros no, y el pulso y el tiempo se leían dos veces).
    var showsStats = true
    var onExit: () -> Void
    /// Bajar la sesión sin pausarla; abajo queda la barra con el ejercicio y el tiempo corriendo.
    var onMinimize: () -> Void = {}

    var body: some View {
        HStack(spacing: CenitSpacing.group) {
            // La ✕ es solo cerrar; salir de la sesión es pausar o terminar, con el ícono de pausa.
            HStack(spacing: CenitSpacing.item) {
                RoundIconButton(Text("Pausar o terminar"), systemImage: CenitSymbol.pause, action: onExit)
                // Junto a pausa, la flecha que baja la sesión (para ver la Biblioteca o Cómo vas sin detener el tiempo).
                RoundIconButton(Text("Bajar la sesión"), systemImage: CenitSymbol.minimize, action: onMinimize)
                    .accessibilityHint(model.isPaused ? Text("La sesión sigue en pausa") : Text("La sesión sigue corriendo en la barra de abajo"))
            }
            // El avance vive en la cajita de series. Arriba solo sale (con el nombre) cuando la fila de cajitas ya se fue al
            // desplazar: cada dato en un solo lugar a la vez.
            VStack(spacing: CenitSpacing.inline) {
                // Con la fila de datos ya fuera, la barra dice también el tiempo de la sesión, corriendo solo y quieto en la
                // pausa (el mismo reloj de la fila, `model.elapsed`).
                HStack(spacing: CenitSpacing.item) {
                    // Junto a «sigue solo» puede no caber: el nombre se ve entero o no se ve, nunca «Emp…».
                    ViewThatFits(in: .horizontal) {
                        Text(model.session.routineName).lineLimit(1)
                        Color.clear.frame(width: 0, height: 0)
                    }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .cenitText(.meta)
                        .opacity(showsName || showsStats ? 1 : 0)
                        .accessibilityHidden(!showsName && !showsStats)
                    Group {
                        SessionHeaderPulse(model: model)
                        SessionHeaderClock(model: model)
                    }
                    .opacity(showsStats ? 1 : 0)
                    .accessibilityHidden(!showsStats)
                }
                SegmentBar.sessionProgress(done: model.progress.done, total: model.progress.total, type: model.type)
                    .accessibilityLabel(Text("Avance: \(model.progress.done) de \(model.progress.total) series"))
                    .opacity(showsStats ? 1 : 0)
                    .accessibilityHidden(!showsStats)
            }
            RoundIconButton(Text("Plan de la sesión"), systemImage: "list.bullet") { model.destination = .plan }
        }
        // Es una barra fija: crece hasta AX1 y no más (con letra enorme partía el nombre, el pulso y el tiempo en
        // renglones y se comía media pantalla). El título de abajo sí crece completo.
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
        .lineLimit(1)
    }
}

/// El pulso en la barra de arriba (cuando la fila de datos ya no se ve). Dice lo mismo que la cajita (`WatchPulseReading`).
struct SessionHeaderPulse: View {
    let model: SessionModel

    var body: some View {
        let reading = WatchPulseReading(model: model)
        WatchRetry(model: model, label: reading.spoken) {
            Text("\(Image(systemName: reading.barSymbol)) \(reading.barText)")
                .foregroundStyle(reading.barColor)
                .cenitText(.meta, numeric: true)
                .contentTransition(.numericText())
                .fixedSize()
                .cenitTouchTarget(text: .meta)
        }
        .accessibilityIdentifier("session.header.pulse")
    }
}

/// Lo que dice el pulso, con el reloj adentro. La cajita y la barra de arriba leen esto y nada más, así nunca se
/// contradicen. Con pulso (del reloj o de otro sensor) siempre sale el número.
struct WatchPulseReading {
    let bpm: Int?
    let link: WatchLinkStatus

    init(bpm: Int?, link: WatchLinkStatus) {
        self.bpm = bpm
        self.link = link
    }

    @MainActor init(model: SessionModel) {
        #if DEBUG
        // `-cenitRelojSesion` fotografía un reloj que no manda pulso: el de los datos de ejemplo no cuenta.
        if LaunchFlags.string("cenitRelojSesion") != nil, model.watchLink != .connected {
            self.init(bpm: nil, link: model.watchLink)
            return
        }
        #endif
        self.init(bpm: model.currentHeartRate.map { Int($0.rounded()) }, link: model.watchLink)
    }

    /// Bajo el número, en la cajita.
    var caption: LocalizedStringKey {
        switch link {
        case .calling: "llamando"
        case .unanswered: "sin reloj"
        case .alone: "sigue solo"
        case .stopped: "no mide"
        case .opening: "abriendo"
        case .none, .connected: bpm == nil ? "sin pulso" : "pulso"
        }
    }

    var symbol: String {
        switch link {
        case .calling, .opening, .alone: "applewatch"
        case .unanswered, .stopped: "arrow.clockwise"
        case .connected: bpm == nil ? "heart.slash" : "applewatch"
        case .none: bpm == nil ? "heart.slash" : "heart.fill"
        }
    }

    /// «Sin reloj» se toca: va en el color del texto. «Sigue solo», en ámbar. Lo demás no pide nada.
    var captionColor: Color {
        switch link {
        case .unanswered, .stopped: CenitColor.label
        case .alone: CenitColor.caution
        case .none, .calling, .opening, .connected: CenitColor.secondaryLabel
        }
    }

    var barSymbol: String { bpm != nil && !link.needsWord ? "heart.fill" : symbol }
    var barText: Text { bpm.map { Text($0.formatted()) } ?? Text(caption) }
    var barColor: Color {
        if bpm != nil { return link.needsWord ? captionColor : CenitColor.Intensity.pulse }
        return link.needsWord ? captionColor : CenitColor.tertiaryLabel
    }

    var spoken: Text {
        let pulse = bpm.map { link == .connected ? Text("Pulso del Apple Watch: \($0) latidos por minuto")
                                : Text("Pulso: \($0) latidos por minuto") }
        let state: Text? = switch link {
        case .calling: Text("Llamando a tu reloj")
        case .unanswered: Text("Tu reloj no contesta")
        case .alone: Text("Tu reloj sigue solo")
        case .stopped: Text("Tu reloj dejó de medir. Tus series siguen aquí.")
        case .opening: Text("Abriendo Curlift en tu reloj…")
        case .none, .connected: nil
        }
        if let pulse, let state { return Text("\(pulse). \(state)") }
        return pulse ?? state ?? Text("Sin pulso")
    }
}

private extension WatchLinkStatus {
    /// Hay algo que decir del reloj aunque haya pulso de otro sensor.
    var needsWord: Bool { self == .unanswered || self == .alone || self == .stopped }
}

/// Si el reloj no contesta o dejó de medir, el pulso se toca: dice qué pasa y deja volver a intentar. En los demás estados es solo un dato.
struct WatchRetry<Content: View>: View {
    let model: SessionModel
    let label: Text
    @ViewBuilder var content: Content
    @State private var asks = false
    private var stopped: Bool { model.watchLink == .stopped }

    var body: some View {
        Group {
            if model.watchLink.canRetry {
                Button { asks = true } label: { content.contentShape(Rectangle()) }
                    .buttonStyle(.cenitPress)
                    .accessibilityLabel(label)
                    .accessibilityHint(Text("Para volver a llamarlo"))
            } else {
                content
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(label)
            }
        }
        .cenitConfirm(isPresented: $asks, title: stopped ? Text("Tu reloj dejó de medir") : Text("Tu reloj no contesta"),
                      // Podrías estar en una caminata: abrir Cénit en el reloj la termina.
                      message: stopped ? Text("Tus series siguen aquí. Volver a medir termina el entrenamiento que tengas abierto en el reloj.")
                          : Text("Sigues en el iPhone."),
                      confirm: stopped ? Text("Volver a medir") : Text("Reintentar"), cancel: Text("Ahora no"), role: .normal) {
            if stopped { WatchLink.shared.measureAgain(model) } else { WatchLink.shared.retryWatch(model) }
        }
        // Contestó con la hoja abierta: ya no hay nada que preguntar.
        .onChange(of: model.watchLink.canRetry) { _, can in if !can { asks = false } }
    }
}

/// El tiempo de la sesión en la barra de arriba (solo cuando la fila de datos ya no se ve). En la pausa se queda quieto y
/// dice «en pausa» a VoiceOver.
struct SessionHeaderClock: View {
    let model: SessionModel

    /// En pausa baja a gris, sin dejar de leerse.
    static let pausedInk = CenitColor.Hex.secondaryLabel

    var body: some View {
        Text(verbatim: SessionText.clock(model.elapsed))
            .cenitText(.meta, numeric: true)
            .foregroundStyle(Color(dynamic: model.isPaused ? Self.pausedInk : CenitColor.Hex.label))
            .contentTransition(.numericText())
            .fixedSize()
            .accessibilityIdentifier("session.header.clock")
            .accessibilityLabel(model.isPaused ? Text("En pausa. Tiempo: \(SessionText.clock(model.elapsed))")
                                : Text("Tiempo: \(SessionText.clock(model.elapsed))"))
    }
}

/// "Empuje B" y, debajo, la fila de datos: pulso, tiempo en sesión y series, en 28 y con cifras fijas. Cada cosa una vez. El
/// pulso sale solo en la fila (con un relojito si viene del Apple Watch) y, si la rutina se llama igual que el ejercicio de
/// ahora, el título no se repite (ya lo dice la placa).
struct SessionTitle: View {
    let model: SessionModel
    /// Con el ancho de sobra, el nombre y los tres aros van en un renglón y la tarjeta sube.
    var inline = false
    /// El nombre se ve entero o pasa a la cabecera: nunca cortado por la mitad bajo ella.
    var nameVisible = true
    /// Igual los tres cuadros: enteros o en la cabecera (en el Duo acostado se cortaban por arriba).
    var statsVisible = true
    var onStatsVisibility: (Bool) -> Void = { _ in }
    var onNameVisibility: (Bool) -> Void = { _ in }

    var body: some View {
        VStack(alignment: .leading, spacing: CenitSpacing.group) {
            if inline {
                HStack(spacing: CenitSpacing.group) {
                    if showsRoutineName { name.fixedSize() }
                    Spacer(minLength: CenitSpacing.group)
                    // AR2-B: los tres aros juntos, como una pieza, pegados a la derecha (antes se repartían todo el ancho y
                    // se veían regados).
                    stats.fixedSize(horizontal: true, vertical: false)
                }
            } else {
                if showsRoutineName { name }
                stats
            }
            // El reloj y el iPhone cambiaron la misma serie sin conexión; ganó el cambio más reciente.
            if let line = model.watchMergeLine {
                Text(line).cenitText(.meta, numeric: true)
            }
        }
        .padding(.horizontal, CenitSpacing.inline)
        .padding(.top, CenitSpacing.inline)
    }

    private var stats: some View {
        SessionStats(model: model)
            .opacity(statsVisible ? 1 : 0)
            .onScrollVisibilityChange(threshold: 0.95) { onStatsVisibility($0) }
    }

    private var name: some View {
        Text(model.session.routineName)
            .cenitFont(.sectionTitle)
            .accessibilityAddTraits(.isHeader)
            // En un renglón con los cuadros se va con ellos: si no, se leía dos veces, aquí y en la cabecera.
            .opacity(nameVisible && (!inline || statsVisible) ? 1 : 0)
            .onScrollVisibilityChange(threshold: 0.9) { onNameVisibility($0) }
    }

    /// «Press militar» arriba y en la placa se lee dos veces; si se llaman igual, solo la placa.
    private var showsRoutineName: Bool {
        guard let exercise = model.currentExercise?.name else { return true }
        return !SessionTitle.sameName(model.session.routineName, exercise)
    }

    static func sameName(_ a: String, _ b: String) -> Bool {
        a.trimmingCharacters(in: .whitespaces).compare(b.trimmingCharacters(in: .whitespaces),
                                                       options: [.caseInsensitive, .diacriticInsensitive]) == .orderedSame
    }
}

/// Los tres datos que más se miran entre series, grandes y legibles desde el banco. El pulso en el color de su zona; el
/// tiempo dice «en pausa» si está en pausa; las series, «8 /21» (la sesión libre no tiene total: «6 series»). Marcos: cada
/// dato centrado en un cuadro de pastillas (`SquareRing`) que dice lo suyo. Series: una pastilla por serie, llena al
/// hacerla. Tiempo: doce pastillas de cinco minutos, como la carátula de un reloj; a la hora da la vuelta y empieza otra
/// encima. Pulso: cinco pastillas, una por zona, llenas en su color hasta la zona en la que vas.
struct SessionStats: View {
    let model: SessionModel

    var body: some View {
        StatFigureRow {
            // El pulso se ve en la serie y en el descanso; sin lectura, una raya y por qué, nunca un hueco. Aquí mismo se
            // lee el reloj.
            let reading = WatchPulseReading(model: model)
            WatchRetry(model: model, label: reading.spoken) {
                SquareRing(pulsePills(bpm: Double(reading.bpm ?? 0))) {
                    CenitStat(value: pulseValue(reading), unit: reading.bpm == nil ? nil : Text("lpm"),
                              caption: Text("\(Image(systemName: reading.symbol)) \(Text(reading.caption))")
                                  .foregroundStyle(reading.captionColor),
                              size: .data, alignment: .center)
                }
            }
            .accessibilityIdentifier("session.stats.pulse")
            SquareRing(clockPills, track: clockTrack) {
                CenitStat(value: Text(SessionText.clock(model.elapsed)),
                          caption: model.isPaused ? Text("en pausa") : Text("en sesión"), size: .data, alignment: .center)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(model.isPaused ? Text("En pausa. Tiempo: \(SessionText.clock(model.elapsed))")
                                : Text("Tiempo: \(SessionText.clock(model.elapsed))"))
            SquareRing(setPills) {
                if model.isFree {
                    CenitStat(value: Text(model.progress.done.formatted()), caption: Text("series"), size: .data,
                              alignment: .center)
                } else {
                    CenitStat(value: Text(model.progress.done.formatted()), unit: Text(verbatim: "/\(model.progress.total)"),
                              caption: Text("series"), size: .data, alignment: .center)
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(model.isFree ? Text("\(model.progress.done) series hechas")
                                : Text("\(model.progress.done) de \(model.progress.total) series hechas"))
        }
        .contentTransition(.numericText())
    }

    private func pulseValue(_ reading: WatchPulseReading) -> Text {
        if let bpm = reading.bpm { return Text(bpm.formatted()).foregroundStyle(pulseColor(bpm: Double(bpm))) }
        return Text(verbatim: reading.link == .calling ? "···" : "–").foregroundStyle(CenitColor.tertiaryLabel)
    }

    /// Una pastilla por serie, en el orden de la sesión (las saltadas no cuentan): hecha en el color del tipo, la de ahora
    /// a media luz y lo que falta en gris. En la sesión libre no hay total: las hechas y una más, la que sigue.
    private var setPills: [RingPill] {
        let current = model.current
        var pills: [RingPill] = []
        for exercise in model.session.exercises {
            for index in exercise.sets.indices {
                let ref = SetRef(slot: exercise.id, index: index)
                switch model.session.status(of: ref) {
                case .skipped: continue
                case .pending:
                    pills.append(.init(model.type.color(opacity: .next), fill: ref == current ? 1 : 0))
                default:
                    pills.append(.init(model.type.color))
                }
            }
        }
        if model.isFree { pills.append(.init(model.type.color(opacity: .next))) }
        return pills
    }

    /// Doce pastillas de cinco minutos: la de ahora se va llenando. Pasada la hora la cuenta vuelve a empezar y la pista
    /// queda en gris medio, la vuelta que ya diste.
    private var clockPills: [RingPill] {
        let minute = 5 * 60.0
        let inHour = model.elapsed.truncatingRemainder(dividingBy: 12 * minute)
        return (0..<12).map { .init(CenitColor.label, fill: (inHour - Double($0) * minute) / minute) }
    }

    private var clockTrack: Color {
        model.elapsed >= 12 * 5 * 60 ? CenitColor.Chart.muted.color : CenitColor.Chart.track.color
    }

    /// El número grande lleva el color de su zona, el mismo de sus pastillas. Sin zonas (falta la edad), el de siempre.
    private func pulseColor(bpm: Double) -> Color { model.pulseColor(bpm: bpm) }

    /// Cinco pastillas, una por zona de pulso, llenas en su color hasta la zona en la que vas. Sin zonas (falta la edad),
    /// solo la pista.
    private func pulsePills(bpm: Double) -> [RingPill] {
        let zone = model.heartRate.zones?.zone(of: bpm) ?? 0
        return (0..<5).map { .init(CenitColor.Intensity.color($0), fill: $0 < zone ? 1 : 0) }
    }
}

/// La pantalla se queda encendida mientras haya una sesión abierta (con «Pantalla encendida» de Ajustes), también con la
/// sesión minimizada en la mini barra. Antes iba atada a que se viera la sesión: al minimizarla, el iPhone se apagaba.
struct SessionKeepsScreenOn: ViewModifier {
    /// Hay una sesión abierta y todavía no está en el Fin.
    var isActive: Bool
    @Query private var settingsList: [AppSettings]

    private var keepsOn: Bool { isActive && (settingsList.first?.keepScreenOn ?? true) }

    func body(content: Content) -> some View {
        content
            .onAppear { UIApplication.shared.isIdleTimerDisabled = keepsOn }
            .onChange(of: keepsOn) { _, on in UIApplication.shared.isIdleTimerDisabled = on }
    }
}
